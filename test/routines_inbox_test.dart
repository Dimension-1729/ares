// Tests for Item 1: Routines Inbox (`inbox.list`, `inbox.read`).
//
// Wire shapes pinned against:
// - `hermes-agent/tui_gateway/contracts/canonical.py` lines 517-554
//   (`InboxListParams`, `InboxItem`, `InboxListResult`, `InboxReadParams`,
//   `InboxReadResult`)
// - `hermes-agent/gateway/session_inbox.py` (`LIST_MAX = 200`, `list_items`,
//   `mark_read`)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/routines_inbox.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/inbox_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _connection() => SavedConnection(
  id: 'conn-inbox',
  label: 'Test Hermes',
  host: '127.0.0.1',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:9119',
  singleLogin: true,
  signInMethod: 'none',
);

typedef _RpcHandler =
    FutureOr<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    );

class _FakeGateway extends NextGenGateway {
  _FakeGateway(_RpcHandler handler) : this._(_connection(), handler);

  _FakeGateway._(super.connection, this._handler)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
      );

  final _RpcHandler _handler;
  final List<({String method, Map<String, dynamic> params})> calls = [];

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method: method, params: Map<String, dynamic>.of(params)));
    return await _handler(method, params);
  }
}

NgScope _scope({
  required ConnectionManager connManager,
  required NextGenGateway gateway,
  required Widget child,
}) => NgScope(
  connManager: connManager,
  gateway: gateway,
  connections: [gateway.connection],
  switchTo: (_) async {},
  addGateway: () async {},
  signOut: (_) async {},
  reload: () async {},
  signInAgain: () async {},
  child: child,
);

