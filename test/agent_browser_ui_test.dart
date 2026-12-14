import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_controller.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/agent_browser_pane.dart';

import 'support/fake_agent_browser_engine.dart';

void main() {
  late FakeAgentBrowserEngine fakeEngine;
  late AgentBrowserController controller;
  late AgentBrowserPlatform originalPlatform;

  setUp(() {
    originalPlatform = AgentBrowserPlatform.instance;
    fakeEngine = FakeAgentBrowserEngine();
    AgentBrowserPlatform.instance = AgentBrowserPlatform(
      engineFactory: () => fakeEngine,
      supportedOverride: true,
      linuxOverride: false,
    );
    controller = AgentBrowserController(
      initiallyMounted: true,
      actionSettleDelay: Duration.zero,
    );
  });

  tearDown(() {
    controller.dispose();
    AgentBrowserPlatform.instance = originalPlatform;
  });

  Widget wrap(
    Widget child, {
    Size size = const Size(1100, 760),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook()),
        builder: (context, inner) => NgLocalizationScope(child: inner!),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets(
    'wide layout shows side pane beside chat and handles takeover/hand-back + pointer block',
    (tester) async {
      await controller.openUrl('https://example.com');
      fakeEngine.finishLoad('https://example.com', title: 'Example Domain');

      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          AgentBrowserLayout(
            controller: controller,
            chat: const Center(child: Text('CHAT BODY')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CHAT BODY'), findsOneWidget);
      expect(find.text('Hermes is driving'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agent-browser-take-over')),
        findsOneWidget,
      );

      // Tapping page while Hermes is driving does NOT steal control and shows hint.
      await tester.tap(
        find.byKey(const ValueKey('agent-browser-pointer-shield')),
      );
      await tester.pump();
      expect(controller.isAgentDriving, isTrue);
      expect(fakeEngine.webViewTapCount, 0);
      expect(
        find.byKey(const ValueKey('agent-browser-takeover-hint')),
        findsOneWidget,
      );

      // Explicit takeover switches banner and allows direct taps on WebView.
      await tester.tap(find.byKey(const ValueKey('agent-browser-take-over')));
      await tester.pumpAndSettle();
      expect(controller.isUserInControl, isTrue);
      expect(find.text('You’re in control'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agent-browser-hand-back')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('agent-browser-pointer-shield')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('fake-agent-browser-webview')),
      );
      await tester.pump();
      expect(fakeEngine.webViewTapCount, 1);

      // Hand back returns control to Hermes.
      await tester.tap(find.byKey(const ValueKey('agent-browser-hand-back')));
      await tester.pumpAndSettle();
      expect(controller.isAgentDriving, isTrue);
      expect(find.text('Hermes is driving'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow layout collapses sheet to persistent chip while keeping WebView mounted',
    (tester) async {
      await controller.openUrl('https://example.com');
      fakeEngine.finishLoad('https://example.com', title: 'Example News');

      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          AgentBrowserLayout(
            controller: controller,
            chat: Column(
              children: [
                const Expanded(child: Center(child: Text('PHONE CHAT'))),
                AgentBrowserChip(controller: controller),
              ],
            ),
          ),
          size: const Size(390, 780),
        ),
      );
      await tester.pumpAndSettle();

      // Sheet is expanded initially; collapse it.
      expect(
        find.byKey(const ValueKey('agent-browser-collapse')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('agent-browser-collapse')));
      await tester.pumpAndSettle();

      expect(controller.sheetExpanded, isFalse);
      // WebView stays mounted in the tree (Offstage) so Hermes keeps working.
      expect(
        find.byKey(
          const ValueKey('fake-agent-browser-webview'),
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      // Chip is visible and tapping it reopens the sheet.
      expect(find.byKey(const ValueKey('agent-browser-chip')), findsOneWidget);
      expect(find.text('Example News'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('agent-browser-chip')));
      await tester.pumpAndSettle();
      expect(controller.sheetExpanded, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders without overflow at 320 px width, 2.0 text scale, and Arabic RTL',
    (tester) async {
      await controller.openUrl(
        'https://example.com/very/long/path/that/might/overflow',
      );
      fakeEngine.finishLoad(
        'https://example.com/very/long/path/that/might/overflow',
        title: 'Long Page Title',
      );

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          AgentBrowserLayout(
            controller: controller,
            chat: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AgentBrowserConsentCard(
                    url: 'https://example.com/sign-in',
                    onTurnOn: () {},
                    onNotNow: () {},
                  ),
                  AgentBrowserLinuxNoticeCard(
                    url: 'https://example.com/sign-in',
                    onDismiss: () {},
                  ),
                  AgentBrowserChip(controller: controller),
                ],
              ),
            ),
          ),
          size: const Size(320, 640),
          locale: const Locale('ar'),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Also test collapsed state (chip + consent + linux notice visible at 320px / 2.0x / RTL).
      controller.setSheetExpanded(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'every ng_agent_browser_ l10n key exists across all 14 ARBs with matching placeholders',
    () {
      final dir = Directory('lib/l10n');
      final arbs = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.arb'))
          .toList();
      expect(arbs.length, 14);

      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final keys = en.keys
          .where((k) => k.startsWith('ng_agent_browser_'))
          .toList();
      expect(keys.length, greaterThanOrEqualTo(35));

      final placeholder = RegExp(r'\{(\w+)\}');
      for (final file in arbs) {
        final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in keys) {
          final value = map[key];
          expect(value, isA<String>(), reason: '${file.path}: missing $key');
          expect(
            (value as String).trim(),
            isNotEmpty,
            reason: '${file.path}: empty $key',
          );
          final want = placeholder
              .allMatches(en[key] as String)
              .map((m) => m[1])
              .toSet();
          final got = placeholder.allMatches(value).map((m) => m[1]).toSet();
          expect(
            got,
            want,
            reason: '${file.path}: placeholder mismatch on $key',
          );
        }
      }
    },
  );
}
