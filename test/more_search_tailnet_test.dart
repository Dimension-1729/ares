import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/parked_automotive.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/widgets/tailnet_connection_card.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:hermes_android/nextgen/ui/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/more_search_capture.dart';
import 'support/settings_fixture.dart';

Widget scopedHarness({
  required SharedPreferences prefs,
  required NextGenGateway gateway,
  required Widget page,
  Locale locale = const Locale('en'),
  double scale = 1,
  GlobalKey? capture,
  ConnectionManager? manager,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  builder: (context, child) => NgLocalizationScope(
    child: MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: NgScope(
        connManager: manager ?? ConnectionManager(prefs),
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: RepaintBoundary(key: capture, child: child!),
      ),
    ),
  ),
  home: page,
);
Widget moreHarness(
  SettingsFixture fixture, {
  Locale locale = const Locale('en'),
  double scale = 1,
  GlobalKey? capture,
}) => scopedHarness(
  prefs: fixture.prefs,
  gateway: fixture.gateway,
  page: NgMorePage(onOpenSession: (_) {}),
  locale: locale,
  scale: scale,
  capture: capture,
);
Finder menuTitle(String title) => find.byWidgetPredicate(
  (widget) => widget is NgRow && widget.title == title,
);
const moreSearch = ValueKey('ng-more-search');
const settingsSearch = ValueKey('settings-search');

