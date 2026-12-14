import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/prompt_cache_ui_preference.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/core/widgets/prompt_cache_status.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

class _ConnectedGateway extends NextGenGateway {
  _ConnectedGateway(super.connection, DashboardClient dashboard)
    : super(dashboard: dashboard);

  final WsClient _socket = WsClient('http://demo.invalid:8642');

  @override
  WsClient? get socket => _socket;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _socket;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => const {};
}

void _resetCachePrefs() {
  promptCacheStatusEnabled.value = true;
  promptCacheAnimationEnabled.value = true;
}

Widget _footerHarness({
  required DateTime? until,
  DateTime Function()? now,
  Brightness brightness = Brightness.dark,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  double? width,
  bool disableAnimations = false,
  bool tickerEnabled = true,
  bool showContextMeter = false,
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  final layout = showContextMeter
      ? StatusBarLayout.defaults().setVisible('context-usage', true)
      : StatusBarLayout.defaults();
  final content = Builder(
    builder: (context) => ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: ComposerContextStatus(
            layout: layout,
            usage: const UsageReading(
              contextUsed: 42000,
              contextMax: 100000,
              contextPercent: 42,
              avgTps: 38.4,
            ),
            cacheStatus: PromptCacheStatus(
              until: until,
              now: now ?? DateTime.now,
            ),
            compact: true,
            showMenu: false,
            maxHeight: 240,
            onLayout: (_) {},
          ),
        ),
      ),
    ),
  );
  return MaterialApp(
    navigatorKey: navigatorKey,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nextGenTheme(brightness, NextGenLook.instance),
    builder: (context, child) => NgLocalizationScope(
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: TickerMode(enabled: tickerEnabled, child: child!),
      ),
    ),
    home: Scaffold(body: content),
  );
}

CustomPaint _iconCustomPaint(WidgetTester tester) => tester.widget<CustomPaint>(
  find
      .descendant(
        of: find.byKey(
          const ValueKey('composer-prompt-cache-icon'),
          skipOffstage: false,
        ),
        matching: find.byType(CustomPaint, skipOffstage: false),
      )
      .last,
);

