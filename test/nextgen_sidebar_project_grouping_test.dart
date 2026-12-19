import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/dashboard_api_client.dart';
import 'package:hermes_android/core/services/projects_repository.dart';
import 'package:hermes_android/core/services/server_profile_switcher.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/widgets/session_organisation.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final double _now = DateTime.now().millisecondsSinceEpoch / 1000.0;

Session _row(
  String id,
  String title, {
  double ago = 300,
  bool pinned = false,
  bool active = false,
  String source = 'desktop',
}) => Session(
  id: id,
  title: title,
  model: 'm',
  source: source,
  messageCount: 2,
  isActive: active,
  preview: '',
  startedAt: _now - ago - 60,
  lastActive: _now - ago,
  pinned: pinned,
);

SavedConnection _conn({String id = 'c-proj', String? profile = 'work'}) =>
    SavedConnection(
      id: id,
      label: 'Home',
      host: '127.0.0.1',
      port: 9119,
      apiKey: '',
      desktopGatewayUrl: 'http://127.0.0.1:9119',
      gatewayProfile: profile,
      singleLogin: true,
      signInMethod: 'none',
    );

class _FakeWs extends Fake implements WsClient {
  @override
  bool get isConnected => true;
}

class _FakeProjectsGateway extends NextGenGateway {
  _FakeProjectsGateway(
    super.connection, {
    required super.dashboard,
    required this.onCall,
  });

  final Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  onCall;

  final _wsFake = _FakeWs();

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _wsFake;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) => onCall(method, params);
}

class _FakeApi extends DashboardApiClient {
  _FakeApi(super.dashboard, this.rows) : super.withDashboard();

  List<Session> rows;

  @override
  Future<bool?> showSubagentSessions({String? profile}) async => false;

  @override
  Future<SessionListPage> getSessionsPage({
    int limit = 50,
    int offset = 0,
    String? title,
    String? excludeSources,
    bool Function()? maySendSearch,
    Duration timeout = ApiClient.requestTimeout,
  }) async {
    final matching = title == null || title.isEmpty
        ? rows
        : rows
              .where((s) => s.title.toLowerCase().contains(title.toLowerCase()))
              .toList();
    return SessionListPage(
      sessions: offset == 0 ? matching : const [],
      hasMore: false,
    );
  }

  @override
  Future<void> setSessionUnread(String sessionId, {required bool unread}) =>
      Future.value();
}

class _Harness {
  _Harness({
    required this.gateway,
    required this.model,
    required this.prefs,
    required this.api,
  });

  final _FakeProjectsGateway gateway;
  final NgSessionsModel model;
  final SharedPreferences prefs;
  final _FakeApi api;

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    model.dispose();
    gateway.dispose();
  }
}

