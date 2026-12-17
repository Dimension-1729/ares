import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/connection.dart';
import 'credential_store.dart';
import 'tailnet_native.dart';
import 'tailnet_node.dart';
import 'tailnet_settings.dart';
import 'tls_client_factory.dart';

/// Process-wide activation authority. Normal SavedConnections never touch the
/// native library and retain the original const direct TLS factory.
final class TailnetRuntime extends ChangeNotifier with WidgetsBindingObserver {
  TailnetRuntime._();
  static final TailnetRuntime instance = TailnetRuntime._();

  static const MethodChannel _channel = MethodChannel(
    'com.hermesagent.hermes_android/tailnet',
  );

  TailnetNodeService? _service;
  bool _available = false;
  bool _initialized = false;
  bool _background = false;
  Future<void> _lifecycleTail = Future<void>.value();

  bool get initialized => _initialized;
  bool get nativeSupportPresent => _available;
  TailnetNodeService? get service => _service;
  TailnetNodeStatus get status =>
      _service?.status ?? const TailnetNodeStatus(state: 'unavailable');

  static TlsClientFactory factoryForConnection(SavedConnection connection) {
    if (!connection.tailnetEnabled) return const TlsClientFactory();
    final service = instance._service;
    if (!instance._available || service == null) {
      throw StateError('Embedded Tailscale native support is unavailable');
    }
    return service.tlsClientFactoryFor(connection);
  }

  static String? unsupportedReason(SavedConnection connection) {
    if (connection.isLocalDevice) {
      return 'Embedded Tailscale is not available for the local device.';
    }
    if (connection.usesBrowserSignIn) {
      return 'Browser sign-in is not supported over embedded Tailscale.';
    }
    if (connection.dashboardPortOverride != null &&
        connection.dashboardPortOverride != connection.port) {
      return 'A separate dashboard port cannot use this host-only transport.';
    }
    final override = connection.desktopGatewayUrl?.trim();
    if (override != null && override.isNotEmpty) {
      final uri = Uri.tryParse(override);
      if (uri == null ||
          uri.host != connection.host ||
          uri.port != connection.port) {
        return 'A separate dashboard origin cannot use this transport.';
      }
    }
    if (!connection.singleLogin &&
        connection.hasDashboardAuth &&
        !connection.dashboardProxied) {
      return 'Only a same-origin proxied dashboard is supported.';
    }
    return null;
  }

  Future<void> initialize(
    List<SavedConnection> connections, {
    String? selectedConnectionId,
    TailnetNodeBackend? backend,
    String? stateDirectory,
    bool? platformSupported,
  }) async {
    if (_initialized) return;
    final android = platformSupported ?? (!kIsWeb && Platform.isAndroid);
    if (!android || !tailnetNativeBuildEnabled && backend == null) {
      _initialized = true;
      _available = false;
      notifyListeners();
      return;
    }
    try {
      final actualBackend = backend ?? FfiTailnetNodeBackend();
      final directory =
          stateDirectory ??
          await _channel.invokeMethod<String>('getNoBackupStateDirectory');
      if (directory == null ||
          directory.trim().isEmpty ||
          !await actualBackend.isAvailable()) {
        _available = false;
      } else {
        _service = TailnetNodeService(
          backend: actualBackend,
          settingsStore: TailnetSettingsStore(FlutterSecureCredentialStore()),
          stateDirectory: directory,
        );
        _available = true;
        WidgetsBinding.instance.addObserver(this);
      }
    } catch (_) {
      _service = null;
      _available = false;
    }
    _initialized = true;
    notifyListeners();
    // Registration belongs to the connection owner, which can present a
    // recoverable Tailscale screen. Never hold the root startup scaffold on a
    // control-plane round trip (the native registration timeout is 90 seconds).
  }

  @visibleForTesting
  Future<void> configureForTesting(
    TailnetNodeService service, {
    bool available = true,
  }) async {
    _service = service;
    _available = available;
    _initialized = true;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    WidgetsBinding.instance.removeObserver(this);
    _service = null;
    _available = false;
    _initialized = false;
    _background = false;
    notifyListeners();
  }

  /// First setup may claim an idle node but must never displace a saved owner.
  Future<TailnetNodeStatus> startProvisional(SavedConnection connection) async {
    final service = _service;
    if (!_available ||
        service == null ||
        _background ||
        !TailnetNodeService.isIsolatedOwner(connection.id) ||
        unsupportedReason(connection) != null) {
      throw StateError('Embedded Tailscale is unavailable for setup');
    }
    final result = await service.start(connection);
    notifyListeners();
    return result;
  }

  Future<TailnetNodeStatus> start(SavedConnection connection) async {
    if (!connection.tailnetEnabled) {
      return const TailnetNodeStatus(state: 'disabled');
    }
    final reason = unsupportedReason(connection);
    if (reason != null) throw StateError(reason);
    final service = _service;
    if (!_available || service == null) {
      throw StateError('Embedded Tailscale native support is unavailable');
    }
    if (service.activeConnectionId != null &&
        !service.isRunningFor(connection)) {
      await service.close();
    }
    final result = await service.start(connection);
    notifyListeners();
    return result;
  }

  Future<void> ensureStarted(SavedConnection connection) async {
    final result = await start(connection);
    final service = _service;
    if (service == null || !service.isRunningFor(connection)) {
      throw StateError(
        'Embedded Tailscale could not start (${result.lastError ?? 'stopped'})',
      );
    }
  }

  Future<void> stop(String connectionId) async {
    final service = _service;
    if (service != null && service.ownsConnection(connectionId)) {
      await service.close();
      notifyListeners();
    }
  }

  Future<void> forgetNode(String connectionId) async {
    final service = _service;
    if (service == null) {
      throw StateError('Embedded Tailscale native support is unavailable');
    }
    await service.forgetNode(connectionId);
    notifyListeners();
  }

  Future<void> purgeAccount(String connectionId) async {
    final service = _service;
    if (service == null) return;
    try {
      await service.purgeAccount(connectionId);
    } finally {
      notifyListeners();
    }
  }

  Future<void> closeForImport(Set<String> affectedIds) async {
    final service = _service;
    if (service != null && affectedIds.contains(service.activeConnectionId)) {
      await service.close();
      notifyListeners();
    }
  }

  /// The node is not stopped in the background: a reply still streaming when
  /// the user switches apps (protected by the keep-alive service) must keep
  /// its connection. Only a first-time setup is refused while backgrounded.
  /// On return, a node that Android froze or killed is restarted.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _background = false;
      _lifecycleTail = _lifecycleTail
          .then((_) async {
            final service = _service;
            if (service != null) await service.recoverAfterResume();
            notifyListeners();
          })
          .catchError((Object _) {});
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _background = true;
    }
  }
}
