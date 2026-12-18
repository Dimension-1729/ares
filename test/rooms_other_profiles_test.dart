// Groups another profile on the same server owns.
//
// The server keeps one group store per profile (`tui_gateway/
// methods_groups_forward.py` `_home`), and Hermes Desktop makes a group on the
// profile selected there, naming it on every call (`apps/desktop/src/plugins/
// hermes-bots/canonical-groups.ts` `canonicalGroupRequest`). A list that asks
// only the launch home never shows those groups.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

/// A socket that answers one profile's `groups.list` only when [hold]
/// completes, with what the store held when it was asked.
final class _HeldSocket extends BotsReviewSocket {
  _HeldSocket(super.baseUrl, super.gateway);

  Completer<void>? hold;
  String? holdProfile;

  @override
  Future<Map<String, dynamic>> send(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    void Function()? onSent,
    bool includeProfile = true,
  }) async {
    final answer = await gateway.handle(method, params);
    final held = hold;
    if (held != null &&
        method == 'groups.list' &&
        params['profile'] == holdProfile) {
      await held.future;
    }
    return answer;
  }
}

/// An owner whose every connect returns the next of [sockets] (the last one
/// from then on), as a reconnect does.
RemoteWorkspaceOwner _ownerOver(List<BotsReviewSocket> Function() sockets) {
  final dashboard = _dashboard();
  var next = 0;
  return RemoteWorkspaceOwner(
    connectionId: 'c-bots',
    expectedBaseUrl: dashboard.baseUrl,
    profile: 'work',
    dashboard: dashboard,
    connect: () async {
      final all = sockets();
      return all[next < all.length ? next++ : all.length - 1];
    },
    ownsSocket: (_) => true,
  );
}

DashboardClient _dashboard() => DashboardClient(
  host: '127.0.0.1',
  port: 9,
  username: 'fixture',
  password: 'fixture-password',
  gatewayProfile: 'work',
  httpClient: MockClient((_) async => http.Response('{}', 200)),
);

