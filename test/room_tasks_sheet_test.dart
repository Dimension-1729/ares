import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/room_contract_fixture.dart';

const _blocked = 't_f18bb943';
const _loose = 't_unassigned1';
const _done = 't_done00001';
const _board = 'default';

/// Room with three attested task links and two local members. Never accepts
/// a room send: resolving a task must go through the board, not the chat.
class _TasksGateway extends RoomContractGateway {
  _TasksGateway(super.fixture) {
    state['kanban_tasks'] = [
      for (final id in [_blocked, _loose, _done])
        {'board': _board, 'task_id': id},
    ];
  }

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'profiles.list') {
      calls.add(BotsReviewCall(method, Map.of(params)));
      return {
        'result': {
          'profiles': [
            for (final name in ['default', 'reviewer', 'stranger'])
              {'name': name, 'path': '/fixture/$name', 'is_default': false},
          ],
        },
      };
    }
    return super.handle(method, params);
  }
}

class _TasksHttp extends RoomContractHttp {
  _TasksHttp(super.fixture) {
    Map<String, dynamic> make(
      String id,
      String title,
      String status,
      String? assignee, {
      String? reason,
      bool reasonOnlyInEvent = false,
    }) {
      final detail = fixture.detail;
      (detail['task'] as Map).addAll(<String, dynamic>{
        'id': id,
        'title': title,
        'status': status,
        'assignee': assignee,
        // The production serializer currently omits this even though the
        // detail response carries the reason in its blocked event.
        'block_reason': reasonOnlyInEvent ? null : reason,
      });
      if (reasonOnlyInEvent) {
        detail['events'] = <dynamic>[
          {
            'id': 41,
            'task_id': id,
            'kind': 'blocked',
            'payload': {'reason': reason},
            'created_at': 1797038400,
          },
        ];
      }
      detail['comments'] = <dynamic>[];
      return detail;
    }

    details = {
      _blocked: make(
        _blocked,
        'Pick the storage layout',
        'blocked',
        'default',
        reason: 'Need a decision: one bucket or two?',
        reasonOnlyInEvent: true,
      ),
      _loose: make(_loose, 'Write the migration notes', 'todo', null),
      _done: make(_done, 'Audit the old exports', 'done', 'reviewer'),
    };
    status('blocked');
  }

  late final Map<String, Map<String, dynamic>> details;
  final writes = <http.Request>[];
  int failPatches = 0;
  bool loseCommentReply = false;

  /// Task reads that fail next (a network blip after a write).
  int failReads = 0;
  void Function()? onComment;

  @override
  http.Client get client => _client;

  late final http.Client _client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    http.Response reply(Object value, [int status = 200]) =>
        http.Response(jsonEncode(value), status);
    if (path == '/auth/password-login') {
      return http.Response(
        '{"ok":true}',
        200,
        headers: {'set-cookie': 'hermes_session_at=fixture-cookie'},
      );
    }
    if (path.endsWith('/profiles')) {
      return reply({
        'profiles': [
          for (final name in ['default', 'reviewer', 'stranger'])
            {'name': name},
        ],
      });
    }
    if (path.endsWith('/boards')) return reply(fixture.data['boards']);
    if (path.endsWith('/board')) return reply(board);
    if (path.endsWith('/dispatch')) return reply({'ok': true});
    final match = RegExp(
      r'/tasks/([A-Za-z0-9_]+)(/comments|/reassign)?$',
    ).firstMatch(path);
    if (match == null) return reply({}, 404);
    final detail = details[match.group(1)];
    if (detail == null) return reply({}, 404);
    final task = detail['task'] as Map;
    final verb = match.group(2);
    if (request.method == 'GET' && verb == null) {
      if (failReads > 0) {
        failReads--;
        return reply({}, 503);
      }
      return reply(detail);
    }
    expect(request.url.queryParameters['board'], _board);
    writes.add(request);
    if (request.method == 'DELETE' && verb == null) {
      details.remove(match.group(1));
      return reply({'ok': true});
    }
    final body = jsonDecode(request.body) as Map;
    if (request.method == 'POST' && verb == '/comments') {
      (detail['comments'] as List).add({
        'author': body['author'],
        'body': body['body'],
        'created_at': 1797038400,
      });
      onComment?.call();
      if (loseCommentReply) return reply({}, 503);
      return reply({'ok': true});
    }
    if (request.method == 'POST' && verb == '/reassign') {
      task['assignee'] = body['profile'];
      if (task['status'] == 'running') task['status'] = 'ready';
      return reply({'ok': true, 'task_id': task['id']});
    }
    if (request.method == 'PATCH' && verb == null) {
      if (failPatches > 0) {
        failPatches--;
        return reply({'detail': 'refused'}, 409);
      }
      if (body['status'] == 'ready' && task['status'] == 'blocked') {
        task['status'] = 'ready';
      }
      return reply({'task': task});
    }
    return reply({}, 404);
  });

  List<http.Request> writesTo(String suffix) =>
      writes.where((w) => w.url.path.endsWith(suffix)).toList();
}

