import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_auto_notifications.dart';
import 'package:hermes_android/core/services/auto_messaging_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/normal_gateway_application_session.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// #252: the reply to a car-dictated message is settled by the background
/// session owner. With Ares on screen it must still reach a projected car,
/// as the car conversation only (never a phone-shade fallback).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notificationPrefs.value = NotificationPrefs.defaults;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidAutoNotifications.debugAvailable = true;
    AndroidAutoNotifications.debugChannel = const MethodChannel('unused');
    AndroidAutoNotifications.carProjected.value = false;
    androidAutoNotificationsEnabled.value = true;
    AutoMessagingService.debugOwnerAvailable = true;
  });
  tearDown(() {
    notificationPrefs.value = NotificationPrefs.defaults;
    debugDefaultTargetPlatformOverride = null;
    AndroidAutoNotifications.debugAvailable = null;
    AndroidAutoNotifications.debugChannel = null;
    AndroidAutoNotifications.carProjected.value = false;
    androidAutoNotificationsEnabled.value = true;
    AutoMessagingService.debugOwnerAvailable = false;
  });

  Future<_Fixture> complete({
    required bool background,
    String status = 'complete',
    bool conversationRejected = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final f = _Fixture(
      background: background,
      manager: ConnectionManager(prefs),
      reject: conversationRejected,
    );
    addTearDown(f.close);
    await f.start();
    f.emit('message.start', {});
    f.emit('message.complete', {'text': 'Car answer', 'status': status});
    f.rpc.complete();
    await _flush();
    return f;
  }

  test('on screen, car projecting: one car conversation', () async {
    AndroidAutoNotifications.carProjected.value = true;
    final f = await complete(background: false);
    expect(f.sink.rows, hasLength(1));
    expect(f.sink.rows.single.conversation, isNotNull);
    expect(f.sink.rows.single.body, 'Car answer');
  });

  test('on screen, no car: nothing (unchanged)', () async {
    final f = await complete(background: false);
    expect(f.sink.rows, isEmpty);
  });

  test('on screen, car projecting, switch off: nothing', () async {
    AndroidAutoNotifications.carProjected.value = true;
    androidAutoNotificationsEnabled.value = false;
    final f = await complete(background: false);
    expect(f.sink.rows, isEmpty);
  });

  test('on screen, car projecting, failed turn: no phone alert', () async {
    AndroidAutoNotifications.carProjected.value = true;
    final f = await complete(background: false, status: 'error');
    expect(f.sink.rows, isEmpty);
  });

  test('on screen, car projecting, owner rejects: no phone fallback', () async {
    AndroidAutoNotifications.carProjected.value = true;
    final f = await complete(background: false, conversationRejected: true);
    expect(f.sink.attempts, 1);
    expect(f.sink.rows, isEmpty);
  });

  test('background keeps the conversation and its ordinary fallback', () async {
    final ok = await complete(background: true);
    expect(ok.sink.rows.single.conversation, isNotNull);
    final rejected = await complete(
      background: true,
      conversationRejected: true,
    );
    expect(rejected.sink.rows.single.conversation, isNull);
    expect(rejected.sink.rows.single.title, 'Hermes response ready');
  });
}

final _connection = SavedConnection(
  id: 'review',
  label: 'Review',
  host: 'review.invalid',
  port: 8642,
  apiKey: 'fixture-key',
);

class _Sink implements TurnNotificationSink {
  _Sink(this.reject);
  final bool reject;
  final rows = <TurnNotification>[];
  int attempts = 0;
  @override
  Future<void> initialize() async {}
  @override
  Future<bool?> requestPermission() async => true;
  @override
  Future<bool?> checkPermission() async => true;
  @override
  Future<NotificationResponse?> takeInitialLaunchResponse() async => null;
  @override
  Future<void> show(TurnNotification notification) async {
    if (notification.conversation != null) {
      attempts++;
      if (reject) throw StateError('Conversation authority unavailable');
    }
    rows.add(notification);
  }

  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

Future<void> _flush() async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _Fixture {
  _Fixture({
    required bool background,
    required ConnectionManager manager,
    required bool reject,
  }) : sink = _Sink(reject) {
    service = TurnNotificationService(sink: sink);
    session = NormalGatewayApplicationSession(
      connection: _connection,
      scope: 'auto-review',
      notifications: service,
      submit:
          ({
            required sessionId,
            required text,
            required onEvent,
            required onSent,
          }) {
            onSent();
            session.receiveEvent(
              'local',
              StreamEvent(
                type: 'turn.start',
                data: const {},
                turnId: 'fixture-turn',
              ),
            );
            entered.complete();
            return rpc.future;
          },
      resume: ({required localSessionId, required storedSessionId}) async =>
          ResumedGatewaySession(runtimeSessionId: 'runtime', running: true),
      history: (_) async => const [],
    );
    session.conversationFor = (id) => ConversationNotificationTarget(
      manager,
      _connection,
      {'connectionId': _connection.id, 'sessionId': id},
    );
    session.setLifecycle(background: background);
  }
  final _Sink sink;
  late final TurnNotificationService service;
  late final NormalGatewayApplicationSession session;
  late NormalGatewayChatOwner chat;
  final rpc = Completer<void>();
  final entered = Completer<void>();

  Future<void> start() async {
    await session.ready;
    await service.ensureInitialized();
    chat = session.chatFor('local', storedSessionId: 'canonical', title: 'Ex');
    chat
        .submitPrepared(
          reservation: chat.reserve()!,
          text: 'Prompt',
          localContent: 'Prompt',
        )
        .ignore();
    await entered.future;
  }

  void emit(String type, Map<String, dynamic> data) {
    session.receiveEvent(
      'local',
      StreamEvent(type: type, data: data, turnId: 'fixture-turn'),
    );
    if (type == 'message.complete') {
      session.receiveEvent(
        'local',
        StreamEvent(type: 'turn.end', data: data, turnId: 'fixture-turn'),
      );
    }
  }

  Future<void> close() async {
    await session.close();
  }
}
