import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_auto_notifications.dart';
import 'package:hermes_android/core/services/auto_messaging_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_turn_application_controller.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_turn_notification_sink.dart';

class _Secrets implements CredentialStore {
  String? value = jsonEncode({'api_key': 'fixture-secret'});
  String? cached;
  @override
  String? readCached(String key) => cached;
  @override
  Future<String?> read(String key) async => cached = value;
  @override
  Future<void> write(String key, String v) async => value = v;
  @override
  Future<void> delete(String key) async => value = cached = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('android-auto-test');
  late List<MethodCall> calls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notificationPrefs.value = NotificationPrefs.defaults;
    androidAutoNotificationsEnabled.value = true;
    AndroidAutoNotifications.carProjected.value = false;
    AndroidAutoNotifications.debugAvailable = true;
    AndroidAutoNotifications.debugChannel = channel;
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'carConnected' ? true : null;
    });
  });
  tearDown(() {
    AndroidAutoNotifications.debugAvailable = null;
    AndroidAutoNotifications.debugChannel = null;
    AndroidAutoNotifications.carProjected.value = false;
    androidAutoNotificationsEnabled.value = true;
    AutoMessagingService.debugOwnerAvailable = false;
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(AutoMessagingService.platform, null);
  });

  group('preference', () {
    test('defaults ON, and only a stored bool overrides it', () async {
      final prefs = await SharedPreferences.getInstance();
      androidAutoNotificationsEnabled.value = false;
      AndroidAutoNotifications.loadFromPrefs(prefs);
      expect(androidAutoNotificationsEnabled.value, isTrue);
      await prefs.setString(AndroidAutoNotifications.storageKey, 'nope');
      AndroidAutoNotifications.loadFromPrefs(prefs);
      expect(androidAutoNotificationsEnabled.value, isTrue);
      await prefs.setBool(AndroidAutoNotifications.storageKey, false);
      AndroidAutoNotifications.loadFromPrefs(prefs);
      expect(androidAutoNotificationsEnabled.value, isFalse);
    });

    test('off then on persists, notifies both transitions, withdraws car '
        'conversations when off and creates the channel when on', () async {
      final prefs = await SharedPreferences.getInstance();
      final seen = <bool>[];
      void listener() => seen.add(androidAutoNotificationsEnabled.value);
      androidAutoNotificationsEnabled.addListener(listener);
      addTearDown(
        () => androidAutoNotificationsEnabled.removeListener(listener),
      );

      await AndroidAutoNotifications.setEnabled(false, prefs);
      expect(prefs.getBool(AndroidAutoNotifications.storageKey), isFalse);
      expect(calls.map((c) => c.method), ['cancelAll']);
      expect(AndroidAutoNotifications.active, isFalse);

      await AndroidAutoNotifications.setEnabled(true, prefs);
      expect(prefs.getBool(AndroidAutoNotifications.storageKey), isTrue);
      expect(calls.map((c) => c.method), ['cancelAll', 'ensureChannel']);
      expect(calls.last.arguments, {
        'channelLabel': TurnNotificationService.turnChannel.name,
      });
      expect(seen, [false, true]);

      // A restart reads the persisted choice.
      await AndroidAutoNotifications.setEnabled(false, prefs);
      androidAutoNotificationsEnabled.value = true;
      AndroidAutoNotifications.loadFromPrefs(prefs);
      expect(androidAutoNotificationsEnabled.value, isFalse);
    });

    test(
      'builds without the extensions never touch the native owner',
      () async {
        AndroidAutoNotifications.debugAvailable = false;
        await AndroidAutoNotifications.setEnabled(true);
        await AndroidAutoNotifications.ensureChannel();
        await AndroidAutoNotifications.refreshCarConnection();
        expect(calls, isEmpty);
        expect(AndroidAutoNotifications.carActive, isFalse);
        expect(
          AndroidAutoNotifications.conversationsAllowed,
          isTrue,
          reason: 'Play keeps its phone conversations',
        );
      },
    );

    test('availability follows platform, Play and parked build gates', () {
      AndroidAutoNotifications.debugAvailable = null;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      // Tests run without ARES_PLAY_BUILD / ARES_PARKED_AUTOMOTIVE: the
      // GitHub build, which carries the extensions.
      expect(AndroidAutoNotifications.available, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(AndroidAutoNotifications.available, isFalse);
    });
  });

  group('car projection state', () {
    test(
      'refresh reads the native provider; failure is not connected',
      () async {
        await AndroidAutoNotifications.refreshCarConnection();
        expect(AndroidAutoNotifications.carProjected.value, isTrue);
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: 'x'),
        );
        await AndroidAutoNotifications.refreshCarConnection();
        expect(AndroidAutoNotifications.carProjected.value, isFalse);
        messenger.setMockMethodCallHandler(channel, null);
        AndroidAutoNotifications.carProjected.value = true;
        await AndroidAutoNotifications.refreshCarConnection();
        expect(AndroidAutoNotifications.carProjected.value, isFalse);
      },
    );

    test('the platform owner creates the channel eagerly, reads projection '
        'and follows native connection broadcasts', () async {
      AndroidAutoNotifications.debugChannel = null;
      final native = <String>[];
      messenger.setMockMethodCallHandler(AutoMessagingService.platform, (
        call,
      ) async {
        native.add(call.method);
        return call.method == 'carConnected' ? false : null;
      });
      final prefs = await SharedPreferences.getInstance();
      final service = AutoMessagingService(
        manager: ConnectionManager(prefs),
        turns: GatewayTurnApplicationController(),
        supported: true,
      )..initialize();
      addTearDown(service.dispose);
      await pumpEventQueue();
      expect(native, containsAll(['ensureChannel', 'carConnected', 'claim']));
      Future<void> broadcast(bool connected) => messenger.handlePlatformMessage(
        AutoMessagingService.platform.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('carConnection', connected),
        ),
        (_) {},
      );
      await broadcast(true);
      expect(AndroidAutoNotifications.carProjected.value, isTrue);
      await broadcast(false);
      expect(AndroidAutoNotifications.carProjected.value, isFalse);
    });

    test('switched off: no eager channel', () async {
      androidAutoNotificationsEnabled.value = false;
      await AndroidAutoNotifications.ensureChannel();
      expect(calls, isEmpty);
    });
  });

  group('reply route', () {
    ReplyAlertRoute route({
      bool onScreen = false,
      bool stopped = false,
      bool serverPush = false,
      bool failed = false,
    }) => AndroidAutoNotifications.replyRoute(
      onScreen: onScreen,
      stopped: stopped,
      serverPush: serverPush,
      failed: failed,
    );

    test('without a projected car the phone rules are unchanged', () {
      expect(route(), (skip: null, carOnlyElse: null));
      expect(route(failed: true), (skip: null, carOnlyElse: null));
      expect(route(onScreen: true).skip, 'Ares was on screen');
      expect(route(onScreen: true, stopped: true).skip, 'Ares was on screen');
      expect(route(stopped: true).skip, 'the turn was stopped');
      expect(route(serverPush: true).skip, 'server push delivers replies');
    });

    test(
      'a projected car gets on-screen and server-push replies, car only',
      () {
        AndroidAutoNotifications.carProjected.value = true;
        expect(route(), (skip: null, carOnlyElse: null));
        expect(route(onScreen: true), (
          skip: null,
          carOnlyElse: 'Ares was on screen',
        ));
        expect(route(serverPush: true), (
          skip: null,
          carOnlyElse: 'server push delivers replies',
        ));
        // Stopped or failed turns have no reply to read aloud.
        expect(route(onScreen: true, stopped: true).skip, 'Ares was on screen');
        expect(route(stopped: true).skip, 'the turn was stopped');
        expect(route(onScreen: true, failed: true).skip, 'Ares was on screen');
      },
    );

    test('switched off restores the phone-only rules', () {
      AndroidAutoNotifications.carProjected.value = true;
      androidAutoNotificationsEnabled.value = false;
      expect(route(onScreen: true).skip, 'Ares was on screen');
      expect(route(serverPush: true).skip, 'server push delivers replies');
    });
  });

  group('turn notification service', () {
    late ConnectionManager manager;
    late ConversationNotificationTarget target;
    late RecordingTurnNotificationSink sink;
    late TurnNotificationService service;

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final c = SavedConnection(
        id: 'c',
        label: 'C',
        host: 'fixture.invalid',
        port: 8642,
        apiKey: '',
        gatewayProfile: 'profile-a',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('saved_connections', [jsonEncode(c.toMap())]);
      manager = ConnectionManager(prefs, credentialStore: _Secrets());
      await manager.refreshConnectionCredentials('c');
      target = TurnNotificationService.conversationTarget(
        manager,
        manager.getConnections().single,
        'stored',
      )!;
      AutoMessagingService.debugOwnerAvailable = true;
      sink = RecordingTurnNotificationSink()..permissionResult = true;
      service = TurnNotificationService(sink: sink);
      await service.ensureInitialized();
    });

    Future<void> reply({String turn = 't1', String? carOnly}) =>
        service.showTurnCompleted(
          title: 'Chat',
          turnSummary: 'Answer',
          turnId: turn,
          sessionId: 'stored',
          connectionId: 'c',
          conversation: target,
          carOnlyElse: carOnly,
        );

    test('car-only without a projected car posts nothing', () async {
      await reply(carOnly: 'Ares was on screen');
      expect(sink.shown, isEmpty);
      expect(
        TurnNotificationService.recentAttempts.value.first.detail,
        'Ares was on screen',
      );
    });

    test('car-only with a projected car posts the conversation once per '
        'session burst, never an ordinary alert', () async {
      AndroidAutoNotifications.carProjected.value = true;
      await reply(carOnly: 'Ares was on screen');
      expect(sink.shown.map((n) => n.conversation), [same(target)]);
      // The background session owner settling the same reply: one car
      // conversation, not two.
      expect(
        await service.showConversationReply(
          title: 'Chat',
          body: 'Answer',
          turnId: 'classic-1',
          sessionId: 'stored',
          connectionId: 'c',
          conversation: target,
          carOnlyElse: 'Ares was on screen',
        ),
        isTrue,
      );
      expect(sink.shown, hasLength(1));
    });

    test(
      'car-only conversation rejected by the owner: no phone fallback',
      () async {
        AndroidAutoNotifications.carProjected.value = true;
        final rejecting = _RejectingSink()..permissionResult = true;
        final s = TurnNotificationService(sink: rejecting);
        await s.ensureInitialized();
        await s.showTurnCompleted(
          title: 'Chat',
          turnSummary: 'Answer',
          turnId: 't1',
          sessionId: 'stored',
          connectionId: 'c',
          conversation: target,
          carOnlyElse: 'Ares was on screen',
        );
        expect(rejecting.attempts, 1);
        expect(rejecting.shown, isEmpty);
      },
    );

    test('switched off: background replies use the ordinary alert, never a '
        'car-readable conversation', () async {
      androidAutoNotificationsEnabled.value = false;
      await reply();
      expect(sink.shown.map((n) => n.conversation), [isNull]);
      expect(
        await service.showConversationReply(
          title: 'Chat',
          body: 'Answer',
          turnId: 'classic-1',
          sessionId: 'stored',
          connectionId: 'c',
          conversation: target,
        ),
        isFalse,
        reason: 'caller keeps its generic alert',
      );
    });

    test('switched on: background replies stay conversations', () async {
      await reply();
      expect(sink.shown.map((n) => n.conversation), [same(target)]);
    });
  });
}

class _RejectingSink extends RecordingTurnNotificationSink {
  int attempts = 0;
  @override
  Future<void> show(TurnNotification notification) async {
    if (notification.conversation != null) {
      attempts++;
      throw StateError('Conversation authority unavailable');
    }
    await super.show(notification);
  }
}