void main() {
  setUpAll(loadMoreCaptureFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    TailnetRuntime.instance.resetForTesting();
    nextGenHistoryLinePosition.value = NgHistoryLinePosition.right;
  });
  tearDown(() {
    TailnetRuntime.instance.resetForTesting();
    nextGenHistoryLinePosition.value = NgHistoryLinePosition.right;
  });

  testWidgets(
    'More exposes visible search and filters all local menu entries',
    (tester) async {
      var requests = 0;
      final fixture = SettingsFixture(
        await SharedPreferences.getInstance(),
        reply: (_) async {
          requests++;
          return http.Response('{}', 503);
        },
      );
      addTearDown(fixture.dispose);
      final capture = GlobalKey();
      await tester.pumpWidget(moreHarness(fixture, capture: capture));
      await tester.pumpAndSettle();
      final search = find.byKey(moreSearch);
      expect(search, findsOneWidget);
      final requestBaseline = requests;
      await captureMoreWidget(tester, capture, 'more-initial');
      await tester.enterText(search, '  FrEe    MoDeLs  ');
      await tester.pump();
      expect(find.byKey(const ValueKey('ng-more-free-models')), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-more-discover')), findsNothing);
      expect(find.text(ngL.ng_chats), findsNothing);
      await captureMoreWidget(tester, capture, 'more-filtered');
      await tester.enterText(search, ngL.ng_browse_and_read_installed_skills);
      await tester.pump();
      expect(menuTitle(ngL.ng_skills_library), findsOneWidget);
      await tester.enterText(search, ngL.ng_models_and_providers);
      await tester.pump();
      expect(menuTitle('OpenRouter'), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-more-free-models')), findsOneWidget);
      await tester.enterText(search, 'settings yaml');
      await tester.pump();
      expect(menuTitle(ngL.ng_config_file), findsOneWidget);
      expect(menuTitle(ngL.ng_agents), findsNothing);
      await tester.enterText(search, 'plugins');
      await tester.pump();
      expect(menuTitle(ngL.ng_capabilities), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-more-discover')),
        isParkedAutomotive ? findsNothing : findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('ng-more-server-plugins')),
        findsOneWidget,
      );
      await tester.enterText(search, 'xyzzzz-no-such-menu-item');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('ng-more-search-empty')),
        findsOneWidget,
      );
      expect(find.byType(NgSectionLabel), findsNothing);
      await captureMoreWidget(tester, capture, 'more-empty');
      await tester.tap(find.byKey(const ValueKey('ng-more-search-clear')));
      await tester.pump();
      expect(menuTitle(ngL.ng_archived_chats), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ng-more-skate')),
        400,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.byKey(const ValueKey('ng-more-skate')), findsOneWidget);
      expect(
        requests,
        requestBaseline,
        reason: 'Menu filtering and clearing must not fetch data',
      );
    },
  );

  testWidgets(
    'search keeps unavailable CLI disabled and does not bypass parked gates',
    (tester) async {
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(moreHarness(fixture));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(moreSearch), ngL.ng_release_more_cli);
      await tester.pump();
      expect(
        tester
            .widget<NgRow>(
              find.byKey(const ValueKey('ng-more-cli-unavailable')),
            )
            .onTap,
        isNull,
      );
      await tester.enterText(find.byKey(moreSearch), ngL.ng_discover_title);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('ng-more-discover')),
        isParkedAutomotive ? findsNothing : findsOneWidget,
      );
    },
  );

  testWidgets(
    'query survives owner reload and old callbacks cannot open stale routes',
    (tester) async {
      var callsA = 0;
      var callsB = 0;
      final prefs = await SharedPreferences.getInstance();
      final connection = SavedConnection(
        id: 'same-owner-id',
        label: 'Fixture',
        host: 'demo.invalid',
        port: 8642,
        apiKey: '',
        singleLogin: true,
        signInMethod: 'none',
        gatewayProfile: 'work',
      );
      final a = NextGenGateway(
        connection,
        dashboard: DashboardClient(
          host: 'demo.invalid',
          gatewayProfile: 'work',
          httpClient: MockClient((_) async {
            callsA++;
            return http.Response('{}', 503);
          }),
        ),
      );
      final b = NextGenGateway(
        connection.copyWith(gatewayProfile: 'personal'),
        dashboard: DashboardClient(
          host: 'demo.invalid',
          gatewayProfile: 'personal',
          httpClient: MockClient((_) async {
            callsB++;
            return http.Response('{}', 503);
          }),
        ),
      );
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      Widget app(NextGenGateway gateway) => scopedHarness(
        prefs: prefs,
        gateway: gateway,
        page: NgMorePage(onOpenSession: (_) {}),
      );
      await tester.pumpWidget(app(a));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(moreSearch), 'settings yaml');
      await tester.pump();
      final oldTap = tester.widget<NgRow>(menuTitle(ngL.ng_config_file)).onTap!;
      await tester.pumpWidget(app(b));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byKey(moreSearch)).controller!.text,
        'settings yaml',
      );
      oldTap();
      await tester.pump();
      expect(find.byType(NgConfigPage), findsNothing);
      expect(callsA, 0);
      expect(callsB, 0);
      await tester.tap(menuTitle(ngL.ng_config_file));
      await tester.pumpAndSettle();
      expect(find.byType(NgConfigPage), findsOneWidget);
      expect(callsA, 0);
      expect(callsB, greaterThan(0));
    },
  );

  testWidgets(
    'Escape and Back clear query without trapping normal navigation',
    (tester) async {
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(moreHarness(fixture));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(moreSearch), 'agents');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byKey(moreSearch)).controller!.text,
        isEmpty,
      );
      await tester.enterText(find.byKey(moreSearch), 'plugins');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byKey(moreSearch)).controller!.text,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('localized title search ${locale.toLanguageTag()}', (
      tester,
    ) async {
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(moreHarness(fixture, locale: locale));
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(locale);
      await tester.enterText(find.byKey(moreSearch), l.ng_agents);
      await tester.pump();
      expect(menuTitle(l.ng_agents), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('More narrow RTL at 2x and desktop layout', (tester) async {
    final fixture = SettingsFixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    final capture = GlobalKey();
    for (final size in [const Size(320, 760), const Size(1280, 800)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        moreHarness(
          fixture,
          locale: const Locale('ar'),
          scale: 2,
          capture: capture,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(moreSearch),
        lookupAppLocalizations(const Locale('ar')).ng_agents,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        Directionality.of(tester.element(find.byKey(moreSearch))),
        TextDirection.rtl,
      );
      await captureMoreWidget(
        tester,
        capture,
        size.width < 400 ? 'more-rtl-2x-phone' : 'more-rtl-2x-desktop',
      );
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
    'Settings Tailscale search explicitly explains standard build availability',
    (tester) async {
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      final capture = GlobalKey();
      await tester.pumpWidget(
        scopedHarness(
          prefs: fixture.prefs,
          gateway: fixture.gateway,
          page: const NgSettingsPage(),
          capture: capture,
        ),
      );
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(const Locale('en'));
      for (final word in ['tailscale', 'tailnet', 'VPN']) {
        await tester.enterText(find.byKey(settingsSearch), word);
        await tester.pump();
        expect(
          find.byKey(const ValueKey('settings-result-ng.tailscale')),
          findsOneWidget,
        );
        if (!tailnetNativeBuildEnabled) {
          expect(find.textContaining(l.tailnet_unavailable), findsOneWidget);
        }
        expect(
          find.byType(TailnetConnectionCard),
          findsNothing,
          reason: 'Metadata search must not mount credential-loading controls',
        );
      }
      await captureMoreWidget(
        tester,
        capture,
        'settings-tailnet-search-unavailable',
      );
      await tester.tap(
        find.byKey(const ValueKey('settings-result-ng.tailscale')),
      );
      await tester.pumpAndSettle();
      if (!tailnetNativeBuildEnabled) {
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ng-settings-tailnet-unavailable')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(TailnetConnectionCard), findsNothing);
        expect(
          find.byKey(const Key('connection_tailnet_toggle')),
          findsNothing,
        );
        expect(find.text(l.tailnet_unavailable), findsOneWidget);
        await captureMoreWidget(
          tester,
          capture,
          'settings-tailnet-information-unavailable',
        );
      }
    },
  );

  testWidgets('Settings tailnet item is absent for local device', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final conn = SavedConnection(
      id: 'local-test',
      label: 'Device',
      host: '127.0.0.1',
      port: 8642,
      apiKey: '',
      singleLogin: true,
      signInMethod: SavedConnection.localDeviceSignInMethod,
    );
    final gateway = NextGenGateway(
      conn,
      dashboard: DashboardClient(
        host: '127.0.0.1',
        port: 8642,
        httpClient: MockClient((_) async => http.Response('{}', 503)),
      ),
    );
    addTearDown(gateway.dispose);
    await tester.pumpWidget(
      scopedHarness(
        prefs: prefs,
        gateway: gateway,
        page: const NgSettingsPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(settingsSearch), 'tailnet');
    await tester.pump();
    expect(
      find.byKey(const ValueKey('settings-result-ng.tailscale')),
      findsNothing,
    );
  });

  testWidgets(
    'Settings exposes history line position and changes every choice',
    (tester) async {
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(settingsSearch), 'history line');
      await tester.pump();
      final result = find.byKey(
        const ValueKey('settings-result-ng.chat.historyLine'),
      );
      expect(result, findsOneWidget);
      await tester.tap(result);
      await tester.pumpAndSettle();
      final menu = find.byKey(const ValueKey('ng-history-line-menu'));
      await tester.ensureVisible(menu);
      for (final position in [
        NgHistoryLinePosition.left,
        NgHistoryLinePosition.off,
        NgHistoryLinePosition.right,
      ]) {
        await tester.tap(menu);
        await tester.pumpAndSettle();
        final item = find.byWidgetPredicate(
          (widget) =>
              widget is CheckedPopupMenuItem<NgHistoryLinePosition> &&
              widget.value == position,
        );
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(nextGenHistoryLinePosition.value, position);
        expect(
          fixture.prefs.getString(NextGenPreferences.historyLinePositionKey),
          position.name,
        );
      }
    },
  );

  test(
    'More and history labels are genuinely translated across all 14 ARBs',
    () {
      final files = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.arb'))
          .toList();
      expect(files, hasLength(15));
      final english =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      for (final file in files) {
        final data =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in [
          'ng_more_search',
          'ng_more_search_empty',
          'ng_history_line',
          'ng_history_line_right',
          'ng_history_line_left',
        ]) {
          expect(data[key], isA<String>());
          expect((data[key] as String).trim(), isNotEmpty);
          expect(data[key], isNot(contains('{')));
          if (!file.path.endsWith('app_en.arb')) {
            expect(data[key], isNot(english[key]));
          }
        }
      }
    },
  );
}