Widget _app(
  RemoteWorkspaceOwner owner,
  _TasksGateway gateway, {
  double textScale = 1,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: RoomSummary.fromJson(gateway.state['room'] as Map),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await botsShown(tester, find.byKey(const Key('room-tasks-open')));
  await botsStep(tester, 6);
  await tester.tap(find.byKey(const Key('room-tasks-open')));
  await botsStep(tester, 8);
  await botsShown(
    tester,
    find.byKey(const ValueKey('room-task-card-$_board/$_blocked')),
  );
}

Finder _k(String name, String id) => find.byKey(ValueKey('$name-$_board/$id'));

String _text(WidgetTester tester, Finder f) => tester.widget<Text>(f).data!;

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    // The list builds lazily; a short phone has not built every card, and a
    // card that changed section may now sit above the viewport.
    final list = find.descendant(
      of: find.byKey(const Key('room-tasks-list')),
      matching: find.byType(Scrollable),
    );
    for (final delta in [-120.0, 120.0]) {
      for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
        await tester.drag(list, Offset(0, -delta));
        await tester.pump();
      }
    }
  }
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await botsStep(tester, 12);
}

void _noRoomSends(_TasksGateway gateway) => expect(
  gateway.calls.where(
    (c) =>
        c.method == 'groups.send' ||
        c.method == 'groups.continue' ||
        c.method.startsWith('session.'),
  ),
  isEmpty,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ({_TasksGateway gateway, _TasksHttp http, RemoteWorkspaceOwner owner})
  setup() {
    final fixture = RoomContractFixture();
    final gateway = _TasksGateway(fixture);
    final transport = _TasksHttp(fixture);
    return (
      gateway: gateway,
      http: transport,
      owner: roomContractOwner(gateway, transport),
    );
  }

  testWidgets(
    'header button opens the tasks popup: assignees, a red blocked card and its reason; opening writes nothing',
    (tester) async {
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);

      expect(find.byKey(const Key('room-tasks-dialog')), findsOneWidget);
      expect(find.text('Tasks in this group'), findsOneWidget);
      expect(
        _text(tester, find.byKey(const Key('room-tasks-summary'))),
        '1 blocked · 1 active',
      );
      // The badge on the header button counts blocked tasks.
      final badge = tester.widget<Badge>(
        find.byKey(const Key('room-tasks-badge')),
      );
      expect(badge.isLabelVisible, isTrue);
      expect((badge.label as Text).data, '1');

      expect(find.text('Pick the storage layout'), findsOneWidget);
      expect(_text(tester, _k('room-task-status', _blocked)), 'Blocked');
      expect(
        _text(tester, _k('room-task-assignee', _blocked)),
        'Assigned to one',
      );
      expect(
        tester.widget<SelectableText>(_k('room-task-reason', _blocked)).data,
        'Need a decision: one bucket or two?',
      );
      final card = tester.widget<Container>(_k('room-task-card', _blocked));
      final decoration = card.decoration! as BoxDecoration;
      expect((decoration.border! as Border).top.width, 1.5);
      final plain =
          tester.widget<Container>(_k('room-task-card', _loose)).decoration!
              as BoxDecoration;
      expect(
        (decoration.border! as Border).top.color,
        isNot((plain.border! as Border).top.color),
      );
      expect(decoration.color, isNot(plain.color));

      expect(_text(tester, _k('room-task-assignee', _loose)), 'Unassigned');
      // Only blocked tasks carry the resolve controls.
      expect(_k('room-task-note', _loose), findsNothing);
      expect(_k('room-task-resolve', _loose), findsNothing);
      // Finished work is folded away until asked for.
      expect(_k('room-task-card', _done), findsNothing);
      await _tap(tester, find.byKey(const Key('room-tasks-done-toggle')));
      expect(_text(tester, _k('room-task-assignee', _done)), 'Assigned to two');

      expect(s.http.writes, isEmpty);
      _noRoomSends(s.gateway);
    },
  );

  testWidgets(
    'a resolution is sent to the task and unblocks it, through the board only',
    (tester) async {
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);

      expect(
        _text(
          tester,
          find.descendant(
            of: _k('room-task-resolve', _blocked),
            matching: find.byType(Text),
          ),
        ),
        'Unblock',
      );
      await tester.enterText(
        _k('room-task-note', _blocked),
        ' Use two buckets. ',
      );
      await tester.pump();
      expect(find.text('Send and unblock'), findsOneWidget);
      await _tap(tester, _k('room-task-resolve', _blocked));

      expect(s.http.writes, hasLength(2));
      expect(s.http.writes[0].method, 'POST');
      expect(s.http.writes[0].url.path, endsWith('/tasks/$_blocked/comments'));
      expect(jsonDecode(s.http.writes[0].body), {
        'body': 'Use two buckets.',
        'author': 'ares',
      });
      expect(s.http.writes[1].method, 'PATCH');
      expect(s.http.writes[1].url.path, endsWith('/tasks/$_blocked'));
      expect(jsonDecode(s.http.writes[1].body), {'status': 'ready'});

      expect(
        _text(tester, _k('room-task-notice', _blocked)),
        'Sent to one and unblocked.',
      );
      expect(_text(tester, _k('room-task-status', _blocked)), 'Ready');
      expect(_k('room-task-note', _blocked), findsNothing);
      _noRoomSends(s.gateway);
    },
  );

  testWidgets(
    '"Send, keep blocked" posts the answer and leaves the task blocked',
    (tester) async {
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      expect(_k('room-task-send-only', _blocked), findsNothing);
      await tester.enterText(
        _k('room-task-note', _blocked),
        'Waiting on legal',
      );
      await tester.pump();
      await _tap(tester, _k('room-task-send-only', _blocked));

      expect(s.http.writes, hasLength(1));
      expect(s.http.writes.single.url.path, endsWith('/comments'));
      expect(
        _text(tester, _k('room-task-notice', _blocked)),
        'Sent to one. The task is still blocked.',
      );
      expect(_text(tester, _k('room-task-status', _blocked)), 'Blocked');
      expect(
        tester
            .widget<TextField>(_k('room-task-note', _blocked))
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'a refused unblock keeps the answer once: the retry does not post it again',
    (tester) async {
      final s = setup()..http.failPatches = 1;
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      await tester.enterText(_k('room-task-note', _blocked), 'Go with B');
      await tester.pump();
      await _tap(tester, _k('room-task-resolve', _blocked));

      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(
        _text(tester, _k('room-task-notice', _blocked)),
        contains('could not be unblocked'),
      );
      expect(_text(tester, _k('room-task-status', _blocked)), 'Blocked');
      // The typed answer is still there for the retry.
      expect(find.text('Go with B'), findsOneWidget);

      await _tap(tester, _k('room-task-resolve', _blocked));
      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(s.http.writesTo('/tasks/$_blocked'), hasLength(2));
      expect(_text(tester, _k('room-task-status', _blocked)), 'Ready');
    },
  );

  testWidgets('a lost reply to the answer is checked, not posted twice', (
    tester,
  ) async {
    final s = setup()..http.loseCommentReply = true;
    await tester.pumpWidget(_app(s.owner, s.gateway));
    await _open(tester);
    await tester.enterText(_k('room-task-note', _blocked), 'Ship it');
    await tester.pump();
    await _tap(tester, _k('room-task-resolve', _blocked));

    expect(s.http.writesTo('/comments'), hasLength(1));
    expect((s.http.details[_blocked]!['comments'] as List), hasLength(1));
    expect(_text(tester, _k('room-task-status', _blocked)), 'Ready');
  });

  testWidgets(
    'an unassigned task is assigned to a group member; outsiders are not offered',
    (tester) async {
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      await _tap(tester, _k('room-task-menu', _loose));
      expect(find.text('Assign to'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-stranger')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-default')),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-reviewer')),
      );

      expect(s.http.writes, hasLength(1));
      expect(
        s.http.writes.single.url.path,
        endsWith('/tasks/$_loose/reassign'),
      );
      expect(jsonDecode(s.http.writes.single.body), {
        'profile': 'reviewer',
        'reclaim_first': true,
      });
      expect(
        _text(tester, _k('room-task-assignee', _loose)),
        'Assigned to two',
      );
      expect(
        _text(tester, _k('room-task-notice', _loose)),
        'Now assigned to two.',
      );
      _noRoomSends(s.gateway);
    },
  );

  testWidgets(
    'reassigning a blocked task offers only the other member; a running task asks first',
    (tester) async {
      final s = setup();
      (s.http.details[_loose]!['task'] as Map).addAll(<String, dynamic>{
        'status': 'running',
        'assignee': 'reviewer',
      });
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);

      await _tap(tester, _k('room-task-menu', _blocked));
      expect(find.text('Reassign to'), findsOneWidget);
      expect(
        find.byKey(
          const ValueKey('room-task-assign-$_board/$_blocked-default'),
        ),
        findsNothing,
      );
      await _tap(
        tester,
        find.byKey(
          const ValueKey('room-task-assign-$_board/$_blocked-reviewer'),
        ),
      );
      expect(s.http.writesTo('/tasks/$_blocked/reassign'), hasLength(1));
      expect(
        _text(tester, _k('room-task-assignee', _blocked)),
        'Assigned to two',
      );

      await _tap(tester, _k('room-task-menu', _loose));
      await _tap(
        tester,
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-default')),
      );
      expect(
        find.byKey(const Key('room-task-reassign-confirm')),
        findsOneWidget,
      );
      expect(s.http.writesTo('/tasks/$_loose/reassign'), isEmpty);
      await _tap(tester, find.text('Cancel'));
      expect(s.http.writesTo('/tasks/$_loose/reassign'), isEmpty);

      await _tap(tester, _k('room-task-menu', _loose));
      await _tap(
        tester,
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-default')),
      );
      await _tap(
        tester,
        find.byKey(const Key('room-task-reassign-confirm-go')),
      );
      expect(s.http.writesTo('/tasks/$_loose/reassign'), hasLength(1));
      expect(
        _text(tester, _k('room-task-assignee', _loose)),
        'Assigned to one',
      );
    },
  );

  testWidgets(
    'deleting a running task warns first, then deletes the exact card',
    (tester) async {
      final s = setup();
      (s.http.details[_loose]!['task'] as Map).addAll(<String, dynamic>{
        'status': 'running',
        'assignee': 'reviewer',
      });
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);

      Future<void> openDelete() async {
        await _tap(tester, _k('room-task-menu', _loose));
        await _tap(tester, _k('room-task-delete', _loose));
      }

      await openDelete();
      expect(find.byKey(const Key('room-task-delete-confirm')), findsOneWidget);
      expect(find.textContaining('stops the current agent'), findsOneWidget);
      expect(s.http.writesTo('/tasks/$_loose'), isEmpty);
      await _tap(tester, find.text('Cancel'));
      expect(s.http.writesTo('/tasks/$_loose'), isEmpty);

      await openDelete();
      await _tap(tester, find.byKey(const Key('room-task-delete-confirm-go')));
      final deletes = s.http
          .writesTo('/tasks/$_loose')
          .where((request) => request.method == 'DELETE')
          .toList();
      expect(deletes, hasLength(1));
      expect(deletes.single.url.queryParameters['board'], _board);
      expect(_k('room-task-card', _loose), findsNothing);
      expect(_k('room-task-card', _blocked), findsOneWidget);
      _noRoomSends(s.gateway);
    },
  );

  testWidgets('a task the room no longer links is not written to', (
    tester,
  ) async {
    final s = setup();
    await tester.pumpWidget(_app(s.owner, s.gateway));
    await _open(tester);
    await tester.enterText(_k('room-task-note', _blocked), 'Too late');
    await tester.pump();
    s.gateway.state['kanban_tasks'] = [
      {'board': _board, 'task_id': _loose},
    ];
    await _tap(tester, _k('room-task-resolve', _blocked));
    expect(s.http.writes, isEmpty);
  });

  testWidgets('a member removed from the room cannot be assigned', (
    tester,
  ) async {
    final s = setup();
    await tester.pumpWidget(_app(s.owner, s.gateway));
    await _open(tester);
    await _tap(tester, _k('room-task-menu', _loose));
    final room = s.gateway.state['room'] as Map;
    room['members'] = [
      (room['members'] as List).firstWhere((m) => m['profile'] == 'default'),
    ];
    await _tap(
      tester,
      find.byKey(const ValueKey('room-task-assign-$_board/$_loose-reviewer')),
    );
    expect(s.http.writes, isEmpty);
    expect(
      _text(tester, _k('room-task-notice', _loose)),
      "That didn't work. Nothing was changed.",
    );
  });

  testWidgets('a server without room task links says so and reads no tasks', (
    tester,
  ) async {
    final s = setup();
    (s.gateway.caps['features'] as List).remove(RoomObservationFeatures.kanban);
    await tester.pumpWidget(_app(s.owner, s.gateway));
    await botsShown(tester, find.byKey(const Key('room-tasks-open')));
    await botsStep(tester, 6);
    await tester.tap(find.byKey(const Key('room-tasks-open')));
    await botsStep(tester, 10);
    expect(find.byKey(const Key('room-tasks-unsupported')), findsOneWidget);
    expect(
      s.http.requests.where((r) => r.url.path.contains('/tasks/')),
      isEmpty,
    );
    expect(s.http.writes, isEmpty);
  });

  testWidgets(
    'a lost reply whose check also fails is not called unchanged, and the retry finds the answer instead of posting it again',
    (tester) async {
      final s = setup()..http.loseCommentReply = true;
      s.http.onComment = () => s.http.failReads = 1;
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      await tester.enterText(_k('room-task-note', _blocked), 'Ship it');
      await tester.pump();
      await _tap(tester, _k('room-task-resolve', _blocked));

      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(s.http.writesTo('/tasks/$_blocked'), isEmpty);
      expect(
        _text(tester, _k('room-task-notice', _blocked)),
        isNot(contains('Nothing was changed')),
      );
      expect(find.text('Ship it'), findsOneWidget);

      s.http
        ..onComment = null
        ..loseCommentReply = false;
      await _tap(tester, _k('room-task-resolve', _blocked));
      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(s.http.writesTo('/tasks/$_blocked'), hasLength(1));
      expect(_text(tester, _k('room-task-status', _blocked)), 'Ready');
    },
  );

  testWidgets(
    'the room dropping the task while the answer is sent stops the unblock',
    (tester) async {
      final s = setup();
      s.http.onComment = () => s.gateway.state['kanban_tasks'] = [
        {'board': _board, 'task_id': _loose},
      ];
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      await tester.enterText(_k('room-task-note', _blocked), 'Go');
      await tester.pump();
      await _tap(tester, _k('room-task-resolve', _blocked));
      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(s.http.writesTo('/tasks/$_blocked'), isEmpty);
      expect((s.http.details[_blocked]!['task'] as Map)['status'], 'blocked');
    },
  );

  testWidgets('leaving the app while the answer is sent stops the unblock', (
    tester,
  ) async {
    final s = setup();
    s.http.onComment = () =>
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.pumpWidget(_app(s.owner, s.gateway));
    await _open(tester);
    await tester.enterText(_k('room-task-note', _blocked), 'Go');
    await tester.pump();
    await _tap(tester, _k('room-task-resolve', _blocked));
    expect(s.http.writesTo('/comments'), hasLength(1));
    expect(s.http.writesTo('/tasks/$_blocked'), isEmpty);
  });

  testWidgets(
    'a task that started running after it was listed still asks before reassigning',
    (tester) async {
      final s = setup();
      (s.http.details[_loose]!['task'] as Map)['assignee'] = 'reviewer';
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      expect(_text(tester, _k('room-task-status', _loose)), 'To do');
      (s.http.details[_loose]!['task'] as Map)['status'] = 'running';
      await _tap(tester, _k('room-task-menu', _loose));
      await _tap(
        tester,
        find.byKey(const ValueKey('room-task-assign-$_board/$_loose-default')),
      );
      expect(
        find.byKey(const Key('room-task-reassign-confirm')),
        findsOneWidget,
      );
      expect(s.http.writes, isEmpty);
      await _tap(tester, find.text('Cancel'));
      expect(s.http.writes, isEmpty);
    },
  );

  testWidgets(
    'a finished task has no assign entries, only the board link and Delete',
    (tester) async {
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway));
      await _open(tester);
      await _tap(tester, find.byKey(const Key('room-tasks-done-toggle')));
      await _tap(tester, _k('room-task-menu', _done));
      expect(find.text('Reassign to'), findsNothing);
      expect(
        find.byKey(const ValueKey('room-task-open-board-$_board/$_done')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('room-task-delete-$_board/$_done')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'with the keyboard up on a short phone the answer field stays usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      addTearDown(tester.view.reset);
      final s = setup();
      await tester.pumpWidget(_app(s.owner, s.gateway, textScale: 2));
      await _open(tester);
      await tester.enterText(_k('room-task-note', _blocked), 'Typed over keys');
      await tester.pump();
      await _tap(tester, _k('room-task-resolve', _blocked));
      expect(s.http.writesTo('/comments'), hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  for (final locale in ['en', 'ar', 'de']) {
    testWidgets(
      'phone sheet at 320 wide and 2x text ($locale): every control reachable, no overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final s = setup();
        await tester.pumpWidget(
          _app(s.owner, s.gateway, textScale: 2, locale: Locale(locale)),
        );
        await _open(tester);
        expect(find.byKey(const Key('room-tasks-sheet')), findsOneWidget);
        await tester.enterText(
          _k('room-task-note', _blocked),
          'A long enough answer to wrap over several lines on a small phone.',
        );
        await tester.pump();
        expect(_k('room-task-send-only', _blocked), findsOneWidget);
        await _tap(tester, _k('room-task-resolve', _blocked));
        expect(s.http.writesTo('/comments'), hasLength(1));
        expect(s.http.writesTo('/tasks/$_blocked'), hasLength(1));
        await _tap(tester, _k('room-task-menu', _loose));
        await _tap(
          tester,
          find.byKey(
            const ValueKey('room-task-assign-$_board/$_loose-reviewer'),
          ),
        );
        expect(s.http.writesTo('/reassign'), hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
