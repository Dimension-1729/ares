import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues({});
    notificationPrefs.value = NotificationPrefs.defaults.copyWith(
      kind: HermesNotificationKind.newFreeModels,
      kindValue: true,
    );
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(WindowsToastSink.channel, null);
    debugDefaultTargetPlatformOverride = null;
    notificationPrefs.value = NotificationPrefs.defaults;
  });
  test(
    'Windows tickets retain account-fenced Free models destination without a fake chat',
    () async {
      final connection = SavedConnection(
        id: 'fixture',
        label: 'Fixture',
        host: 'example.invalid',
        port: 443,
        apiKey: 'test-key',
        gatewayProfile: 'research',
      );
      final target = WindowsToastTarget.captureFreeModels(
        connection,
        provider: 'openrouter',
        modelId: 'example/free',
        filter: 'new',
      )!;
      expect(target.sessionId, isEmpty);
      expect(target.matches(connection), isTrue);
      expect(
        target.matches(connection.copyWith(apiKey: 'different-account')),
        isFalse,
      );
      String? ticket;
      Map<Object?, Object?> platformPayload = {};
      messenger.setMockMethodCallHandler(WindowsToastSink.channel, (
        call,
      ) async {
        if (call.method == 'show') {
          platformPayload = call.arguments as Map;
          ticket = platformPayload['ticket'] as String;
        }
        if (call.method == 'listen') return ticket;
        return null;
      });
      final sink = WindowsToastSink();
      await sink.show(
        TurnNotification(
          id: 42,
          title: 'Public model title',
          body: 'Public model',
          payload: '',
          kind: HermesNotificationKind.newFreeModels,
          channel: TurnNotificationService.noticesChannel,
          windowsTarget: target,
        ),
      );
      expect(jsonEncode(platformPayload), isNot(contains('example/free')));
      expect(jsonEncode(platformPayload), isNot(contains('test-key')));
      final response =
          await WindowsToastSink().takeInitialLaunchResponse()
              as WindowsToastResponse;
      final route = NotificationRoute.fromResponse(response);
      expect(route.isFreeModelsRoute, isTrue);
      expect(route.connectionId, 'fixture');
      expect(route.originProfile, 'research');
      expect(route.freeModelsProvider, 'openrouter');
      expect(route.freeModelsModelId, 'example/free');
      expect(route.freeModelsFilter, 'new');
      expect(route.sessionId, isNull);
      expect(route.hasProvenance, isTrue);
      expect(await sink.takeInitialLaunchResponse(), isNull);
    },
  );
}
