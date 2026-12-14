import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/widgets/group_conversation_options.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'mobile_push_service_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late fixture.Fixture f;
  setUp(() async {
    notificationPrefs.value = NotificationPrefs.defaults;
    f = fixture.Fixture();
    await f.setup();
  });
  tearDown(() => f.close());

  test('only a typed gateway settled pass is hidden, never idle prose', () {
    RoomLogEvent event(
      String kind,
      String actor,
      Map<String, dynamic> payload,
    ) => RoomLogEvent(
      seq: 1,
      eventId: 'e',
      kind: kind,
      actorKind: actor,
      payload: payload,
    );
    expect(
      isGroupIdleEvent(
        event('turn.settled', 'gateway', {
          'passed': true,
          'message_event_id': null,
        }),
      ),
      isTrue,
    );
    for (final other in [
      event('message.member', 'member', {'text': 'idle'}),
      event('message.member', 'member', {'text': 'I fixed the idle timeout.'}),
      event('turn.settled', 'gateway', {
        'passed': false,
        'message_event_id': 'message',
      }),
      event('turn.settled', 'gateway', {
        'passed': 'true',
        'message_event_id': null,
      }),
      event('turn.settled', 'gateway', {'passed': true}),
      event('turn.settled', 'member', {
        'passed': true,
        'message_event_id': null,
      }),
    ]) {
      expect(isGroupIdleEvent(other), isFalse);
    }
  });

  test(
    'old server group refusal has no permission, disable or registration effects',
    () async {
      f.seed(active: true);
      await f.service.initialize(f.manager);
      f.methods.clear();
      f.requests.clear();
      await expectLater(
        f.service.configureGroups(f.connection, ['room-a']),
        throwsFormatException,
      );
      expect(f.service.active, isTrue);
      expect(f.methods, isNot(contains('disable')));
      expect(f.methods, isNot(contains('permission')));
      expect(f.methods, isNot(contains('enable')));
      expect(
        f.requests.where(
          (r) =>
              r.method != 'GET' && r.url.path.contains('/plugins/mobile-push/'),
        ),
        isEmpty,
      );
    },
  );

  test(
    'room opt-in renews the encrypted handshake without broadening legacy sessions',
    () async {
      f.seed(active: true);
      await f.service.initialize(f.manager);
      f.onCapabilities = (_) async => http.Response(
        jsonEncode({
          'schema': 1,
          'registration_fence': 1,
          'enabled': true,
          'session_scope_modes': ['explicit', 'authorized'],
          'transports': ['webpush'],
          'vapid_public_key': base64Url
              .encode([4, ...List.filled(64, 1)])
              .replaceAll('=', ''),
          'group_push': {
            'schema': 1,
            'placement': 'profile',
            'kinds': ['group_message', 'group_idle'],
          },
        }),
        200,
      );
      f.onGroupAccess = (_) async => http.Response(
        jsonEncode({
          'schema': 1,
          'placement': 'profile',
          'room_id': 'room-a',
          'allowed': true,
        }),
        200,
      );
      f.afterCommand = (method, args) async {
        if (method == 'enable') {
          f.native.addAll({
            'endpoint': 'https://distributor.invalid/fixture',
            'keys': {'p256dh': 'fixture', 'auth': 'fixture'},
          });
          f.challenge();
        }
      };
      f.onEvents = (_) async => http.Response(
        jsonEncode({
          'installation_id': f.native['installation'],
          'generation': 7,
          'session_scope': 'explicit',
          'events': [],
          'has_more': false,
          'next_cursor': 0,
        }),
        200,
      );
      await f.service.configureGroups(f.connection, ['room-a']);
      expect(f.service.active, isTrue);
      expect(f.service.groupRooms, ['room-a']);
      expect(f.service.groupIdle, isFalse);
      final body =
          jsonDecode(f.requests.lastWhere((r) => r.method == 'PUT').body)
              as Map;
      expect(body['group_rooms'], ['room-a']);
      expect(body['group_idle'], isFalse);
      expect(body['session_ids'], ['durable-session']);
      expect(body.containsKey('session_scope'), isFalse);
    },
  );

  test(
    'group reconciliation routes a room, never a room-shaped session; revocation invalidates tap',
    () async {
      f.seed(active: true);
      f.native.addAll({
        'group_rooms': ['room-a'],
        'group_idle': false,
      });
      final group = {
        'cursor': 1,
        'event_id': 'group-event',
        'kind': 'group_message',
        'room_id': 'room-a',
        'expires_at': f.expiry,
      };
      var revoked = false;
      f.onEvents = (request) async {
        expect(
          request.url.queryParameters['installation_id'],
          f.native['installation'],
        );
        expect(request.url.queryParameters['generation'], '7');
        return http.Response(
          jsonEncode({
            'installation_id': f.native['installation'],
            'generation': 7,
            'session_scope': 'explicit',
            'events': revoked
                ? []
                : [
                    group,
                    {
                      ...group,
                      'event_id': 'private-session-disguised',
                      'session_id': 'room-a',
                    },
                    {...group, 'event_id': 'other-room', 'room_id': 'room-b'},
                    {
                      ...group,
                      'event_id': 'idle-default-off',
                      'kind': 'group_idle',
                    },
                  ],
            'has_more': false,
            'next_cursor': 1,
          }),
          200,
        );
      };
      f.tap('group-event');
      await f.service.initialize(f.manager);
      expect(f.service.events.map((e) => e['event_id']), ['group-event']);
      final route = await f.service.takePendingNotificationRoute();
      expect(route, isNotNull);
      expect(route!.sessionId, isEmpty);
      expect(route.roomId, 'room-a');
      expect(await f.service.isRouteCurrent(route), isTrue);
      revoked = true;
      expect(await f.service.isRouteCurrent(route), isFalse);
    },
  );

  testWidgets(
    'actual room opt-in widget refuses old servers without disabling ordinary push',
    (tester) async {
      f.seed(active: true);
      await f.service.initialize(f.manager);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: GroupConversationOptions(
              connection: f.connection,
              roomId: 'room-a',
              service: f.service,
              onHideIdle: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      f.methods.clear();
      await tester.tap(find.byKey(const Key('group-push-opt-in')));
      await tester.pumpAndSettle();
      expect(f.service.active, isTrue);
      expect(f.service.groupRooms, isEmpty);
      expect(f.methods, isNot(contains('disable')));
      expect(f.methods, isNot(contains('permission')));
      final idle = tester.widget<SwitchListTile>(
        find.byKey(const Key('group-push-idle')),
      );
      expect(idle.value, isFalse);
      expect(idle.onChanged, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('hide idle persists separately from push consent', (
    tester,
  ) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: GroupConversationOptions(
            connection: f.connection,
            roomId: 'room-a',
            onHideIdle: changes.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(changes.last, isFalse);
    await tester.tap(find.byKey(const Key('group-hide-idle')));
    await tester.pumpAndSettle();
    expect(changes.last, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'group_transcript_hide_idle_v1',
      ),
      isTrue,
    );
    expect(f.native['enabled'], isFalse);
    expect(
      notificationPrefs.value.toJson(),
      NotificationPrefs.defaults.toJson(),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
