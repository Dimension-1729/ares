import 'dart:async';
import 'dart:io';

import '../models/connection.dart';
import 'tailnet_native.dart';
import 'tailnet_settings.dart';
import 'tailnet_transport.dart';
import 'tls_client_factory.dart';

/// Process-wide embedded-node lifecycle. No global socket or proxy is installed.
/// Callers must explicitly inject [tlsClientFactoryFor] into saved-connection
/// REST and WebSocket clients; normal connections never consult this service.
final class TailnetNodeService {
  TailnetNodeService({
    required this._backend,
    required TailnetSettingsStore settingsStore,
    required String stateDirectory,
  }) : _settings = settingsStore,
       _stateDirectory = stateDirectory {
    if (stateDirectory.trim().isEmpty) {
      throw ArgumentError.value(
        stateDirectory,
        'stateDirectory',
        'Use Android noBackupFilesDir for tsnet node keys',
      );
    }
  }

  final TailnetNodeBackend _backend;
  final TailnetSettingsStore _settings;
  final String _stateDirectory;

  TailnetNodeStatus _status = const TailnetNodeStatus(state: 'stopped');
  String? _connectionId;
  String? _startingConnectionId;
  SavedConnection? _activeConnection;
  SavedConnection? _suspendedConnection;
  String? _suspendingConnectionId;
  TailnetDialer? _dialer;
  bool _transitioning = false;
  int _lifecycleGeneration = 0;
  Completer<void>? _startDrain;
  Completer<void>? _closeDrain;

