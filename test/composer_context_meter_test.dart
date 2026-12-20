import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/composer/generation_speed.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/prompt_cache_ui_preference.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/theme/hermes_theme.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/core/widgets/generation_speed.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_chat_updates.dart';

class _NgGateway extends NextGenGateway {
  _NgGateway(super.connection, DashboardClient dashboard)
    : super(dashboard: dashboard);

  WsClient current = WsClient('http://10.0.0.5:9119');
  final calls = <(String, String?)>[];
  FutureOr<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )?
  onCall;

  @override
  WsClient? get socket => current;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => current;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method, params['session_id']?.toString()));
    final handler = onCall;
    if (handler != null) return await handler(method, params);
    return const {};
  }
}

Map<String, dynamic> _breakdownPayload(
  int percent, {
  String label = 'System prompt',
  int tokens = 2000,
}) => {
  'categories': [
    {'id': 'system', 'label': label, 'tokens': tokens},
  ],
  'context_max': 100000,
  'context_used': percent * 1000,
  'context_percent': percent,
};

DashboardClient _emptyDashboard() => DashboardClient(
  host: '10.0.0.5',
  proxied: true,
  httpClient: MockClient(
    (_) async => http.Response(
      jsonEncode({'messages': const <Object>[]}),
      200,
      headers: {'content-type': 'application/json'},
    ),
  ),
);

Widget _ngApp(
  _NgGateway gateway,
  ConnectionManager connManager,
  Widget child,
) => MaterialApp(
  locale: const Locale('en'),
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: NgScope(
    connManager: connManager,
    gateway: gateway,
    connections: [gateway.connection],
    switchTo: (_) async {},
    addGateway: () async {},
    signOut: (_) async {},
    reload: () async {},
    signInAgain: () async {},
    child: Scaffold(body: child),
  ),
);

