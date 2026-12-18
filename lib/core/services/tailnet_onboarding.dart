import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/client_certificate.dart';
import 'connection_manager.dart';
import 'hermes_sign_in.dart';
import 'tailnet_node.dart';
import 'tailnet_runtime.dart';
import 'tailnet_settings.dart';

final class TailnetOnboardingBusy extends StateError {
  TailnetOnboardingBusy()
    : super('The embedded node has another owner or a pending transition');
}

/// The control server did not accept this phone: usually an auth key that was
/// already used, expired or revoked.
final class TailnetRegistrationFailed extends StateError {
  TailnetRegistrationFailed() : super('Tailscale registration failed');
}

/// An explicitly requested, unsaved first-connection transport. It never enters
/// the saved account list until the ordinary gateway sign-in has succeeded.
/// Native registration remains in the existing backend's helper isolate.
final class TailnetOnboarding {
  TailnetOnboarding._(
    this.manager,
    this.connection,
    this._service,
    this._owner,
  );

  final ConnectionManager manager;
  final SavedConnection connection;
  final TailnetNodeService _service;
  final bool Function() _owner;
  final Set<http.Client> _clients = {};
  bool _cancelled = false;
  bool _handedOff = false;
  Future<void>? _cleanup;

  bool get isCurrent => !_cancelled && _owner();
  String? get provisionalId => _handedOff ? null : connection.id;

  static Future<TailnetOnboarding> open({
    required ConnectionManager manager,
    required GatewayUrl url,
    required TailnetConnectionSettings settings,
    required String authKey,
    required bool Function() isCurrent,
    required void Function(TailnetOnboarding) onStaged,
  }) async {
    final runtime = TailnetRuntime.instance;
    final service = runtime.service;
    if (!runtime.nativeSupportPresent || service == null || !isCurrent()) {
      throw StateError('Native Tailscale unavailable');
    }
    final connection = await manager.stageTailnetBootstrap(
      url,
      settings,
      authKey: authKey,
      isCurrent: isCurrent,
    );
    final lease = TailnetOnboarding._(manager, connection, service, isCurrent);
    try {
      onStaged(lease); // The caller can cancel even while native start is held.
      lease._requireCurrent();
      if (service.lifecycleBusy || service.hasOwner) {
        throw TailnetOnboardingBusy();
      }
      final status = await runtime.startProvisional(connection);
      lease._requireCurrent();
      if (!status.isRunning || !service.isRunningFor(connection)) {
        if (status.lastError == 'registration_failed') {
          throw TailnetRegistrationFailed();
        }
        throw StateError('Native Tailscale not connected');
      }
      await manager.clearTailnetBootstrapKey(connection.id);
      lease._requireCurrent();
      return lease;
    } catch (_) {
      await lease.cancel();
      rethrow;
    }
  }

  void _requireCurrent() {
    if (!isCurrent) throw StateError('Tailscale setup cancelled');
  }

  /// A fresh client, closed by probe/sign-in's normal ownership contract. Every
  /// request rechecks the lease and exact gateway origin. Nothing is exported,
  /// no process-wide networking override is installed, and no direct fallback
  /// exists if this node stopped or the owner changed.
  http.Client createClient(ClientCertificateConfig? certificate) {
    _requireCurrent();
    final client = _LeaseClient(
      _service.tlsClientFactoryFor(connection).createRestClient(certificate),
      () => isCurrent && _service.isRunningFor(connection),
      Uri.parse(connection.desktopGatewayUrl!),
      (client) => _clients.remove(client),
    );
    _clients.add(client);
    return client;
  }

  /// Called immediately when ConnectionManager has committed the same ID.
  /// Afterwards disposal closes only temporary HTTP clients, not the saved node.
  void handOff(SavedConnection saved) {
    _requireCurrent();
    if (saved.id != connection.id ||
        !saved.tailnetEnabled ||
        saved.host != connection.host ||
        saved.port != connection.port) {
      throw StateError('Tailscale owner mismatch');
    }
    _handedOff = true;
  }

  Future<void> cancel() {
    _cancelled = true; // Revoke before any await, including secure-store I/O.
    for (final client in _clients.toList()) {
      client.close();
    }
    if (_handedOff || manager.tailnetBootstrapCommitted(connection.id)) {
      return Future<void>.value();
    }
    return _cleanup ??= () async {
      // Both calls revoke synchronously. Start the two cleanups before awaiting
      // either: a held native reply must not delay transaction cancellation.
      final node = _service.discardProvisional(connection.id);
      final settings = manager.discardTailnetBootstrap(connection.id);
      await Future.wait([node, settings]);
    }();
  }
}

final class _LeaseClient extends http.BaseClient {
  _LeaseClient(this.inner, this.current, this.origin, this.onClosed);
  final http.Client inner;
  final bool Function() current;
  final Uri origin;
  final void Function(http.Client) onClosed;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (closed ||
        !current() ||
        request.url.host != origin.host ||
        request.url.port != origin.port ||
        request.url.scheme != origin.scheme ||
        request.url.userInfo.isNotEmpty) {
      throw StateError('Tailscale request outside the active gateway lease');
    }
    request.followRedirects = false;
    return inner.send(request);
  }

  @override
  void close() {
    if (closed) return;
    closed = true;
    inner.close();
    onClosed(this);
  }
}
