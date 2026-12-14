import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/bots/bot_face_builder.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/sidebar_agents.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/settings_fixture.dart';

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
  Key? sidebarKey,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenSidebarAgentsEnabled.value = true;
    AgentActivityBoard.instance.reset();
  });

  tearDown(() {
    nextGenSidebarAgentsEnabled.value = true;
    AgentActivityBoard.instance.reset();
  });

  group('NgSessionsSidebar Agents section', () {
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
      'tapping Agents header label and Agents grid tile both open NgDestination.agents',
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

        // Existing grid tile still navigates to NgDestination.agents.
        await tester.tap(find.byIcon(Icons.smart_toy_outlined));
        await _settle(tester);
        expect(destinations, [NgDestination.agents, NgDestination.agents]);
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
      'unsupported gateway hides section; unsupported rooms silently omits group chats',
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
        expect(find.text('Group chats'), findsNothing);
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
    });
  });
}