  // Only newly reserved IDs select isolated storage. Legacy IDs retain their
  // exact directory; no implicit migration, deletion, or identity replacement.
  static bool isIsolatedOwner(String id) => RegExp(
    r'^tailnet-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ).hasMatch(id);
  String _directoryFor(String id) =>
      isIsolatedOwner(id) ? '$_stateDirectory/owners/$id' : _stateDirectory;

  /// Only the uncommitted lease calls this. Invalidate a held start now, then
  /// wait for its late native close before removing its isolated local files.
  /// It never logs out and cannot remove legacy/common-directory node state.
  Future<void> discardProvisional(String id) async {
    if (!isIsolatedOwner(id)) throw ArgumentError('Not a provisional owner');
    final owns = ownsConnection(id);
    final drain = owns ? _startDrain : null;
    final closeDrain = owns ? _closeDrain : null;
    if (owns) await close();
    if (drain != null) await drain.future;
    if (closeDrain != null) await closeDrain.future;
    final directory = Directory(_directoryFor(id));
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  bool get lifecycleBusy => _transitioning;
  bool get hasOwner =>
      _connectionId != null ||
      _startingConnectionId != null ||
      _suspendedConnection != null ||
      _suspendingConnectionId != null;
  TailnetNodeStatus get status => _status;
  String? get activeConnectionId => _connectionId;
  bool ownsConnection(String connectionId) =>
      _connectionId == connectionId ||
      _startingConnectionId == connectionId ||
      _suspendedConnection?.id == connectionId ||
      _suspendingConnectionId == connectionId;
  bool isRunningFor(SavedConnection connection) =>
      _connectionId == connection.id &&
      _activeConnection?.host == connection.host &&
      _activeConnection?.port == connection.port &&
      _dialer != null;
  Future<TailnetStoredSettings> settingsFor(String connectionId) =>
      _settings.read(connectionId);

  static bool _sameSettings(
    TailnetConnectionSettings a,
    TailnetConnectionSettings b,
  ) =>
      a.enabled == b.enabled &&
      a.controlUrl == b.controlUrl &&
      a.hostname == b.hostname &&
      a.ephemeral == b.ephemeral;

  Future<TailnetNodeStatus> start(SavedConnection connection) async {
    if (_transitioning) {
      throw StateError('An embedded Tailscale lifecycle change is in progress');
    }
    if ((_connectionId != null && _connectionId != connection.id) ||
        (_suspendedConnection != null &&
            _suspendedConnection!.id != connection.id)) {
      throw StateError(
        'The embedded node is already owned by another connection',
      );
    }
    if (_connectionId == connection.id && _dialer != null) {
      return _status;
    }
    // Claim the transition before the first await so concurrent callers cannot
    // both enter the native process-wide start boundary.
    _transitioning = true;
    final drain = Completer<void>();
    _startDrain = drain;
    final generation = ++_lifecycleGeneration;
    _startingConnectionId = connection.id;
    _status = const TailnetNodeStatus(state: 'starting');
    try {
      final stored = await _settings.read(connection.id);
      if (generation != _lifecycleGeneration) return _status;
      if (!stored.settings.enabled) {
        _status = const TailnetNodeStatus(state: 'disabled');
        return _status;
      }
      final authKey = await _settings.authKeyForStart(connection.id) ?? '';
      if (generation != _lifecycleGeneration) return _status;
      final result = await _backend.start(
        stateDirectory: _directoryFor(connection.id),
        authKey: authKey,
        settings: stored.settings,
      );
      final current = await _settings.read(connection.id);
      final stale =
          generation != _lifecycleGeneration ||
          !current.settings.enabled ||
          !_sameSettings(current.settings, stored.settings);
      if (stale) {
        // A disable or replacement configuration won while native registration
        // was in flight. Close only that stale native node; never write the old
        // settings or auth key back over the user's newer configuration.
        await _backend.close();
        if (generation == _lifecycleGeneration) {
          _clearTransport();
          _suspendedConnection = null;
          _status = const TailnetNodeStatus(state: 'disabled');
        }
        return _status;
      }
      final dialer = TailnetDialer.forConnection(
        connection,
        proxyHost: result.proxyHost,
        proxyPort: result.proxyPort,
        proxyUsername: result.proxyUsername,
        proxyPassword: result.proxyPassword,
      );
      _connectionId = connection.id;
      _activeConnection = connection;
      _suspendedConnection = null;
      _dialer = dialer;
      _status = TailnetNodeStatus(
        state: result.status.state,
        tailscaleIps: List<String>.unmodifiable(result.status.tailscaleIps),
      );
      return _status;
    } on TailnetNativeException catch (error) {
      return _startFailed(error.code, generation);
    } on TailnetTransportException catch (error) {
      return _startFailed(error.code, generation);
    } catch (_) {
      return _startFailed('start_failed', generation);
    } finally {
      if (generation == _lifecycleGeneration) _startingConnectionId = null;
      _transitioning = false;
      _startDrain = null;
      drain.complete();
    }
  }

  Future<TailnetNodeStatus> _startFailed(String code, int generation) async {
    try {
      await _backend.close();
    } catch (_) {
      // Native close is best-effort during an already failed start.
    } finally {
      if (generation == _lifecycleGeneration) {
        _clearTransport();
        _status = TailnetNodeStatus(state: 'error', lastError: code);
      }
    }
    return _status;
  }

  /// A factory for the active SavedConnection only. An opted-in connection can
  /// never silently fall back to direct networking when its node is unavailable.
  TlsClientFactory tlsClientFactoryFor(SavedConnection connection) {
    if (_connectionId != connection.id ||
        _activeConnection?.host != connection.host ||
        _activeConnection?.port != connection.port ||
        _dialer == null) {
      throw StateError('The embedded Tailscale node is not running');
    }
    return TlsClientFactory(tailnetDialer: _dialer);
  }

  Future<TailnetNodeStatus> refreshStatus() async {
    try {
      final next = await _backend.status();
      _status = TailnetNodeStatus(
        state: next.state,
        tailscaleIps: List<String>.unmodifiable(next.tailscaleIps),
      );
      return _status;
    } on TailnetNativeException catch (error) {
      _status = TailnetNodeStatus(state: 'error', lastError: error.code);
      return _status;
    }
  }

  Future<void> close() async {
    _lifecycleGeneration++;
    _startingConnectionId = null;
    if (_transitioning) {
      // Native start holds its own mutex, so waiting here would make the
      // disable control hang. Invalidate it now; the late start closes itself.
      _clearTransport();
      _suspendedConnection = null;
      _status = const TailnetNodeStatus(state: 'stopped');
      return;
    }
    _transitioning = true;
    final drain = Completer<void>();
    _closeDrain = drain;
    try {
      await _backend.close();
      _clearTransport();
      _suspendedConnection = null;
      _status = const TailnetNodeStatus(state: 'stopped');
    } finally {
      _transitioning = false;
      _closeDrain = null;
      drain.complete();
    }
  }

  Future<void> suspendForBackground() async {
    final active = _activeConnection;
    if (active == null) {
      if (_startingConnectionId != null) await close();
      return;
    }
    _suspendingConnectionId = active.id;
    final closing = close();
    final generation = _lifecycleGeneration;
    try {
      await closing;
      if (generation == _lifecycleGeneration) _suspendedConnection = active;
    } finally {
      _suspendingConnectionId = null;
    }
  }

  Future<TailnetNodeStatus> resumeFromBackground() async {
    final connection = _suspendedConnection;
    _suspendedConnection = null;
    if (connection == null) {
      return _status;
    }
    return start(connection);
  }

  /// Account deletion/import cleanup is local and unconditional even if the
  /// control-plane logout fails. The explicit Forget UI uses [forgetNode]
  /// instead, which retains settings for retry when logout fails.
  Future<void> purgeAccount(String connectionId) async {
    final ownsNode = _connectionId == connectionId;
    try {
      if (ownsNode) {
        await _backend.logout();
      }
    } finally {
      if (ownsNode) {
        _clearTransport();
        _suspendedConnection = null;
        _status = const TailnetNodeStatus(state: 'stopped');
      }
      await _settings.clear(connectionId);
    }
  }

  /// Logs the node out of the tailnet, closes its proxy and erases the selected
  /// connection's auth key and opt-in settings. This is the Forget-node action's
  /// service boundary; UI activation must ask for explicit confirmation first.
  Future<void> forgetNode(String connectionId) async {
    if (_transitioning) {
      throw StateError('An embedded Tailscale lifecycle change is in progress');
    }
    _transitioning = true;
    try {
      try {
        await _backend.logout();
      } finally {
        _clearTransport();
      }
      await _settings.clear(connectionId);
      _status = const TailnetNodeStatus(state: 'stopped');
    } finally {
      _transitioning = false;
    }
  }

  void _clearTransport() {
    _connectionId = null;
    _activeConnection = null;
    _dialer = null;
  }
}
