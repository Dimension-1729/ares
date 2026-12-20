import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/bots/bot_face_builder.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/sidebar_agents.dart';
import 'package:hermes_android/nextgen/data/sidebar_shortcuts.dart';
import 'package:hermes_android/nextgen/data/agent_activity_feed.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_responsive_capture.dart';
import 'support/settings_fixture.dart';
import 'support/room_contract_fixture.dart';
import 'support/task_allocation_fixture.dart';
import 'group_task_allocation_test.dart'
    show openAllocation, createDraft, pickAgent;
import 'package:hermes_android/nextgen/data/sidebar_room_status.dart';

SavedConnection _connection({
  String id = 'c-sidebar',
  String? profile = 'work',
  bool singleLogin = true,
}) => SavedConnection(
  id: id,
  label: 'Home',
  host: '127.0.0.1',
  port: 9,
  apiKey: 'fixture-key',
  dashboardUsername: 'fixture',
  dashboardPassword: 'fixture-password',
  desktopGatewayUrl: 'http://127.0.0.1:9',
  gatewayProfile: profile,
  singleLogin: singleLogin,
  signInMethod: 'none',
);

class _SidebarTestGateway extends NextGenGateway {
  _SidebarTestGateway(super.connection)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('/sessions')) {
              return http.Response(
                jsonEncode({
                  'sessions': [
                    {
                      'id': 'chat-1',
                      'title': 'Regular chat',
                      'source': 'cli',
                      'message_count': 2,
                      'started_at': 1750000000,
                      'last_active': 1750000000,
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'model': 'test-model'}), 200);
          }),
        ),
      );

  List<Map<String, dynamic>> activeRows = [];
  int activityReads = 0;
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (method == 'session.active_list') {
      activityReads++;
      return {'sessions': activeRows};
    }
    return super.call(method, params, timeout: timeout);
  }

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);
}

class _ConfigurableBotsGateway extends BotsReviewGateway {
  bool unsupportedRoster = false;
  bool unsupportedRooms = false;
  bool failRosterTransient = false;
  Completer<void>? rosterHold;
  List<Map<String, dynamic>>? customRooms;

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'profiles.list') {
      final hold = rosterHold;
      if (hold != null) await hold.future;
      if (unsupportedRoster) {
        calls.add(BotsReviewCall(method, params));
        return {
          'error': {'code': -32601, 'message': 'Method not found'},
        };
      }
      if (failRosterTransient) {
        calls.add(BotsReviewCall(method, params));
        return {
          'error': {'code': -32000, 'message': 'Temporary outage'},
        };
      }
    }
    if ((method == 'groups.capabilities' || method == 'groups.list') &&
        unsupportedRooms) {
      calls.add(BotsReviewCall(method, params));
      return {
        'error': {'code': -32601, 'message': 'Method not found'},
      };
    }
    if (method == 'groups.list' && customRooms != null) {
      calls.add(BotsReviewCall(method, params));
      return {
        'result': {'rooms': customRooms},
      };
    }
    return super.handle(method, params);
  }
}

RemoteWorkspaceOwner _ownerFor(
  BotsReviewGateway gateway, {
  String connectionId = 'c-sidebar',
  String? profile = 'work',
}) {
  final dashboard = DashboardClient(
    host: '127.0.0.1',
    port: 9,
    username: 'fixture',
    password: 'fixture-password',
    gatewayProfile: profile,
    httpClient: MockClient((_) async => http.Response('{}', 200)),
  );
  final socket = BotsReviewSocket(dashboard.baseUrl, gateway);
  return RemoteWorkspaceOwner(
    connectionId: connectionId,
    expectedBaseUrl: dashboard.baseUrl,
    profile: profile,
    dashboard: dashboard,
    connect: () async => socket,
    ownsSocket: (_) => true,
  );
}

NgScope _makeScope({
  required SharedPreferences prefs,
  required NextGenGateway gateway,
  required Widget child,
}) => NgScope(
  connManager: ConnectionManager(prefs),
  gateway: gateway,
  connections: [gateway.connection],
  switchTo: (_) async {},
  addGateway: () async {},
  signOut: (_) async {},
  reload: () async {},
  signInAgain: () async {},
  child: child,
);

Widget _sidebarHarness({
  required SharedPreferences prefs,
  required NextGenGateway gateway,
  required NgSessionsModel sessionsModel,
  NgSidebarAgentsModel? agentsModel,
  ValueChanged<NgDestination>? onDestination,
  Future<void> Function(BotRosterProfile bot)? onOpenAgent,
  void Function(RoomSummary room)? onOpenRoom,
  void Function(BotRosterProfile bot, BotRosterSession session)?
  onOpenAgentSession,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  bool docked = false,
  bool reduceMotion = false,
  Key? sidebarKey,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: reduceMotion,
    ),
    child: NgLocalizationScope(
      child: _makeScope(prefs: prefs, gateway: gateway, child: child!),
    ),
  ),
  home: Scaffold(
    body: NgSessionsSidebar(
      key: sidebarKey,
      model: sessionsModel,
      agentsModel: agentsModel,
      currentSessionId: null,
      onOpen: (_) {},
      onNewChat: () {},
      onDestination: onDestination ?? (_) {},
      onOpenAgent: onOpenAgent,
      onOpenRoom: onOpenRoom,
      onOpenAgentSession: onOpenAgentSession,
      docked: docked,
    ),
  ),
);

