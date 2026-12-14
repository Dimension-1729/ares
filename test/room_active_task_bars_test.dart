import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, MethodCall, SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart'
    show captureCacheWidget, loadResponsiveCaptureFonts;
import 'support/room_contract_fixture.dart';

/// Multi-agent / multi-session gateway over the captured production fixture
/// schema. Never fabricates canonical-chat fallbacks or live sends.
class _MultiSessionRoomGateway extends RoomContractGateway {
  _MultiSessionRoomGateway(super.fixture);

  /// Expected session_id -> (profile, title) for authorized `session.resume`.
  final Map<String, ({String profile, String title})> validSessions = {};
  void Function(Map<String, dynamic> params)? onBeforeResume;

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'session.resume') {
      final sessionId = params['session_id'] as String?;
      final profile = params['profile'] as String?;
      expect(params['omit_messages'], isTrue);
      expect(params['defer_history'], isTrue);
      expect(params['source'], 'desktop');
      calls.add(BotsReviewCall(method, Map.of(params)));
      onBeforeResume?.call(params);
      if (denySession) {
        return {
          'error': {'code': 403, 'message': 'PRIVATE_SESSION_DENIED'},
        };
      }
      if (resumeHold case final hold?) return hold.future;
      if (resumeOverride case final override?) return {'result': override};
      final entry = sessionId == null ? null : validSessions[sessionId];
      if (entry != null && entry.profile == profile) {
        final reply = fixture.resume;
        reply['session_id'] = sessionId;
        reply['stored_session_id'] = sessionId;
        (reply['info'] as Map)['profile_name'] = entry.profile;
        (reply['info'] as Map)['title'] = entry.title;
        return {'result': reply};
      }
      if (sessionId == fixture.sessionId && profile == fixture.profile) {
        return {'result': fixture.resume};
      }
      return {
        'error': {'code': 404, 'message': 'SESSION_NOT_FOUND'},
      };
    }
    return super.handle(method, params);
  }
}

/// Multi-card board fixture derived from the captured production board DTO.
class _MultiCardRoomHttp extends RoomContractHttp {
  _MultiCardRoomHttp(super.fixture);

  void setTasks(List<Map<String, dynamic>> tasks) {
    final template = fixture.cards.first;
    final columns = board['columns'] as List;
    for (final column in columns) {
      (column['tasks'] as List).clear();
    }
    for (final spec in tasks) {
      final status = spec['status'] as String;
      final card = cloneRoomJson(template)
        ..['id'] = spec['id']
        ..['title'] = spec['title']
        ..['status'] = status
        ..['assignee'] = spec['assignee']
        ..['session_id'] = spec['session_id']
        ..['archived'] = spec['archived'] == true;
      final colName = status == 'archived' ? 'done' : status;
      final target = columns.firstWhere(
        (column) => column['name'] == colName,
        orElse: () => columns.first,
      );
      (target['tasks'] as List).add(card);
    }
    board['latest_event_id'] = (board['latest_event_id'] as int) + 1;
  }
}

Map<String, dynamic> _member(
  String id,
  String profile,
  String name, {
  bool peer = false,
}) => {
  'member_id': id,
  'handle': id,
  'profile': profile,
  'display_name': name,
  if (peer)
    'target': {
      'kind': 'peer',
      'profile': profile,
      'installation_id': 'peer-inst-1',
    },
};

Map<String, dynamic> _kanbanTaskRef({
  String board = 'default',
  required String taskId,
  String? memberId,
  int? executionGeneration,
  String? sessionId,
  String? sessionProfile,
}) => {
  'board': board,
  'task_id': taskId,
  'member_id': ?memberId,
  'execution_generation': ?executionGeneration,
  'session_id': ?sessionId,
  'session_profile': ?sessionProfile,
};

Map<String, dynamic> _activityRow({
  required String memberId,
  required String status,
  required String taskId,
  String? sessionId,
  String? sessionProfile,
  int? executionGeneration = 1,
  String? tool,
}) => {
  'member_id': memberId,
  'status': status,
  'task_id': taskId,
  'execution_generation': ?executionGeneration,
  'session_id': ?sessionId,
  'session_profile': ?sessionProfile,
  'tool': ?tool,
  'round_index': 0,
  'started_at': 1797038302.8,
  'progress_at': 1797038303.1,
  'thread_id': 'thread',
};

Widget _buildRoomApp(
  RemoteWorkspaceOwner owner,
  RoomContractGateway gateway,
  List<BotChatPage> opened, {
  Brightness brightness = Brightness.dark,
  double keyboardHeight = 0,
  double textScale = 1.0,
  GlobalKey? boundary,
  RoomSummary? roomOverride,
}) {
  final theme = nextGenTheme(brightness, NextGenLook.instance);
  return MaterialApp(
    theme: theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          textStyle: const TextStyle(
            fontFamily: 'Geist',
            fontFamilyFallback: ['AresCaptureArabic'],
          ),
        ),
      ),
      textTheme: theme.textTheme.apply(
        fontFamilyFallback: const ['AresCaptureArabic'],
      ),
    ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: true,
        viewInsets: EdgeInsets.only(bottom: keyboardHeight),
      ),
      child: RepaintBoundary(key: boundary, child: child!),
    ),
    home: BotRoomScreen(
      owner: owner,
      route: owner.route(),
      connection: botsReviewConnection,
      room: roomOverride ?? RoomSummary.fromJson(gateway.state['room'] as Map),
      openWorkingSession: (_, page) async {
        opened.add(page);
      },
    ),
  );
}

Future<void> _ready(WidgetTester tester) async {
  await botsShown(
    tester,
    find.byKey(const ValueKey('room-working-agents-toggle')),
  );
  await botsStep(tester, 12);
}

Future<void> _tick(WidgetTester tester, [int seconds = 4]) async {
  await tester.pump(Duration(seconds: seconds));
  await botsStep(tester, 10);
}

Future<void> _close(WidgetTester tester, RemoteWorkspaceOwner owner) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await botsStep(tester, 2);
  owner.close();
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  const directory = String.fromEnvironment('ROOM_ACTIVE_BARS_CAPTURE_DIR');
  if (directory.isEmpty) return;
  final bytes = await captureCacheWidget(tester, key, name);
  await tester.runAsync(() async {
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(bytes);
  });
}

/// Checks whether a widget's rendered rect is strictly inside [viewport]
/// (not clipped offscreen) and hit-testable.
void _expectVisibleInViewport(
  WidgetTester tester,
  Finder target,
  Rect viewport, {
  String? reason,
}) {
  expect(target, findsOneWidget, reason: reason);
  final rect = tester.getRect(target);
  expect(rect.top, greaterThanOrEqualTo(viewport.top - 0.5), reason: reason);
  expect(
    rect.bottom,
    lessThanOrEqualTo(viewport.bottom + 0.5),
    reason: reason,
  );
  expect(target.hitTestable(), findsOneWidget, reason: reason);
}

/// Inspects container decoration colour on [barFinder] to verify yellow
/// (warningSoft/warning) vs red (dangerSoft/danger) tinting.
Color? _containerFill(WidgetTester tester, Finder barFinder) {
  final container = tester.widget<Container>(barFinder);
  final deco = container.decoration;
  return deco is BoxDecoration ? deco.color : null;
}

Color? _containerBorder(WidgetTester tester, Finder barFinder) {
  final container = tester.widget<Container>(barFinder);
  final deco = container.decoration;
  return deco is BoxDecoration ? deco.border?.top.color : null;
}

