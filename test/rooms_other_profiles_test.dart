// Groups another profile on the same server owns.
//
// The server keeps one group store per profile (`tui_gateway/
// methods_groups_forward.py` `_home`), and Hermes Desktop makes a group on the
// profile selected there, naming it on every call (`apps/desktop/src/plugins/
// hermes-bots/canonical-groups.ts` `canonicalGroupRequest`). A list that asks
// only the launch home never shows those groups.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

Map<String, dynamic> _row(String id, String name, {double updated = 1}) => {
  'room_id': id,
  'name': name,
  'members': [
    {'member_id': 'workbot', 'profile': 'workbot', 'handle': 'workbot'},
    {
      'member_id': 'researchbot',
      'profile': 'researchbot',
      'handle': 'researchbot',
    },
  ],
  'authority_gateway_id': 'install:fixture',
  'authority_epoch': 1,
  'revision': 1,
  'updated_at': updated,
};

Map<String, dynamic> _ok(Map<String, dynamic> result) => {'result': result};
Map<String, dynamic> _refused(int code, String message) => {
  'error': {'code': code, 'message': message},
};

/// One group store per profile, as the server keeps them. A call reaches a
/// group only when it names the profile that owns it; the launch home is the
/// call with no profile.
final class _Stores {
  _Stores(this.byProfile);

  /// '' is the launch home.
  final Map<String, List<Map<String, dynamic>>> byProfile;
  final asked = <(String method, String? profile, String? roomId)>[];
  final unavailable = <String>{};
  Completer<void>? hold;
  String? holdProfile;

  Map<String, dynamic>? call(String method, Map<String, dynamic> p) {
    final profile = p['profile'] as String?;
    final roomId = p['room_id'] as String?;
    asked.add((method, profile, roomId));
    if (profile != null && unavailable.contains(profile)) {
      return _refused(4000, "profile '$profile' is unavailable");
    }
    final store = byProfile[profile ?? ''] ?? const [];
    switch (method) {
      case 'groups.list':
        return _ok({'rooms': store, 'next_offset': null});
      case 'groups.capabilities':
        return _ok({
          'protocol_version': 2,
          'driver': true,
          'persistent_process': true,
          'authority_gateway_id': 'install:fixture',
          'features': <String>[],
          'methods': ['groups.list', 'groups.state', 'groups.rename'],
          'seatable_profiles': [profile ?? 'default'],
        });
      case 'groups.state':
        final room = store.where((r) => r['room_id'] == roomId).firstOrNull;
        if (room == null) return _refused(4110, 'hosted room not found');
        return _ok({'room': room, 'context': <String, dynamic>{}});
      case 'groups.rename':
        final room = store.where((r) => r['room_id'] == roomId).firstOrNull;
        if (room == null) return _refused(4110, 'hosted room not found');
        return _ok({
          'room': {...room, 'name': p['name']},
        });
    }
    return null;
  }
}