Future<_Harness> _pumpSidebar(
  WidgetTester tester, {
  required List<Session> rows,
  required Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  onCall,
  Set<String> unreadIds = const {},
  String? profile = 'work',
  bool preProbeUnsupported = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(600, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final seenIds = rows
      .where((r) => !unreadIds.contains(r.id))
      .map((r) => '"${r.id}": $_now')
      .join(', ');
  final conn = _conn(profile: profile);
  final scopeKey = supportsServerProfileSwitching(conn)
      ? connectionProfileScopeKey(conn.id, profile)
      : conn.id;
  SharedPreferences.setMockInitialValues({
    'nextgen.seen_chats.$scopeKey':
        '{"since": ${_now - 3600}, "chats": {$seenIds}}',
  });
  final prefs = await SharedPreferences.getInstance();
  final dashboard = DashboardClient.fromConnection(
    conn,
    httpClient: MockClient((_) async => http.Response('{}', 200)),
  );
  final gateway = _FakeProjectsGateway(
    conn,
    dashboard: dashboard,
    onCall: onCall,
  );
  final api = _FakeApi(dashboard, rows);
  gateway.api = api;

  if (preProbeUnsupported) {
    final view = await gateway.projects(prefs).repository.refresh();
    expect(view.support, ProjectsSupport.unsupported);
  }

  NgScope scope(Widget child) => NgScope(
    connManager: ConnectionManager(prefs),
    gateway: gateway,
    connections: [conn],
    switchTo: (_) async {},
    addGateway: () async {},
    signOut: (_) async {},
    reload: () async {},
    signInAgain: () async {},
    child: child,
  );

  final model = NgSessionsModel(scope(const SizedBox()))..sessions = rows;

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: scope(
        Scaffold(
          body: NgSessionsSidebar(
            model: model,
            currentSessionId: null,
            onOpen: (_) {},
            onNewChat: () {},
            onDestination: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return _Harness(gateway: gateway, model: model, prefs: prefs, api: api);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _openOrganiseMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Organise chats'));
  await _settle(tester);
}

Future<void> _chooseOrganise(WidgetTester tester, String label) async {
  await _openOrganiseMenu(tester);
  await tester.tap(find.widgetWithText(CheckedPopupMenuItem<Object>, label));
  await _settle(tester);
}

void main() {
  testWidgets(
    'groups chats by project with No project bucket, keeps pins above, and preserves status dot and timestamp',
    (tester) async {
      final treeGate = Completer<Map<String, dynamic>>();
      var treeCalls = 0;
      final rows = [
        _row('pin', 'Pinned work', ago: 600, pinned: true),
        _row('s1', 'Design tokens', ago: 120, active: true),
        _row('s2', 'API schema', ago: 180),
        _row('s3', 'Button audit', ago: 240),
        _row('s4', 'Home bucket chat', ago: 300),
        _row('s5', 'Unlisted chat', ago: 360),
      ];

      final h = await _pumpSidebar(
        tester,
        rows: rows,
        unreadIds: const {'s2'},
        onCall: (method, _) {
          if (method == 'projects.tree') {
            treeCalls++;
            return treeGate.future;
          }
          return Future.value(const <String, dynamic>{});
        },
      );

      // Default is flat list: no project fetches or headers yet.
      expect(treeCalls, 0);
      expect(find.text('FRONTEND'), findsNothing);
      expect(find.text('NO PROJECT'), findsNothing);
      expect(find.text('PINNED'), findsOneWidget);
      expect(find.text('RECENT'), findsOneWidget);

      // Option appears even while support is still unknown.
      await _openOrganiseMenu(tester);
      expect(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Group by project'),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Group by project'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // While projects.tree is still loading, UI stays non-blocking and renders
      // a flat list rather than misclassifying every chat as "No project".
      expect(treeCalls, 1);
      expect(find.text('Design tokens'), findsOneWidget);
      expect(find.text('NO PROJECT'), findsNothing);

      // Complete projects.tree with two projects + synthetic Home bucket.
      treeGate.complete({
        'projects': [
          {
            'id': 'p-fe',
            'label': 'Frontend',
            'sessionIds': ['pin', 's1', 's3'],
          },
          {
            'id': 'p-be',
            'label': 'Backend',
            'sessionIds': ['s2'],
          },
          {
            'id': '__no_project__',
            'label': 'Home',
            'isNoProject': true,
            'sessionIds': ['s4'],
          },
        ],
        'scoped_session_ids': ['pin', 's1', 's2', 's3'],
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('PINNED'), findsOneWidget);
      expect(find.text('RECENT'), findsNothing);
      expect(find.text('FRONTEND'), findsOneWidget);
      expect(find.text('BACKEND'), findsOneWidget);
      expect(find.text('NO PROJECT'), findsOneWidget);

      double y(String text) => tester.getTopLeft(find.text(text)).dy;

      // Pinned chat remains above project sections.
      expect(y('Pinned work'), lessThan(y('FRONTEND')));

      // Frontend holds s1 and s3 together above Backend.
      expect(y('FRONTEND'), lessThan(y('Design tokens')));
      expect(y('Design tokens'), lessThan(y('Button audit')));
      expect(y('Button audit'), lessThan(y('BACKEND')));

      // Backend holds s2 above No project.
      expect(y('BACKEND'), lessThan(y('API schema')));
      expect(y('API schema'), lessThan(y('NO PROJECT')));

      // No project holds both the Home bucket chat (s4) and unlisted chat (s5).
      expect(y('NO PROJECT'), lessThan(y('Home bucket chat')));
      expect(y('Home bucket chat'), lessThan(y('Unlisted chat')));

      // Running halo, unread status dot, and relative timestamps stay intact.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AgentActivityHalo && w.activity == AgentActivity.working,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics && w.properties.label == 'Finished, unread reply',
        ),
        findsOneWidget,
      );
      expect(find.text('2m'), findsOneWidget);
      expect(find.text('3m'), findsOneWidget);

      // Switching back to Default grouping restores the flat list.
      await _chooseOrganise(tester, 'Default grouping');
      expect(find.text('FRONTEND'), findsNothing);
      expect(find.text('NO PROJECT'), findsNothing);
      expect(find.text('RECENT'), findsOneWidget);

      await h.dispose(tester);
    },
  );

  testWidgets('re-groups on projects.changed and ignores duplicates or other profiles', (
    tester,
  ) async {
    var treeCalls = 0;
    var treeResponse = <String, dynamic>{
      'projects': [
        {
          'id': 'p-alpha',
          'label': 'Alpha',
          'sessionIds': ['s1'],
        },
      ],
      'scoped_session_ids': ['s1'],
    };

    final h = await _pumpSidebar(
      tester,
      rows: [
        _row('s1', 'First chat', ago: 60),
        _row('s2', 'Second chat', ago: 120),
      ],
      onCall: (method, _) async {
        if (method == 'projects.tree') {
          treeCalls++;
          return treeResponse;
        }
        return const <String, dynamic>{};
      },
    );

    await _chooseOrganise(tester, 'Group by project');
    expect(treeCalls, 1);
    expect(find.text('ALPHA'), findsOneWidget);
    expect(find.text('NO PROJECT'), findsOneWidget);

    // Move s2 into a new project "Beta" and rename Alpha -> Alpha v2.
    treeResponse = {
      'projects': [
        {
          'id': 'p-alpha',
          'label': 'Alpha v2',
          'sessionIds': ['s1'],
        },
        {
          'id': 'p-beta',
          'label': 'Beta',
          'sessionIds': ['s2'],
        },
      ],
      'scoped_session_ids': ['s1', 's2'],
    };

    // Unrelated profile broadcast must be ignored.
    h.gateway.debugEmit(
      StreamEvent(
        type: 'projects.changed',
        data: const {
          'broadcast_id': 'b-other',
          'profiles': ['personal'],
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(treeCalls, 1);

    // Matching profile broadcast refreshes and re-groups.
    h.gateway.debugEmit(
      StreamEvent(
        type: 'projects.changed',
        data: const {
          'broadcast_id': 'b-1',
          'profiles': ['work'],
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(treeCalls, 2);
    expect(find.text('ALPHA V2'), findsOneWidget);
    expect(find.text('BETA'), findsOneWidget);
    expect(find.text('NO PROJECT'), findsNothing);

    // Duplicate broadcast_id is deduped.
    h.gateway.debugEmit(
      StreamEvent(
        type: 'projects.changed',
        data: const {
          'broadcast_id': 'b-1',
          'profiles': ['work'],
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(treeCalls, 2);

    // While in standard grouping, projects.changed marks overview stale without
    // fetching immediately; switching back to project grouping refreshes it.
    await _chooseOrganise(tester, 'Default grouping');
    treeResponse = {
      'projects': [
        {
          'id': 'p-gamma',
          'label': 'Gamma',
          'sessionIds': ['s1', 's2'],
        },
      ],
      'scoped_session_ids': ['s1', 's2'],
    };
    h.gateway.debugEmit(
      StreamEvent(
        type: 'projects.changed',
        data: const {'broadcast_id': 'b-2'},
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(treeCalls, 2);

    await _chooseOrganise(tester, 'Group by project');
    expect(treeCalls, 3);
    expect(find.text('GAMMA'), findsOneWidget);

    await h.dispose(tester);
  });

  testWidgets(
    'hides Group by project when repository already knows gateway is unsupported',
    (tester) async {
      final h = await _pumpSidebar(
        tester,
        rows: [_row('s1', 'Solo chat')],
        preProbeUnsupported: true,
        onCall: (method, _) async {
          throw JsonRpcError(
            method,
            'Method not found',
            code: -32601,
          );
        },
      );

      expect(h.model.projectsGroupingSupported, isFalse);
      await _openOrganiseMenu(tester);
      expect(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Default grouping'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Group by status'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Group by project'),
        findsNothing,
      );

      await h.dispose(tester);
    },
  );

  testWidgets(
    'degrades gracefully and hides option when projects.tree reports unsupported',
    (tester) async {
      final h = await _pumpSidebar(
        tester,
        rows: [_row('s1', 'Chat one'), _row('s2', 'Chat two')],
        onCall: (method, _) async {
          if (method == 'projects.tree') {
            throw JsonRpcError(
              method,
              'Method not found',
              code: -32601,
            );
          }
          return const <String, dynamic>{};
        },
      );

      await _chooseOrganise(tester, 'Group by project');

      // Falls back cleanly to standard flat list and hides the unsupported option.
      expect(h.model.projectsGroupingSupported, isFalse);
      expect(h.model.group, SessionGroup.standard);
      expect(find.text('Chat one'), findsOneWidget);
      expect(find.text('Chat two'), findsOneWidget);
      expect(find.text('NO PROJECT'), findsNothing);

      await _openOrganiseMenu(tester);
      expect(
        find.widgetWithText(CheckedPopupMenuItem<Object>, 'Group by project'),
        findsNothing,
      );

      await h.dispose(tester);
    },
  );

  testWidgets('project grouping respects Running filter without empty groups', (
    tester,
  ) async {
    final h = await _pumpSidebar(
      tester,
      rows: [
        _row('s1', 'Running build', ago: 60, active: true),
        _row('s2', 'Idle note', ago: 120, active: false),
      ],
      onCall: (method, _) async {
        if (method == 'projects.tree') {
          return {
            'projects': [
              {
                'id': 'p-ops',
                'label': 'Ops',
                'sessionIds': ['s1'],
              },
              {
                'id': 'p-docs',
                'label': 'Docs',
                'sessionIds': ['s2'],
              },
            ],
            'scoped_session_ids': ['s1', 's2'],
          };
        }
        return const <String, dynamic>{};
      },
    );

    await _chooseOrganise(tester, 'Group by project');
    expect(find.text('OPS'), findsOneWidget);
    expect(find.text('DOCS'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Running'));
    await _settle(tester);

    expect(find.text('OPS'), findsOneWidget);
    expect(find.text('Running build'), findsOneWidget);
    expect(find.text('DOCS'), findsNothing);
    expect(find.text('Idle note'), findsNothing);

    await h.dispose(tester);
  });
}