void main() {
  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final font = File('/System/Library/Fonts/SFArabic.ttf');
    if (font.existsSync()) {
      await (FontLoader('AresCaptureArabic')..addFont(
            Future.value(ByteData.sublistView(font.readAsBytesSync())),
          ))
          .load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'expanded working-agents panel shows all 4 simultaneous agents in constrained phone viewport with keyboard and opens each exact session',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      final members = [
        _member('ag-1', 'alpha', 'Synthetic Alpha'),
        _member('ag-2', 'beta', 'Synthetic Beta'),
        _member('ag-3', 'gamma', 'Synthetic Gamma'),
        _member('ag-4', 'delta', 'Synthetic Delta'),
      ];
      (gateway.state['room'] as Map)['name'] = 'Synthetic Group Ops';
      (gateway.state['room'] as Map)['members'] = members;
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        _activityRow(
          memberId: 'ag-1',
          status: 'running',
          taskId: 'dtask:alpha-1',
          sessionId: 'sess-alpha-1',
          sessionProfile: 'alpha',
          tool: 'terminal',
        ),
        _activityRow(
          memberId: 'ag-2',
          status: 'running',
          taskId: 'dtask:beta-1',
          sessionId: 'sess-beta-1',
          sessionProfile: 'beta',
          tool: 'search_files',
        ),
        _activityRow(
          memberId: 'ag-3',
          status: 'running',
          taskId: 'dtask:gamma-1',
          sessionId: 'sess-gamma-1',
          sessionProfile: 'gamma',
          tool: 'read_file',
        ),
        _activityRow(
          memberId: 'ag-4',
          status: 'queued',
          taskId: 'dtask:delta-1',
          sessionId: 'sess-delta-1',
          sessionProfile: 'delta',
          tool: 'patch',
        ),
      ];
      gateway.validSessions.addAll({
        'sess-alpha-1': (profile: 'alpha', title: 'Synthetic Alpha Run'),
        'sess-beta-1': (profile: 'beta', title: 'Synthetic Beta Run'),
        'sess-gamma-1': (profile: 'gamma', title: 'Synthetic Gamma Run'),
        'sess-delta-1': (profile: 'delta', title: 'Synthetic Delta Run'),
      });
      gateway.state['kanban_tasks'] = [];
      final http = _MultiCardRoomHttp(fixture)..setTasks([]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];
      final boundary = GlobalKey();

      await tester.pumpWidget(
        _buildRoomApp(
          owner,
          gateway,
          opened,
          keyboardHeight: 200,
          boundary: boundary,
        ),
      );
      await _ready(tester);

      // Focus composer first, then verify expanding working agents releases focus.
      await tester.tap(find.byKey(const Key('room-message-input')));
      await botsStep(tester, 4);
      expect(FocusManager.instance.primaryFocus?.hasFocus, isTrue);

      await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
      await botsStep(tester, 6);

      // Composer input focus should be released on explicit expansion.
      final inputField = tester.widget<TextField>(
        find.byKey(const Key('room-message-input')),
      );
      expect(inputField.focusNode?.hasFocus, isFalse);

      final scrollFinder = find.byKey(const Key('room-working-agents-scroll'));
      expect(scrollFinder, findsOneWidget);
      final viewport = tester.getRect(scrollFinder);
      expect(viewport.height, greaterThan(90));

      // Composer controls must remain reserved and hittable.
      expect(
        find.byKey(const Key('room-send-button')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('room-pinned-composer')).hitTestable(),
        findsOneWidget,
      );

      // Transcript must remain a real ListView without a new wrapping Stack.
      expect(
        find.ancestor(
          of: find.byKey(const Key('room-conversation-list')),
          matching: find.byType(Stack),
        ),
        findsNothing,
      );

      await _capture(tester, boundary, 'working-agents-4-constrained');

      final scrollable = find
          .descendant(of: scrollFinder, matching: find.byType(Scrollable))
          .first;

      for (final (memberId, expectedSession, expectedProfile) in [
        ('ag-1', 'sess-alpha-1', 'alpha'),
        ('ag-2', 'sess-beta-1', 'beta'),
        ('ag-3', 'sess-gamma-1', 'gamma'),
        ('ag-4', 'sess-delta-1', 'delta'),
      ]) {
        final openFinder = find.byKey(ValueKey('room-open-agent-$memberId'));
        await tester.scrollUntilVisible(
          openFinder,
          60,
          scrollable: scrollable,
        );
        await botsStep(tester, 3);
        _expectVisibleInViewport(
          tester,
          openFinder,
          viewport,
          reason: 'Agent $memberId must be visible and hittable in scroll viewport',
        );
        opened.clear();
        await tester.tap(openFinder);
        await botsStep(tester, 12);
        expect(opened, hasLength(1), reason: 'Agent $memberId should open session');
        expect(opened.single.storedId, expectedSession);
        expect(opened.single.profile, expectedProfile);
      }

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'multi-task member expands exact task rows instead of ambiguous one-tap and idle/queued sibling does not mask running sibling',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      (gateway.state['room'] as Map)['name'] = 'Synthetic Multi-Task Room';
      (gateway.state['room'] as Map)['members'] = [
        _member('ag-idle-first', 'alpha', 'Synthetic Alpha'),
        _member('ag-multi', 'beta', 'Synthetic Beta'),
      ];
      // ag-idle-first has an idle sibling BEFORE a single running row ->
      // idle sibling must NOT mask the running sibling or block single-tap!
      // ag-multi has a queued sibling BEFORE a running sibling ->
      // queued sibling must NOT mask running status/tool, and multi-task
      // expands exact per-task rows instead of unsafe ambiguous one-tap!
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        _activityRow(
          memberId: 'ag-idle-first',
          status: 'idle',
          taskId: 'dtask:old-idle',
        ),
        _activityRow(
          memberId: 'ag-idle-first',
          status: 'running',
          taskId: 'dtask:alpha-run',
          sessionId: 'sess-alpha-run',
          sessionProfile: 'alpha',
          tool: 'terminal',
        ),
        _activityRow(
          memberId: 'ag-multi',
          status: 'queued',
          taskId: 'dtask:beta-queued',
          sessionId: 'sess-beta-queued',
          sessionProfile: 'beta',
        ),
        _activityRow(
          memberId: 'ag-multi',
          status: 'running',
          taskId: 'dtask:beta-run',
          sessionId: 'sess-beta-run',
          sessionProfile: 'beta',
          tool: 'search_files',
        ),
      ];
      gateway.validSessions.addAll({
        'sess-alpha-run': (profile: 'alpha', title: 'Alpha Active'),
        'sess-beta-queued': (profile: 'beta', title: 'Beta Queued'),
        'sess-beta-run': (profile: 'beta', title: 'Beta Running'),
      });
      gateway.state['kanban_tasks'] = [];
      final owner = roomContractOwner(
        gateway,
        _MultiCardRoomHttp(fixture)..setTasks([]),
      );
      final opened = <BotChatPage>[];
      final boundary = GlobalKey();

      await tester.pumpWidget(
        _buildRoomApp(owner, gateway, opened, boundary: boundary),
      );
      await _ready(tester);
      await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
      await botsStep(tester, 6);
      await _capture(tester, boundary, 'working-agents-multitask-dark');

      // 1. ag-idle-first: idle sibling did NOT mask single running task; tap opens it!
      final alphaOpen = find.byKey(const ValueKey('room-open-agent-ag-idle-first'));
      expect(alphaOpen.hitTestable(), findsOneWidget);
      await tester.tap(alphaOpen);
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-alpha-run');
      expect(opened.single.profile, 'alpha');

      // 2. ag-multi: parent member row must NOT allow ambiguous one-tap.
      final betaParent = find.byKey(const ValueKey('room-open-agent-ag-multi'));
      if (betaParent.evaluate().isNotEmpty) {
        expect(tester.widget<InkWell>(betaParent).onTap, isNull);
      }

      // 3. ag-multi expands exact task rows for both tasks (running first, then queued).
      final betaRunTask = find.byKey(
        const ValueKey('room-open-agent-task-ag-multi-dtask:beta-run'),
      );
      final betaQueuedTask = find.byKey(
        const ValueKey('room-open-agent-task-ag-multi-dtask:beta-queued'),
      );
      expect(betaRunTask.hitTestable(), findsOneWidget);
      expect(betaQueuedTask.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(betaRunTask).top,
        lessThan(tester.getRect(betaQueuedTask).top),
        reason: 'Running sibling should appear ahead of queued sibling',
      );

      // Tap exact running task -> opens sess-beta-run.
      opened.clear();
      await tester.tap(betaRunTask);
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-beta-run');
      expect(opened.single.profile, 'beta');

      // Tap exact queued task -> opens sess-beta-queued.
      opened.clear();
      await tester.tap(betaQueuedTask);
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-beta-queued');
      expect(opened.single.profile, 'beta');

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  for (final brightness in [Brightness.dark, Brightness.light]) {
    testWidgets(
      'persistent bottom Kanban bar shows yellow for active-only, red precedence for blocked/mixed with counts+icons, hides when no active/blocked, persists across panels/keyboard/metadata-only refresh (brightness=$brightness)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fixture = RoomContractFixture();
        final gateway = _MultiSessionRoomGateway(fixture);
        (gateway.state['room'] as Map)['name'] = 'Synthetic Kanban Group';
        (gateway.state['room'] as Map)['members'] = [
          _member('m-one', 'default', 'Synthetic Athena'),
          _member('m-two', 'reviewer', 'Synthetic Hermes'),
        ];
        (gateway.state['driver_status'] as Map)['member_activity'] = [
          _activityRow(
            memberId: 'm-one',
            status: 'running',
            taskId: 'dtask:run-1',
            sessionId: 'sess-athena-1',
            sessionProfile: 'default',
            tool: 'terminal',
          ),
          _activityRow(
            memberId: 'm-two',
            status: 'blocked',
            taskId: 'dtask:blk-1',
            sessionId: 'sess-hermes-1',
            sessionProfile: 'reviewer',
            tool: 'patch',
          ),
        ];
        gateway.validSessions.addAll({
          'sess-athena-1': (profile: 'default', title: 'Athena Active Work'),
          'sess-hermes-1': (profile: 'reviewer', title: 'Hermes Blocked Work'),
        });
        // Associated tasks only: t_active_1, t_active_2. Board also has t_global (unrelated).
        // Updated from former Path B creator-Task.session_id fallback (bug):
        // positive navigation requires a Core-attested direct worker tuple on
        // groups.state.kanban_tasks[]. Synthetic UI DTO double (not native capture).
        gateway.state['kanban_tasks'] = [
          _kanbanTaskRef(
            taskId: 't_active_1',
            memberId: 'm-one',
            executionGeneration: 1,
            sessionId: 'sess-athena-1',
            sessionProfile: 'default',
          ),
          _kanbanTaskRef(taskId: 't_active_2'),
        ];
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': 't_active_1',
              'title': 'Synthetic Active Task One',
              'status': 'running',
              'assignee': 'default',
              'session_id': 'sess-athena-1',
            },
            {
              'id': 't_active_2',
              'title': 'Synthetic Active Task Two',
              'status': 'ready',
              'assignee': 'reviewer',
              'session_id': null,
            },
            {
              'id': 't_global',
              'title': 'UNRELATED GLOBAL CARD',
              'status': 'blocked',
              'assignee': 'default',
              'session_id': 'sess-athena-1',
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        final boundary = GlobalKey();
        final colors = NgColors.build(brightness, NgAccent.blue, false, true);

        await tester.pumpWidget(
          _buildRoomApp(
            owner,
            gateway,
            opened,
            brightness: brightness,
            keyboardHeight: 180,
            boundary: boundary,
          ),
        );
        await _ready(tester);

        // 1. Active-only: bar visible, YELLOW tint, active count + icon + text, no global card.
        final bar = find.byKey(const Key('room-active-tasks-bar'));
        expect(bar.hitTestable(), findsOneWidget);
        expect(_containerFill(tester, bar), colors.warningSoft);
        expect(
          _containerBorder(tester, bar),
          colors.warning.withValues(alpha: 0.45),
        );
        expect(
          find.descendant(of: bar, matching: find.textContaining('2 active')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: bar, matching: find.byType(Icon)),
          findsWidgets,
        );
        expect(find.text('UNRELATED GLOBAL CARD'), findsNothing);

        if (brightness == Brightness.light) {
          await _capture(tester, boundary, 'kanban-bar-active-yellow-light');
        }

        // Persists when Info is tapped and when working-agents panel toggles!
        await tester.tap(find.byKey(const Key('room-conversation-info')));
        await botsStep(tester, 4);
        expect(bar.hitTestable(), findsOneWidget);

        await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
        await botsStep(tester, 4);
        expect(bar.hitTestable(), findsOneWidget);
        await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
        await botsStep(tester, 4);

        // 2. Metadata-only refresh (no new chat messages) switches to MIXED (1 blocked + 1 active) -> RED precedence!
        // Synthetic UI DTO double: Core emits attested direct worker tuple for blocked t_active_2.
        final logBefore = cloneRoomJson(gateway.log);
        gateway.state['kanban_tasks'] = [
          _kanbanTaskRef(
            taskId: 't_active_1',
            memberId: 'm-one',
            executionGeneration: 1,
            sessionId: 'sess-athena-1',
            sessionProfile: 'default',
          ),
          _kanbanTaskRef(
            taskId: 't_active_2',
            memberId: 'm-two',
            executionGeneration: 1,
            sessionId: 'sess-hermes-1',
            sessionProfile: 'reviewer',
          ),
        ];
        http.setTasks([
          {
            'id': 't_active_1',
            'title': 'Synthetic Active Task One',
            'status': 'running',
            'assignee': 'default',
            'session_id': 'sess-athena-1',
          },
          {
            'id': 't_active_2',
            'title': 'Synthetic Blocked Task Two',
            'status': 'blocked',
            'assignee': 'reviewer',
            'session_id': 'sess-hermes-1',
          },
          {
            'id': 't_global',
            'title': 'UNRELATED GLOBAL CARD',
            'status': 'blocked',
            'assignee': 'default',
            'session_id': 'sess-athena-1',
          },
        ]);
        await _tick(tester, 16);
        expect(gateway.log, logBefore);
        expect(bar.hitTestable(), findsOneWidget);
        expect(_containerFill(tester, bar), colors.dangerSoft);
        expect(
          _containerBorder(tester, bar),
          colors.danger.withValues(alpha: 0.45),
        );
        expect(
          find.descendant(of: bar, matching: find.textContaining('1 blocked')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: bar, matching: find.textContaining('1 active')),
          findsOneWidget,
        );

        // Tap bar to expand -> shows BOTH tasks with owner agent/avatar and per-row colours!
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        final panel = find.byKey(const Key('room-active-tasks-panel'));
        expect(panel, findsOneWidget);
        expect(find.text('UNRELATED GLOBAL CARD'), findsNothing);

        final blockedRow = find.byKey(
          const ValueKey('room-active-task-row-default/t_active_2'),
        );
        final activeRow = find.byKey(
          const ValueKey('room-active-task-row-default/t_active_1'),
        );
        expect(blockedRow, findsOneWidget);
        expect(activeRow, findsOneWidget);
        // Blocked row precedes active row and carries red status text; active carries yellow.
        expect(
          tester.getRect(blockedRow).top,
          lessThan(tester.getRect(activeRow).top),
        );
        final blockedStatusText = tester.widget<Text>(
          find
              .descendant(of: blockedRow, matching: find.text('Blocked'))
              .first,
        );
        expect(blockedStatusText.style?.color, colors.danger);
        final activeStatusText = tester.widget<Text>(
          find.descendant(of: activeRow, matching: find.text('Running')).first,
        );
        expect(activeStatusText.style?.color, colors.warning);

        // Owner agents + avatars rendered on each row.
        expect(
          find.descendant(
            of: blockedRow,
            matching: find.textContaining('Synthetic Hermes'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: blockedRow,
            matching: find.byKey(const ValueKey('room-agent-avatar-m-two')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: activeRow,
            matching: find.textContaining('Synthetic Athena'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: activeRow,
            matching: find.byKey(const ValueKey('room-agent-avatar-m-one')),
          ),
          findsOneWidget,
        );

        // Verify AppBar Info/settings buttons are unobstructed and non-overlapping
        // with the expanded dark/light mixed red strip and composer.
        final infoBtn = find.byKey(const Key('room-conversation-info'));
        final settingsBtn = find.byKey(const Key('room-settings-button'));
        expect(infoBtn.hitTestable(), findsOneWidget);
        expect(settingsBtn.hitTestable(), findsOneWidget);
        final infoBounds = tester.getRect(infoBtn);
        final settingsBounds = tester.getRect(settingsBtn);
        final barBounds = tester.getRect(bar);
        final composerBounds = tester.getRect(
          find.byKey(const Key('room-pinned-composer')),
        );
        expect(infoBounds.overlaps(settingsBounds), isFalse);
        expect(infoBounds.overlaps(barBounds), isFalse);
        expect(settingsBounds.overlaps(barBounds), isFalse);
        expect(barBounds.top, greaterThanOrEqualTo(infoBounds.bottom));
        expect(barBounds.top, greaterThanOrEqualTo(settingsBounds.bottom));
        expect(barBounds.bottom, lessThanOrEqualTo(composerBounds.top + 1));

        if (brightness == Brightness.dark) {
          await _capture(tester, boundary, 'kanban-bar-mixed-red-expanded-dark');
        }

        // Tap blocked task row -> opens Hermes's exact working session!
        await tester.tap(
          find.byKey(const ValueKey('room-active-task-open-default/t_active_2')),
        );
        await botsStep(tester, 12);
        expect(opened, hasLength(1));
        expect(opened.single.storedId, 'sess-hermes-1');
        expect(opened.single.profile, 'reviewer');

        // Tap active task row -> opens Athena's exact working session!
        opened.clear();
        await tester.tap(
          find.byKey(const ValueKey('room-active-task-open-default/t_active_1')),
        );
        await botsStep(tester, 12);
        expect(opened, hasLength(1));
        expect(opened.single.storedId, 'sess-athena-1');
        expect(opened.single.profile, 'default');

        // 3. Blocked-only: mark active task done -> bar stays RED with 1 blocked only.
        http.setTasks([
          {
            'id': 't_active_1',
            'title': 'Synthetic Active Task One',
            'status': 'done',
            'assignee': 'default',
            'session_id': 'sess-athena-1',
          },
          {
            'id': 't_active_2',
            'title': 'Synthetic Blocked Task Two',
            'status': 'blocked',
            'assignee': 'reviewer',
            'session_id': 'sess-hermes-1',
          },
        ]);
        await _tick(tester, 16);
        expect(bar.hitTestable(), findsOneWidget);
        expect(_containerFill(tester, bar), colors.dangerSoft);
        expect(
          find.descendant(of: bar, matching: find.textContaining('1 blocked')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: bar, matching: find.textContaining('active')),
          findsNothing,
        );

        // 4. All tasks done -> bar HIDES completely!
        http.setTasks([
          {
            'id': 't_active_1',
            'title': 'Synthetic Active Task One',
            'status': 'done',
            'assignee': 'default',
            'session_id': 'sess-athena-1',
          },
          {
            'id': 't_active_2',
            'title': 'Synthetic Blocked Task Two',
            'status': 'done',
            'assignee': 'reviewer',
            'session_id': 'sess-hermes-1',
          },
        ]);
        await _tick(tester, 16);
        expect(bar, findsNothing);

        expect(tester.takeException(), isNull);
        await _close(tester, owner);
      },
    );
  }

  testWidgets(
    'expanded Kanban task bar scrolls and hits all 5 active/blocked tasks in constrained phone viewport with keyboard and reserves composer space',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      (gateway.state['room'] as Map)['name'] = 'Synthetic Scroll Room';
      (gateway.state['room'] as Map)['members'] = [
        _member('m-1', 'p1', 'Synthetic One'),
        _member('m-2', 'p2', 'Synthetic Two'),
        _member('m-3', 'p3', 'Synthetic Three'),
        _member('m-4', 'p4', 'Synthetic Four'),
        _member('m-5', 'p5', 'Synthetic Five'),
      ];
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        for (var i = 1; i <= 5; i++)
          _activityRow(
            memberId: 'm-$i',
            status: i <= 2 ? 'blocked' : 'running',
            taskId: 'dtask:t-$i',
            sessionId: 'sess-p-$i',
            sessionProfile: 'p$i',
            tool: 'terminal',
          ),
      ];
      for (var i = 1; i <= 5; i++) {
        gateway.validSessions['sess-p-$i'] = (
          profile: 'p$i',
          title: 'Synthetic Run $i',
        );
      }
      // Updated from former Path B creator-Task.session_id fallback (bug):
      // positive navigation requires explicit Core-attested direct worker tuples.
      // Synthetic UI DTO double (not a production native capture claim).
      gateway.state['kanban_tasks'] = [
        for (var i = 1; i <= 5; i++)
          _kanbanTaskRef(
            taskId: 't_s_$i',
            memberId: 'm-$i',
            executionGeneration: 1,
            sessionId: 'sess-p-$i',
            sessionProfile: 'p$i',
          ),
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          for (var i = 1; i <= 5; i++)
            {
              'id': 't_s_$i',
              'title': 'Synthetic Task Row $i',
              'status': i <= 2 ? 'blocked' : 'running',
              'assignee': 'p$i',
              'session_id': 'sess-p-$i',
            },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];

      await tester.pumpWidget(
        _buildRoomApp(owner, gateway, opened, keyboardHeight: 200),
      );
      await _ready(tester);

      await tester.tap(find.byKey(const Key('room-message-input')));
      await botsStep(tester, 4);
      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);

      // Focus released on explicit expansion.
      final inputField = tester.widget<TextField>(
        find.byKey(const Key('room-message-input')),
      );
      expect(inputField.focusNode?.hasFocus, isFalse);

      // Composer remains reachable.
      expect(
        find.byKey(const Key('room-send-button')).hitTestable(),
        findsOneWidget,
      );

      final scrollFinder = find.byKey(const Key('room-active-tasks-scroll'));
      expect(scrollFinder, findsOneWidget);
      final viewport = tester.getRect(scrollFinder);
      final scrollable = find
          .descendant(of: scrollFinder, matching: find.byType(Scrollable))
          .first;

      for (var i = 1; i <= 5; i++) {
        final taskOpen = find.byKey(
          ValueKey('room-active-task-open-default/t_s_$i'),
        );
        await tester.scrollUntilVisible(
          taskOpen,
          60,
          scrollable: scrollable,
        );
        await botsStep(tester, 3);
        _expectVisibleInViewport(
          tester,
          taskOpen,
          viewport,
          reason: 'Task t_s_$i must be visible and hittable in scroll viewport',
        );
        opened.clear();
        await tester.tap(taskOpen);
        await botsStep(tester, 12);
        expect(opened, hasLength(1));
        expect(opened.single.storedId, 'sess-p-$i');
        expect(opened.single.profile, 'p$i');
      }

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'missing capabilities, malformed/mismatched fields and unlinked tasks stay honestly disabled or hidden without guessing',
    (tester) async {
      final fixture = RoomContractFixture();

      // Case A: room_kanban_provenance_v1 NOT advertised -> bar stays hidden even if kanban_tasks is in JSON.
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        (gateway.caps['features'] as List).remove(
          RoomObservationFeatures.kanban,
        );
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Should Not Appear',
              'status': 'blocked',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        await tester.pumpWidget(_buildRoomApp(owner, gateway, []));
        await _ready(tester);
        expect(find.byKey(const Key('room-active-tasks-bar')), findsNothing);
        expect(http.boardReads, 0);
        await _close(tester, owner);
      }

      // Case B: kanban supported, navigation NOT supported -> bar shows tasks, rows are disabled with explanation, zero session.resume calls.
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        (gateway.caps['features'] as List).remove(
          RoomObservationFeatures.navigation,
        );
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Synthetic No-Nav Task',
              'status': 'running',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        final openFinder = find.byKey(
          ValueKey('room-active-task-open-default/${fixture.taskId}'),
        );
        expect(tester.widget<InkWell>(openFinder).onTap, isNull);
        expect(
          find.descendant(
            of: openFinder,
            matching: find.text('Current chat unavailable'),
          ),
          findsOneWidget,
        );
        expect(opened, isEmpty);
        expect(gateway.named('session.resume'), isEmpty);
        await _close(tester, owner);
      }

      // Case C: assignee/profile mismatch (coordinator created card assigned to reviewer) & missing session -> disabled, no guessing.
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        gateway.state['kanban_tasks'] = [
          {'board': 'default', 'task_id': 't_mismatch'},
          {'board': 'default', 'task_id': 't_missing_sess'},
        ];
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': 't_mismatch',
              'title': 'Assigned To Reviewer Not Creator',
              'status': 'running',
              'assignee': 'reviewer',
              'session_id': fixture.sessionId, // belongs to 'default'
            },
            {
              'id': 't_missing_sess',
              'title': 'No Session Bound',
              'status': 'blocked',
              'assignee': 'default',
              'session_id': null,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        for (final id in ['t_mismatch', 't_missing_sess']) {
          final ink = find.byKey(ValueKey('room-active-task-open-default/$id'));
          expect(tester.widget<InkWell>(ink).onTap, isNull);
          expect(
            find.descendant(
              of: ink,
              matching: find.text('Current chat unavailable'),
            ),
            findsOneWidget,
          );
        }
        expect(opened, isEmpty);
        expect(gateway.named('session.resume'), isEmpty);
        await _close(tester, owner);
      }
    },
  );

  testWidgets(
    'Kanban task session navigation fences generation change, owner switch, account mutation and room switch',
    (tester) async {
      final fixture = RoomContractFixture();

      // Updated from former Path B creator-Task.session_id fallback (bug):
      // positive fencing controls use synthetic Core-attested direct worker tuples
      // on groups.state.kanban_tasks[] (not a production native capture claim).
      List<Map<String, dynamic>> directFixtureTasks({int generation = 1}) => [
        _kanbanTaskRef(
          board: fixture.boardName,
          taskId: fixture.taskId,
          memberId: fixture.memberId,
          executionGeneration: generation,
          sessionId: fixture.sessionId,
          sessionProfile: fixture.profile,
        ),
      ];

      // 1. Execution generation changes between tap and preflight confirm -> aborts without opening!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        gateway.state['kanban_tasks'] = directFixtureTasks(generation: 1);
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Synthetic Gen Task',
              'status': 'running',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);

        // Bump execution_generation on server right before user taps cached UI row.
        gateway.state['kanban_tasks'] = directFixtureTasks(generation: 2);
        await tester.tap(
          find.byKey(
            ValueKey('room-active-task-open-default/${fixture.taskId}'),
          ),
        );
        await botsStep(tester, 12);
        expect(opened, isEmpty);
        expect(gateway.named('session.resume'), isEmpty);
        await _close(tester, owner);
      }

      // 2. Owner switch while session.resume is held -> late authorized reply discarded!
      {
        final first = _MultiSessionRoomGateway(fixture);
        first.state['kanban_tasks'] = directFixtureTasks(generation: 1);
        final held = first.resumeHold = Completer<Map<String, dynamic>>();
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Synthetic Owner Fence Task',
              'status': 'running',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final ownerA = roomContractOwner(first, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(ownerA, first, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        await tester.tap(
          find.byKey(
            ValueKey('room-active-task-open-default/${fixture.taskId}'),
          ),
        );
        await botsStep(tester, 8);
        expect(first.named('session.resume'), hasLength(1));

        final second = _MultiSessionRoomGateway(fixture);
        final ownerB = roomContractOwner(second, _MultiCardRoomHttp(fixture));
        await tester.pumpWidget(_buildRoomApp(ownerB, second, opened));
        await _ready(tester);
        held.complete({'result': fixture.resume});
        await botsStep(tester, 10);
        expect(opened, isEmpty);
        ownerA.close();
        await _close(tester, ownerB);
      }

      // 3. Account mutation while session.resume is held -> discarded!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        gateway.state['kanban_tasks'] = directFixtureTasks(generation: 1);
        final held = gateway.resumeHold = Completer<Map<String, dynamic>>();
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Synthetic Account Fence Task',
              'status': 'running',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        await tester.tap(
          find.byKey(
            ValueKey('room-active-task-open-default/${fixture.taskId}'),
          ),
        );
        await botsStep(tester, 8);
        final lease = ConnectionMutationBarrier.begin([
          botsReviewConnection.id,
        ]);
        try {
          held.complete({'result': fixture.resume});
          await botsStep(tester, 10);
          expect(opened, isEmpty);
          await _close(tester, owner);
        } finally {
          lease.release();
        }
      }

      // 4. Room switch while session.resume is held -> discarded!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        gateway.state['kanban_tasks'] = directFixtureTasks(generation: 1);
        final held = gateway.resumeHold = Completer<Map<String, dynamic>>();
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': fixture.taskId,
              'title': 'Synthetic Room Fence Task',
              'status': 'running',
              'assignee': fixture.profile,
              'session_id': fixture.sessionId,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        await tester.tap(
          find.byKey(
            ValueKey('room-active-task-open-default/${fixture.taskId}'),
          ),
        );
        await botsStep(tester, 8);
        expect(gateway.named('session.resume'), hasLength(1));

        // Switch to another room on the same owner.
        final otherRoomState = fixture.settled;
        (otherRoomState['room'] as Map)['room_id'] = 'room-other';
        (otherRoomState['room'] as Map)['name'] = 'Other Synthetic Room';
        gateway.state = otherRoomState;
        await tester.pumpWidget(
          _buildRoomApp(
            owner,
            gateway,
            opened,
            roomOverride: RoomSummary.fromJson(otherRoomState['room'] as Map),
          ),
        );
        await _ready(tester);
        held.complete({'result': fixture.resume});
        await botsStep(tester, 10);
        expect(opened, isEmpty);
        await _close(tester, owner);
      }
    },
  );

  testWidgets(
    'creator Task.session_id must NEVER open same-profile creator or unassigned never-started card; attested direct worker tuple opens worker',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      (gateway.state['room'] as Map)['name'] = 'Synthetic Creator Guard Room';
      (gateway.state['room'] as Map)['members'] = [
        _member('m-coord', 'default', 'Synthetic Coordinator'),
      ];
      // Same-profile coordinator is STILL actively running in the room.
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        _activityRow(
          memberId: 'm-coord',
          status: 'running',
          taskId: 'dtask:coord-live',
          sessionId: 'sess-creator-live',
          sessionProfile: 'default',
          tool: 'terminal',
        ),
      ];
      gateway.validSessions.addAll({
        'sess-creator-live': (profile: 'default', title: 'Creator Session'),
        'sess-worker-actual': (profile: 'default', title: 'Actual Worker Run'),
      });

      // Card 1: same-profile assignee, creator Task.session_id set, NO worker tuple yet.
      // Card 2: unassigned never-started card, creator Task.session_id set, NO worker tuple.
      // Card 3: same-profile separate worker accepted card -> explicit direct worker tuple
      //         while board Task.session_id STILL records the originating creator session.
      gateway.state['kanban_tasks'] = [
        _kanbanTaskRef(taskId: 't_same_prof_no_worker'),
        _kanbanTaskRef(taskId: 't_unassigned_never_started'),
        _kanbanTaskRef(
          taskId: 't_separate_worker_attested',
          memberId: 'm-coord',
          executionGeneration: 2,
          sessionId: 'sess-worker-actual',
          sessionProfile: 'default',
        ),
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          {
            'id': 't_same_prof_no_worker',
            'title': 'Same-Profile Assigned Before Worker Attestation',
            'status': 'running',
            'assignee': 'default',
            'session_id': 'sess-creator-live',
          },
          {
            'id': 't_unassigned_never_started',
            'title': 'Unassigned Never Started Card',
            'status': 'ready',
            'assignee': null,
            'session_id': 'sess-creator-live',
          },
          {
            'id': 't_separate_worker_attested',
            'title': 'Separate Worker Accepted Card',
            'status': 'running',
            'assignee': 'default',
            'session_id': 'sess-creator-live',
          },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];

      await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
      await _ready(tester);
      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);

      // 1 & 2: Both cards MUST remain visible in the active bar, but DISABLED (never open creator!).
      for (final id in [
        't_same_prof_no_worker',
        't_unassigned_never_started',
      ]) {
        final row = find.byKey(ValueKey('room-active-task-row-default/$id'));
        expect(row, findsOneWidget, reason: '$id must stay visible');
        final ink = find.byKey(ValueKey('room-active-task-open-default/$id'));
        expect(
          tester.widget<InkWell>(ink).onTap,
          isNull,
          reason: '$id must NOT fall back to creator Task.session_id',
        );
        expect(
          find.descendant(
            of: ink,
            matching: find.text('Current chat unavailable'),
          ),
          findsOneWidget,
        );
      }
      expect(gateway.named('session.resume'), isEmpty);

      // 3: Card with explicit direct worker tuple opens the WORKER session, NEVER creator!
      final workerOpen = find.byKey(
        const ValueKey(
          'room-active-task-open-default/t_separate_worker_attested',
        ),
      );
      expect(tester.widget<InkWell>(workerOpen).onTap, isNotNull);
      await tester.scrollUntilVisible(
        workerOpen,
        60,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-active-tasks-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await botsStep(tester, 3);
      await tester.tap(workerOpen);
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-worker-actual');
      expect(opened.single.profile, 'default');
      expect(opened.single.storedId, isNot('sess-creator-live'));
      expect(gateway.named('session.resume'), hasLength(1));
      expect(
        gateway.named('session.resume').single.params['session_id'],
        'sess-worker-actual',
      );

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'partial or malformed optional worker tuples stay visible, disable open, and NEVER downgrade to creator fallback',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      (gateway.state['room'] as Map)['members'] = [
        _member('m-coord', 'default', 'Synthetic Coordinator'),
      ];
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        _activityRow(
          memberId: 'm-coord',
          status: 'running',
          taskId: 'dtask:coord-live',
          sessionId: 'sess-creator-live',
          sessionProfile: 'default',
          tool: 'terminal',
        ),
      ];
      gateway.validSessions['sess-creator-live'] = (
        profile: 'default',
        title: 'Creator Live',
      );
      gateway.state['kanban_tasks'] = [
        // Missing execution_generation
        {
          'board': 'default',
          'task_id': 't_partial_no_gen',
          'member_id': 'm-coord',
          'session_id': 'sess-worker-1',
          'session_profile': 'default',
        },
        // Invalid execution_generation < 1
        {
          'board': 'default',
          'task_id': 't_bad_gen_zero',
          'member_id': 'm-coord',
          'execution_generation': 0,
          'session_id': 'sess-worker-2',
          'session_profile': 'default',
        },
        // Malformed session_profile
        {
          'board': 'default',
          'task_id': 't_bad_profile',
          'member_id': 'm-coord',
          'execution_generation': 1,
          'session_id': 'sess-worker-3',
          'session_profile': '../bad',
        },
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          {
            'id': 't_partial_no_gen',
            'title': 'Partial Missing Generation',
            'status': 'blocked',
            'assignee': 'default',
            'session_id': 'sess-creator-live',
          },
          {
            'id': 't_bad_gen_zero',
            'title': 'Zero Generation Tuple',
            'status': 'running',
            'assignee': 'default',
            'session_id': 'sess-creator-live',
          },
          {
            'id': 't_bad_profile',
            'title': 'Malformed Profile Tuple',
            'status': 'running',
            'assignee': 'default',
            'session_id': 'sess-creator-live',
          },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];

      await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
      await _ready(tester);
      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);

      for (final id in ['t_partial_no_gen', 't_bad_gen_zero', 't_bad_profile']) {
        expect(
          find.byKey(ValueKey('room-active-task-row-default/$id')),
          findsOneWidget,
          reason: '$id has valid board/task association and must remain visible',
        );
        final ink = find.byKey(ValueKey('room-active-task-open-default/$id'));
        expect(
          tester.widget<InkWell>(ink).onTap,
          isNull,
          reason: '$id malformed tuple must fail closed and never fallback',
        );
        expect(
          find.descendant(
            of: ink,
            matching: find.text('Current chat unavailable'),
          ),
          findsOneWidget,
        );
      }
      expect(opened, isEmpty);
      expect(gateway.named('session.resume'), isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'conflicting duplicate board/task generation tuples keep card visible but disabled; identical duplicates dedupe and open exact session',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      (gateway.state['room'] as Map)['members'] = [
        _member('m-one', 'default', 'Synthetic Worker One'),
      ];
      (gateway.state['driver_status'] as Map)['member_activity'] = [];
      gateway.validSessions.addAll({
        'sess-gen-1': (profile: 'default', title: 'Stale Gen 1'),
        'sess-gen-2': (profile: 'default', title: 'New Gen 2'),
        'sess-dup-ok': (profile: 'default', title: 'Identical Dedupe Run'),
      });
      gateway.state['kanban_tasks'] = [
        // Conflicting generation duplicates -> MUST NOT head-first open sess-gen-1!
        _kanbanTaskRef(
          taskId: 't_conflict_gen',
          memberId: 'm-one',
          executionGeneration: 1,
          sessionId: 'sess-gen-1',
          sessionProfile: 'default',
        ),
        _kanbanTaskRef(
          taskId: 't_conflict_gen',
          memberId: 'm-one',
          executionGeneration: 2,
          sessionId: 'sess-gen-2',
          sessionProfile: 'default',
        ),
        // Conflicting attested vs legacy duplicate -> fail closed, keep visible!
        _kanbanTaskRef(
          taskId: 't_conflict_legacy',
          memberId: 'm-one',
          executionGeneration: 1,
          sessionId: 'sess-gen-1',
          sessionProfile: 'default',
        ),
        _kanbanTaskRef(taskId: 't_conflict_legacy'),
        // Identical duplicates -> dedupe and allow open!
        _kanbanTaskRef(
          taskId: 't_identical_dup',
          memberId: 'm-one',
          executionGeneration: 1,
          sessionId: 'sess-dup-ok',
          sessionProfile: 'default',
        ),
        _kanbanTaskRef(
          taskId: 't_identical_dup',
          memberId: 'm-one',
          executionGeneration: 1,
          sessionId: 'sess-dup-ok',
          sessionProfile: 'default',
        ),
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          {
            'id': 't_conflict_gen',
            'title': 'Conflicting Generation Card',
            'status': 'blocked',
            'assignee': 'default',
            'session_id': null,
          },
          {
            'id': 't_conflict_legacy',
            'title': 'Conflicting Legacy vs Attested Card',
            'status': 'running',
            'assignee': 'default',
            'session_id': null,
          },
          {
            'id': 't_identical_dup',
            'title': 'Identical Duplicate Tuple Card',
            'status': 'running',
            'assignee': 'default',
            'session_id': null,
          },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];

      await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
      await _ready(tester);
      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);

      for (final id in ['t_conflict_gen', 't_conflict_legacy']) {
        expect(
          find.byKey(ValueKey('room-active-task-row-default/$id')),
          findsOneWidget,
          reason: '$id must remain visible when board/task association confirmed',
        );
        final ink = find.byKey(ValueKey('room-active-task-open-default/$id'));
        expect(
          tester.widget<InkWell>(ink).onTap,
          isNull,
          reason: '$id conflicting duplicate must NOT head-first open',
        );
      }

      // Identical duplicate deduplicates to a single row and opens sess-dup-ok.
      final okRow = find.byKey(
        const ValueKey('room-active-task-row-default/t_identical_dup'),
      );
      expect(okRow, findsOneWidget);
      final okOpen = find.byKey(
        const ValueKey('room-active-task-open-default/t_identical_dup'),
      );
      expect(tester.widget<InkWell>(okOpen).onTap, isNotNull);
      await tester.scrollUntilVisible(
        okOpen,
        60,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-active-tasks-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await botsStep(tester, 3);
      await tester.tap(okOpen);
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-dup-ok');
      expect(opened.single.profile, 'default');
      expect(gateway.named('session.resume'), hasLength(1));

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'blocked card opens retained attested last worker session after ordinary room discussion settled',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture)
        ..state = fixture.settled
        ..log = fixture.settledLog;
      (gateway.state['room'] as Map)['name'] = 'Synthetic Settled Blocked Room';
      (gateway.state['room'] as Map)['members'] = [
        _member('m-coord', 'default', 'Synthetic Athena'),
        _member('m-worker', 'reviewer', 'Synthetic Hermes'),
      ];
      // Ordinary discussion has settled (running=false, empty member_activity).
      (gateway.state['driver_status'] as Map)['running'] = false;
      (gateway.state['driver_status'] as Map)['member_activity'] = [];
      gateway.validSessions['sess-worker-blocked-last'] = (
        profile: 'reviewer',
        title: 'Hermes Blocked Attempt 3',
      );
      gateway.state['kanban_tasks'] = [
        _kanbanTaskRef(
          taskId: 't_blocked_after_settle',
          memberId: 'm-worker',
          executionGeneration: 3,
          sessionId: 'sess-worker-blocked-last',
          sessionProfile: 'reviewer',
        ),
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          {
            'id': 't_blocked_after_settle',
            'title': 'Blocked Task Retained After Settled',
            'status': 'blocked',
            'assignee': 'reviewer',
            'session_id': 'sess-creator-originating',
          },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];

      await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
      await _ready(tester);

      final bar = find.byKey(const Key('room-active-tasks-bar'));
      expect(bar.hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: bar, matching: find.textContaining('1 blocked')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);
      final openFinder = find.byKey(
        const ValueKey(
          'room-active-task-open-default/t_blocked_after_settle',
        ),
      );
      expect(tester.widget<InkWell>(openFinder).onTap, isNotNull);
      await tester.tap(openFinder);
      await botsStep(tester, 12);

      expect(opened, hasLength(1));
      expect(opened.single.storedId, 'sess-worker-blocked-last');
      expect(opened.single.profile, 'reviewer');
      expect(gateway.named('session.resume'), hasLength(1));
      expect(
        gateway.named('session.resume').single.params['session_id'],
        'sess-worker-blocked-last',
      );

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'direct-tuple Kanban navigation rejects generation bump or capability revocation while session.resume await is in flight',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      final fixture = RoomContractFixture();

      // 1. Generation changes around await session.resume -> post-resume recheck rejects!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        final held = gateway.resumeHold = Completer<Map<String, dynamic>>();
        (gateway.state['room'] as Map)['members'] = [
          _member('m-one', 'default', 'Synthetic Worker'),
        ];
        gateway.validSessions['sess-direct-g1'] = (
          profile: 'default',
          title: 'Worker Gen 1',
        );
        gateway.state['kanban_tasks'] = [
          _kanbanTaskRef(
            taskId: 't_gen_inflight',
            memberId: 'm-one',
            executionGeneration: 1,
            sessionId: 'sess-direct-g1',
            sessionProfile: 'default',
          ),
        ];
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': 't_gen_inflight',
              'title': 'Inflight Generation Drift Task',
              'status': 'running',
              'assignee': 'default',
              'session_id': null,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        await tester.tap(
          find.byKey(
            const ValueKey('room-active-task-open-default/t_gen_inflight'),
          ),
        );
        await botsStep(tester, 8);
        expect(gateway.named('session.resume'), hasLength(1));

        // Server advances card attempt to generation 2 before session.resume returns.
        gateway.state['kanban_tasks'] = [
          _kanbanTaskRef(
            taskId: 't_gen_inflight',
            memberId: 'm-one',
            executionGeneration: 2,
            sessionId: 'sess-direct-g2',
            sessionProfile: 'default',
          ),
        ];
        final reply = fixture.resume;
        reply['session_id'] = 'sess-direct-g1';
        reply['stored_session_id'] = 'sess-direct-g1';
        (reply['info'] as Map)['profile_name'] = 'default';
        held.complete({'result': reply});
        await botsStep(tester, 12);
        expect(opened, isEmpty);
        await _close(tester, owner);
      }

      // 2. Navigation capability revoked while session.resume await is in flight -> rejects!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
        final held = gateway.resumeHold = Completer<Map<String, dynamic>>();
        (gateway.state['room'] as Map)['members'] = [
          _member('m-one', 'default', 'Synthetic Worker'),
        ];
        gateway.validSessions['sess-direct-cap'] = (
          profile: 'default',
          title: 'Worker Cap Check',
        );
        gateway.state['kanban_tasks'] = [
          _kanbanTaskRef(
            taskId: 't_cap_inflight',
            memberId: 'm-one',
            executionGeneration: 1,
            sessionId: 'sess-direct-cap',
            sessionProfile: 'default',
          ),
        ];
        final http = _MultiCardRoomHttp(fixture)
          ..setTasks([
            {
              'id': 't_cap_inflight',
              'title': 'Inflight Capability Revoke Task',
              'status': 'blocked',
              'assignee': 'default',
              'session_id': null,
            },
          ]);
        final owner = roomContractOwner(gateway, http);
        final opened = <BotChatPage>[];
        await tester.pumpWidget(_buildRoomApp(owner, gateway, opened));
        await _ready(tester);
        await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
        await botsStep(tester, 6);
        await tester.tap(
          find.byKey(
            const ValueKey('room-active-task-open-default/t_cap_inflight'),
          ),
        );
        await botsStep(tester, 8);
        expect(gateway.named('session.resume'), hasLength(1));

        // Revoke navigation capability before session.resume returns.
        (gateway.caps['features'] as List).remove(
          RoomObservationFeatures.navigation,
        );
        final reply = fixture.resume;
        reply['session_id'] = 'sess-direct-cap';
        reply['stored_session_id'] = 'sess-direct-cap';
        (reply['info'] as Map)['profile_name'] = 'default';
        held.complete({'result': reply});
        await botsStep(tester, 12);
        expect(opened, isEmpty);
        await _close(tester, owner);
      }
    },
  );

  testWidgets(
    'normal phone height multi-agent expansion shows 2+ rows simultaneously, dismisses keyboard via TextInput.hide, hits all 4 agents, and keeps AppBar Info/settings bounds unobstructed',
    (tester) async {
      // Synthetic UI DTO double (not a production native capture claim).
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final textInputMethods = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        (MethodCall call) async {
          textInputMethods.add(call.method);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.textInput,
          null,
        );
        // Restore default testTextInput handler.
        tester.testTextInput.register();
      });

      final fixture = RoomContractFixture();
      final gateway = _MultiSessionRoomGateway(fixture);
      final members = [
        _member('ag-1', 'alpha', 'Synthetic Alpha'),
        _member('ag-2', 'beta', 'Synthetic Beta'),
        _member('ag-3', 'gamma', 'Synthetic Gamma'),
        _member('ag-4', 'delta', 'Synthetic Delta'),
      ];
      (gateway.state['room'] as Map)['name'] = 'Synthetic Group Ops';
      (gateway.state['room'] as Map)['members'] = members;
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        _activityRow(
          memberId: 'ag-1',
          status: 'running',
          taskId: 'dtask:alpha-1',
          sessionId: 'sess-alpha-1',
          sessionProfile: 'alpha',
          tool: 'terminal',
        ),
        _activityRow(
          memberId: 'ag-2',
          status: 'running',
          taskId: 'dtask:beta-1',
          sessionId: 'sess-beta-1',
          sessionProfile: 'beta',
          tool: 'search_files',
        ),
        _activityRow(
          memberId: 'ag-3',
          status: 'running',
          taskId: 'dtask:gamma-1',
          sessionId: 'sess-gamma-1',
          sessionProfile: 'gamma',
          tool: 'read_file',
        ),
        _activityRow(
          memberId: 'ag-4',
          status: 'queued',
          taskId: 'dtask:delta-1',
          sessionId: 'sess-delta-1',
          sessionProfile: 'delta',
          tool: 'patch',
        ),
      ];
      gateway.validSessions.addAll({
        'sess-alpha-1': (profile: 'alpha', title: 'Synthetic Alpha Run'),
        'sess-beta-1': (profile: 'beta', title: 'Synthetic Beta Run'),
        'sess-gamma-1': (profile: 'gamma', title: 'Synthetic Gamma Run'),
        'sess-delta-1': (profile: 'delta', title: 'Synthetic Delta Run'),
      });
      gateway.state['kanban_tasks'] = [
        _kanbanTaskRef(
          taskId: 't_blk_1',
          memberId: 'ag-1',
          executionGeneration: 1,
          sessionId: 'sess-alpha-1',
          sessionProfile: 'alpha',
        ),
      ];
      final http = _MultiCardRoomHttp(fixture)
        ..setTasks([
          {
            'id': 't_blk_1',
            'title': 'Synthetic Blocked Card',
            'status': 'blocked',
            'assignee': 'alpha',
            'session_id': null,
          },
        ]);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];
      final boundary = GlobalKey();

      await tester.pumpWidget(
        _buildRoomApp(owner, gateway, opened, boundary: boundary),
      );
      await _ready(tester);

      // Focus composer first, then expand working-agents panel and verify keyboard dismiss.
      await tester.tap(find.byKey(const Key('room-message-input')));
      await botsStep(tester, 4);
      textInputMethods.clear();

      await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
      await botsStep(tester, 6);
      expect(
        textInputMethods,
        contains('TextInput.hide'),
        reason: 'Expanding working agents must invoke TextInput.hide',
      );

      final scrollFinder = find.byKey(const Key('room-working-agents-scroll'));
      expect(scrollFinder, findsOneWidget);
      final viewport = tester.getRect(scrollFinder);

      // Normal phone height (390x844, keyboard dismissed): at least 2 agent rows
      // must be simultaneously fully visible and hittable without scrolling!
      var simultaneouslyVisible = 0;
      for (final memberId in ['ag-1', 'ag-2', 'ag-3', 'ag-4']) {
        final f = find.byKey(ValueKey('room-open-agent-$memberId'));
        final r = tester.getRect(f);
        if (r.top >= viewport.top - 0.5 &&
            r.bottom <= viewport.bottom + 0.5 &&
            f.hitTestable().evaluate().length == 1) {
          simultaneouslyVisible++;
        }
      }
      expect(
        simultaneouslyVisible,
        greaterThanOrEqualTo(2),
        reason: 'Normal phone height must show 2+ working-agent rows at once',
      );

      // Verify AppBar Info/settings buttons are unobstructed and non-overlapping.
      final infoFinder = find.byKey(const Key('room-conversation-info'));
      final settingsFinder = find.byKey(const Key('room-settings-button'));
      final barFinder = find.byKey(const Key('room-active-tasks-bar'));
      expect(infoFinder.hitTestable(), findsOneWidget);
      expect(settingsFinder.hitTestable(), findsOneWidget);
      final infoRect = tester.getRect(infoFinder);
      final settingsRect = tester.getRect(settingsFinder);
      final barRect = tester.getRect(barFinder);
      expect(infoRect.overlaps(settingsRect), isFalse);
      expect(infoRect.overlaps(barRect), isFalse);
      expect(settingsRect.overlaps(barRect), isFalse);
      expect(barRect.top, greaterThanOrEqualTo(infoRect.bottom));
      expect(barRect.top, greaterThanOrEqualTo(settingsRect.bottom));

      await _capture(tester, boundary, 'working-agents-4-normal-height');

      // Every agent must be reachable/hittable through scroll and open its exact session.
      final scrollable = find
          .descendant(of: scrollFinder, matching: find.byType(Scrollable))
          .first;
      for (final (memberId, expectedSession, expectedProfile) in [
        ('ag-1', 'sess-alpha-1', 'alpha'),
        ('ag-2', 'sess-beta-1', 'beta'),
        ('ag-3', 'sess-gamma-1', 'gamma'),
        ('ag-4', 'sess-delta-1', 'delta'),
      ]) {
        final openFinder = find.byKey(ValueKey('room-open-agent-$memberId'));
        await tester.scrollUntilVisible(
          openFinder,
          60,
          scrollable: scrollable,
        );
        await botsStep(tester, 3);
        _expectVisibleInViewport(tester, openFinder, viewport);
        opened.clear();
        await tester.tap(openFinder);
        await botsStep(tester, 12);
        expect(opened, hasLength(1));
        expect(opened.single.storedId, expectedSession);
        expect(opened.single.profile, expectedProfile);
      }

      // Also verify expanding active-tasks bar dismisses keyboard via TextInput.hide
      // and keeps Info/settings unobstructed!
      await tester.tap(find.byKey(const Key('room-message-input')));
      await botsStep(tester, 4);
      textInputMethods.clear();
      await tester.tap(find.byKey(const Key('room-active-tasks-toggle')));
      await botsStep(tester, 6);
      expect(
        textInputMethods,
        contains('TextInput.hide'),
        reason: 'Expanding active tasks bar must invoke TextInput.hide',
      );
      expect(infoFinder.hitTestable(), findsOneWidget);
      expect(settingsFinder.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(barFinder).overlaps(tester.getRect(infoFinder)),
        isFalse,
      );
      expect(
        tester.getRect(barFinder).overlaps(tester.getRect(settingsFinder)),
        isFalse,
      );

      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  test(
    'RoomKanbanReferences.parse classifies absent, attested, malformed and conflicting tuples and currentRoomKanbanTaskSession rejects member_activity generation drift',
    () {
      final parsed = RoomKanbanReferences.parse({
        'kanban_tasks': [
          {'board': 'default', 'task_id': 't_legacy'},
          {'board': 'default', 'task_id': 't_legacy'},
          {
            'board': 'default',
            'task_id': 't_ok',
            'member_id': 'm-1',
            'execution_generation': 2,
            'session_id': 'sess-ok',
            'session_profile': 'alpha',
          },
          {
            'board': 'default',
            'task_id': 't_ok',
            'member_id': 'm-1',
            'execution_generation': 2,
            'session_id': 'sess-ok',
            'session_profile': 'alpha',
          },
          {
            'board': 'default',
            'task_id': 't_malformed',
            'member_id': 'm-1',
            'session_id': 'sess-partial',
          },
          {
            'board': 'default',
            'task_id': 't_conflict',
            'member_id': 'm-1',
            'execution_generation': 1,
            'session_id': 'sess-1',
            'session_profile': 'alpha',
          },
          {
            'board': 'default',
            'task_id': 't_conflict',
            'member_id': 'm-1',
            'execution_generation': 2,
            'session_id': 'sess-2',
            'session_profile': 'alpha',
          },
        ],
      });
      expect(parsed.status, RoomKanbanReferenceStatus.ready);
      expect(parsed.cards.map((c) => c.taskId).toList(), [
        't_legacy',
        't_ok',
        't_malformed',
        't_conflict',
      ]);
      final byId = {for (final c in parsed.cards) c.taskId: c};
      expect(byId['t_legacy']!.sessionStatus, RoomKanbanSessionStatus.absent);
      expect(byId['t_legacy']!.sessionReference, isNull);
      expect(byId['t_ok']!.sessionStatus, RoomKanbanSessionStatus.attested);
      expect(byId['t_ok']!.sessionReference?.sessionId, 'sess-ok');
      expect(
        byId['t_malformed']!.sessionStatus,
        RoomKanbanSessionStatus.malformed,
      );
      expect(byId['t_malformed']!.sessionReference, isNull);
      expect(
        byId['t_conflict']!.sessionStatus,
        RoomKanbanSessionStatus.conflicting,
      );
      expect(byId['t_conflict']!.sessionReference, isNull);

      final fixture = RoomContractFixture();
      final caps = RoomCapabilities.fromJson(fixture.capabilities);
      final room = RoomSummary.fromJson({
        ...(fixture.active['room'] as Map),
        'members': [_member('m-1', 'alpha', 'Alpha')],
      });
      final contradictingDriver = RoomDriverStatus.fromJson({
        ...(fixture.active['driver_status'] as Map),
        'member_activity': [
          _activityRow(
            memberId: 'm-1',
            status: 'running',
            taskId: 't_ok',
            executionGeneration: 3,
            sessionId: 'sess-new',
            sessionProfile: 'alpha',
          ),
        ],
      });
      expect(
        currentRoomKanbanTaskSession(
          room: room,
          driver: contradictingDriver,
          capabilities: caps,
          references: parsed,
          board: 'default',
          taskId: 't_ok',
          status: 'running',
          confirmed: true,
          archived: false,
          assignee: 'alpha',
        ),
        isNull,
      );
    },
  );

  test('all 15 ARB files define room active/blocked count keys with valid placeholders', () {
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.arb'))
        .toList();
    expect(files, hasLength(15));
    for (final file in files) {
      final source = file.readAsStringSync();
      final values = jsonDecode(source) as Map<String, dynamic>;
      for (final key in ['ng_board_active', 'ng_room_tasks_blocked']) {
        expect(values[key], isA<String>(), reason: '${file.path}:$key');
        expect((values[key] as String).trim(), isNotEmpty);
        expect(
          RegExp('"$key"' r'\s*:').allMatches(source).length,
          1,
          reason: 'no duplicate key ${file.path}:$key',
        );
        expect(
          RegExp(r'\{[^}]+\}')
              .allMatches(values[key] as String)
              .map((m) => m.group(0))
              .toList(),
          ['{count}'],
          reason: 'exact placeholder ${file.path}:$key',
        );
      }
      if (file.path.endsWith('app_en.arb')) {
        expect(
          values['@ng_room_tasks_blocked']['placeholders']['count']['type'],
          'int',
        );
      }
    }
  });
}