Future<void> _drainNg(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockChatImageRecovery();
  });

  testWidgets('context meter warns at 65% and opens its breakdown', (
    tester,
  ) async {
    const reading = UsageReading(
      contextUsed: 65000,
      contextMax: 100000,
      contextPercent: 65,
    );
    const breakdown = ContextReading(
      categories: [
        ContextCategory(id: 'system', label: 'System prompt', tokens: 2000),
      ],
      contextUsed: 65000,
      contextMax: 100000,
      contextPercent: 65,
      usable: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults().setVisible(
              'context-usage',
              true,
            ),
            usage: reading,
            breakdown: breakdown,
            compact: true,
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('composer-context-meter')),
      findsOneWidget,
    );
    expect(find.text('65%'), findsOneWidget);
    expect(find.text('System prompt'), findsNothing);
    final progress = tester.widget<ContextUsageBar>(
      find.byType(ContextUsageBar),
    );
    expect(progress.value, 0.65);
    expect(
      progress.color,
      HermesTokens.of(tester.element(find.byType(ContextUsageBar))).warning,
    );

    await tester.tap(find.byKey(const ValueKey('composer-context-meter')));
    await tester.pump();
    expect(find.text('System prompt 2,000'), findsOneWidget);
  });

  // The breakdown's raw integers read as an unreadable run of digits
  // (190478); they must render as grouped thousands in the person's locale.
  testWidgets('breakdown token counts render with grouped thousands', (
    tester,
  ) async {
    const breakdown = ContextReading(
      categories: [
        ContextCategory(id: 'system', label: 'System prompt', tokens: 190478),
      ],
      contextUsed: 65000,
      contextMax: 100000,
      contextPercent: 65,
      usable: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults().setVisible(
              'context-usage',
              true,
            ),
            usage: const UsageReading(
              contextUsed: 65000,
              contextMax: 100000,
              contextPercent: 65,
            ),
            breakdown: breakdown,
            compact: true,
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('composer-context-meter')));
    await tester.pump();
    expect(find.text('System prompt 190,478'), findsOneWidget);
  });

  testWidgets('context meter stays visible when usage is not reported', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults().setVisible(
              'context-usage',
              true,
            ),
            usage: const UsageReading(),
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('composer-context-meter')),
      findsOneWidget,
    );
    expect(find.text('Context'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  // 5.3.6: the context meter is part of the default chrome; only the
  // diagnostics (cache, timers, throughput) start hidden.
  test('the default layout shows the context meter and hides diagnostics', () {
    final defaults = StatusBarLayout.defaults();
    expect(defaults.visible('context-usage'), isTrue);
    for (final id in const [
      'cache-hit-rate',
      'running-timer',
      'session-timer',
      'tokens-per-second',
    ]) {
      expect(defaults.visible(id), isFalse, reason: id);
    }
    expect(defaults.isDefault, isTrue);
    final hidden = defaults.setVisible('context-usage', false);
    expect(hidden.visible('context-usage'), isFalse);
    expect(hidden.isDefault, isFalse);
    expect(hidden.reset().visible('context-usage'), isTrue);
  });

  testWidgets('a fresh install shows the context meter by default', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final layout = await loadStatusLayout();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: layout,
            usage: const UsageReading(
              contextUsed: 20000,
              contextMax: 100000,
              contextPercent: 20,
            ),
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('composer-context-meter')),
      findsOneWidget,
    );
    expect(find.text('20%'), findsOneWidget);
  });

  test('switching the meter off is saved and survives a reload', () async {
    SharedPreferences.setMockInitialValues({});
    await saveStatusLayout(
      StatusBarLayout.defaults().setVisible('context-usage', false),
    );
    final reloaded = await loadStatusLayout();
    expect(reloaded.visible('context-usage'), isFalse);
  });

  // Issue #519: the Status sheet offers a context-usage toggle, so hiding
  // it must actually hide the meter — and hiding everything must collapse
  // the bar. The re-entry point is the + sheet's Status entry, which lives
  // outside this widget.
  testWidgets('hiding context-usage hides the meter and collapses the bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults().setVisible(
              'context-usage',
              false,
            ),
            usage: const UsageReading(
              contextUsed: 20000,
              contextMax: 100000,
              contextPercent: 20,
            ),
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('composer-context-meter')),
      findsNothing,
      reason: 'context-usage is switched off, so the meter must not render',
    );
    expect(
      find.byKey(const ValueKey('composer-context-status')),
      findsNothing,
      reason: 'with no meter, chips or menu the bar must collapse entirely',
    );
  });

  testWidgets('showing context-usage brings the meter back', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults().setVisible(
              'context-usage',
              true,
            ),
            usage: const UsageReading(
              contextUsed: 20000,
              contextMax: 100000,
              contextPercent: 20,
            ),
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('composer-context-meter')),
      findsOneWidget,
    );
    expect(find.text('20%'), findsOneWidget);
  });

  testWidgets('hiding context-usage keeps the remaining status chips', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: StatusBarLayout.defaults()
                .setVisible('context-usage', false)
                .setVisible('session-timer', true),
            usage: const UsageReading(
              contextUsed: 20000,
              contextMax: 100000,
              contextPercent: 20,
            ),
            sessionSinceMs: 1_700_000_000_000,
            nowMs: 1_700_000_061_000,
            showMenu: false,
            maxHeight: 200,
            onLayout: (_) {},
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('composer-context-meter')), findsNothing);
    expect(
      find.byKey(const ValueKey('composer-context-status')),
      findsOneWidget,
      reason: 'a visible chip keeps the bar alive without the meter',
    );
    expect(find.textContaining('Session'), findsOneWidget);
  });

  testWidgets(
    'narrow meter at 2.0x text scale fits without overflow and exposes expanded semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            theme: ThemeData.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(240, 400),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: SizedBox(
                  width: 220,
                  child: ComposerContextStatus(
                    layout: StatusBarLayout.defaults().setVisible(
                      'context-usage',
                      true,
                    ),
                    usage: const UsageReading(
                      contextUsed: 100000,
                      contextMax: 100000,
                      contextPercent: 100,
                      estimated: true,
                    ),
                    breakdown: const ContextReading(
                      categories: [
                        ContextCategory(
                          id: 'system',
                          label: 'System prompt',
                          tokens: 4000,
                        ),
                      ],
                      contextUsed: 100000,
                      contextMax: 100000,
                      contextPercent: 100,
                      estimated: true,
                      usable: true,
                    ),
                    compact: true,
                    showMenu: false,
                    maxHeight: 200,
                    onLayout: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('~100%'), findsOneWidget);
        final progress = tester.widget<ContextUsageBar>(
          find.byType(ContextUsageBar),
        );
        expect(
          progress.color,
          HermesTokens.of(tester.element(find.byType(ContextUsageBar))).danger,
        );

        final toggle = find.byKey(
          const ValueKey('composer-context-breakdown-toggle'),
        );
        expect(
          tester.getSemantics(toggle).flagsCollection.isExpanded,
          Tristate.isFalse,
        );
        await tester.tap(toggle);
        await tester.pump();
        expect(
          tester.getSemantics(toggle).flagsCollection.isExpanded,
          Tristate.isTrue,
        );
        expect(find.text('System prompt 4,000'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  test(
    'NgUsage parses context_percent and ignores billing-only or negative values',
    () {
      final reported = NgUsage.parse({
        'input_tokens': 50000,
        'output_tokens': 8000,
        'context_percent': 67,
      })!;
      expect(reported.contextPercent, 67);
      expect(reported.contextUsed, isNull);
      expect(reported.contextMax, isNull);

      final billingOnly = NgUsage.parse({
        'input_tokens': 120000,
        'output_tokens': 30000,
        'context_used': -1,
        'context_max': 0,
        'context_percent': -5,
      })!;
      expect(billingOnly.contextUsed, isNull);
      expect(billingOnly.contextMax, isNull);
      expect(billingOnly.contextPercent, isNull);
    },
  );

  testWidgets(
    'NextGen live session.usage updates meter over stale breakdown and ignores billing-only usage',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      // These tests drive the context meter, so seed the layout of a user
      // who switched context-usage on (it is hidden by default, issue #519).
      SharedPreferences.setMockInitialValues({
        'composer_status_hidden_v1': [
          'cache-hit-rate',
          'running-timer',
          'session-timer',
          'tokens-per-second',
        ],
      });
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final prefs = await SharedPreferences.getInstance();
      final connManager = ConnectionManager(prefs);
      final conn = SavedConnection(
        id: 'ng-live-usage',
        label: 'Home',
        host: '10.0.0.5',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://10.0.0.5:9119',
        singleLogin: true,
        signInMethod: 'none',
        dashboardProxied: true,
        gatewayProfile: 'work',
      );
      final gateway = _NgGateway(conn, _emptyDashboard());
      var postTurn = false;
      gateway.onCall = (method, _) async {
        if (method == 'session.context_breakdown') {
          return _breakdownPayload(postTurn ? 20 : 18);
        }
        return const {};
      };
      final chat = NgChatController(gateway, sessionId: 'stored-1')
        ..runtimeId = 'rt-1';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      await tester.pumpWidget(
        _ngApp(gateway, connManager, NgChatView(chat: chat)),
      );
      await _drainNg(tester);
      expect(find.text('18%'), findsOneWidget);

      // Billing-only usage event (no context window) must not disturb 18%.
      gateway.debugEmit(
        StreamEvent(
          type: 'session.usage',
          sessionId: 'rt-1',
          data: {
            'usage': {'input_tokens': 95000, 'output_tokens': 12000},
          },
        ),
      );
      await _drainNg(tester);
      expect(find.text('18%'), findsOneWidget);

      // Live mid-turn session.usage with reported context window immediately
      // updates the meter to 72% amber even though pre-turn breakdown was 18%.
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-1', data: {}),
      );
      gateway.debugEmit(
        StreamEvent(
          type: 'session.usage',
          sessionId: 'rt-1',
          data: {
            'usage': {'context_used': 72000, 'context_max': 100000},
          },
        ),
      );
      await _drainNg(tester);
      expect(find.text('72%'), findsOneWidget);
      final progress = tester.widget<ContextUsageBar>(
        find.byType(ContextUsageBar),
      );
      expect(
        progress.color,
        HermesTokens.of(tester.element(find.byType(ContextUsageBar))).warning,
      );

      // Turn finishes (e.g. after compression): fresh breakdown 20% supersedes
      // older 72% session.usage.
      postTurn = true;
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-1',
          data: {'text': 'done'},
        ),
      );
      await _drainNg(tester);
      expect(find.text('20%'), findsOneWidget);
    },
  );

  testWidgets(
    'NextGen discards stale breakdown on chat swap, queues turn-end refresh while in-flight, and suppresses -32601 until reconnect',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      // These tests drive the context meter, so seed the layout of a user
      // who switched context-usage on (it is hidden by default, issue #519).
      SharedPreferences.setMockInitialValues({
        'composer_status_hidden_v1': [
          'cache-hit-rate',
          'running-timer',
          'session-timer',
          'tokens-per-second',
        ],
      });
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final prefs = await SharedPreferences.getInstance();
      final connManager = ConnectionManager(prefs);
      final conn = SavedConnection(
        id: 'ng-lifecycle',
        label: 'Home',
        host: '10.0.0.5',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://10.0.0.5:9119',
        singleLogin: true,
        signInMethod: 'none',
        dashboardProxied: true,
        gatewayProfile: 'work',
      );
      final gateway = _NgGateway(conn, _emptyDashboard());
      final chatAGate = Completer<Map<String, dynamic>>();
      final pollGate = Completer<Map<String, dynamic>>();
      var chatBCalls = 0;
      var failUnsupported = false;

      gateway.onCall = (method, params) async {
        if (method != 'session.context_breakdown') return const {};
        if (failUnsupported) {
          throw JsonRpcError(method, 'Method not found', code: -32601);
        }
        final sid = params['session_id']?.toString();
        if (sid == 'rt-a') return chatAGate.future;
        chatBCalls++;
        if (chatBCalls == 1) {
          return _breakdownPayload(25, label: 'Chat B prompt', tokens: 500);
        }
        if (chatBCalls == 2) return pollGate.future;
        return _breakdownPayload(66, label: 'Chat B final', tokens: 6600);
      };

      final chatA = NgChatController(gateway, sessionId: 'stored-a')
        ..runtimeId = 'rt-a';
      final chatB = NgChatController(gateway, sessionId: 'stored-b')
        ..runtimeId = 'rt-b';
      addTearDown(() {
        chatA.dispose();
        chatB.dispose();
        gateway.dispose();
      });

      final viewKey = GlobalKey();
      await tester.pumpWidget(
        _ngApp(gateway, connManager, NgChatView(key: viewKey, chat: chatA)),
      );
      await _drainNg(tester);

      // Expand on chat A, then swap widget.chat to chat B via didUpdateWidget.
      await tester.tap(find.byKey(const ValueKey('composer-context-meter')));
      await tester.pump();
      await tester.pumpWidget(
        _ngApp(gateway, connManager, NgChatView(key: viewKey, chat: chatB)),
      );
      await _drainNg(tester);

      // Late chat A response must not overwrite chat B.
      chatAGate.complete(_breakdownPayload(91, label: 'Stale A', tokens: 9100));
      await _drainNg(tester);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('91%'), findsNothing);
      // Opening the breakdown on the fresh chat shows chat B's own
      // breakdown — only chat A's late reply had to be dropped.
      if (find
          .byKey(const ValueKey('composer-context-breakdown'))
          .evaluate()
          .isEmpty) {
        await tester.tap(
          find.byKey(const ValueKey('composer-context-breakdown-toggle')),
        );
        await tester.pump();
      }
      expect(find.text('Chat B prompt 500'), findsOneWidget);
      expect(find.text('Stale A 9,100'), findsNothing);

      // Start a turn on chat B, let 5s poll go in flight, end turn mid-flight.
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-b', data: {}),
      );
      await _drainNg(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(chatBCalls, 2);

      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-b',
          data: {'text': 'done'},
        ),
      );
      await _drainNg(tester);
      expect(chatBCalls, 2);

      pollGate.complete(_breakdownPayload(45));
      await _drainNg(tester);
      expect(chatBCalls, 3);
      expect(find.text('66%'), findsOneWidget);

      // Switch handler to -32601 unsupported: one probe marks socket unsupported.
      failUnsupported = true;
      final callsBeforeUnsupported = gateway.calls
          .where((c) => c.$1 == 'session.context_breakdown')
          .length;
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-b', data: {}),
      );
      await _drainNg(tester);
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-b',
          data: {'text': 'done 2'},
        ),
      );
      await _drainNg(tester);
      expect(
        gateway.calls.where((c) => c.$1 == 'session.context_breakdown').length,
        callsBeforeUnsupported + 1,
      );

      // Another turn on the same socket makes ZERO breakdown RPCs.
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-b', data: {}),
      );
      await tester.pump(const Duration(seconds: 6));
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-b',
          data: {'text': 'done 3'},
        ),
      );
      await _drainNg(tester);
      expect(
        gateway.calls.where((c) => c.$1 == 'session.context_breakdown').length,
        callsBeforeUnsupported + 1,
      );

      // Reconnecting with a fresh socket re-enables probing once.
      failUnsupported = false;
      gateway.current = WsClient('http://10.0.0.5:9119');
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-b', data: {}),
      );
      await _drainNg(tester);
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-b',
          data: {'text': 'done 4'},
        ),
      );
      await _drainNg(tester);
      expect(
        gateway.calls.where((c) => c.$1 == 'session.context_breakdown').length,
        callsBeforeUnsupported + 2,
      );
      expect(find.text('66%'), findsOneWidget);
    },
  );

  testWidgets(
    'NextGen breakdown polling pauses, coalesces resume and preserves background turn end',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final conn = SavedConnection(
        id: 'ng-background-poll',
        label: 'Home',
        host: '10.0.0.5',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://10.0.0.5:9119',
        singleLogin: true,
        signInMethod: 'none',
        dashboardProxied: true,
      );
      final gateway = _NgGateway(conn, _emptyDashboard());
      Completer<Map<String, dynamic>>? gate;
      var reads = 0;
      gateway.onCall = (method, _) async {
        if (method != 'session.context_breakdown') return const {};
        reads++;
        return gate?.future ?? Future.value(_breakdownPayload(25));
      };
      final chat = NgChatController(gateway, sessionId: 'stored-poll')
        ..runtimeId = 'rt-poll';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await tester.pumpWidget(_ngApp(gateway, manager, NgChatView(chat: chat)));
      await _drainNg(tester);
      expect(reads, 1);
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-poll', data: {}),
      );
      await _drainNg(tester);
      gate = Completer<Map<String, dynamic>>();
      await tester.pump(const Duration(seconds: 5));
      expect(reads, 2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 20));
      expect(reads, 2);
      // Resume must queue exactly one fresh read behind the held older read.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _drainNg(tester);
      expect(reads, 2);
      final held = gate;
      gate = null;
      held.complete(_breakdownPayload(35));
      await _drainNg(tester);
      expect(reads, 3);
      await tester.pump(const Duration(seconds: 5));
      await _drainNg(tester);
      expect(reads, 4);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-poll',
          data: {'text': 'done'},
        ),
      );
      await _drainNg(tester);
      await tester.pump(const Duration(seconds: 20));
      expect(reads, 4);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _drainNg(tester);
      expect(reads, 5);
      await tester.pump(const Duration(seconds: 10));
      expect(reads, 5, reason: 'idle chat has no periodic poll');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
      expect(reads, 5);
    },
  );

  testWidgets('meter uses green, amber and red context bands', (tester) async {
    for (final percent in [20, 65, 95]) {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: ThemeData.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ComposerContextStatus(
              layout: StatusBarLayout.defaults().setVisible(
                'context-usage',
                true,
              ),
              usage: UsageReading(contextPercent: percent),
              showMenu: false,
              maxHeight: 200,
              onLayout: (_) {},
            ),
          ),
        ),
      );
      final progress = tester.widget<ContextUsageBar>(
        find.byType(ContextUsageBar),
      );
      final tokens = HermesTokens.of(
        tester.element(find.byType(ContextUsageBar)),
      );
      final color = percent >= 90
          ? tokens.danger
          : percent >= 65
          ? tokens.warning
          : tokens.success;
      expect(progress.color, color, reason: '$percent% context band');
    }
  });

  testWidgets(
    'late unsupported result from old socket cannot disable replacement',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      // These tests drive the context meter, so seed the layout of a user
      // who switched context-usage on (it is hidden by default, issue #519).
      SharedPreferences.setMockInitialValues({
        'composer_status_hidden_v1': [
          'cache-hit-rate',
          'running-timer',
          'session-timer',
          'tokens-per-second',
        ],
      });
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final connection = SavedConnection(
        id: 'socket-race',
        label: 'Fixture',
        host: '10.0.0.5',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://10.0.0.5:9119',
        singleLogin: true,
        signInMethod: 'none',
        dashboardProxied: true,
      );
      final gateway = _NgGateway(connection, _emptyDashboard());
      final held = Completer<Map<String, dynamic>>();
      var reads = 0;
      gateway.onCall = (method, _) async {
        if (method != 'session.context_breakdown') return const {};
        reads++;
        if (reads == 1) return held.future;
        return _breakdownPayload(31);
      };
      final chat = NgChatController(gateway, sessionId: 'stored-race')
        ..runtimeId = 'rt-race';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await tester.pumpWidget(_ngApp(gateway, manager, NgChatView(chat: chat)));
      await _drainNg(tester);
      expect(reads, 1);
      gateway.current = WsClient('http://10.0.0.5:9119');
      gateway.debugEmit(
        StreamEvent(type: 'message.start', sessionId: 'rt-race', data: {}),
      );
      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          sessionId: 'rt-race',
          data: {'text': 'done'},
        ),
      );
      await _drainNg(tester);
      held.completeError(
        JsonRpcError(
          'session.context_breakdown',
          'Method not found',
          code: -32601,
        ),
      );
      await _drainNg(tester);
      expect(isContextBreakdownUnsupported(gateway.current), isFalse);
      expect(reads, 2);
      expect(find.text('31%'), findsOneWidget);
    },
  );

  // Issue #519 follow-up: same-State transitions when hiding context-usage
  // while another chip keeps the widget mounted must tear down the breakdown,
  // meter semantics and meter-owned speed widgets, preserve the independent
  // tokens-per-second chip, and reset manual expansion on re-enable.
  for (final compact in [true, false]) {
    testWidgets(
      'same-State visible-expanded -> hidden with remaining chip -> visible '
      '(compact=$compact) removes breakdown/semantics/speed and keeps throughput chip',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          const speed = GenerationSpeed(
            revision: 1,
            models: [
              GenerationSample(
                provider: 'openai',
                model: 'm',
                outputTokens: 200,
                duration: 10,
                calls: 2,
              ),
            ],
            latest: GenerationSample(
              provider: 'openai',
              model: 'm',
              outputTokens: 300,
              duration: 10,
              calls: 1,
            ),
          );
          const reading = UsageReading(
            contextUsed: 25000,
            contextMax: 100000,
            contextPercent: 25,
            avgTps: 42.0,
          );
          const breakdown = ContextReading(
            usable: true,
            contextUsed: 25000,
            contextMax: 100000,
            contextPercent: 25,
            categories: [
              ContextCategory(
                id: 'system',
                label: 'System prompt',
                tokens: 2000,
              ),
            ],
          );

          Widget buildBar(StatusBarLayout layout) => MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: GenerationSpeedScope(
                speed: speed,
                child: ComposerContextStatus(
                  layout: layout,
                  usage: reading,
                  breakdown: breakdown,
                  compact: compact,
                  showMenu: false,
                  maxHeight: 300,
                  onLayout: (_) {},
                ),
              ),
            ),
          );

          final bothVisible = StatusBarLayout.defaults()
              .setVisible('context-usage', true)
              .setVisible('tokens-per-second', true);

          await tester.pumpWidget(buildBar(bothVisible));
          final initialState = tester.state(find.byType(ComposerContextStatus));

          // The breakdown starts folded on any pane; open it.
          expect(
            find.byKey(const ValueKey('composer-context-breakdown')),
            findsNothing,
          );
          await tester.tap(
            find.byKey(const ValueKey('composer-context-breakdown-toggle')),
          );
          await tester.pump();

          // Visible + expanded: meter, breakdown, speed readout/breakdown and
          // independent throughput chip all render.
          expect(
            find.byKey(const ValueKey('composer-context-meter')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('composer-context-breakdown')),
            findsOneWidget,
          );
          expect(find.text('System prompt 2,000'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('composer-generation-speed')),
            findsOneWidget,
          );
          expect(find.text('Last 30.0 tok/s'), findsOneWidget);
          expect(find.text('Session avg · 20.0 tok/s'), findsOneWidget);
          expect(find.text('Output tokens/sec 42 t/s'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    const ValueKey('composer-context-breakdown-toggle'),
                  ),
                )
                .flagsCollection
                .isExpanded,
            Tristate.isTrue,
          );

          // Hide context-usage on the SAME State while tokens-per-second stays
          // enabled so the widget remains mounted.
          final hiddenWithChip = bothVisible.setVisible('context-usage', false);
          await tester.pumpWidget(buildBar(hiddenWithChip));
          expect(
            identical(
              tester.state(find.byType(ComposerContextStatus)),
              initialState,
            ),
            isTrue,
          );
          expect(
            find.byKey(const ValueKey('composer-context-meter')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('composer-context-breakdown-toggle')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('composer-context-breakdown')),
            findsNothing,
          );
          expect(find.byType(ContextUsageBar), findsNothing);
          expect(find.text('Context'), findsNothing);
          expect(find.text('System prompt 2,000'), findsNothing);
          expect(
            find.byKey(const ValueKey('composer-generation-speed')),
            findsNothing,
          );
          expect(find.text('Last 30.0 tok/s'), findsNothing);
          expect(find.text('Session avg · 20.0 tok/s'), findsNothing);
          expect(find.byType(GenerationSpeedLabel), findsNothing);
          expect(find.byType(GenerationSpeedBreakdown), findsNothing);
          // Independent tokens-per-second chip survives unchanged.
          expect(find.text('Output tokens/sec 42 t/s'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('composer-context-status')),
            findsOneWidget,
          );

          // Re-enable context-usage on the SAME State.
          await tester.pumpWidget(buildBar(bothVisible));
          expect(
            identical(
              tester.state(find.byType(ComposerContextStatus)),
              initialState,
            ),
            isTrue,
          );
          expect(
            find.byKey(const ValueKey('composer-context-meter')),
            findsOneWidget,
          );
          expect(find.text('Last 30.0 tok/s'), findsOneWidget);
          expect(find.text('Output tokens/sec 42 t/s'), findsOneWidget);
          if (compact) {
            // Old manual expansion was cleared when hidden; starts folded again.
            expect(
              find.byKey(const ValueKey('composer-context-breakdown')),
              findsNothing,
            );
            expect(
              tester
                  .getSemantics(
                    find.byKey(
                      const ValueKey('composer-context-breakdown-toggle'),
                    ),
                  )
                  .flagsCollection
                  .isExpanded,
              Tristate.isFalse,
            );
            await tester.tap(
              find.byKey(const ValueKey('composer-context-breakdown-toggle')),
            );
            await tester.pump();
            expect(
              find.byKey(const ValueKey('composer-context-breakdown')),
              findsOneWidget,
            );
          } else {
            expect(
              find.byKey(const ValueKey('composer-context-breakdown')),
              findsOneWidget,
            );
          }
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets(
    'same-State visible-expanded -> hidden with showMenu true removes breakdown while keeping Status menu',
    (tester) async {
      const breakdown = ContextReading(
        usable: true,
        contextUsed: 25000,
        contextMax: 100000,
        contextPercent: 25,
        categories: [
          ContextCategory(id: 'system', label: 'System prompt', tokens: 2000),
        ],
      );

      Widget buildBar(StatusBarLayout layout) => MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ComposerContextStatus(
            layout: layout,
            usage: const UsageReading(
              contextUsed: 25000,
              contextMax: 100000,
              contextPercent: 25,
            ),
            breakdown: breakdown,
            compact: true,
            showMenu: true,
            maxHeight: 300,
            onLayout: (_) {},
          ),
        ),
      );

      final visible = StatusBarLayout.defaults().setVisible(
        'context-usage',
        true,
      );
      await tester.pumpWidget(buildBar(visible));
      final state = tester.state(find.byType(ComposerContextStatus));
      await tester.tap(
        find.byKey(const ValueKey('composer-context-breakdown-toggle')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-context-breakdown')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        buildBar(StatusBarLayout.defaults().setVisible('context-usage', false)),
      );
      expect(
        identical(tester.state(find.byType(ComposerContextStatus)), state),
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('composer-context-meter')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('composer-context-breakdown')),
        findsNothing,
      );
      expect(find.text('System prompt 2,000'), findsNothing);
      expect(
        find.byKey(const ValueKey('composer-status-menu')),
        findsOneWidget,
      );

      await tester.pumpWidget(buildBar(visible));
      expect(
        identical(tester.state(find.byType(ComposerContextStatus)), state),
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('composer-context-meter')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-context-breakdown')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'all hidden and showMenu false gives exact zero height; independent cache row follows its own preference',
    (tester) async {
      promptCacheStatusEnabled.value = true;
      addTearDown(() => promptCacheStatusEnabled.value = true);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ComposerContextStatus(
              layout: StatusBarLayout.defaults().setVisible(
                'context-usage',
                false,
              ),
              usage: const UsageReading(
                contextUsed: 20000,
                contextMax: 100000,
                contextPercent: 20,
              ),
              showMenu: false,
              maxHeight: 200,
              onLayout: (_) {},
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(ComposerContextStatus)).height, 0.0);
      expect(
        find.byKey(const ValueKey('composer-context-status')),
        findsNothing,
      );

      // Independent prompt cache row still honours its own setting even when
      // all status items are hidden, and collapses to zero height when turned off.
      final now = tester.binding.clock.now;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ComposerContextStatus(
              layout: StatusBarLayout.defaults().setVisible(
                'context-usage',
                false,
              ),
              usage: const UsageReading(
                contextUsed: 20000,
                contextMax: 100000,
                contextPercent: 20,
              ),
              promptCacheWarmUntil: now().add(const Duration(minutes: 3)),
              cacheNow: now,
              showMenu: false,
              maxHeight: 200,
              onLayout: (_) {},
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-context-meter')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('composer-context-status')),
        findsNothing,
      );

      promptCacheStatusEnabled.value = false;
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsNothing,
      );
      expect(tester.getSize(find.byType(ComposerContextStatus)).height, 0.0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
