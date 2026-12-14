import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

// Real gateway/hosted_room_discussion.py validate_user_payload requires text AND
// thread_id. Desktop canonical-group-send.ts defaults thread_id to event_id.
// These wire captures can also be passed to that actual Python validator.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final explicitEvent in [true, false]) {
    test(
      'fresh Room send includes thread identity (explicit=$explicitEvent)',
      () async {
        final calls = <Map<String, dynamic>>[];
        final gateway = BotsReviewGateway()
          ..roomOverride = (method, params) {
            if (method != 'groups.send') return null;
            calls.add(jsonDecode(jsonEncode(params)) as Map<String, dynamic>);
            return {
              'result': {
                'accepted': true,
                'client_event_id': params['event_id'],
                'driver_started': true,
              },
            };
          };
        final owner = botsReviewOwner(gateway);
        final pane = owner.pane();
        addTearDown(pane.close);
        final target = await pane.bind(owner.route());
        final original = <String, dynamic>{
          'text': 'Synthetic wire contract fixture',
        };
        await target.roomSend(
          'room-ops',
          original,
          eventId: explicitEvent
              ? '90000000-0000-4000-8000-000000000001'
              : null,
        );
        expect(calls, hasLength(1));
        final wire = calls.single;
        expect(wire['event_id'], isA<String>());
        expect((wire['event_id'] as String).isNotEmpty, isTrue);
        expect((wire['payload'] as Map)['thread_id'], wire['event_id']);
        expect(
          original,
          {'text': 'Synthetic wire contract fixture'},
          reason:
              'Adding protocol identity must not mutate the composer payload',
        );
        _capture(explicitEvent ? 'fresh-explicit' : 'fresh-generated', wire);
      },
    );
  }

  test(
    'explicit reply thread is retained, not replaced by a new conversation',
    () async {
      late Map<String, dynamic> wire;
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) {
          if (method != 'groups.send') return null;
          wire = jsonDecode(jsonEncode(params)) as Map<String, dynamic>;
          return {
            'result': {
              'accepted': true,
              'client_event_id': params['event_id'],
              'driver_started': true,
            },
          };
        };
      final owner = botsReviewOwner(gateway);
      final pane = owner.pane();
      addTearDown(pane.close);
      final target = await pane.bind(owner.route());
      await target.roomSend('room-ops', {
        'text': 'Synthetic reply',
        'thread_id': 'existing-discussion',
      }, eventId: '90000000-0000-4000-8000-000000000002');
      expect((wire['payload'] as Map)['thread_id'], 'existing-discussion');
      _capture('explicit-reply', wire);
    },
  );

  test(
    'explicit retry reuses both event identity and discussion thread',
    () async {
      final calls = <Map<String, dynamic>>[];
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) {
          if (method != 'groups.send') return null;
          calls.add(jsonDecode(jsonEncode(params)) as Map<String, dynamic>);
          if (calls.length == 1) {
            return {
              'error': {
                'code': 4001,
                'message': 'invalid_params',
                'data': {'admitted': false},
              },
            };
          }
          return {
            'result': {
              'accepted': true,
              'client_event_id': params['event_id'],
              'driver_started': true,
            },
          };
        };
      final owner = botsReviewOwner(gateway);
      final pane = owner.pane();
      addTearDown(pane.close);
      final target = await pane.bind(owner.route());
      const id = '90000000-0000-4000-8000-000000000003';
      final payload = {'text': 'Synthetic explicit retry'};
      await expectLater(
        target.roomSend('room-ops', payload, eventId: id),
        throwsA(
          isA<RoomRefusal>()
              .having((e) => e.code, 'code', 4001)
              .having((e) => e.admitted, 'not admitted', false),
        ),
      );
      await target.roomSend('room-ops', payload, eventId: id);
      expect(calls, hasLength(2));
      expect(calls.first, calls.last);
      expect((calls.last['payload'] as Map)['thread_id'], id);
      _capture('explicit-retry', calls.last);
    },
  );
}

void _capture(String name, Map<String, dynamic> wire) {
  const directory = String.fromEnvironment('ROOM_THREAD_CAPTURE_DIR');
  if (directory.isEmpty) return;
  final target = Directory(directory)..createSync(recursive: true);
  File('${target.path}/$name.json').writeAsStringSync(jsonEncode(wire));
}
