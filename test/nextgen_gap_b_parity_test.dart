import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/screens/open_router_screen.dart';
import 'package:hermes_android/core/screens/provider_screen.dart';
import 'package:hermes_android/core/services/chat_space_store.dart';
import 'package:hermes_android/core/services/config_backup.dart';
import 'package:hermes_android/core/services/config_backup_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/server_profile_switcher.dart';
import 'package:hermes_android/core/services/session_source_filter_preference.dart';
import 'package:hermes_android/core/services/verbose_mode_preference.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/core/widgets/projects_pane.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/projects_page.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestGateway extends NextGenGateway {
  _TestGateway(super.connection, http.Client httpClient)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: httpClient,
        ),
      );

  @override
  void start() {}
}

SavedConnection _conn({
  String id = 'ng-b-1',
  String? profile,
  int port = 9119,
}) => SavedConnection(
  id: id,
  label: 'Test Gateway',
  host: '127.0.0.1',
  port: port,
  apiKey: '',
  singleLogin: true,
  dashboardProxied: true,
  signInMethod: 'none',
  desktopGatewayUrl: 'http://127.0.0.1:$port',
  gatewayProfile: profile,
);

Widget _wrapNg({
  required ConnectionManager manager,
  required NextGenGateway gateway,
  required Widget child,
}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: preferredSupportedLocales(),
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (_, inner) => NgLocalizationScope(child: inner!),
    home: NgScope(
      connManager: manager,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    verboseModeEnabled.value = false;
  });

  testWidgets(
    'NgSettingsPage exposes verbose_mode and session_sources with zero network calls and live NgChatView sync',
    (tester) async {
      SharedPreferences.setMockInitialValues({'verbose_mode': false});
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final requests = <Uri>[];
      final gateway = _TestGateway(
        _conn(id: 'conn-verbose', profile: 'work'),
        MockClient((req) async {
          requests.add(req.url);
          return http.Response('{}', 200);
        }),
      );
      final chat = NgChatController(gateway);
      final assistant = NgAssistantItem('a1', open: false)
        ..text = 'Done.'
        ..reasoning = 'Detailed internal reasoning step'
        ..inputTokens = 123
        ..outputTokens = 45;
      assistant.tools.add(
        NgTool(
          id: 't1',
          name: 'read_file',
          detail: '/secret/private/path.env',
          input: '{"path":"/secret/private/path.env"}',
          output: 'TOP_SECRET=1',
        ),
      );
      chat.items.addAll([
        assistant,
        NgSystemItem(
          'sys1',
          kind: NgSystemKind.note,
          body: 'Background system details',
        ),
      ]);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      });

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: NgChatView(chat: chat),
        ),
      );
      await tester.pump();

      // Default (verbose=false): thinking, tools, private detail, and verbose meta stay hidden.
      expect(find.text('Detailed internal reasoning step'), findsNothing);
      expect(find.text('read_file'), findsNothing);
      expect(find.textContaining('path.env'), findsNothing);
      expect(find.byKey(const ValueKey('ng-verbose-meta-a1')), findsNothing);

      // Open Chat Settings: zero account/model/session calls made by our controls.
      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: const NgSettingsPage(initialCategory: SettingsCategory.chat),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        requests.where(
          (u) =>
              !u.path.endsWith('/api/audio/voice-live/status') &&
              !u.path.endsWith('/api/auth/me'),
        ),
        isEmpty,
      );

      final verboseSwitch = find.byKey(
        const ValueKey('ng-settings-verbose-mode'),
      );
      expect(verboseSwitch, findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-settings-session-sources')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        verboseSwitch,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(verboseSwitch);
      await tester.pumpAndSettle();
      expect(prefs.getBool('verbose_mode'), isTrue);
      expect(verboseModeEnabled.value, isTrue);

      // Return to chat: thinking, tools, raw detail, system card, and metadata expand live.
      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: NgChatView(chat: chat),
        ),
      );
      await tester.pump();

      expect(find.text('Detailed internal reasoning step'), findsOneWidget);
      expect(find.text('read_file'), findsOneWidget);
      expect(find.text('/secret/private/path.env'), findsOneWidget);
      expect(find.text('TOP_SECRET=1'), findsOneWidget);
      expect(find.text('Background system details'), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-verbose-meta-a1')), findsOneWidget);

      // Turning verbose back off collapses and hides raw private args again.
      await VerboseModePreferenceStore.setEnabled(false, prefs: prefs);
      await tester.pump();
      expect(find.text('Detailed internal reasoning step'), findsNothing);
      expect(find.text('read_file'), findsNothing);
      expect(find.textContaining('path.env'), findsNothing);
      expect(find.byKey(const ValueKey('ng-verbose-meta-a1')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'session_source_filter_preference isolates connection+profile and updates on same-id switch',
    (tester) async {
      final connA = _conn(id: 'same-id', profile: 'work');
      final connB = _conn(id: 'same-id', profile: 'personal');
      final scopeA = connectionProfileScopeKey(connA.id, connA.gatewayProfile);
      final scopeB = connectionProfileScopeKey(connB.id, connB.gatewayProfile);
      SharedPreferences.setMockInitialValues({
        'excluded_session_sources_$scopeA': ['telegram'],
        'excluded_session_sources_$scopeB': ['whatsapp'],
      });
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final sessionsJson = jsonEncode({
        'sessions': [
          {
            'id': 's-mobile',
            'title': 'Mobile chat',
            'model': 'gpt-5',
            'source': 'mobile',
            'message_count': 2,
            'started_at': 1700000000,
            'last_active': 1700000100,
          },
          {
            'id': 's-tg',
            'title': 'Telegram chat',
            'model': 'gpt-5',
            'source': 'telegram',
            'message_count': 2,
            'started_at': 1700000000,
            'last_active': 1700000200,
          },
          {
            'id': 's-wa',
            'title': 'WhatsApp chat',
            'model': 'gpt-5',
            'source': 'whatsapp',
            'message_count': 2,
            'started_at': 1700000000,
            'last_active': 1700000300,
          },
        ],
        'has_more': false,
      });
      http.Response handler(http.Request req) {
        if (req.url.path.endsWith('/api/sessions')) {
          return http.Response(sessionsJson, 200);
        }
        return http.Response('{}', 200);
      }

      final gatewayA = _TestGateway(connA, MockClient((r) async => handler(r)));
      final gatewayB = _TestGateway(connB, MockClient((r) async => handler(r)));
      addTearDown(() {
        gatewayA.dispose();
        gatewayB.dispose();
      });

      late NgSessionsModel model;
      Widget buildSidebar(NextGenGateway gw) => _wrapNg(
        manager: manager,
        gateway: gw,
        child: Builder(
          builder: (context) {
            final scope = NgScope.of(context);
            return NgSessionsSidebar(
              model: model,
              currentSessionId: null,
              onOpen: (_) {},
              onNewChat: () {},
              onDestination: (_) {},
              docked: true,
            )..let((_) => model.scope = scope);
          },
        ),
      );

      // Initialize model in scopeA.
      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gatewayA,
          child: Builder(
            builder: (context) {
              model = NgSessionsModel(NgScope.of(context));
              return NgSessionsSidebar(
                model: model,
                currentSessionId: null,
                onOpen: (_) {},
                onNewChat: () {},
                onDestination: (_) {},
                docked: true,
              );
            },
          ),
        ),
      );
      addTearDown(model.dispose);
      await model.refresh();
      await tester.pumpAndSettle();

      expect(find.text('Mobile chat'), findsOneWidget);
      expect(find.text('Telegram chat'), findsNothing);
      expect(find.text('WhatsApp chat'), findsOneWidget);

      // Switch same connection ID to profile B: invalidates A's filter and applies B's.
      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gatewayB,
          child: Builder(
            builder: (context) {
              model.scope = NgScope.of(context);
              return NgSessionsSidebar(
                model: model,
                currentSessionId: null,
                onOpen: (_) {},
                onNewChat: () {},
                onDestination: (_) {},
                docked: true,
              );
            },
          ),
        ),
      );
      await model.refresh();
      await tester.pumpAndSettle();

      expect(find.text('Mobile chat'), findsOneWidget);
      expect(find.text('Telegram chat'), findsOneWidget);
      expect(find.text('WhatsApp chat'), findsNothing);
      expect(buildSidebar, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'ConfigBackupService preserves verbose_mode and excluded_session_sources_ including legacy unscoped key',
    () async {
      SharedPreferences.setMockInitialValues({
        'verbose_mode': true,
        'excluded_session_sources_legacy-conn': ['discord'],
        'excluded_session_sources_conn-1::profile:work': ['telegram'],
      });
      final sourcePrefs = await SharedPreferences.getInstance();
      final sourceService = ConfigBackupService(
        connectionManager: ConnectionManager(sourcePrefs),
        preferences: sourcePrefs,
      );
      final backup = await sourceService.export(appVersion: '5.3.0');
      expect(backup.preferences['verbose_mode'], isTrue);
      expect(
        backup.preferences['excluded_session_sources_legacy-conn'],
        ['discord'],
      );
      expect(
        backup.preferences['excluded_session_sources_conn-1::profile:work'],
        ['telegram'],
      );

      SharedPreferences.setMockInitialValues({});
      verboseModeEnabled.value = false;
      final beforeChanges = sessionSourceFilterChanges.value;
      final targetPrefs = await SharedPreferences.getInstance();
      final targetService = ConfigBackupService(
        connectionManager: ConnectionManager(targetPrefs),
        preferences: targetPrefs,
      );
      await targetService.import(
        ConfigBackup.fromJson(backup.toJson()),
        mode: ConfigImportMode.merge,
      );

      expect(verboseModeEnabled.value, isTrue);
      expect(sessionSourceFilterChanges.value, greaterThan(beforeChanges));
      expect(
        readExcludedSessionSources(targetPrefs, 'legacy-conn'),
        {'discord'},
      );
      expect(
        readExcludedSessionSources(
          targetPrefs,
          connectionProfileScopeKey('conn-1', 'work'),
        ),
        {'telegram'},
      );
    },
  );

  testWidgets(
    'NgMorePage exposes OpenRouter/OpenAI/Claude/DeepSeek usage rows with zero eager calls and passes scope dashboard',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final requestedPaths = <String>[];
      final gateway = _TestGateway(
        _conn(id: 'ng-more-prov', profile: 'prod'),
        MockClient((req) async {
          requestedPaths.add(req.url.path);
          if (req.url.path.endsWith('/api/analytics/models')) {
            return http.Response(jsonEncode({'models': []}), 200);
          }
          if (req.url.path.endsWith('/api/models/options')) {
            return http.Response(jsonEncode({}), 200);
          }
          return http.Response('{}', 200);
        }),
      );
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: NgMorePage(onOpenSession: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      // Opening NgMorePage makes zero analytics/model network calls.
      expect(requestedPaths, isEmpty);

      final list = find
          .descendant(
            of: find.byKey(const ValueKey('ng-more-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final openRouterFinder = find.byKey(
        const ValueKey('ng-more-provider-openrouter'),
      );
      await tester.scrollUntilVisible(
        openRouterFinder,
        200,
        scrollable: list,
      );
      await tester.ensureVisible(openRouterFinder);
      await tester.pumpAndSettle();
      expect(find.text('OpenRouter'), findsOneWidget);
      expect(find.text('OpenAI'), findsOneWidget);
      expect(find.text('Claude (Anthropic)'), findsOneWidget);
      expect(find.text('DeepSeek'), findsOneWidget);
      expect(requestedPaths, isEmpty);

      // Tapping OpenRouter pushes OpenRouterScreen wired with gateway.dashboard.
      await tester.tap(openRouterFinder);
      await tester.pumpAndSettle();
      final openRouter = tester.widget<OpenRouterScreen>(
        find.byType(OpenRouterScreen),
      );
      expect(identical(openRouter.dashboardClient, gateway.dashboard), isTrue);
      expect(requestedPaths, contains('/api/analytics/models'));

      // Back and tap DeepSeek -> pushes ProviderScreen wired with gateway.dashboard.
      await tester.pageBack();
      await tester.pumpAndSettle();
      final deepseekFinder = find.byKey(
        const ValueKey('ng-more-provider-deepseek'),
      );
      await tester.scrollUntilVisible(
        deepseekFinder,
        200,
        scrollable: list,
      );
      await tester.ensureVisible(deepseekFinder);
      await tester.pumpAndSettle();
      await tester.tap(deepseekFinder);
      await tester.pumpAndSettle();
      final deepseek = tester.widget<ProviderScreen>(
        find.byType(ProviderScreen),
      );
      expect(deepseek.providerId, 'deepseek');
      expect(identical(deepseek.dashboardClient, gateway.dashboard), isTrue);
    },
  );

  testWidgets(
    'NgProjectsPage wires ChatSpaceStore scoped by connection+profile and re-scopes on switch',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final connA = _conn(id: 'proj-conn', profile: 'alpha');
      final connB = _conn(id: 'proj-conn', profile: 'beta');
      final gwA = _TestGateway(
        connA,
        MockClient((_) async => http.Response('{}', 200)),
      );
      final gwB = _TestGateway(
        connB,
        MockClient((_) async => http.Response('{}', 200)),
      );

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gwA,
          child: NgProjectsPage(
            onOpenSession: (_) {},
            onNewProjectChat: (_) {},
          ),
        ),
      );
      await tester.pump();
      final paneA = tester.widget<ProjectsPane>(find.byType(ProjectsPane));
      expect(paneA.spaceStore, isA<ChatSpaceStore>());
      expect(
        paneA.spaceStore!.connectionId,
        connectionProfileScopeKey('proj-conn', 'alpha'),
      );

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gwB,
          child: NgProjectsPage(
            onOpenSession: (_) {},
            onNewProjectChat: (_) {},
          ),
        ),
      );
      await tester.pump();
      final paneB = tester.widget<ProjectsPane>(find.byType(ProjectsPane));
      expect(
        paneB.spaceStore!.connectionId,
        connectionProfileScopeKey('proj-conn', 'beta'),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      if (!gwA.isDisposed) gwA.dispose();
      if (!gwB.isDisposed) gwB.dispose();
      await tester.pump(const Duration(seconds: 21));
    },
  );
}

extension<T> on T {
  T let(void Function(T) fn) {
    fn(this);
    return this;
  }
}
