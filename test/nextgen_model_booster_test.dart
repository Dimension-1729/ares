// The Models page's quota booster section, driven by a status payload the
// real `model-booster` plugin produced (test/fixtures/model_booster_status.json).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_monitor_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/model_booster.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/models_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/models_page_fixture.dart';

Map<String, dynamic> realStatus() =>
    jsonDecode(
          File('test/fixtures/model_booster_status.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

Map<String, dynamic> withStatus(
  Map<String, dynamic> base,
  Map<String, dynamic> changes,
) => {
  ...base,
  'status': {...base['status'] as Map<String, dynamic>, ...changes},
};

Widget app(
  Widget home, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: NgLocalizationScope(child: child!),
  ),
  home: home,
);

Future<ModelsFixture> open(
  WidgetTester tester, {
  void Function(ModelsFixture)? arrange,
  Size size = const Size(800, 3600),
  Locale locale = const Locale('en'),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fixture = ModelsFixture();
  arrange?.call(fixture);
  addTearDown(fixture.client.close);
  await tester.pumpWidget(
    app(
      NgModelsPage(connection: modelsConnection, client: fixture.client),
      locale: locale,
      scale: scale,
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

class _CountingMonitor extends FreeModelsMonitorService {
  _CountingMonitor(SharedPreferences prefs)
    : super(prefs: prefs, enableLifecycleTimers: false);
  int refreshes = 0;

  @override
  Future<void> refreshAssignmentsOnly() async => refreshes++;
}

Finder inBooster(String text) => find.descendant(
  of: find.byKey(const ValueKey('ng-booster')),
  matching: find.text(text),
);

Finder inBoosterContaining(String text) => find.descendant(
  of: find.byKey(const ValueKey('ng-booster')),
  matching: find.textContaining(text),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  group('status parsing', () {
    test('the plugin\'s real payload is read in full', () {
      final s = NgBoosterStatus.fromJson(realStatus());
      expect(s.state, NgBoosterState.boosting);
      expect(s.observeOnly, isFalse);
      expect(s.horizonHours, 24);
      expect(s.usageFresh, isTrue);
      expect(s.error, isNull); // empty string means no error
      expect(s.active!.target, 'openai-codex/gpt-6.1-sol-900k');
      expect(s.active!.effort, 'high');
      expect(s.active!.remainingPercent, 41.5);
      expect(
        s.active!.windowLabel,
        'Personal (me@example.com) · Weekly',
      );
      expect(s.active!.resetsAt, DateTime.utc(2026, 12, 14, 15));
      expect(
        s.baselineModel,
        'claude-subscription-directsdk-experimental/claude-fable-5-2[1m]',
      );
      expect(s.rules.map((r) => r.id), ['codex-personal', 'kimi-monthly']);
      expect(s.rules[1].eligible, isFalse);
      expect(s.rules[1].reason, 'resets in 28.0 h (> 24 h)');
      expect(s.events.single.action, 'start');
    });

    test('malformed values stay unknown instead of becoming zero', () {
      final json = withStatus(realStatus(), {
        'rules': [
          {
            'id': 'x',
            'window': 'W',
            'target': 'p/m',
            'remaining_percent': 'NaN',
            'resets_at': '2026-12-14T15:00:00', // no offset: rejected
          },
          {'id': 'missing-target', 'window': 'W'},
          'junk',
        ],
        'active': {'rule_id': 'x'}, // no target: not a boost
        'horizon_hours': -3,
      });
      final s = NgBoosterStatus.fromJson(json);
      expect(s.rules, hasLength(1));
      expect(s.rules.single.remainingPercent, isNull);
      expect(s.rules.single.resetsAt, isNull);
      expect(s.active, isNull);
      expect(s.horizonHours, 24);
    });

    test('percentages are clamped and modes default to observe', () {
      final s = NgBoosterStatus.fromJson(
        withStatus(realStatus(), {
          'mode': 'something-new',
          'rules': [
            {
              'id': 'a',
              'window': 'W',
              'target': 'p/m',
              'remaining_percent': 140,
            },
          ],
          'active': null,
        }),
      );
      expect(s.rules.single.remainingPercent, 100);
      expect(s.observeOnly, isTrue);
      expect(s.state, NgBoosterState.observing);
    });

    test('an answer that is not the plugin\'s is refused', () {
      expect(
        () => NgBoosterStatus.fromJson({'status': {}}),
        throwsFormatException,
      );
    });

    test('a plugin that has never run has no status yet', () {
      final s = NgBoosterStatus.fromJson({
        'installed': true,
        'status': null,
        'paused': false,
        'events': [],
      });
      expect(s.hasRun, isFalse);
      expect(s.rules, isEmpty);
    });
  });

  testWidgets('a gateway without the plugin shows no booster section', (
    tester,
  ) async {
    final fixture = await open(tester);
    expect(find.text('QUOTA BOOSTER'), findsNothing);
    expect(find.byKey(const ValueKey('ng-booster-unavailable')), findsNothing);
    expect(fixture.at('/api/plugins/model-booster/status'), hasLength(1));
  });

  testWidgets('an active boost says what is used, why, and what comes back', (
    tester,
  ) async {
    await open(tester, arrange: (f) => f.booster = realStatus());
    expect(find.text('QUOTA BOOSTER'), findsOneWidget);
    expect(inBooster('Boosting'), findsWidgets);
    expect(
      inBooster('Using openai-codex/gpt-6.1-sol-900k at High effort'),
      findsOneWidget,
    );
    expect(
      inBoosterContaining(
        'Personal (me@example.com) · Weekly: 42% left',
      ),
      findsOneWidget,
    );
    expect(
      inBooster(
        'Then back to claude-subscription-directsdk-experimental/claude-fable-5-2[1m]',
      ),
      findsOneWidget,
    );
    // Watched allowances, with the reason a rule is not ready.
    expect(inBooster('Watched allowances'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ng-booster-rule-codex-personal')),
      findsOneWidget,
    );
    expect(inBooster('resets in 28.0 h (> 24 h)'), findsOneWidget);
    expect(inBoosterContaining('80% left'), findsOneWidget);
    // Recent changes.
    expect(inBoosterContaining('Boosted'), findsOneWidget);
    expect(
      inBooster(
        'claude-subscription-directsdk-experimental/claude-fable-5-2[1m] → '
        'openai-codex/gpt-6.1-sol-900k',
      ),
      findsOneWidget,
    );
    expect(inBooster('Pause'), findsOneWidget);
  });

  testWidgets('observe mode, stale usage and a reported problem are said', (
    tester,
  ) async {
    await open(
      tester,
      arrange: (f) => f.booster = withStatus(realStatus(), {
        'mode': 'observe',
        'active': null,
        'usage': {'ok': false, 'fresh': false},
        'error': 'start failed: hermes config set model failed',
      }),
    );
    expect(inBooster('Observe only'), findsOneWidget);
    expect(
      inBooster(
        'Observe only: it logs what it would do and leaves the default model alone.',
      ),
      findsOneWidget,
    );
    expect(
      inBooster(
        'Usage data is missing or out of date, so no new boost will start.',
      ),
      findsOneWidget,
    );
    expect(
      inBoosterContaining('Last run reported a problem: start failed'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('ng-booster-active')), findsNothing);
  });

  testWidgets('a booster that has not run yet cannot be paused', (
    tester,
  ) async {
    await open(
      tester,
      arrange: (f) => f.booster = {
        'installed': true,
        'status': null,
        'paused': false,
        'events': [],
      },
    );
    expect(
      inBooster('The booster hasn\'t run on this gateway yet.'),
      findsOneWidget,
    );
    final toggle = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('ng-booster-toggle')),
    );
    expect(toggle.onPressed, isNull);
  });

  testWidgets('a failed read offers a retry and never shows server detail', (
    tester,
  ) async {
    final fixture = await open(
      tester,
      arrange: (f) => f
        ..booster = realStatus()
        ..boosterStatus = 500,
    );
    expect(
      find.byKey(const ValueKey('ng-booster-unavailable')),
      findsOneWidget,
    );
    expect(find.text('Couldn\'t load the quota booster.'), findsOneWidget);
    expect(find.textContaining('secret-detail'), findsNothing);
    fixture.boosterStatus = 200;
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('ng-booster-unavailable')),
        matching: find.text('Retry'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ng-booster')), findsOneWidget);
  });

  testWidgets('page refresh reloads the booster too', (tester) async {
    final fixture = await open(
      tester,
      arrange: (f) => f.booster = realStatus(),
    );
    expect(fixture.at('/api/plugins/model-booster/status'), hasLength(1));
    await tester.tap(find.byKey(const ValueKey('ng-models-refresh')));
    await tester.pumpAndSettle();
    expect(fixture.at('/api/plugins/model-booster/status'), hasLength(2));
  });

  testWidgets('pause posts once, says so, and re-reads the default model', (
    tester,
  ) async {
    final fixture = await open(
      tester,
      arrange: (f) => f.booster = realStatus(),
    );
    final infoReads = fixture.at('/model/info').length;
    await tester.tap(find.byKey(const ValueKey('ng-booster-toggle')));
    await tester.pumpAndSettle();
    expect(
      fixture.at('/api/plugins/model-booster/pause', 'POST'),
      hasLength(1),
    );
    expect(find.text('Booster paused.'), findsOneWidget);
    expect(inBooster('Paused'), findsOneWidget);
    expect(inBooster('Resume'), findsOneWidget);
    // Even with a stale per-rule flag, no row claims to be boosting.
    expect(inBooster('Boosting'), findsNothing);
    expect(fixture.at('/model/info').length, greaterThan(infoReads));

    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(const ValueKey('ng-booster-toggle')));
    await tester.pumpAndSettle();
    expect(
      fixture.at('/api/plugins/model-booster/resume', 'POST'),
      hasLength(1),
    );
    expect(find.text('Booster resumed.'), findsOneWidget);
  });

  testWidgets('a refused pause says so and keeps the shown state', (
    tester,
  ) async {
    final fixture = await open(
      tester,
      arrange: (f) => f
        ..booster = realStatus()
        ..boosterWriteStatus = 500,
    );
    final infoReads = fixture.at('/model/info').length;
    await tester.tap(find.byKey(const ValueKey('ng-booster-toggle')));
    await tester.pumpAndSettle();
    expect(
      find.text('Couldn\'t change the booster. Try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('secret-detail'), findsNothing);
    expect(inBooster('Pause'), findsOneWidget);
    expect(fixture.at('/model/info').length, infoReads);
  });

  for (final accepted in [true, false]) {
    testWidgets('a ${accepted ? 'pause' : 'refused pause'} '
        '${accepted ? 'tells' : 'does not tell'} the free models monitor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fixture = ModelsFixture()
        ..booster = realStatus()
        ..boosterWriteStatus = accepted ? 200 : 500;
      addTearDown(fixture.client.close);
      final prefs = await SharedPreferences.getInstance();
      final monitor = _CountingMonitor(prefs);
      addTearDown(monitor.dispose);
      final gateway = NextGenGateway(
        modelsConnection,
        dashboard: fixture.client,
      );
      addTearDown(gateway.dispose);
      await tester.pumpWidget(
        app(
          NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [modelsConnection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            freeModelsMonitor: monitor,
            child: NgModelsPage(
              connection: modelsConnection,
              client: fixture.client,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(monitor.refreshes, 0);
      await tester.tap(find.byKey(const ValueKey('ng-booster-toggle')));
      await tester.pumpAndSettle();
      expect(monitor.refreshes, accepted ? 1 : 0);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('answers arriving after the page left are dropped', () async {
    final fixture = ModelsFixture()..booster = realStatus();
    final c = NgModelBoosterController(fixture.client);
    var notified = 0;
    c.addListener(() => notified++);
    final pending = c.load();
    c.dispose();
    await pending;
    expect(notified, 1); // only the synchronous "loading" notification
    fixture.client.close();
  });

  for (final (locale, title) in [
    (const Locale('en'), 'QUOTA BOOSTER'),
    (const Locale('de'), 'KONTINGENT-BOOSTER'),
    (const Locale('ru'), 'УСКОРИТЕЛЬ КВОТ'),
    (const Locale('ar'), 'معزّز الحصة'),
    (const Locale('ja'), 'クォータブースター'),
  ]) {
    testWidgets('fits a narrow phone at large text in $locale', (tester) async {
      await open(
        tester,
        size: const Size(320, 640),
        locale: locale,
        scale: 2,
        arrange: (f) => f.booster = realStatus(),
      );
      expect(tester.takeException(), isNull);
      final list = find.byType(Scrollable).first;
      // The section's label, checked before scrolling past it.
      await tester.scrollUntilVisible(find.text(title), 200, scrollable: list);
      expect(find.text(title), findsOneWidget);
      for (final key in [
        'ng-booster-state',
        'ng-booster-active',
        'ng-booster-rule-kimi-monthly',
        'ng-booster-event-0',
      ]) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey(key)),
          200,
          scrollable: list,
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$locale $key');
      }
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpAndSettle();
    });
  }
}