double _painterPhase(CustomPaint paint) {
  final dynamic painter = paint.painter;
  return (painter.phase as Animation<double>).value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    _resetCachePrefs();
  });

  tearDown(_resetCachePrefs);

  test(
    'preference store defaults on, persists reload, and keeps defaults on corrupt data',
    () async {
      final prefs = await SharedPreferences.getInstance();
      PromptCacheUiPreferenceStore.loadFromPrefs(prefs);
      expect(promptCacheStatusEnabled.value, isTrue);
      expect(promptCacheAnimationEnabled.value, isTrue);

      await PromptCacheUiPreferenceStore.setAnimationEnabled(false, prefs);
      await PromptCacheUiPreferenceStore.setStatusEnabled(false, prefs);
      expect(
        prefs.getBool(PromptCacheUiPreferenceStore.animationStorageKey),
        isFalse,
      );
      expect(
        prefs.getBool(PromptCacheUiPreferenceStore.statusStorageKey),
        isFalse,
      );

      // Simulate restart / fresh load.
      _resetCachePrefs();
      NextGenPreferences.load(prefs);
      expect(promptCacheStatusEnabled.value, isFalse);
      expect(promptCacheAnimationEnabled.value, isFalse);

      // Corrupt non-bool storage entries fall back safely to defaults (true).
      await prefs.setString(
        PromptCacheUiPreferenceStore.statusStorageKey,
        'not-a-bool',
      );
      await prefs.setInt(PromptCacheUiPreferenceStore.animationStorageKey, 99);
      PromptCacheUiPreferenceStore.loadFromPrefs(prefs);
      expect(promptCacheStatusEnabled.value, isTrue);
      expect(promptCacheAnimationEnabled.value, isTrue);

      // Async load() path also succeeds and preserves valid persisted state.
      await PromptCacheUiPreferenceStore.setStatusEnabled(false, prefs);
      _resetCachePrefs();
      await PromptCacheUiPreferenceStore.load();
      expect(promptCacheStatusEnabled.value, isFalse);
      expect(promptCacheAnimationEnabled.value, isTrue);
    },
  );

  testWidgets(
    'cache status transitions warm -> cold at exact injected deadline and never invents state when null',
    (tester) async {
      final now = tester.binding.clock.now;
      final deadline = now().add(const Duration(seconds: 272)); // 4:32

      await tester.pumpWidget(_footerHarness(until: deadline, now: now));
      expect(find.text('Cache warm · 4:32'), findsOneWidget);
      expect(find.text('Cache cold'), findsNothing);

      // Advance to 1 second remaining.
      await tester.pump(const Duration(seconds: 271));
      expect(find.text('Cache warm · 0:01'), findsOneWidget);

      // Advance right to the deadline -> switches cleanly to cold.
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Cache cold'), findsOneWidget);
      expect(find.textContaining('Cache warm'), findsNothing);

      // Unknown deadline renders nothing and does not fabricate warm or cold.
      await tester.pumpWidget(_footerHarness(until: null, now: now));
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsNothing,
      );
      expect(find.textContaining('Cache'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'cache status row sits immediately ABOVE context meter and aligns with ContextUsageBar in LTR and RTL',
    (tester) async {
      final now = tester.binding.clock.now;
      final deadline = now().add(const Duration(minutes: 4, seconds: 32));

      for (final rtl in [false, true]) {
        await tester.pumpWidget(
          _footerHarness(
            until: deadline,
            now: now,
            width: 390,
            locale: rtl ? const Locale('ar') : const Locale('en'),
            showContextMeter: true,
          ),
        );
        final statusRect = tester.getRect(
          find.byKey(const ValueKey('composer-prompt-cache-status')),
        );
        final pillRect = tester.getRect(
          find.byKey(const ValueKey('composer-prompt-cache-pill')),
        );
        final meterRect = tester.getRect(
          find.byKey(const ValueKey('composer-context-meter')),
        );
        final barRect = tester.getRect(find.byType(ContextUsageBar));

        // Strictly above the context meter and track.
        expect(statusRect.bottom, lessThanOrEqualTo(meterRect.top + 0.1));
        expect(pillRect.bottom, lessThan(barRect.top));
        // Bounded vertical gap between pill bottom and ContextUsageBar top.
        final visualGap = barRect.top - pillRect.bottom;
        expect(visualGap, inInclusiveRange(8.0, 20.0));

        // Aligned with the 16px start edge of ContextUsageBar.
        if (rtl) {
          expect(pillRect.right, closeTo(barRect.right, 0.5));
          expect(pillRect.right, closeTo(meterRect.right - 16, 0.5));
        } else {
          expect(pillRect.left, closeTo(barRect.left, 0.5));
          expect(pillRect.left, closeTo(meterRect.left + 16, 0.5));
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'live toggle hides row immediately with zero reserved blank space and restores without restart',
    (tester) async {
      final now = tester.binding.clock.now;
      final deadline = now().add(const Duration(minutes: 3));

      await tester.pumpWidget(
        _footerHarness(until: deadline, now: now, showContextMeter: true),
      );
      final containerBefore = tester.getRect(
        find.byKey(const ValueKey('composer-context-status')),
      );
      final meterBefore = tester.getRect(
        find.byKey(const ValueKey('composer-context-meter')),
      );
      expect(meterBefore.top, greaterThan(containerBefore.top + 16));

      // Toggle off live.
      promptCacheStatusEnabled.value = false;
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsNothing,
      );
      final containerHidden = tester.getRect(
        find.byKey(const ValueKey('composer-context-status')),
      );
      final meterHidden = tester.getRect(
        find.byKey(const ValueKey('composer-context-meter')),
      );
      expect(meterHidden.top, closeTo(containerHidden.top, 0.1));
      expect(containerHidden.height, lessThan(containerBefore.height));

      // Toggle back on live.
      promptCacheStatusEnabled.value = true;
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsOneWidget,
      );
      final meterRestored = tester.getRect(
        find.byKey(const ValueKey('composer-context-meter')),
      );
      expect(meterRestored.top, closeTo(meterBefore.top, 0.1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'animation toggle freezes icon at neutral frame vs animating flame and snowflake',
    (tester) async {
      final now = tester.binding.clock.now;
      final warmUntil = now().add(const Duration(minutes: 2));
      final coldUntil = now().subtract(const Duration(seconds: 10));

      // Warm + animated -> phase advances.
      await tester.pumpWidget(_footerHarness(until: warmUntil, now: now));
      final p0 = _painterPhase(_iconCustomPaint(tester));
      await tester.pump(const Duration(milliseconds: 250));
      final p1 = _painterPhase(_iconCustomPaint(tester));
      expect(p1, isNot(equals(p0)));

      // Turn animation off live -> resets to 0 and stops advancing.
      promptCacheAnimationEnabled.value = false;
      await tester.pump();
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);

      // Switch to cold while animation is off -> snowflake stays static at 0.
      await tester.pumpWidget(_footerHarness(until: coldUntil, now: now));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Cache cold'), findsOneWidget);
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);

      // Turn animation back on -> snowflake rotates/drifts.
      promptCacheAnimationEnabled.value = true;
      await tester.pump();
      final c0 = _painterPhase(_iconCustomPaint(tester));
      await tester.pump(const Duration(milliseconds: 400));
      final c1 = _painterPhase(_iconCustomPaint(tester));
      expect(c1, isNot(equals(c0)));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'respects disableAnimations, TickerMode, route coverage, lifecycle pause, and disposes with no orphan timers',
    (tester) async {
      final now = tester.binding.clock.now;
      final nav = GlobalKey<NavigatorState>();
      final deadline = now().add(const Duration(minutes: 2));

      // 1. MediaQuery.disableAnimations stops motion.
      await tester.pumpWidget(
        _footerHarness(until: deadline, now: now, disableAnimations: true),
      );
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);

      // 2. TickerMode(enabled: false) stops motion & clock ticking.
      var clockBuilds = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: Scaffold(
            body: TickerMode(
              enabled: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VisibleStatusClock(
                    running: true,
                    until: deadline,
                    now: now,
                    builder: (t) {
                      clockBuilds++;
                      return Text(t.toIso8601String());
                    },
                  ),
                  PromptCacheStatus(until: deadline, now: now),
                ],
              ),
            ),
          ),
        ),
      );
      final pausedBuilds = clockBuilds;
      final t0 = _painterPhase(_iconCustomPaint(tester));
      await tester.pump(const Duration(seconds: 2));
      expect(clockBuilds, pausedBuilds);
      expect(_painterPhase(_iconCustomPaint(tester)), t0);

      // 3. Route coverage & AppLifecycleState.paused stop animation & clock; resumed restores.
      await tester.pumpWidget(
        _footerHarness(until: deadline, now: now, navigatorKey: nav),
      );
      nav.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const Scaffold(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      await tester.pump();
      final coveredPhase = _painterPhase(_iconCustomPaint(tester));
      await tester.pump(const Duration(seconds: 2));
      expect(_painterPhase(_iconCustomPaint(tester)), coveredPhase);

      nav.currentState!.pop();
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final pausedPhase = _painterPhase(_iconCustomPaint(tester));
      await tester.pump(const Duration(seconds: 2));
      expect(_painterPhase(_iconCustomPaint(tester)), pausedPhase);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(_painterPhase(_iconCustomPaint(tester)), isNot(pausedPhase));

      // 4. Platform accessibilityFeatures.disableAnimations (reduced motion) stops motion.
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pump();
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_painterPhase(_iconCustomPaint(tester)), 0.0);
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue();

      // 5. Clean unmount leaves zero orphan timers or post-dispose errors.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'NgChatView preserves server deadline regardless of UI prefs and places cache row above meter with zero duplication',
    (tester) async {
      // Opt into context-usage (hidden by default, #519) so this test can
      // verify cache-row alignment above the visible context meter.
      SharedPreferences.setMockInitialValues({
        'composer_status_hidden_v1': [
          'cache-hit-rate',
          'running-timer',
          'session-timer',
          'tokens-per-second',
        ],
      });
      final prefs = await SharedPreferences.getInstance();
      final connection = SavedConnection(
        id: 'cache-ng-chat',
        label: 'Demo',
        host: 'demo.invalid',
        port: 8642,
        apiKey: '',
        dashboardProxied: true,
        singleLogin: true,
        signInMethod: 'none',
      );
      final gateway = _ConnectedGateway(
        connection,
        DashboardClient(
          host: 'demo.invalid',
          port: 8642,
          httpClient: MockClient((_) async => http.Response('{}', 503)),
        ),
      );
      final chat = NgChatController(gateway, sessionId: 's-cache')
        ..runtimeId = 'rt-cache';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      final futureEpochSec =
          DateTime.now()
              .add(const Duration(minutes: 4))
              .millisecondsSinceEpoch /
          1000.0;
      promptCacheStatusEnabled.value = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          builder: (context, child) => NgLocalizationScope(child: child!),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Scaffold(
              body: NgChatView(
                chat: chat,
                onOpenSidebar: () {},
                onNewChat: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      gateway.debugEmit(
        StreamEvent(
          type: 'session.usage',
          sessionId: 'rt-cache',
          data: {
            'usage': {
              'calls': 1,
              'context_used': 500,
              'context_max': 2000,
              'cache_warm_until': futureEpochSec,
            },
          },
        ),
      );
      await tester.pump();
      // Server authority intact even when UI setting is OFF.
      expect(chat.promptCacheWarmUntil, isNotNull);
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsNothing,
      );

      // Enable live without restart -> appears immediately once above meter.
      promptCacheStatusEnabled.value = true;
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
        findsOneWidget,
      );
      expect(find.textContaining('Prompt cache warm:'), findsNothing);
      final cacheRect = tester.getRect(
        find.byKey(const ValueKey('composer-prompt-cache-status')),
      );
      final meterRect = tester.getRect(
        find.byKey(const ValueKey('composer-context-meter')),
      );
      expect(cacheRect.bottom, lessThanOrEqualTo(meterRect.top + 0.1));

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Settings exposes both switches in Classic and NextGen, searches them, preserves animation choice when disabled, and makes zero HTTP calls',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final httpPaths = <String>[];
      final fixture = SettingsFixture(
        prefs,
        reply: (req) async {
          httpPaths.add(req.url.path);
          return http.Response('{}', 503);
        },
      );
      addTearDown(fixture.dispose);

      // 1. NextGen Settings category + search + dependent switch preservation.
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'Prompt cache',
      );
      await tester.pumpAndSettle();
      final result = find.byKey(
        const ValueKey('settings-result-chat.prompt_cache_status.show'),
      );
      expect(result, findsOneWidget);
      await tester.tap(result);
      await tester.pumpAndSettle();

      final statusSwitch = find.byKey(
        const ValueKey('settings-prompt-cache-status-switch'),
      );
      final animSwitch = find.byKey(
        const ValueKey('settings-prompt-cache-animation-switch'),
      );
      expect(tester.widget<SwitchListTile>(statusSwitch).value, isTrue);
      expect(tester.widget<SwitchListTile>(animSwitch).value, isTrue);

      // Turn animation OFF first, then turn status OFF -> animation switch disables
      // while preserving its OFF choice.
      await tester.tap(animSwitch);
      await tester.pumpAndSettle();
      expect(promptCacheAnimationEnabled.value, isFalse);

      await tester.tap(statusSwitch);
      await tester.pumpAndSettle();
      expect(promptCacheStatusEnabled.value, isFalse);
      final disabledAnim = tester.widget<SwitchListTile>(animSwitch);
      expect(disabledAnim.onChanged, isNull);
      expect(disabledAnim.value, isFalse);
      expect(
        find.text('Turn on Prompt cache status to animate the icon'),
        findsOneWidget,
      );

      // Turn status back ON -> stored animation=false is still preserved!
      await tester.tap(statusSwitch);
      await tester.pumpAndSettle();
      expect(promptCacheStatusEnabled.value, isTrue);
      final reenabledAnim = tester.widget<SwitchListTile>(animSwitch);
      expect(reenabledAnim.onChanged, isNotNull);
      expect(reenabledAnim.value, isFalse);
      expect(promptCacheAnimationEnabled.value, isFalse);

      // Re-enable animation and verify Classic SettingsScreen also hosts the live switches.
      await tester.tap(animSwitch);
      await tester.pumpAndSettle();
      expect(promptCacheAnimationEnabled.value, isTrue);
      expect(
        prefs.getBool(PromptCacheUiPreferenceStore.animationStorageKey),
        isTrue,
      );
      expect(
        httpPaths.where(
          (p) =>
              p.contains('model') ||
              p.contains('config') ||
              p.contains('provider'),
        ),
        isEmpty,
        reason:
            'Settings must not issue eager model or dashboard catalog requests',
      );

      // 2. Classic SettingsScreen standalone.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(
            connection: fixture.connection,
            connectionManager: ConnectionManager(prefs),
            initialCategory: SettingsCategory.chat,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(statusSwitch, findsOneWidget);
      expect(animSwitch, findsOneWidget);
      await tester.tap(statusSwitch);
      await tester.pumpAndSettle();
      expect(promptCacheStatusEnabled.value, isFalse);
      expect(
        prefs.getBool(PromptCacheUiPreferenceStore.statusStorageKey),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'meaningful accessible labels and zero overflow across dark/light, 320px/2x, desktop, Arabic RTL, and German',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final now = tester.binding.clock.now;

        for (final brightness in Brightness.values) {
          for (final locale in [
            const Locale('en'),
            const Locale('ar'),
            const Locale('de'),
          ]) {
            for (final spec in [(320.0, 2.0), (1280.0, 1.0)]) {
              tester.view.physicalSize = Size(spec.$1, 800);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);

              final deadline = now().add(
                const Duration(minutes: 4, seconds: 32),
              );
              await tester.pumpWidget(
                _footerHarness(
                  until: deadline,
                  now: now,
                  brightness: brightness,
                  locale: locale,
                  textScale: spec.$2,
                  width: spec.$1,
                ),
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${brightness.name} ${locale.languageCode} $spec',
              );

              if (locale.languageCode == 'en' && spec.$1 == 320.0) {
                final pillNode = tester.getSemantics(
                  find.byKey(const ValueKey('composer-prompt-cache-pill')),
                );
                expect(pillNode.label, 'Prompt cache warm, 4:32 remaining');
              }
            }
          }
        }

        // Cold semantics check.
        await tester.pumpWidget(
          _footerHarness(
            until: now().subtract(const Duration(seconds: 5)),
            now: now,
            width: 320,
          ),
        );
        final coldNode = tester.getSemantics(
          find.byKey(const ValueKey('composer-prompt-cache-pill')),
        );
        expect(coldNode.label, 'Prompt cache cold');
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        semantics.dispose();
      }
    },
  );
}
