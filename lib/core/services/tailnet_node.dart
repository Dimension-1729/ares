import 'dart:async';
import 'dart:convert';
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

  /// tsnet keeps the node identity in this file under the owner directory.
  static const String nodeStateFile = 'tailscaled.state';

  /// Ares' own marker beside a registered identity: the control server it
  /// belongs to. Written only after a successful registration.
  static const String identityMarkerFile = 'ares-node.json';

  /// One registered identity from a setup that never finished (the gateway
  /// probe failed, the address changed, the user cancelled). Auth keys are
  /// usually single-use and are erased once used, so deleting this identity
  /// would leave an orphaned node in the tailnet and a phone that cannot join
  /// again without a new key. The next setup for the same control server
  /// adopts it instead of registering anew.
  String get parkedDirectory => '$_stateDirectory/owners/_parked';

  static Future<bool> _hasIdentity(String directory) =>
      File('$directory/$nodeStateFile').exists();

  Future<String?> _markerControlUrl(String directory) async {
    try {
      final raw = await File('$directory/$identityMarkerFile').readAsString();
      final value = (jsonDecode(raw) as Map<String, dynamic>)['control_url'];
      return value is String ? value : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeMarker(String directory, String controlUrl) async {
    try {
      await File(
        '$directory/$identityMarkerFile',
      ).writeAsString(jsonEncode(<String, String>{'control_url': controlUrl}));
    } catch (_) {
      // Best effort: without a marker the identity is simply never adopted.
    }
  }

  /// Moves a parked identity into an isolated owner's empty directory when it
  /// was registered against the same control server.
  Future<void> _adoptParked(String id, String controlUrl) async {
    if (!isIsolatedOwner(id)) return;
    final target = _directoryFor(id);
    if (await _hasIdentity(target)) return;
    final parked = Directory(parkedDirectory);
    if (!await parked.exists() || !await _hasIdentity(parked.path)) return;
    if (await _markerControlUrl(parked.path) != controlUrl) return;
    final existing = Directory(target);
    if (await existing.exists()) await existing.delete(recursive: true);
    await existing.parent.create(recursive: true);
    await parked.rename(target);
  }

  /// Synchronous on purpose: a few small files, and Forget node must not wait
  /// on a file-system future (it runs inside the UI's confirmation flow).
  Future<void> _discardParked() async {
    try {
      final parked = Directory(parkedDirectory);
      if (parked.existsSync()) parked.deleteSync(recursive: true);
    } on FileSystemException {
      // Best effort: Forget's logout and settings erasure still stand.
    }
  }

  /// Only the uncommitted lease calls this. Invalidate a held start now, then
  /// wait for its late native close. A registered identity is parked for the
  /// next setup; anything else in the isolated directory is removed. It never
  /// logs out and cannot touch legacy/common-directory node state.
  Future<void> discardProvisional(String id) async {
    if (!isIsolatedOwner(id)) throw ArgumentError('Not a provisional owner');
    final owns = ownsConnection(id);
    final drain = owns ? _startDrain : null;
    final closeDrain = owns ? _closeDrain : null;
    if (owns) await close();
    if (drain != null) await drain.future;
    if (closeDrain != null) await closeDrain.future;
    final directory = Directory(_directoryFor(id));
    if (!await directory.exists()) return;
    if (await _hasIdentity(directory.path) &&
        await _markerControlUrl(directory.path) != null) {
      await _discardParked();
      await directory.rename(parkedDirectory);
      return;
    }
    await directory.delete(recursive: true);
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
      final directory = _directoryFor(connection.id);
      try {
        await _adoptParked(connection.id, stored.settings.controlUrl);
      } catch (_) {
        // A failed adoption leaves an ordinary first registration.
      }
      if (generation != _lifecycleGeneration) return _status;
      final result = await _backend.start(
        stateDirectory: directory,
        authKey: authKey,
        settings: stored.settings,
      );
      if (isIsolatedOwner(connection.id) && await _hasIdentity(directory)) {
        await _writeMarker(directory, stored.settings.controlUrl);
      }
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

  /// The node keeps running while Ares is in the background, so a reply that
  /// is still streaming (and the keep-alive service protecting it) keeps its
  /// connection. Android may still freeze or kill the process; on return this
  /// restarts the node only when it is no longer running.
  Future<TailnetNodeStatus> recoverAfterResume() async {
    final connection = _activeConnection;
    if (connection == null || _transitioning) return _status;
    final current = await refreshStatus();
    // Starting: tsnet is reconnecting by itself after the process thawed.
    if (current.isRunning ||
        current.state == 'Starting' ||
        _activeConnection?.id != connection.id) {
      return _status;
    }
    await close();
    return start(connection);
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
      await _discardParked();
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
