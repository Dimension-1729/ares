import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/agent_browser_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

void main() {
  late AgentBrowserPlatform originalPlatform;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    originalPlatform = AgentBrowserPlatform.instance;
    AgentBrowserPlatform.enabledNotifier.value = false;
  });

  tearDown(() {
    AgentBrowserPlatform.instance = originalPlatform;
    AgentBrowserPlatform.enabledNotifier.value = false;
  });

  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nextGenTheme(Brightness.dark, NextGenLook()),
    builder: (context, inner) => NgLocalizationScope(child: inner!),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  testWidgets(
    'defaults OFF, toggles preference without gateway work, and clears browsing data',
    (tester) async {
      var clearCalls = 0;
      final platform = AgentBrowserPlatform(
        supportedOverride: true,
        linuxOverride: false,
        clearDataHandler: () async {
          clearCalls++;
        },
      );
      AgentBrowserPlatform.instance = platform;
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        wrap(AgentBrowserSettingsCard(platform: platform, preferences: prefs)),
      );
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        const ValueKey('ng-agent-browser-toggle'),
      );
      expect(tester.widget<Switch>(toggleFinder).value, isFalse);
      expect(NextGenPreferences.agentBrowserEnabled(prefs), isFalse);

      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggleFinder).value, isTrue);
      expect(NextGenPreferences.agentBrowserEnabled(prefs), isTrue);
      expect(AgentBrowserPlatform.enabledNotifier.value, isTrue);

      // Clear browsing data confirmation dialog.
      await tester.tap(
        find.byKey(const ValueKey('ng-agent-browser-clear-data')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ng-agent-browser-clear-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('ng-agent-browser-clear-confirm')),
      );
      await tester.pumpAndSettle();
      expect(clearCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows Not available on Linux with disabled toggle on Linux', (
    tester,
  ) async {
    final linuxPlatform = AgentBrowserPlatform(
      supportedOverride: false,
      linuxOverride: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      wrap(
        AgentBrowserSettingsCard(platform: linuxPlatform, preferences: prefs),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not available on Linux'), findsOneWidget);
    final toggle = tester.widget<Switch>(
      find.byKey(const ValueKey('ng-agent-browser-toggle')),
    );
    expect(toggle.onChanged, isNull);
    expect(
      find.byKey(const ValueKey('ng-agent-browser-clear-data')),
      findsNothing,
    );
  });

  testWidgets(
    'ng.agent_browser is registered in NextGen settings catalogue under device',
    (tester) async {
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);

      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();

      final browser = tester.widget<SettingsBrowser>(
        find.byType(SettingsBrowser),
      );
      final item = browser.items
          .where((i) => i.id == 'ng.agent_browser')
          .firstOrNull;
      expect(item, isNotNull);
      expect(item!.category, SettingsCategory.device);
      expect(tester.takeException(), isNull);
    },
  );
}
