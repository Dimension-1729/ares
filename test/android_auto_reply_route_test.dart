import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_auto_notifications.dart';
import 'package:hermes_android/core/services/auto_messaging_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/main_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_turn_notification_sink.dart';

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

/// #252: a reply that completes while Ares is on screen on the phone still
/// reaches a projected Android Auto car as a conversation notification.
void main() {
  late RecordingTurnNotificationSink sink;
  late NextGenGateway gateway;
  const channel = MethodChannel('android-auto-route-test');

  setUp(() {
    AndroidAutoNotifications.debugAvailable = true;
    AndroidAutoNotifications.debugChannel = channel;
    AndroidAutoNotifications.carProjected.value = false;
    androidAutoNotificationsEnabled.value = true;
    AutoMessagingService.debugOwnerAvailable = true;
  });
  tearDown(() {
    AndroidAutoNotifications.debugAvailable = null;
    AndroidAutoNotifications.debugChannel = null;
    AndroidAutoNotifications.carProjected.value = false;
    androidAutoNotificationsEnabled.value = true;
    AutoMessagingService.debugOwnerAvailable = false;
  });

  Future<void> pumpMain(WidgetTester tester) async {
    final conn = _conn();
    SharedPreferences.setMockInitialValues({
      '${NextGenPreferences.lastSessionKeyPrefix}c1': 's1',
      'saved_connections': [jsonEncode(conn.toMap())],
    });
    final prefs = await SharedPreferences.getInstance();
    sink = RecordingTurnNotificationSink()..permissionResult = true;
    final service = TurnNotificationService(sink: sink);
    await service.ensureInitialized();
    TurnNotificationService.debugShared = service;
    addTearDown(() => TurnNotificationService.debugShared = null);
    notificationPrefs.value = NotificationPrefs.defaults;
    gateway = NextGenGateway(conn);
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [conn],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: const NgMainPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    nextGenOpenRequest.value = (
      connectionId: 'c1',
      sessionId: 's1',
      profile: null,
      hasProfile: false,
      accountBinding: null,
      originMutation: null,
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    gateway.dispose();
    await tester.pump(const Duration(seconds: 30));
  }

  StreamEvent ev(String type, [Map<String, dynamic> data = const {}]) =>
      StreamEvent(type: type, data: data, sessionId: 's1');

  Future<void> replyInSight(WidgetTester tester, String text) async {
    gateway.debugEmit(ev('message.start'));
    gateway.debugEmit(ev('message.delta', {'text': text}));
    gateway.debugEmit(ev('message.complete', {'status': 'complete'}));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('in sight with Android Auto projecting: the car conversation '
      'is posted, nothing else', (tester) async {
    await pumpMain(tester);
    AndroidAutoNotifications.carProjected.value = true;
    await replyInSight(tester, 'Read me in the car');
    expect(
      sink.shown,
      hasLength(1),
      reason: '${sink.shown.map((n) => n.body)}',
    );
    final posted = sink.shown.single;
    expect(posted.body, 'Read me in the car');
    expect(posted.conversation, isNotNull);
    expect(posted.conversation!.data['sessionId'], 's1');
    expect(posted.conversation!.data['connectionId'], 'c1');
    expect(
      TurnNotificationService.recentAttempts.value.first.outcome,
      'posted',
    );
    await unmount(tester);
  });

  testWidgets('in sight without a car: unchanged, no notification', (
    tester,
  ) async {
    await pumpMain(tester);
    await replyInSight(tester, 'Seen on the phone');
    expect(sink.shown, isEmpty);
    expect(
      TurnNotificationService.recentAttempts.value.first.detail,
      'Ares was on screen',
    );
    await unmount(tester);
  });

  testWidgets('in sight, car projecting, switch off: no notification', (
    tester,
  ) async {
    await pumpMain(tester);
    AndroidAutoNotifications.carProjected.value = true;
    androidAutoNotificationsEnabled.value = false;
    await replyInSight(tester, 'Not for the car');
    expect(sink.shown, isEmpty);
    expect(
      TurnNotificationService.recentAttempts.value.first.detail,
      'Ares was on screen',
    );
    await unmount(tester);
  });

  testWidgets('in sight, car projecting, stopped turn: nothing to read', (
    tester,
  ) async {
    await pumpMain(tester);
    AndroidAutoNotifications.carProjected.value = true;
    gateway.debugEmit(ev('message.start'));
    gateway.debugEmit(ev('message.delta', {'text': 'Partial'}));
    gateway.debugEmit(ev('message.complete', {'status': 'interrupted'}));
    await tester.pump();
    await tester.pump();
    expect(sink.shown, isEmpty);
    await unmount(tester);
  });
}
