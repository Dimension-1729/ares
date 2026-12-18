import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'connection_manager.dart';
import 'turn_notification_service.dart';

/// Native state of this phone's hermes-mobile-app-connector push pairing.
@immutable
class ConnectorPushState {
  const ConnectorPushState({
    this.deviceId,
    this.endpoint,
    this.p256dh,
    this.auth,
    this.installId,
    this.connectionId,
    this.paired = false,
    this.registering = false,
    this.lastError,
    this.received = 0,
    this.shown = 0,
  });

  factory ConnectorPushState.fromMap(Map<Object?, Object?> map) =>
      ConnectorPushState(
        deviceId: map['deviceId'] as String?,
        endpoint: map['endpoint'] as String?,
        p256dh: map['p256dh'] as String?,
        auth: map['auth'] as String?,
        installId: map['installId'] as String?,
        connectionId: map['connectionId'] as String?,
        paired: map['paired'] == true,
        registering: map['registering'] == true,
        lastError: map['lastError'] as String?,
        received: (map['received'] as num?)?.toInt() ?? 0,
        shown: (map['shown'] as num?)?.toInt() ?? 0,
      );

  final String? deviceId;
  final String? endpoint;
  final String? p256dh;
  final String? auth;
  final String? installId;
  final String? connectionId;
  final bool paired;
  final bool registering;
  final String? lastError;
  final int received;
  final int shown;

  bool get hasEndpoint => endpoint != null && p256dh != null && auth != null;

  // Value equality: refresh() re-reads native status constantly; an unchanged
  // status must not notify listeners (a new-but-equal object did, and the
  // settings card's listener restarted its refresh forever).
  @override
  bool operator ==(Object other) =>
      other is ConnectorPushState &&
      other.deviceId == deviceId &&
      other.endpoint == endpoint &&
      other.p256dh == p256dh &&
      other.auth == auth &&
      other.installId == installId &&
      other.connectionId == connectionId &&
      other.paired == paired &&
      other.registering == registering &&
      other.lastError == lastError &&
      other.received == received &&
      other.shown == shown;

  @override
  int get hashCode => Object.hash(
    deviceId,
    endpoint,
    p256dh,
    auth,
    installId,
    connectionId,
    paired,
    registering,
    lastError,
    received,
    shown,
  );

  /// Server push owns reply alerts for this connection; Ares's own reply
  /// notifications stand down so the user does not get two.
  bool deliversRepliesFor(String connectionId) =>
      paired && this.connectionId == connectionId;
}

class ConnectorPairingException implements Exception {
  ConnectorPairingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Pairs this phone with Nous's hermes-mobile-app-connector through the Ares
/// push relay (server/ares-push-relay). Pairing order matters:
///   1. relay /status: running + VAPID public key
///   2. UnifiedPush endpoint for the relay's VAPID key (native)
///   3. connector POST /pair {relay_url}: install key + preview key
///   4. preview key into the Keystore-wrapped native store
///   5. relay PUT /devices/{deviceId}: where the relay sends this install's pushes
/// The relay never sees notification text; only the phone holds the preview key.
class ConnectorPush {
  ConnectorPush._();
  @visibleForTesting
  ConnectorPush.forTest({this.pollInterval = const Duration(milliseconds: 1)});
  static final ConnectorPush instance = ConnectorPush._();

  static const channelName = 'com.hermesagent.hermes_android/connector_push';
  static const _channel = MethodChannel(channelName);
  Duration pollInterval = const Duration(milliseconds: 400);
  static const relayPlugin = 'ares-push-relay';
  static const connectorPlugin = 'hermes-mobile-app-connector';

  final ValueNotifier<ConnectorPushState> state = ValueNotifier(
    const ConnectorPushState(),
  );
  bool _initialized = false;