Map<String, dynamic> _inboxListPayload({
  List<Map<String, dynamic>>? items,
  int? unreadCount,
}) {
  // Exact `InboxListResult` / `InboxItem` wire shape from
  // `hermes-agent/tui_gateway/contracts/canonical.py:521-536`.
  final list =
      items ??
      [
        {
          'session_id': 'cron-run-1',
          'job_id': 'job-daily',
          'job_name': 'Daily Brief',
          'delivered_at': 1700000100.5,
          'preview': 'All 4 checks passed.',
          'unread': true,
          'running': false,
        },
        {
          'session_id': 'cron-run-2',
          'job_id': 'job-sync',
          'job_name': 'Repo Sync',
          'delivered_at': 1700000200.0,
          'preview': '',
          'unread': false,
          'running': true,
        },
      ];
  return {
    'items': list,
    'unread_count':
        unreadCount ?? list.where((item) => item['unread'] == true).length,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RoutinesInbox wire shapes and model', () {
    test(
      'pins inbox.list and inbox.read wire contracts and parses items',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'inbox.list') {
            return _inboxListPayload();
          }
          if (method == 'inbox.read') {
            // Exact `InboxReadResult` from
            // `hermes-agent/tui_gateway/contracts/canonical.py:547-550`.
            return {
              'session_id': params['session_id'],
              'unread': !(params['read'] as bool),
            };
          }
          throw StateError('Unexpected method $method');
        });
        addTearDown(gateway.dispose);

        final model = NgRoutinesInboxModel(gateway);
        addTearDown(model.dispose);
        await model.refresh();

        expect(gateway.calls, isNotEmpty);
        expect(gateway.calls.first.method, 'inbox.list');
        expect(gateway.calls.first.params, {'limit': 200});

        expect(model.available, isTrue);
        expect(model.loaded, isTrue);
        expect(model.loadError, isNull);
        expect(model.unreadCount, 1);
        expect(model.items, hasLength(2));

        final first = model.items[0];
        expect(first.sessionId, 'cron-run-1');
        expect(first.jobId, 'job-daily');
        expect(first.jobName, 'Daily Brief');
        expect(first.deliveredAt, 1700000100.5);
        expect(first.preview, 'All 4 checks passed.');
        expect(first.unread, isTrue);
        expect(first.running, isFalse);

        final second = model.items[1];
        expect(second.sessionId, 'cron-run-2');
        expect(second.running, isTrue);
        expect(second.toSession().endedAt, isNull);
        expect(first.toSession().endedAt, 1700000100.5);

        await model.markRead('cron-run-1', read: true);
        final readCall = gateway.calls.last;
        expect(readCall.method, 'inbox.read');
        expect(readCall.params, {'session_id': 'cron-run-1', 'read': true});
        expect(model.items[0].unread, isFalse);
        expect(model.unreadCount, 0);
      },
    );

    test(
      'older gateway (-32601) hides inbox with no throw and no error noise',
      () async {
        var listCalls = 0;
        final gateway = _FakeGateway((method, params) {
          if (method == 'inbox.list') {
            listCalls++;
            throw JsonRpcError(method, 'Method not found', code: -32601);
          }
          throw StateError('Unexpected method $method');
        });
        addTearDown(gateway.dispose);

        final model = NgRoutinesInboxModel(
          gateway,
          tickCoalesce: const Duration(milliseconds: 10),
        );
        addTearDown(model.dispose);
        await model.refresh();

        expect(model.available, isFalse);
        expect(model.loaded, isFalse);
        expect(model.loadError, isNull);
        expect(model.items, isEmpty);
        expect(model.unreadCount, 0);

        final countAfterProbe = listCalls;
        // Subsequent sessions.changed events must not hammer an older gateway.
        gateway.debugEmit(
          StreamEvent(type: 'sessions.changed', data: const {}),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(listCalls, countAfterProbe);
      },
    );

    test(
      'rolls back optimistic markRead on failure and survives stale refresh',
      () async {
        final readGate = Completer<Map<String, dynamic>>();
        final gateway = _FakeGateway((method, params) {
          if (method == 'inbox.list') {
            return _inboxListPayload();
          }
          if (method == 'inbox.read') {
            return readGate.future;
          }
          throw StateError('Unexpected method $method');
        });
        addTearDown(gateway.dispose);

        final model = NgRoutinesInboxModel(gateway);
        addTearDown(model.dispose);
        await model.refresh();
        expect(model.unreadCount, 1);

        // Start markRead, then let a stale list response land before markRead settles.
        final writeFuture = model.markRead('cron-run-1', read: true);
        expect(model.items.first.unread, isFalse);
        expect(model.unreadCount, 0);

        await model.refresh();
        // Optimistic write stays intact despite the stale list saying unread=true.
        expect(model.items.first.unread, isFalse);
        expect(model.unreadCount, 0);

        // Now fail the write: state rolls back cleanly.
        readGate.completeError(
          JsonRpcError('inbox.read', 'permission_denied', code: 4001),
        );
        await expectLater(writeFuture, throwsA(isA<JsonRpcError>()));
        expect(model.items.first.unread, isTrue);
        expect(model.unreadCount, 1);
      },
    );
  });

  group('NgInboxPage and sidebar widget tests', () {
    Future<void> pumpInboxPage(
      WidgetTester tester, {
      required NgRoutinesInboxModel model,
      required ValueChanged<Session> onOpen,
      VoidCallback? onOpenScheduled,
      Size size = const Size(420, 800),
      double textScale = 1.0,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook()),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => NgLocalizationScope(
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
          home: NgInboxPage(
            model: model,
            onOpenSession: onOpen,
            onOpenScheduled: onOpenScheduled,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets(
      'shows items, live running badge, unread count, opens run and marks read',
      (tester) async {
        final opened = <Session>[];
        final gateway = _FakeGateway((method, params) {
          if (method == 'inbox.list') return _inboxListPayload();
          if (method == 'inbox.read') {
            return {
              'session_id': params['session_id'],
              'unread': !(params['read'] as bool),
            };
          }
          return const {};
        });
        addTearDown(gateway.dispose);

        final model = NgRoutinesInboxModel(gateway);
        addTearDown(model.dispose);
        await model.refresh();

        await pumpInboxPage(
          tester,
          model: model,
          onOpen: opened.add,
          size: const Size(320, 640),
          textScale: 2.0,
        );

        expect(find.text('Daily Brief'), findsOneWidget);
        expect(find.text('Repo Sync'), findsOneWidget);
        expect(find.text('Running'), findsOneWidget);
        expect(find.text('1 unread'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const ValueKey('ng-inbox-item-cron-run-1')),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(opened, hasLength(1));
        expect(opened.single.id, 'cron-run-1');
        expect(
          gateway.calls.any(
            (c) =>
                c.method == 'inbox.read' &&
                c.params['session_id'] == 'cron-run-1' &&
                c.params['read'] == true,
          ),
          isTrue,
        );
      },
    );

    testWidgets('empty inbox offers button to Scheduled jobs', (tester) async {
      var scheduledOpened = false;
      final gateway = _FakeGateway((method, params) {
        if (method == 'inbox.list') {
          return _inboxListPayload(items: const [], unreadCount: 0);
        }
        return const {};
      });
      addTearDown(gateway.dispose);

      final model = NgRoutinesInboxModel(gateway);
      addTearDown(model.dispose);
      await model.refresh();

      await pumpInboxPage(
        tester,
        model: model,
        onOpen: (_) {},
        onOpenScheduled: () => scheduledOpened = true,
        size: const Size(1280, 800),
      );

      expect(find.text('Inbox is empty'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ng-inbox-open-scheduled')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(scheduledOpened, isTrue);
    });

    testWidgets(
      'sidebar shows Inbox tile only when available and hides on older gateway',
      (tester) async {
        SharedPreferences.setMockInitialValues(const {});
        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final destinations = <NgDestination>[];

        final oldGateway = _FakeGateway((method, params) {
          throw JsonRpcError(method, 'Method not found', code: -32601);
        });
        addTearDown(oldGateway.dispose);
        final oldInbox = NgRoutinesInboxModel(oldGateway);
        addTearDown(oldInbox.dispose);
        await oldInbox.refresh();

        final oldScope = _scope(
          connManager: connManager,
          gateway: oldGateway,
          child: const SizedBox.shrink(),
        );
        final oldSessions = NgSessionsModel(oldScope);
        addTearDown(oldSessions.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => NgLocalizationScope(child: child!),
            home: _scope(
              connManager: connManager,
              gateway: oldGateway,
              child: Scaffold(
                body: NgSessionsSidebar(
                  model: oldSessions,
                  inboxModel: oldInbox,
                  currentSessionId: null,
                  onOpen: (_) {},
                  onNewChat: () {},
                  onDestination: destinations.add,
                  docked: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byKey(const ValueKey('ng-sidebar-inbox-tile')),
          findsNothing,
        );

        // Now with a Hermes 1.0 gateway supporting inbox.list:
        final v1Gateway = _FakeGateway((method, params) {
          if (method == 'inbox.list') return _inboxListPayload();
          return const {};
        });
        addTearDown(v1Gateway.dispose);
        final v1Inbox = NgRoutinesInboxModel(v1Gateway);
        addTearDown(v1Inbox.dispose);
        await v1Inbox.refresh();

        final v1Scope = _scope(
          connManager: connManager,
          gateway: v1Gateway,
          child: const SizedBox.shrink(),
        );
        final v1Sessions = NgSessionsModel(v1Scope);
        addTearDown(v1Sessions.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => NgLocalizationScope(child: child!),
            home: _scope(
              connManager: connManager,
              gateway: v1Gateway,
              child: Scaffold(
                body: NgSessionsSidebar(
                  model: v1Sessions,
                  inboxModel: v1Inbox,
                  currentSessionId: null,
                  onOpen: (_) {},
                  onNewChat: () {},
                  onDestination: destinations.add,
                  docked: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byKey(const ValueKey('ng-sidebar-inbox-tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ng-sidebar-inbox-unread')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('ng-sidebar-inbox-tile')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(destinations, [NgDestination.inbox]);
      },
    );
  });
}
