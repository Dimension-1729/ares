import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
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
        gateway.state['kanban_tasks'] = [
          {'board': 'default', 'task_id': 't_active_1'},
          {'board': 'default', 'task_id': 't_active_2'},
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
        final logBefore = cloneRoomJson(gateway.log);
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
      gateway.state['kanban_tasks'] = [
        for (var i = 1; i <= 5; i++) {'board': 'default', 'task_id': 't_s_$i'},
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

      // 1. Execution generation changes between tap and preflight confirm -> aborts without opening!
      {
        final gateway = _MultiSessionRoomGateway(fixture);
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
        ((gateway.state['driver_status'] as Map)['member_activity'][0]
            as Map)['execution_generation'] = 2;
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