Future<WorkspaceTarget> _target(BotsReviewGateway gateway) async {
  final owner = botsReviewOwner(gateway);
  addTearDown(owner.close);
  final pane = owner.pane();
  addTearDown(pane.close);
  return pane.bind(owner.route());
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a group another profile owns is listed, and every later call on it '
      'names that profile', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group', updated: 10)],
      'researchbot': [_row('room-desk', 'Made in Desktop', updated: 20)],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );

    final home = await target.roomList(limit: 50);
    expect(home.map((r) => r.roomId), ['room-home']);
    final all = await target.roomListElsewhere([
      'workbot',
      'researchbot',
    ], home: home);
    expect(all.map((r) => r.name), [
      'Made in Desktop',
      'Home group',
    ], reason: 'both groups, newest change first');

    stores.asked.clear();
    final state = await target.roomState('room-desk');
    expect(state.room.name, 'Made in Desktop');
    await target.roomCapabilities(roomId: 'room-desk');
    await target.roomState('room-home');
    await target.roomCapabilities(roomId: 'room-home');
    expect(stores.asked, [
      ('groups.state', 'researchbot', 'room-desk'),
      ('groups.capabilities', 'researchbot', null),
      ('groups.state', null, 'room-home'),
      ('groups.capabilities', null, null),
    ]);
  });

  test('a server that ignores the profile repeats the launch-home list: no '
      'group is doubled and none is moved to another profile', () async {
    final rooms = [_row('room-home', 'Home group')];
    final asked = <String?>[];
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (method == 'groups.list') {
          return _ok({'rooms': rooms, 'next_offset': null});
        }
        if (method == 'groups.state') {
          asked.add(p['profile'] as String?);
          return _ok({'room': rooms.single, 'context': <String, dynamic>{}});
        }
        return null;
      };
    final target = await _target(gateway);

    final home = await target.roomList(limit: 50);
    final all = await target.roomListElsewhere([
      'workbot',
      'researchbot',
    ], home: home);
    expect(all.map((r) => r.roomId), ['room-home']);
    await target.roomState('room-home');
    expect(asked, [null], reason: 'still a launch-home group');
  });

  test('a profile that refuses, or never answers in time, adds nothing and '
      'does not fail the list', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    })..unavailable.add('workbot');
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (p['profile'] == 'broken') throw StateError('socket closed');
        return stores.call(method, p);
      };
    final target = await _target(gateway);

    final home = await target.roomList(limit: 50);
    final all = await target.roomListElsewhere([
      'workbot',
      'broken',
      'researchbot',
    ], home: home);
    expect(all.map((r) => r.roomId).toSet(), {'room-home', 'room-desk'});
  });

  test('one read of the other profiles is shared by list refreshes, and a '
      'change to a group reads them again', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    int elsewhereReads() =>
        stores.asked.where((c) => c.$1 == 'groups.list' && c.$2 != null).length;

    final home = await target.roomList(limit: 50);
    await target.roomListElsewhere(['researchbot'], home: home);
    expect(elsewhereReads(), 1);
    final again = await target.roomListElsewhere(['researchbot'], home: home);
    expect(elsewhereReads(), 1, reason: 'reused within its max age');
    expect(again, hasLength(2));
    expect(target.roomsWithElsewhere(home), hasLength(2));

    await target.roomRename('room-desk', 'event-1', 'Renamed');
    expect(stores.asked.last, ('groups.rename', 'researchbot', 'room-desk'));
    await target.roomListElsewhere(['researchbot'], home: home);
    expect(elsewhereReads(), 2, reason: 'a rename makes the next read fresh');

    await target.roomListElsewhere(['researchbot'], home: home, force: true);
    expect(elsewhereReads(), 3);
  });

  test('a group that left its profile stops being sent there', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    var home = await target.roomList(limit: 50);
    await target.roomListElsewhere(['researchbot'], home: home);

    // The launch home now lists it (handed over, or the server repeats lists).
    stores.byProfile[''] = [
      _row('room-home', 'Home group'),
      _row('room-desk', 'Made in Desktop'),
    ];
    home = await target.roomList(limit: 50);
    final all = await target.roomListElsewhere(
      ['researchbot'],
      home: home,
      force: true,
    );
    expect(all.map((r) => r.roomId).toSet(), {'room-home', 'room-desk'});
    expect(all, hasLength(2));
    stores.asked.clear();
    await target.roomState('room-desk');
    expect(stores.asked.single, ('groups.state', null, 'room-desk'));
  });

  test('the launch home is read to its last page', () async {
    final offsets = <int>[];
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (method != 'groups.list') return null;
        final offset = p['offset'] as int;
        offsets.add(offset);
        final limit = p['limit'] as int;
        const total = 120;
        final end = offset + limit > total ? total : offset + limit;
        return _ok({
          'rooms': [
            for (var i = offset; i < end; i++) _row('room-$i', 'Group $i'),
          ],
          'next_offset': end < total ? end : null,
        });
      };
    final target = await _target(gateway);

    final rooms = await target.roomList(limit: 50);
    expect(offsets, [0, 50, 100]);
    expect(rooms, hasLength(120));
    expect(rooms.last.roomId, 'room-119');
  });

  test('a page that does not move forward ends the read', () async {
    var reads = 0;
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (method != 'groups.list') return null;
        reads++;
        return _ok({
          'rooms': [_row('room-a', 'A')],
          'next_offset': 0,
        });
      };
    final target = await _target(gateway);

    expect(await target.roomList(limit: 50), hasLength(1));
    expect(reads, 1);
  });

  testWidgets('the Rooms tab shows a group another profile owns', (
    tester,
  ) async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group', updated: 10)],
      'researchbot': [_row('room-desk', 'Made in Desktop', updated: 20)],
    });
    final owner = botsReviewOwner(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    addTearDown(owner.close);

    await tester.pumpWidget(
      botsReviewApp(
        owner,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      ),
    );
    await botsShown(tester, find.text('WorkBot'));
    await tester.tap(find.text('Rooms'));
    await botsStep(tester, 2);
    await botsShown(tester, find.text('Made in Desktop'));
    expect(find.text('Home group'), findsOneWidget);
    expect(
      stores.asked.where((c) => c.$1 == 'groups.list').map((c) => c.$2).toSet(),
      containsAll(<String?>[null, 'workbot', 'researchbot']),
    );
  });
}