Future<void> _settle(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(loadResponsiveCaptureFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenSidebarAgentsEnabled.value = true;
    nextGenSidebarShortcuts.value = ngDefaultSidebarShortcuts;
    nextGenSidebarGroupsFirst.value = true;
    AgentActivityBoard.instance.reset();
  });

  tearDown(() {
    nextGenSidebarAgentsEnabled.value = true;
    nextGenSidebarShortcuts.value = ngDefaultSidebarShortcuts;
    nextGenSidebarGroupsFirst.value = true;
    AgentActivityBoard.instance.reset();
  });

  test(
    'sidebar order defaults safely and persists both choices at startup',
    () async {
      for (final value in [null, 'broken', 42]) {
        SharedPreferences.setMockInitialValues({
          NextGenPreferences.sidebarGroupsFirstKey: ?value,
        });
        final prefs = await SharedPreferences.getInstance();
        NextGenPreferences.load(prefs);
        expect(nextGenSidebarGroupsFirst.value, isTrue);
      }
      final prefs = await SharedPreferences.getInstance();
      await NextGenPreferences.setSidebarGroupsFirst(prefs, false);
      expect(prefs.getBool(NextGenPreferences.sidebarGroupsFirstKey), isFalse);
      nextGenSidebarGroupsFirst.value = true;
      NextGenPreferences.load(prefs);
      expect(nextGenSidebarGroupsFirst.value, isFalse);
      await NextGenPreferences.setSidebarGroupsFirst(prefs, true);
      nextGenSidebarGroupsFirst.value = false;
      NextGenPreferences.load(prefs);
      expect(nextGenSidebarGroupsFirst.value, isTrue);
    },
  );

  for (final docked in [false, true]) {
    testWidgets(
      'sidebar order swaps live without resetting rows docked=$docked',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox(),
        );
        final bots = _ConfigurableBotsGateway();
        final owner = _ownerFor(bots);
        addTearDown(owner.close);
        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);
        final capture = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: _sidebarHarness(
              prefs: prefs,
              gateway: gateway,
              sessionsModel: sessions,
              agentsModel: agents,
              docked: docked,
            ),
          ),
        );
        await _settle(tester);
        final group = find.text('Group chats');
        final header = find.byKey(const ValueKey('ng-sidebar-agents-header'));
        await captureResponsiveWidget(
          tester,
          capture,
          '${Platform.environment['DISCOVER_CAPTURE_STAGE'] ?? 'after'}-sidebar-default-docked-$docked',
        );
        expect(
          tester.getTopLeft(group).dy,
          lessThan(tester.getTopLeft(header).dy),
        );
        final roomElement = find.text('Ops Room').evaluate().single;
        final agentElement = find.text('WorkBot').evaluate().single;
        final calls = bots.calls.length;
        await NextGenPreferences.setSidebarGroupsFirst(prefs, false);
        await tester.pump();
        expect(
          tester.getTopLeft(group).dy,
          greaterThan(tester.getTopLeft(header).dy),
        );
        expect(find.text('Ops Room').evaluate().single, same(roomElement));
        expect(find.text('WorkBot').evaluate().single, same(agentElement));
        expect(
          bots.calls.length,
          calls,
          reason: 'Order is presentation-only, no gateway work',
        );
        await captureResponsiveWidget(
          tester,
          capture,
          'sidebar-agents-first-docked-$docked',
        );
        await NextGenPreferences.setSidebarGroupsFirst(prefs, true);
        await tester.pump();
        expect(
          tester.getTopLeft(group).dy,
          lessThan(tester.getTopLeft(header).dy),
        );
        expect(find.text('Ops Room').evaluate().single, same(roomElement));
        await tester.pumpWidget(const SizedBox());
        nextGenSidebarGroupsFirst.value = false;
        NextGenPreferences.load(prefs);
        expect(nextGenSidebarGroupsFirst.value, isTrue);
        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
            docked: docked,
          ),
        );
        await _settle(tester);
        expect(
          tester.getTopLeft(group).dy,
          lessThan(tester.getTopLeft(header).dy),
        );
      },
    );
  }

  testWidgets('the sidebar lists a group another profile on the server owns '
      'and opens it', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final gateway = _SidebarTestGateway(_connection());
    addTearDown(gateway.dispose);
    final scope = _makeScope(
      prefs: prefs,
      gateway: gateway,
      child: const SizedBox(),
    );
    // Hermes Desktop makes a group on the profile selected there, so the
    // launch home's own list does not hold it.
    final bots = _ConfigurableBotsGateway();
    final home = bots.roomOverride;
    bots.roomOverride = (method, params) {
      if (method == 'groups.list' && params['profile'] == 'researchbot') {
        return {
          'result': {
            'rooms': [
              {
                'room_id': 'room-desk',
                'name': 'Made in Desktop',
                'members': [
                  {'member_id': 'workbot', 'profile': 'workbot'},
                  {'member_id': 'researchbot', 'profile': 'researchbot'},
                ],
                'revision': 1,
              },
            ],
            'next_offset': null,
          },
        };
      }
      if (method == 'groups.list' && params['profile'] != null) {
        return {
          'result': {'rooms': <Object>[], 'next_offset': null},
        };
      }
      return home?.call(method, params);
    };
    final owner = _ownerFor(bots);
    addTearDown(owner.close);
    final sessions = NgSessionsModel(scope);
    addTearDown(sessions.dispose);
    final agents = NgSidebarAgentsModel(scope, owner: owner);
    addTearDown(agents.dispose);
    RoomSummary? opened;
    await tester.pumpWidget(
      _sidebarHarness(
        prefs: prefs,
        gateway: gateway,
        sessionsModel: sessions,
        agentsModel: agents,
        onOpenRoom: (room) => opened = room,
      ),
    );
    await _settle(tester);
    expect(find.text('Ops Room'), findsOneWidget);
    expect(find.text('Made in Desktop'), findsOneWidget);
    await tester.tap(find.text('Made in Desktop'));
    await _settle(tester);
    expect(opened?.roomId, 'room-desk');
  });

  testWidgets('groups-only sidebar has no orphan Agents heading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final gateway = _SidebarTestGateway(_connection());
    addTearDown(gateway.dispose);
    final scope = _makeScope(
      prefs: prefs,
      gateway: gateway,
      child: const SizedBox(),
    );
    final bots = _ConfigurableBotsGateway()..profiles.clear();
    final owner = _ownerFor(bots);
    addTearDown(owner.close);
    final sessions = NgSessionsModel(scope);
    addTearDown(sessions.dispose);
    final agents = NgSidebarAgentsModel(scope, owner: owner);
    addTearDown(agents.dispose);
    await tester.pumpWidget(
      _sidebarHarness(
        prefs: prefs,
        gateway: gateway,
        sessionsModel: sessions,
        agentsModel: agents,
      ),
    );
    await _settle(tester);
    expect(find.text('Ops Room'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ng-sidebar-agents-header')),
      findsNothing,
    );
    await NextGenPreferences.setSidebarGroupsFirst(prefs, false);
    await tester.pump();
    expect(find.text('Ops Room'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ng-sidebar-agents-header')),
      findsNothing,
    );
  });

  group('NgSessionsSidebar Agents section', () {
    testWidgets('an old task menu cannot revive across sidebar scope A-B-A', (
      tester,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      final gateway = _SidebarTestGateway(botsReviewConnection);
      final gatewayB = _SidebarTestGateway(_connection(id: 'c-other'));
      final scope = _makeScope(
        prefs: prefs,
        gateway: gateway,
        child: const SizedBox(),
      );
      final scopeB = _makeScope(
        prefs: prefs,
        gateway: gatewayB,
        child: const SizedBox(),
      );
      final fixture = RoomContractFixture();
      final transport = TaskAllocationHttp(fixture);
      final owner = roomContractOwner(
        TaskAllocationGateway(fixture),
        transport,
      );
      final ownerB = _ownerFor(
        _ConfigurableBotsGateway(),
        connectionId: 'c-other',
      );
      final sessions = NgSessionsModel(scope);
      final agents = NgSidebarAgentsModel(scope, owner: owner);
      await tester.pumpWidget(
        _sidebarHarness(
          prefs: prefs,
          gateway: gateway,
          sessionsModel: sessions,
          agentsModel: agents,
        ),
      );
      await botsShown(tester, find.byKey(const Key('group-task-actions')));
      await tester.tap(find.byKey(const Key('group-task-actions')));
      await botsStep(tester, 3);
      final epoch = agents.bindingEpoch;
      agents.updateScope(scopeB, owner: ownerB);
      agents.updateScope(scope, owner: owner);
      expect(agents.bindingEpoch, greaterThan(epoch));
      await tester.tap(find.text('Create task').last);
      await botsStep(tester, 8);
      expect(find.byKey(const Key('group-task-dialog')), findsNothing);
      expect(transport.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
      agents.dispose();
      sessions.dispose();
      owner.close();
      ownerB.close();
      gateway.dispose();
      gatewayB.dispose();
    });
    testWidgets(
      'sidebar task creation and assignment use its real scoped roster',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(botsReviewConnection);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox(),
        );
        final fixture = RoomContractFixture();
        final bots = TaskAllocationGateway(fixture);
        final transport = TaskAllocationHttp(fixture);
        final owner = roomContractOwner(bots, transport);
        final sessions = NgSessionsModel(scope);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await openAllocation(tester);
        await createDraft(tester);
        expect(transport.writes, isEmpty);
        await tester.tap(find.byKey(const Key('group-task-submit')));
        await botsStep(tester, 8);
        expect(transport.writes, hasLength(1));
        expect(
          jsonDecode(transport.writes.single.body),
          containsPair('assignee', 'workbot'),
        );
        await tester.tap(find.text('Close'));
        await botsStep(tester, 3);
        await openAllocation(tester, assign: true);
        await tester.tap(
          find.byKey(ValueKey('group-task-card-${fixture.boardName}')),
        );
        await botsStep(tester, 3);
        await tester.tap(find.textContaining(fixture.taskId).last);
        await botsStep(tester, 3);
        await pickAgent(tester, 'researchbot');
        await tester.tap(find.byKey(const Key('group-task-submit')));
        await botsStep(tester, 8);
        expect(transport.writes, hasLength(2));
        expect(jsonDecode(transport.writes.last.body), {
          'profile': 'researchbot',
          'reclaim_first': true,
        });
        await tester.pumpWidget(const SizedBox());
        agents.dispose();
        sessions.dispose();
        owner.close();
        gateway.dispose();
      },
    );
    testWidgets(
      'group folds reload independently across retained A-B-A owners',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('nextgen.sidebar.groups_collapsed.c-sidebar', true);
        final gatewayA = _SidebarTestGateway(_connection());
        final gatewayB = _SidebarTestGateway(_connection(id: 'c-other'));
        final ownerA = _ownerFor(_ConfigurableBotsGateway());
        final ownerB = _ownerFor(
          _ConfigurableBotsGateway(),
          connectionId: 'c-other',
        );
        final scopeA = _makeScope(
          prefs: prefs,
          gateway: gatewayA,
          child: const SizedBox(),
        );
        final scopeB = _makeScope(
          prefs: prefs,
          gateway: gatewayB,
          child: const SizedBox(),
        );
        final sessions = NgSessionsModel(scopeA);
        final agents = NgSidebarAgentsModel(scopeA, owner: ownerA);
        for (final (scope, gateway, owner, collapsed) in [
          (scopeA, gatewayA, ownerA, true),
          (scopeB, gatewayB, ownerB, false),
          (scopeA, gatewayA, ownerA, true),
        ]) {
          sessions.scope = scope;
          agents.updateScope(scope, owner: owner);
          await tester.pumpWidget(
            _sidebarHarness(
              prefs: prefs,
              gateway: gateway,
              sessionsModel: sessions,
              agentsModel: agents,
            ),
          );
          await _settle(tester, 12);
          expect(
            find.byKey(const ValueKey('ng-sidebar-groups-header')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('ng-sidebar-room-room-ops')),
            collapsed ? findsNothing : findsOneWidget,
          );
          expect(find.text('WorkBot'), findsWidgets);
        }
        await tester.pumpWidget(const SizedBox());
        agents.dispose();
        sessions.dispose();
        ownerA.close();
        ownerB.close();
        gatewayA.dispose();
        gatewayB.dispose();
      },
    );

    testWidgets(
      'owner-scoped live feed colours agent/session and room separately',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection())
          ..activeRows = [
            {
              'id': 'sess-canonical-workbot',
              'session_key': 'runtime-work',
              'status': 'working',
            },
          ];
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox(),
        );
        final bots = _ConfigurableBotsGateway();
        final owner = _ownerFor(bots);
        final sessions = NgSessionsModel(scope);
        var clock = DateTime.utc(2030);
        final agents = NgSidebarAgentsModel(
          scope,
          owner: owner,
          clock: () => clock,
        );
        final feed = NgAgentActivityFeed.forGateway(gateway);
        // Two consumers still share one active_list flight/timer.
        feed.retain();
        final capture = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: _sidebarHarness(
              prefs: prefs,
              gateway: gateway,
              sessionsModel: sessions,
              agentsModel: agents,
            ),
          ),
        );
        await _settle(tester, 12);
        expect(gateway.activityReads, 1);
        final row = find.byKey(const ValueKey('ng-sidebar-agent-workbot'));
        expect(
          find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('agent-halo-working')),
          ),
          findsOneWidget,
        );
        final halo = tester.widget<DecoratedBox>(
          find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('agent-halo-working')),
          ),
        );
        final colors = NgColors.of(tester.element(row));
        expect(
          ((halo.decoration as BoxDecoration).border! as Border).top.color,
          colors.success.withValues(alpha: .9),
        );
        // A globally busy bot does not make an unrelated room busy.
        final room = find.byKey(const ValueKey('ng-sidebar-room-room-ops'));
        expect(
          find.descendant(
            of: room,
            matching: find.byKey(const ValueKey('agent-halo-working')),
          ),
          findsNothing,
        );
        bots.roomOverride = (method, params) => method == 'groups.state'
            ? {
                'result': {
                  'room': bots.rooms[params['room_id']],
                  'driver_status': {
                    'running': true,
                    'working': true,
                    'member_activity': [
                      {
                        'member_id': 'workbot',
                        'status': 'running',
                        'tool': 'terminal',
                      },
                    ],
                  },
                },
              }
            : null;
        await feed.refresh();
        await _settle(tester, 12);
        expect(
          find.descendant(
            of: room,
            matching: find.byKey(const ValueKey('agent-halo-working')),
          ),
          findsOneWidget,
        );
        final captureDirectory =
            Platform.environment['ARES_GROUP_SIDEBAR_CAPTURE_DIR'];
        if (captureDirectory != null) {
          final bytes = await captureResponsiveWidget(
            tester,
            capture,
            'group-working-sidebar',
          );
          await tester.runAsync(() async {
            await Directory(captureDirectory).create(recursive: true);
            await File(
              '$captureDirectory/sidebar-working.png',
            ).writeAsBytes(bytes);
          });
        }
        // A capability-advertised committed terminal observation wins over
        // contradictory legacy flags. Quiet/failed/missing reads never turn green.
        final native = RoomContractFixture();
        var state = native.settled;
        var failRoomRead = false;
        bots.roomOverride = (method, params) {
          if (method == 'groups.capabilities') {
            return {'result': native.capabilities};
          }
          if (method != 'groups.state') return null;
          if (failRoomRead) throw StateError('room unavailable');
          return {
            'result': {...state, 'room': bots.rooms[params['room_id']]},
          };
        };
        await feed.refresh();
        await _settle(tester, 12);
        expect(agents.roomPhase('room-ops'), SidebarRoomPhase.finished);
        final material = tester.widget<Material>(
          find.ancestor(of: room, matching: find.byType(Material)).first,
        );
        expect(material.color, colors.success.withValues(alpha: .12));
        final status = find.byKey(
          const ValueKey('ng-sidebar-room-status-room-ops'),
        );
        expect(tester.widget<Text>(status).data, ngL.ng_loop_finished);
        if (captureDirectory != null) {
          final bytes = await captureResponsiveWidget(
            tester,
            capture,
            'group-finished-sidebar',
          );
          await tester.runAsync(
            () => File(
              '$captureDirectory/sidebar-finished.png',
            ).writeAsBytes(bytes),
          );
        }
        clock = clock.add(const Duration(seconds: 9));
        expect(agents.roomPhase('room-ops'), SidebarRoomPhase.unknown);
        state = native.active;
        await feed.refresh();
        await _settle(tester, 12);
        expect(agents.roomPhase('room-ops'), SidebarRoomPhase.working);
        expect(
          tester
              .widget<Material>(
                find.ancestor(of: room, matching: find.byType(Material)).first,
              )
              .color,
          colors.accent.withValues(alpha: .12),
        );
        failRoomRead = true;
        await feed.refresh();
        await _settle(tester, 12);
        expect(agents.roomPhase('room-ops'), SidebarRoomPhase.unknown);
        failRoomRead = false;
        await feed.refresh();
        await _settle(tester, 12);
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-groups-toggle')),
        );
        await _settle(tester);
        final hiddenReads = bots.calls
            .where((call) => call.method == 'groups.state')
            .length;
        await feed.refresh();
        await _settle(tester);
        expect(
          bots.calls.where((call) => call.method == 'groups.state').length,
          hiddenReads,
        );
        expect(agents.roomPhase('room-ops'), SidebarRoomPhase.unknown);

        gateway.activeRows = [
          {'id': 'sess-canonical-workbot', 'status': 'waiting'},
        ];
        await feed.refresh();
        await _settle(tester);
        expect(
          find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('agent-halo-waiting')),
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
            reduceMotion: true,
          ),
        );
        await _settle(tester);
        final waitingHalo = find
            .descendant(of: row, matching: find.byType(AgentActivityHalo))
            .first;
        expect(
          find.descendant(
            of: waitingHalo,
            matching: find.byType(AnimatedBuilder),
          ),
          findsNothing,
        );
        gateway.activeRows = [];
        await feed.refresh();
        feed.board.reportTurn('workbot', failed: true);
        await _settle(tester);
        expect(
          find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('agent-halo-error')),
          ),
          findsOneWidget,
        );
        final lease = ConnectionMutationBarrier.begin([gateway.connection.id]);
        await _settle(tester);
        expect(
          find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('agent-halo-error')),
          ),
          findsNothing,
        );
        expect(agents.activityKnown, isFalse);
        lease.release();
        await tester.pumpWidget(const SizedBox());
        feed.release();
        final reads = gateway.activityReads;
        await tester.pump(const Duration(seconds: 10));
        expect(gateway.activityReads, reads);
        agents.dispose();
        sessions.dispose();
        owner.close();
        gateway.dispose();
      },
    );

    testWidgets(
      'visible by default with agents, group chats and capped agent sessions',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        // Give workbot 6 sessions so the cap of 5 + "Show all" is exercised.
        botsApi.profiles[0]['sessions'] = [
          for (var i = 1; i <= 6; i++)
            {
              'id': 'agent-sess-$i',
              'title': 'Agent Session $i',
              'last_active': 1750000000 + i * 60,
            },
        ];
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester);

        // Agents and group chats appear; each agent's sessions sit under it,
        // not in a section of their own.
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-header')),
          findsOneWidget,
        );
        expect(find.text('WorkBot'), findsOneWidget);
        expect(find.text('ResearchBot'), findsOneWidget);
        expect(find.text('Group chats'), findsOneWidget);
        expect(find.text('Ops Room'), findsOneWidget);
        expect(find.text('Agent sessions'), findsNothing);
        expect(
          tester.getTopLeft(find.text('Group chats')).dy,
          lessThan(
            tester
                .getTopLeft(
                  find.byKey(const ValueKey('ng-sidebar-agents-header')),
                )
                .dy,
          ),
        );
        final workBotY = tester.getTopLeft(find.text('WorkBot')).dy;
        final researchBotY = tester.getTopLeft(find.text('ResearchBot')).dy;
        final sessionY = tester.getTopLeft(find.text('Agent Session 6')).dy;
        expect(sessionY, greaterThan(workBotY));
        expect(sessionY, lessThan(researchBotY));

        // Most recent 5 sessions are shown; the oldest is behind "Show all".
        expect(find.text('Agent Session 6'), findsOneWidget);
        expect(find.text('Agent Session 2'), findsOneWidget);
        expect(find.text('Agent Session 1'), findsNothing);
        final showAll = find.byKey(
          const ValueKey('ng-sidebar-agents-show-all-workbot'),
        );
        expect(showAll, findsOneWidget);

        // Expanding in place reveals the remaining sessions.
        await tester.ensureVisible(showAll);
        await tester.tap(showAll);
        await _settle(tester);
        expect(find.text('Agent Session 1'), findsOneWidget);
        expect(find.text('Show fewer'), findsOneWidget);

        // One agent folds on its own: its sessions go, the agent, the other
        // agents and the group chats stay, and the fold is remembered.
        final fold = find.byKey(
          const ValueKey('ng-sidebar-agent-fold-workbot'),
        );
        expect(fold, findsOneWidget);
        expect(
          find.byKey(const ValueKey('ng-sidebar-agent-fold-researchbot')),
          findsNothing,
          reason: 'an agent with no sessions has nothing to fold',
        );
        await tester.ensureVisible(fold);
        await tester.tap(fold);
        await _settle(tester);
        expect(find.text('Agent Session 6'), findsNothing);
        expect(find.text('Show fewer'), findsNothing);
        expect(find.text('WorkBot'), findsOneWidget);
        expect(find.text('ResearchBot'), findsOneWidget);
        expect(find.text('Ops Room'), findsOneWidget);
        expect(
          prefs.getStringList(
            '${NextGenPreferences.sidebarCollapsedAgentsKeyPrefix}c-sidebar',
          ),
          ['workbot'],
        );
        await tester.tap(fold);
        await _settle(tester);
        expect(find.text('Agent Session 6'), findsOneWidget);
      },
    );

    testWidgets(
      'chevron collapses/expands and persists across a rebuilt sidebar',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            sidebarKey: const ValueKey('sidebar-v1'),
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester);

        // Both header targets meet >= 40 px minimum touch target.
        final toggleSize = tester.getSize(
          find.byKey(const ValueKey('ng-sidebar-agents-toggle')),
        );
        final headerLinkSize = tester.getSize(
          find.byKey(const ValueKey('ng-sidebar-agents-header-link')),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(40));
        expect(toggleSize.height, greaterThanOrEqualTo(40));
        expect(headerLinkSize.width, greaterThanOrEqualTo(40));
        expect(headerLinkSize.height, greaterThanOrEqualTo(40));

        expect(find.text('WorkBot'), findsWidgets);
        expect(
          find.byKey(const ValueKey('ng-sidebar-groups-toggle')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-groups-toggle')),
        );
        await _settle(tester);
        expect(
          find.byKey(const ValueKey('ng-sidebar-groups-section')),
          findsOneWidget,
        );
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          prefs.getBool('nextgen.sidebar.groups_collapsed.c-sidebar'),
          isTrue,
        );

        // Tap chevron to collapse.
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-agents-toggle')),
        );
        await _settle(tester);
        expect(find.text('WorkBot'), findsNothing);
        expect(
          prefs.getBool(NextGenPreferences.sidebarAgentsCollapsedKey),
          isTrue,
        );

        // Rebuild a fresh sidebar instance: collapsed state persists.
        await tester.pumpWidget(
          _sidebarHarness(
            sidebarKey: const ValueKey('sidebar-v2'),
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester);
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-header')),
          findsOneWidget,
        );
        expect(find.text('WorkBot'), findsNothing);

        // Tap chevron again to expand.
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-agents-toggle')),
        );
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          prefs.getBool(NextGenPreferences.sidebarAgentsCollapsedKey),
          isFalse,
        );
      },
    );

    testWidgets(
      'a look broadcast reloads fold state into the mounted sidebar',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        botsApi.profiles[0]['last_session'] = {
          'id': 'sess-last-workbot',
          'title': 'Last coding session',
          'last_active': 1750000100,
        };
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          find.byKey(const ValueKey('ng-sidebar-room-room-ops')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey(
              'ng-sidebar-agent-session-workbot-sess-last-workbot',
            ),
          ),
          findsOneWidget,
        );

        // What a settings import leaves behind: the prefs rewritten on
        // disk, then the look broadcast that tells mounted widgets to
        // re-read what they copied into state at init.
        await prefs.setBool(NextGenPreferences.sidebarAgentsCollapsedKey, true);
        await prefs.setBool('nextgen.sidebar.groups_collapsed.c-sidebar', true);
        await prefs.setStringList(
          '${NextGenPreferences.sidebarCollapsedAgentsKeyPrefix}c-sidebar',
          ['workbot'],
        );
        NextGenLook.instance.notifyRestyled();
        await _settle(tester);

        expect(find.text('WorkBot'), findsNothing);
        expect(
          find.byKey(const ValueKey('ng-sidebar-room-room-ops')),
          findsNothing,
        );

        // Expanding the Agents section again shows the imported per-agent
        // fold: workbot's sessions stay hidden until unfolded.
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-agents-toggle')),
        );
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          find.byKey(
            const ValueKey(
              'ng-sidebar-agent-session-workbot-sess-last-workbot',
            ),
          ),
          findsNothing,
        );

        // The un-collapse direction: an import that clears the folds must
        // also land live, without a drawer reopen.
        await prefs.setBool(
          NextGenPreferences.sidebarAgentsCollapsedKey,
          false,
        );
        await prefs.setBool(
          'nextgen.sidebar.groups_collapsed.c-sidebar',
          false,
        );
        await prefs.setStringList(
          '${NextGenPreferences.sidebarCollapsedAgentsKeyPrefix}c-sidebar',
          [],
        );
        NextGenLook.instance.notifyRestyled();
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          find.byKey(const ValueKey('ng-sidebar-room-room-ops')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey(
              'ng-sidebar-agent-session-workbot-sess-last-workbot',
            ),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'tapping Agents header label opens NgDestination.agents and Discover grid tile opens NgDestination.discover',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);
        final destinations = <NgDestination>[];

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
            onDestination: destinations.add,
          ),
        );
        await _settle(tester);

        // Tap the section header label -> NgDestination.agents (does not collapse).
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-agents-header-link')),
        );
        await _settle(tester);
        expect(destinations, [NgDestination.agents]);
        expect(find.text('WorkBot'), findsWidgets);

        // Restored Discover grid tile navigates to NgDestination.discover.
        await tester.tap(find.byIcon(Icons.explore_outlined));
        await _settle(tester);
        expect(destinations, [NgDestination.agents, NgDestination.discover]);
      },
    );

    testWidgets(
      'sidebar shortcuts: long-press picks, swaps, persists and resets; More and Settings stay',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final destinations = <NgDestination>[];

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            onDestination: destinations.add,
          ),
        );
        await _settle(tester);

        String tileLabel(int slot) => tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(ValueKey('ng-sidebar-shortcut-$slot')),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(
          [for (var i = 0; i < 4; i++) tileLabel(i)],
          ['Scheduled', 'Insights', 'Capabilities', 'Discover'],
        );

        // Replace Discover with Kanban.
        await tester.longPress(
          find.byKey(const ValueKey('ng-sidebar-shortcut-3')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ng-sidebar-shortcut-picker')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-shortcut-choice-kanban')),
        );
        await tester.pumpAndSettle();
        expect(tileLabel(3), 'Kanban');
        expect(prefs.getStringList(ngSidebarShortcutsKey), [
          'scheduled',
          'insights',
          'capabilities',
          'kanban',
        ]);
        await tester.tap(find.byKey(const ValueKey('ng-sidebar-shortcut-3')));
        await _settle(tester);
        expect(destinations, [NgDestination.kanban]);

        // Choosing Kanban for the first tile swaps it with the last.
        await tester.longPress(
          find.byKey(const ValueKey('ng-sidebar-shortcut-0')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-shortcut-choice-kanban')),
        );
        await tester.pumpAndSettle();
        expect(tileLabel(0), 'Kanban');
        expect(tileLabel(3), 'Scheduled');

        // Agents can be chosen too, and opens Agents.
        await tester.longPress(
          find.byKey(const ValueKey('ng-sidebar-shortcut-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-shortcut-choice-agents')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('ng-sidebar-shortcut-1')));
        await _settle(tester);
        expect(destinations, [NgDestination.kanban, NgDestination.agents]);

        // More and Settings are fixed: not shortcut tiles, no picker.
        expect(
          find.byKey(const ValueKey('ng-sidebar-shortcut-4')),
          findsNothing,
        );
        await tester.longPress(find.text('More'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ng-sidebar-shortcut-picker')),
          findsNothing,
        );
        await tester.longPress(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ng-sidebar-shortcut-picker')),
          findsNothing,
        );

        // The choice survives a restart.
        nextGenSidebarShortcuts.value = ngDefaultSidebarShortcuts;
        NextGenPreferences.load(prefs);
        expect(nextGenSidebarShortcuts.value, [
          NgSidebarShortcut.kanban,
          NgSidebarShortcut.agents,
          NgSidebarShortcut.capabilities,
          NgSidebarShortcut.scheduled,
        ]);

        // Reset restores the defaults and clears the stored list.
        await tester.longPress(
          find.byKey(const ValueKey('ng-sidebar-shortcut-2')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-shortcut-reset')),
        );
        await tester.pumpAndSettle();
        expect(
          [for (var i = 0; i < 4; i++) tileLabel(i)],
          ['Scheduled', 'Insights', 'Capabilities', 'Discover'],
        );
        expect(prefs.containsKey(ngSidebarShortcutsKey), isFalse);
      },
    );

    testWidgets(
      'tapping an agent, group chat, or agent session invokes the right open path',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        botsApi.profiles[0]['last_session'] = {
          'id': 'sess-last-workbot',
          'title': 'Last coding session',
          'last_active': 1750000100,
        };
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        BotRosterProfile? openedAgent;
        RoomSummary? openedRoom;
        (BotRosterProfile, BotRosterSession)? openedSession;

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
            onOpenAgent: (bot) async => openedAgent = bot,
            onOpenRoom: (room) => openedRoom = room,
            onOpenAgentSession: (bot, session) =>
                openedSession = (bot, session),
          ),
        );
        await _settle(tester);

        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-agent-workbot')),
        );
        await _settle(tester);
        expect(openedAgent?.name, 'workbot');

        await tester.tap(
          find.byKey(const ValueKey('ng-sidebar-room-room-ops')),
        );
        await _settle(tester);
        expect(openedRoom?.roomId, 'room-ops');

        await tester.tap(
          find.byKey(
            const ValueKey(
              'ng-sidebar-agent-session-workbot-sess-last-workbot',
            ),
          ),
        );
        await _settle(tester);
        expect(openedSession?.$1.name, 'workbot');
        expect(openedSession?.$2.id, 'sess-last-workbot');
      },
    );

    testWidgets(
      'shared open helpers reuse canonical Bot Chat resolution, profile-scoped session, and BotRoomScreen',
      (tester) async {
        final botsApi = _ConfigurableBotsGateway();
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);
        final conn = _connection();

        final openedPages = <BotChatPage>[];
        late BuildContext ctx;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            builder: (context, child) => NgLocalizationScope(child: child!),
            home: Builder(
              builder: (context) {
                ctx = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        final pane = owner.pane();
        addTearDown(pane.close);
        final target = await pane.bind(owner.route());
        final roster = await target.botRoster(includeSessions: true);
        final bot = roster.profiles.first;

        // Canonical chat resolves existing Bot Chat without minting a second one.
        await openBotCanonicalChat(
          context: ctx,
          resolveTarget: () async => target,
          stillCurrent: (t) => identical(t, target) && t.isCurrent,
          connection: conn,
          bot: bot,
          subtitle: 'claude-sonnet',
          faceAt: (size) => buildBotFace(bot, size),
          openPage: (_, page) async => openedPages.add(page),
        );
        expect(openedPages.length, 1);
        expect(openedPages.first.profile, 'workbot');
        expect(openedPages.first.storedId, 'sess-canonical-workbot');
        expect(openedPages.first.title, botCanonicalChatTitle);
        expect(openedPages.first.chatConnection.gatewayProfile, 'workbot');
        expect(botsApi.named('session.create'), isEmpty);

        // Agent session opens BotChatPage with the agent's gatewayProfile.
        const customSession = BotRosterSession(
          id: 'sess-custom-42',
          title: 'Deploy checklist',
          lastActive: 1750000200,
        );
        await openBotSession(
          context: ctx,
          connection: conn,
          bot: bot,
          session: customSession,
          subtitle: 'claude-sonnet',
          faceAt: (size) => buildBotFace(bot, size),
          openPage: (_, page) async => openedPages.add(page),
        );
        expect(openedPages.length, 2);
        expect(openedPages.last.profile, 'workbot');
        expect(openedPages.last.storedId, 'sess-custom-42');
        expect(openedPages.last.title, 'Deploy checklist');
        expect(openedPages.last.chatConnection.gatewayProfile, 'workbot');

        // Room opens BotRoomScreen.
        final rooms = await target.roomList();
        unawaited(
          openBotRoom(
            context: ctx,
            owner: owner,
            route: owner.route(),
            connection: conn,
            room: rooms.first,
          ),
        );
        await _settle(tester);
        expect(find.byType(BotRoomScreen), findsOneWidget);
      },
    );

    testWidgets(
      'setting off hides section and makes zero roster/rooms requests; toggling on shows it live',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          NextGenPreferences.sidebarAgentsKey: false,
        });
        final prefs = await SharedPreferences.getInstance();
        NextGenPreferences.load(prefs);
        expect(nextGenSidebarAgentsEnabled.value, isFalse);

        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );
        final botsApi = _ConfigurableBotsGateway();
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester);

        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-header')),
          findsNothing,
        );
        expect(botsApi.named('profiles.list'), isEmpty);
        expect(botsApi.named('groups.capabilities'), isEmpty);
        expect(botsApi.named('groups.list'), isEmpty);

        // Toggling the preference notifier on shows and loads without restart.
        await NextGenPreferences.setShowSidebarAgents(prefs, true);
        await _settle(tester);

        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-header')),
          findsOneWidget,
        );
        expect(find.text('WorkBot'), findsWidgets);
        expect(botsApi.named('profiles.list'), isNotEmpty);
      },
    );

    testWidgets('hidden while a search query or a non-All filter is active', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final prefs = await SharedPreferences.getInstance();
      final gateway = _SidebarTestGateway(_connection());
      addTearDown(gateway.dispose);
      final scope = _makeScope(
        prefs: prefs,
        gateway: gateway,
        child: const SizedBox.shrink(),
      );
      final botsApi = _ConfigurableBotsGateway();
      final owner = _ownerFor(botsApi);
      addTearDown(owner.close);

      final sessions = NgSessionsModel(scope);
      addTearDown(sessions.dispose);
      final agents = NgSidebarAgentsModel(scope, owner: owner);
      addTearDown(agents.dispose);

      await tester.pumpWidget(
        _sidebarHarness(
          prefs: prefs,
          gateway: gateway,
          sessionsModel: sessions,
          agentsModel: agents,
        ),
      );
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('ng-sidebar-agents-header')),
        findsOneWidget,
      );

      // Non-All filter hides the section.
      await tester.tap(find.text('Running'));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('ng-sidebar-agents-header')),
        findsNothing,
      );

      // Returning to All restores it.
      await tester.tap(find.text('All'));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('ng-sidebar-agents-header')),
        findsOneWidget,
      );

      // Entering a search query hides it.
      await tester.enterText(
        find.byKey(const Key('ng-session-search')),
        'hello',
      );
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('ng-sidebar-agents-header')),
        findsNothing,
      );

      // Clearing search restores it.
      await tester.tap(find.byKey(const Key('ng-clear-search')));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('ng-sidebar-agents-header')),
        findsOneWidget,
      );
    });

    testWidgets(
      'unsupported gateway hides section; unsupported rooms shows an explicit explanation',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );

        // 1) Unsupported roster (-32601) -> whole section hidden.
        final unsupportedApi = _ConfigurableBotsGateway()
          ..unsupportedRoster = true;
        final owner1 = _ownerFor(unsupportedApi);
        addTearDown(owner1.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents1 = NgSidebarAgentsModel(scope, owner: owner1);
        addTearDown(agents1.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents1,
          ),
        );
        await _settle(tester);
        expect(agents1.unsupported, isTrue);
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-header')),
          findsNothing,
        );

        // 2) Unsupported rooms (-32601) -> agents stay, group chats omitted silently.
        final noRoomsApi = _ConfigurableBotsGateway()..unsupportedRooms = true;
        final owner2 = _ownerFor(noRoomsApi);
        addTearDown(owner2.close);
        final agents2 = NgSidebarAgentsModel(scope, owner: owner2);
        addTearDown(agents2.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            sidebarKey: const ValueKey('sidebar-no-rooms'),
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents2,
          ),
        );
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(find.text('Group chats'), findsOneWidget);
        expect(
          find.text('This gateway does not support group chats.'),
          findsOneWidget,
        );
        expect(find.text('Ops Room'), findsNothing);
      },
    );

    testWidgets(
      'first load shows loading row (not empty); transient failure keeps rows and offers retry',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final gateway = _SidebarTestGateway(_connection());
        addTearDown(gateway.dispose);
        final scope = _makeScope(
          prefs: prefs,
          gateway: gateway,
          child: const SizedBox.shrink(),
        );

        final hold = Completer<void>();
        final botsApi = _ConfigurableBotsGateway()..rosterHold = hold;
        final owner = _ownerFor(botsApi);
        addTearDown(owner.close);

        final sessions = NgSessionsModel(scope);
        addTearDown(sessions.dispose);
        final agents = NgSidebarAgentsModel(scope, owner: owner);
        addTearDown(agents.dispose);

        await tester.pumpWidget(
          _sidebarHarness(
            prefs: prefs,
            gateway: gateway,
            sessionsModel: sessions,
            agentsModel: agents,
          ),
        );
        await _settle(tester, 2);

        // First load in flight: thin loading row shown, never "No agents yet".
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-loading')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-empty')),
          findsNothing,
        );

        // Overlapping refresh coalesces onto the single flight.
        unawaited(agents.refresh());
        hold.complete();
        botsApi.rosterHold = null;
        await _settle(tester);
        expect(botsApi.named('profiles.list').length, 1);
        expect(find.text('WorkBot'), findsWidgets);

        // Subsequent transient failure keeps last good rows and shows Retry.
        botsApi.failRosterTransient = true;
        await agents.refresh();
        await _settle(tester);
        expect(find.text('WorkBot'), findsWidgets);
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-retry')),
          findsOneWidget,
        );

        // Tapping Retry recovers and clears the error.
        botsApi.failRosterTransient = false;
        await tester.tap(find.byKey(const ValueKey('ng-sidebar-agents-retry')));
        await _settle(tester);
        expect(
          find.byKey(const ValueKey('ng-sidebar-agents-retry')),
          findsNothing,
        );
        expect(find.text('WorkBot'), findsWidgets);
      },
    );

    test(
      'stale reply after connection/profile change (A -> B -> A) is ignored',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final connA = _connection(id: 'conn-a', profile: 'alpha');
        final connB = _connection(id: 'conn-b', profile: 'beta');
        final gwA = _SidebarTestGateway(connA);
        final gwB = _SidebarTestGateway(connB);
        addTearDown(gwA.dispose);
        addTearDown(gwB.dispose);

        final scopeA = _makeScope(
          prefs: prefs,
          gateway: gwA,
          child: const SizedBox.shrink(),
        );
        final scopeB = _makeScope(
          prefs: prefs,
          gateway: gwB,
          child: const SizedBox.shrink(),
        );

        final holdA1 = Completer<void>();
        final apiA1 = _ConfigurableBotsGateway()..rosterHold = holdA1;
        apiA1.profiles
          ..clear()
          ..add({
            'name': 'stale-bot',
            'path': '/stale',
            'display_name': 'StaleBot',
          });
        final apiB = _ConfigurableBotsGateway();
        apiB.profiles
          ..clear()
          ..add({'name': 'beta-bot', 'path': '/b', 'display_name': 'BetaBot'});
        final apiA2 = _ConfigurableBotsGateway();
        apiA2.profiles
          ..clear()
          ..add({
            'name': 'fresh-bot',
            'path': '/fresh',
            'display_name': 'FreshBot',
          });

        final ownerA1 = _ownerFor(
          apiA1,
          connectionId: 'conn-a',
          profile: 'alpha',
        );
        final ownerB = _ownerFor(apiB, connectionId: 'conn-b', profile: 'beta');
        final ownerA2 = _ownerFor(
          apiA2,
          connectionId: 'conn-a',
          profile: 'alpha',
        );
        addTearDown(ownerA1.close);
        addTearDown(ownerB.close);
        addTearDown(ownerA2.close);

        final model = NgSidebarAgentsModel(scopeA, owner: ownerA1);
        addTearDown(model.dispose);
        model.setSidebarOpen(true);

        // Start flight on A1 and hold it.
        final flightA1 = model.refresh();
        await Future<void>.delayed(Duration.zero);

        // Switch to B, then back to A (new owner/generation).
        model.updateScope(scopeB, owner: ownerB);
        await model.refresh();
        expect(model.agents.map((b) => b.name), ['beta-bot']);

        model.updateScope(scopeA, owner: ownerA2);
        await model.refresh();
        expect(model.agents.map((b) => b.name), ['fresh-bot']);

        // Release the stale A1 reply: it must NOT overwrite FreshBot.
        holdA1.complete();
        await flightA1;
        expect(model.agents.map((b) => b.name), ['fresh-bot']);
      },
    );

    testWidgets(
      'renders without overflow at 320 px wide with text scale 2.0 and in Arabic (RTL)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.exceptionAsString();
          if (text.contains('overflowed')) {
            overflows.add(details.toString());
          } else {
            previous?.call(details);
          }
        };

        late TextDirection headerDirection;
        try {
          final prefs = await SharedPreferences.getInstance();
          final gateway = _SidebarTestGateway(_connection());
          addTearDown(gateway.dispose);
          final scope = _makeScope(
            prefs: prefs,
            gateway: gateway,
            child: const SizedBox.shrink(),
          );
          final botsApi = _ConfigurableBotsGateway();
          botsApi.profiles[0]['display_name'] =
              'Very Long Agent Display Name That Must Ellipsize Cleanly';
          botsApi.profiles[0]['sessions'] = [
            for (var i = 1; i <= 6; i++)
              {
                'id': 's-$i',
                'title':
                    'Very long session title number $i for narrow viewports',
                'last_active': 1750000000 + i * 10,
              },
          ];
          final owner = _ownerFor(botsApi);
          addTearDown(owner.close);

          AgentActivityBoard.instance.reportChat(
            'workbot',
            running: true,
            waiting: false,
            failed: false,
          );

          final sessions = NgSessionsModel(scope);
          addTearDown(sessions.dispose);
          final agents = NgSidebarAgentsModel(scope, owner: owner);
          addTearDown(agents.dispose);

          await tester.pumpWidget(
            _sidebarHarness(
              prefs: prefs,
              gateway: gateway,
              sessionsModel: sessions,
              agentsModel: agents,
              locale: const Locale('ar'),
              textScale: 2.0,
            ),
          );
          await _settle(tester);

          await NextGenPreferences.setSidebarGroupsFirst(prefs, false);
          await tester.pump();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ng-sidebar-groups-section')),
            200,
            scrollable: find
                .byWidgetPredicate(
                  (widget) =>
                      widget is Scrollable &&
                      widget.axisDirection == AxisDirection.down,
                )
                .first,
          );
          expect(
            tester
                .getTopLeft(
                  find.byKey(const ValueKey('ng-sidebar-groups-section')),
                )
                .dy,
            greaterThan(
              tester
                  .getTopLeft(
                    find.byKey(const ValueKey('ng-sidebar-agent-section')),
                  )
                  .dy,
            ),
          );
          headerDirection = Directionality.of(
            tester.element(
              find.byKey(const ValueKey('ng-sidebar-agents-header')),
            ),
          );
        } finally {
          FlutterError.onError = previous;
        }

        expect(headerDirection, TextDirection.rtl);
        expect(overflows, isEmpty);
      },
    );

    testWidgets('settings switch toggles preference with zero gateway work', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      var gatewayRequests = 0;
      final fixture = SettingsFixture(
        prefs,
        reply: (_) async {
          gatewayRequests++;
          return http.Response('{}', 200);
        },
      );
      addTearDown(fixture.dispose);

      await tester.pumpWidget(fixture.app(category: SettingsCategory.chat));
      await _settle(tester);

      final beforeToggleRequests = gatewayRequests;
      final toggle = find.byKey(const ValueKey('ng-sidebar-agents-setting'));
      await tester.ensureVisible(toggle);
      expect(toggle, findsOneWidget);
      expect(nextGenSidebarAgentsEnabled.value, isTrue);

      await tester.tap(toggle);
      await _settle(tester);

      expect(nextGenSidebarAgentsEnabled.value, isFalse);
      expect(prefs.getBool(NextGenPreferences.sidebarAgentsKey), isFalse);
      expect(gatewayRequests, beforeToggleRequests);
      final orderMenu = find.byKey(const ValueKey('ng-sidebar-order-menu'));
      await tester.ensureVisible(orderMenu);
      await tester.tap(orderMenu);
      await _settle(tester);
      await tester.tap(
        find.ancestor(
          of: find.text('Agents first').last,
          matching: find.byType(CheckedPopupMenuItem<bool>),
        ),
      );
      await _settle(tester);
      expect(nextGenSidebarGroupsFirst.value, isFalse);
      expect(prefs.getBool(NextGenPreferences.sidebarGroupsFirstKey), isFalse);
      await tester.tap(orderMenu);
      await _settle(tester);
      await tester.tap(
        find.ancestor(
          of: find.text('Groups first').last,
          matching: find.byType(CheckedPopupMenuItem<bool>),
        ),
      );
      await _settle(tester);
      expect(nextGenSidebarGroupsFirst.value, isTrue);
      expect(prefs.getBool(NextGenPreferences.sidebarGroupsFirstKey), isTrue);
      expect(gatewayRequests, beforeToggleRequests);
    });
  });
}