Future<(WorkspaceTarget, _HeldSocket)> _heldTarget(
  BotsReviewGateway gateway,
) async {
  final socket = _HeldSocket(_dashboard().baseUrl, gateway);
  final owner = _ownerOver(() => [socket]);
  addTearDown(owner.close);
  final pane = owner.pane();
  addTearDown(pane.close);
  return (await pane.bind(owner.route()), socket);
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

  test('a profile that never answers is given up on after the timeout, and '
      'the others are still listed', () {
    fakeAsync((async) {
      final stores = _Stores({
        '': [_row('room-home', 'Home group')],
        'researchbot': [_row('room-desk', 'Made in Desktop')],
      });
      late WorkspaceTarget target;
      late _HeldSocket socket;
      _heldTarget(BotsReviewGateway()..roomOverride = stores.call).then((v) {
        (target, socket) = v;
      });
      async.flushMicrotasks();
      socket
        ..hold = Completer<void>()
        ..holdProfile = 'workbot';

      List<RoomSummary>? all;
      target
          .roomListElsewhere(['workbot', 'researchbot'], home: const [])
          .then((v) => all = v);
      async.elapse(roomsElsewhereTimeout - const Duration(seconds: 1));
      expect(all, isNull, reason: 'still waiting for the silent profile');
      async.elapse(const Duration(seconds: 2));
      expect(all?.map((r) => r.roomId), ['room-desk']);
      socket.hold!.complete();
      async.flushMicrotasks();
    });
  });

  test(
    'a profile that refuses adds nothing and does not fail the list',
    () async {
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
    },
  );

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

    // Handed over: the launch home lists it and its old profile no longer does.
    stores.byProfile[''] = [
      _row('room-home', 'Home group'),
      _row('room-desk', 'Made in Desktop'),
    ];
    stores.byProfile['researchbot'] = [];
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

  test('a group that moved to a third profile is sent there, and one that '
      'was removed is no longer listed', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [
        _row('room-desk', 'Made in Desktop'),
        _row('room-gone', 'Removed later'),
      ],
      'workbot': [],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    final home = await target.roomList(limit: 50);
    const names = ['researchbot', 'workbot'];
    await target.roomListElsewhere(names, home: home);
    expect(target.roomHome('room-desk'), 'researchbot');

    stores.byProfile['researchbot'] = [];
    stores.byProfile['workbot'] = [_row('room-desk', 'Made in Desktop')];
    final all = await target.roomListElsewhere(names, home: home, force: true);
    expect(all.map((r) => r.roomId).toSet(), {'room-home', 'room-desk'});
    expect(target.roomHome('room-gone'), isNull);
    stores.asked.clear();
    await target.roomState('room-desk');
    expect(stores.asked.single, ('groups.state', 'workbot', 'room-desk'));
  });

  test('a group that is open stays routed to its profile across a '
      'reconnect', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final gateway = BotsReviewGateway()..roomOverride = stores.call;
    final base = _dashboard().baseUrl;
    final sockets = [
      BotsReviewSocket(base, gateway),
      BotsReviewSocket(base, gateway),
    ];
    final owner = _ownerOver(() => sockets);
    addTearDown(owner.close);
    final first = owner.pane();
    final before = await first.bind(owner.route());
    await before.roomListElsewhere(['researchbot'], home: const []);
    first.close();

    // The connection drops and comes back on a new socket.
    final second = owner.pane();
    addTearDown(second.close);
    final after = await second.bind(owner.route());
    expect(identical(after, before), isFalse);
    stores.asked.clear();
    await after.roomState('room-desk');
    expect(
      stores.asked,
      [('groups.state', 'researchbot', 'room-desk')],
      reason: 'no list was read again: the owner remembered the profile',
    );
    expect(after.roomsWithElsewhere(const []).single.roomId, 'room-desk');
  });

  test('a profile that cannot answer one read keeps its groups listed and '
      'routed', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    final home = await target.roomList(limit: 50);
    await target.roomListElsewhere(['researchbot'], home: home);

    stores.unavailable.add('researchbot');
    final all = await target.roomListElsewhere(
      ['researchbot'],
      home: home,
      force: true,
    );
    expect(all.map((r) => r.roomId).toSet(), {'room-home', 'room-desk'});
    expect(target.roomHome('room-desk'), 'researchbot');
  });

  test('with no other profile left, nothing stays routed to one', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    await target.roomListElsewhere(['researchbot'], home: const []);
    expect(target.roomHome('room-desk'), 'researchbot');

    final all = await target.roomListElsewhere(const [], home: const []);
    expect(all, isEmpty);
    expect(target.roomHome('room-desk'), isNull);
  });

  test('a read that was already on its way when a group was renamed does '
      'not become the current list', () async {
    final stores = _Stores({
      '': [],
      'researchbot': [_row('room-desk', 'Old name')],
    });
    final (target, socket) = await _heldTarget(
      BotsReviewGateway()..roomOverride = stores.call,
    );
    await target.roomListElsewhere(['researchbot'], home: const []);

    // A forced read is asked and answered with the old name, but held.
    socket
      ..hold = Completer<void>()
      ..holdProfile = 'researchbot';
    final slow = target.roomListElsewhere(
      ['researchbot'],
      home: const [],
      force: true,
    );
    await Future<void>.delayed(Duration.zero);
    stores.byProfile['researchbot'] = [_row('room-desk', 'New name')];
    await target.roomRename('room-desk', 'event-1', 'New name');
    socket.hold!.complete();
    socket.hold = null;
    await slow;

    final reads = stores.asked.where((c) => c.$1 == 'groups.list').length;
    final now = await target.roomListElsewhere(['researchbot'], home: const []);
    expect(
      stores.asked.where((c) => c.$1 == 'groups.list').length,
      reads + 1,
      reason: 'the held answer was not kept as fresh',
    );
    expect(now.single.name, 'New name');
  });

  test(
    'two list refreshes at once share one read of the other profiles',
    () async {
      final stores = _Stores({
        '': [],
        'researchbot': [_row('room-desk', 'Made in Desktop')],
      });
      final target = await _target(
        BotsReviewGateway()..roomOverride = stores.call,
      );
      final both = await Future.wait([
        target.roomListElsewhere(['researchbot'], home: const []),
        target.roomListElsewhere(['researchbot'], home: const []),
      ]);
      expect(both[0].single.roomId, 'room-desk');
      expect(both[1].single.roomId, 'room-desk');
      expect(stores.asked.where((c) => c.$1 == 'groups.list'), hasLength(1));
    },
  );

  test('a group opened before any list was read (a notification) is found '
      'on the profile that owns it', () async {
    final stores = _Stores({
      '': [_row('room-home', 'Home group')],
      'researchbot': [_row('room-desk', 'Made in Desktop')],
    });
    final target = await _target(
      BotsReviewGateway()..roomOverride = stores.call,
    );

    final state = await target.roomState('room-desk');
    expect(state.room.name, 'Made in Desktop');
    expect(stores.asked.first, ('groups.state', null, 'room-desk'));
    expect(stores.asked.last, ('groups.state', 'researchbot', 'room-desk'));
    expect(target.roomHome('room-desk'), 'researchbot');

    // A group nobody holds is refused as before, and is not looked for on
    // every call.
    stores.asked.clear();
    await expectLater(
      target.roomState('room-none'),
      throwsA(isA<RoomRefusal>().having((e) => e.roomMissing, 'missing', true)),
    );
    await expectLater(
      target.roomState('room-none'),
      throwsA(isA<RoomRefusal>()),
    );
    expect(
      stores.asked.where((c) => c.$1 == 'groups.list'),
      isEmpty,
      reason: 'the look a moment ago is reused',
    );
    expect(stores.asked, [
      ('groups.state', null, 'room-none'),
      ('groups.state', null, 'room-none'),
    ]);
  });

  test('another profile is read to its last page', () async {
    final offsets = <int>[];
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (method != 'groups.list') return null;
        if (p['profile'] != 'researchbot') {
          return _ok({'rooms': <Object>[], 'next_offset': null});
        }
        final offset = p['offset'] as int;
        offsets.add(offset);
        final limit = p['limit'] as int;
        const total = 130;
        final end = offset + limit > total ? total : offset + limit;
        return _ok({
          'rooms': [
            for (var i = offset; i < end; i++) _row('room-$i', 'Group $i'),
          ],
          'next_offset': end < total ? end : null,
        });
      };
    final target = await _target(gateway);

    final all = await target.roomListElsewhere(['researchbot'], home: const []);
    expect(offsets, [0, 100]);
    expect(all, hasLength(130));
    expect(target.roomHome('room-129'), 'researchbot');
  });

  test('a gateway that keeps naming a later page with nothing new on it '
      'ends the read', () async {
    var reads = 0;
    final gateway = BotsReviewGateway()
      ..roomOverride = (method, p) {
        if (method != 'groups.list') return null;
        reads++;
        return _ok({
          'rooms': reads == 1 ? [_row('room-a', 'A')] : <Object>[],
          'next_offset': (p['offset'] as int) + 50,
        });
      };
    final target = await _target(gateway);

    expect(await target.roomList(limit: 50), hasLength(1));
    expect(reads, 2);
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