  /// Registers the native change listener and drains a connector tap that
  /// launched or resumed the app. Safe to call repeatedly.
  Future<void> initialize() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (!_initialized) {
      _initialized = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'changed') {
          await refresh();
          await _drainTap();
        }
      });
    }
    await refresh();
    await _drainTap();
  }

  Future<ConnectorPushState> refresh() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('status');
      if (raw != null) state.value = ConnectorPushState.fromMap(raw);
    } on MissingPluginException {
      // Non-Android host or a test without the channel.
    } on PlatformException {
      // Keep the last known state.
    }
    return state.value;
  }

  Future<void> _drainTap() async {
    try {
      final tap = await _channel.invokeMethod<String>('takeTap');
      if (tap == null || tap.isEmpty) return;
      notificationResponseHandler?.call(
        NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: tap,
        ),
      );
    } on MissingPluginException {
      // Not Android.
    } on PlatformException {
      // Nothing to route.
    }
  }

  Future<Map<String, dynamic>> _json(
    DashboardClient dashboard,
    String method,
    String endpoint, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final res = await dashboard.apiRequest(
      method,
      endpoint,
      body: body,
      queryParameters: query,
      timeout: const Duration(seconds: 15),
    );
    if (res.statusCode == 404) {
      throw ConnectorPairingException(
        endpoint.startsWith('plugins/$relayPlugin')
            ? 'The Ares push relay is not installed on the server '
                  '(server/ares-push-relay/install.sh).'
            : 'hermes-mobile-app-connector is not installed on the server.',
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String detail = 'HTTP ${res.statusCode}';
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['detail'] != null) {
          detail = '${decoded['detail']}';
        }
      } catch (_) {}
      throw ConnectorPairingException(detail);
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) {
      throw ConnectorPairingException('Unexpected reply from $endpoint');
    }
    return decoded;
  }

  /// Relay reachability as the server sees it; null when the relay plugin is
  /// missing.
  Future<Map<String, dynamic>?> relayStatus(DashboardClient dashboard) async {
    try {
      return await _json(dashboard, 'GET', 'plugins/$relayPlugin/status');
    } on ConnectorPairingException {
      return null;
    }
  }

  Future<ConnectorPushState> pair({
    required DashboardClient dashboard,
    required String connectionId,
    String? profile,
    Duration endpointTimeout = const Duration(seconds: 25),
  }) async {
    final query = profile == null ? null : {'profile': profile};
    final relay = await _json(dashboard, 'GET', 'plugins/$relayPlugin/status');
    if (relay['relay_running'] != true) {
      throw ConnectorPairingException(
        'The Ares push relay service is not running on the server.',
      );
    }
    final vapid = relay['vapid_public_key'] as String?;
    final relayUrl = relay['relay_url'] as String?;
    if (vapid == null || relayUrl == null) {
      throw ConnectorPairingException('The relay did not report its keys.');
    }

    // 2. UnifiedPush endpoint (arrives asynchronously from the distributor).
    try {
      await _channel.invokeMethod('register', {'vapid': vapid});
    } on PlatformException catch (e) {
      throw ConnectorPairingException(switch (e.code) {
        'push_transport_unavailable' =>
          'No push distributor is available on this phone.',
        'push_transport_choice' =>
          'Several push distributors are installed; choose one in '
              'Notifications first.',
        _ => e.message ?? e.code,
      });
    }
    final deadline = DateTime.now().add(endpointTimeout);
    var current = await refresh();
    while (!current.hasEndpoint) {
      if (current.lastError != null && !current.registering) {
        throw ConnectorPairingException(current.lastError!);
      }
      if (DateTime.now().isAfter(deadline)) {
        throw ConnectorPairingException(
          'The push distributor did not return an endpoint in time.',
        );
      }
      await Future<void>.delayed(pollInterval);
      current = await refresh();
    }

    // 3. Connector pairing: idempotent, returns the existing key if paired.
    final pairing = await _json(
      dashboard,
      'POST',
      'plugins/$connectorPlugin/pair',
      body: {'relay_url': relayUrl},
      query: query,
    );
    final installId = pairing['install_id'] as String?;
    final previewKey = pairing['preview_key'] as String?;
    if (installId == null || previewKey == null) {
      throw ConnectorPairingException(
        'The connector did not return an install id and preview key.',
      );
    }

    // 4. Preview key into the native, Keystore-wrapped store.
    await _channel.invokeMethod('setPairing', {
      'installId': installId,
      'previewKey': previewKey,
      'connectionId': connectionId,
    });

    // 5. Tell the relay where to deliver this install's notifications.
    final latest = await refresh();
    await _json(
      dashboard,
      'PUT',
      'plugins/$relayPlugin/devices/${latest.deviceId}',
      body: {
        'install_id': installId,
        'endpoint': latest.endpoint,
        'p256dh': latest.p256dh,
        'auth': latest.auth,
        'name': 'Ares',
      },
    );
    return refresh();
  }

  /// Stops server push to this phone. The connector's own pairing is left in
  /// place: another phone may share the same install key.
  Future<ConnectorPushState> unpair({DashboardClient? dashboard}) async {
    final deviceId = state.value.deviceId;
    if (dashboard != null && deviceId != null) {
      try {
        await _json(
          dashboard,
          'DELETE',
          'plugins/$relayPlugin/devices/$deviceId',
        );
      } catch (_) {
        // The relay also prunes an endpoint the distributor reports gone.
      }
    }
    try {
      await _channel.invokeMethod('unpair');
    } on MissingPluginException {
      // Not Android.
    }
    return refresh();
  }

  /// Takes down visible server-push notifications, e.g. after message
  /// previews or lock-screen previews are switched off, so no text lingers.
  Future<void> cancelVisible() async {
    try {
      await _channel.invokeMethod('cancelVisible');
    } on MissingPluginException {
      // Not Android.
    } on PlatformException {
      // Best effort: new notifications already follow the switch.
    }
  }
}
