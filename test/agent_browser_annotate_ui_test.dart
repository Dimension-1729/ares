import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_models.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_controller.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/agent_browser_pane.dart';

import 'support/fake_agent_browser_engine.dart';

final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late FakeAgentBrowserEngine fakeEngine;
  late AgentBrowserController controller;
  late AgentBrowserPlatform originalPlatform;

  setUp(() {
    originalPlatform = AgentBrowserPlatform.instance;
    fakeEngine = FakeAgentBrowserEngine(
      supportsRegionScreenshot: true,
      captureHandler: (_) async => _samplePng,
      jsHandler: (script) async {
        if (script.contains('.drain()')) {
          return jsonEncode(<String, Object?>{'events': const <Object?>[]});
        }
        if (script.contains('.beginCapture(') ||
            script.contains('.checkCaptureReady(')) {
          final size = fakeEngine.lastViewportSize ?? const Size(484, 600);
          return jsonEncode(<String, Object?>{
            'ok': true,
            'ready': true,
            'coversSecret': false,
            'viewport': <String, Object?>{
              'innerWidth': size.width,
              'innerHeight': size.height,
              'visualViewportScale': 1.0,
              'visualViewportOffsetLeft': 0.0,
              'visualViewportOffsetTop': 0.0,
            },
          });
        }
        return jsonEncode(<String, Object?>{'ok': true, 'installed': true});
      },
    );
    AgentBrowserPlatform.instance = AgentBrowserPlatform(
      engineFactory: () => fakeEngine,
      supportedOverride: true,
      linuxOverride: false,
    );
    controller = AgentBrowserController(
      initiallyMounted: true,
      actionSettleDelay: Duration.zero,
      annotatePollInterval: Duration.zero,
      annotateCaptureSettleDelay: Duration.zero,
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
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        viewInsets: viewInsets,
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
    'Annotate mode toggles overlay, lists pins in strip, supports note edit/remove and Add to chat hand-off',
    (tester) async {
      await controller.openUrl('https://example.com/pricing');
      fakeEngine.finishLoad('https://example.com/pricing', title: 'Pricing');

      List<AnnotatePin>? handedOffPins;
      String? handedOffUrl;

      tester.view.physicalSize = const Size(1100, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          AgentBrowserLayout(
            controller: controller,
            onAddAnnotationsToChat: (pins, url) async {
              handedOffPins = pins;
              handedOffUrl = url;
            },
            chat: const Center(child: Text('CHAT BODY')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Annotate button visible on supported platform.
      final annotateButton = find.byKey(
        const ValueKey('agent-browser-annotate'),
      );
      expect(annotateButton, findsOneWidget);

      // Start Annotate mode.
      await tester.tap(annotateButton);
      await tester.pumpAndSettle();
      expect(controller.isAnnotating, isTrue);
      expect(
        find.byKey(const ValueKey('agent-browser-annotate-banner')),
        findsOneWidget,
      );
      // Pointer shield must be lifted so taps/drags reach the WebView overlay.
      expect(
        find.byKey(const ValueKey('agent-browser-pointer-shield')),
        findsNothing,
      );

      // State-changing preview.act is refused while Annotate mode is on.
      final actResult = await controller.handleAct(
        const <String, dynamic>{'action': 'click', 'ref': 'btn-go'},
        replayed: false,
        isStillValid: () => true,
      );
      expect(actResult?['success'], isFalse);
      expect(actResult?['error'], 'user_control');

      // Simulate an element pick and an area pick arriving from the overlay.
      await controller.ingestAnnotateDrainPayload(
        jsonEncode(<String, Object?>{
          'events': <Object?>[
            <String, Object?>{
              'type': 'pick-element',
              'rect': <String, Object?>{
                'x': 12,
                'y': 24,
                'width': 120,
                'height': 36,
              },
              'coversSecret': false,
              'identity': <String, Object?>{
                'tag': 'button',
                'selector': 'button.cta',
                'text': 'Start trial',
                'html': '<button class="cta">Start trial</button>',
                'css': <String, Object?>{'color': 'rgb(255, 255, 255)'},
              },
            },
            <String, Object?>{
              'type': 'pick-area',
              'rect': <String, Object?>{
                'x': 50,
                'y': 90,
                'width': 200,
                'height': 80,
              },
              'coversSecret': false,
            },
          ],
        }),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('agent-browser-annotate-strip')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('agent-browser-pin-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('agent-browser-pin-2')), findsOneWidget);
      expect(find.text('Start trial'), findsOneWidget);
      expect(find.text('Add to chat (2)'), findsOneWidget);

      // Edit pin #1's note via the sheet.
      await tester.tap(find.byKey(const ValueKey('agent-browser-pin-1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('agent-browser-pin-note-input')),
        'Increase padding',
      );
      await tester.tap(
        find.byKey(const ValueKey('agent-browser-pin-note-save')),
      );
      await tester.pumpAndSettle();
      expect(controller.annotatePins.first.note, 'Increase padding');
      expect(find.text('Increase padding'), findsOneWidget);

      // Remove pin #1; pin #2 keeps its number (#2).
      await tester.tap(
        find.byKey(const ValueKey('agent-browser-pin-remove-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('agent-browser-pin-1')), findsNothing);
      expect(find.byKey(const ValueKey('agent-browser-pin-2')), findsOneWidget);
      expect(find.text('Add to chat (1)'), findsOneWidget);

      // Tap "Add to chat" -> hands off pin #2, clears strip, leaves Annotate mode.
      await tester.tap(
        find.byKey(const ValueKey('agent-browser-annotate-add-to-chat')),
      );
      await tester.pumpAndSettle();

      expect(handedOffPins, hasLength(1));
      expect(handedOffPins!.single.number, 2);
      expect(handedOffPins!.single.kind, AnnotatePinKind.area);
      expect(handedOffPins!.single.hasScreenshot, isTrue);
      expect(handedOffUrl, 'https://example.com/pricing');
      expect(controller.isAnnotating, isFalse);
      expect(controller.annotatePins, isEmpty);
      expect(
        find.byKey(const ValueKey('agent-browser-annotate-strip')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Annotate banner, pin strip and note sheet fit 320 px width at 2.0x text scale, RTL and keyboard up',
    (tester) async {
      await controller.openUrl('https://example.com/mobile');
      fakeEngine.finishLoad('https://example.com/mobile', title: 'Mobile');
      await controller.startAnnotate();
      await controller.ingestAnnotateDrainPayload(
        jsonEncode(<String, Object?>{
          'events': <Object?>[
            <String, Object?>{
              'type': 'pick-element',
              'rect': <String, Object?>{
                'x': 4,
                'y': 8,
                'width': 100,
                'height': 32,
              },
              'coversSecret': false,
              'identity': <String, Object?>{
                'tag': 'button',
                'selector': 'main>section.hero>button.primary-cta-long-class',
                'text': 'Continue to checkout',
                'html': '<button>Continue</button>',
                'css': <String, Object?>{},
              },
            },
          ],
        }),
      );

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          AgentBrowserLayout(
            controller: controller,
            chat: const Center(child: Text('PHONE')),
          ),
          size: const Size(320, 640),
          locale: const Locale('ar'),
          textScale: 2.0,
          viewInsets: const EdgeInsets.only(bottom: 220),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Open note sheet with keyboard inset active at 320px / 2.0x.
      final pin1 = find.byKey(const ValueKey('agent-browser-pin-1'));
      await tester.ensureVisible(pin1);
      await tester.pumpAndSettle();
      await tester.tap(pin1);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('agent-browser-pin-note-input')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'every ng_h1ba_ l10n key exists across all 14 ARBs with matching placeholders',
    () {
      final dir = Directory('lib/l10n');
      final arbs = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.arb'))
          .toList();
      expect(arbs.length, 15);

      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final keys = en.keys.where((k) => k.startsWith('ng_h1ba_')).toList();
      expect(keys.length, greaterThanOrEqualTo(16));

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
          if (want.isNotEmpty) {
            expect(
              map['@$key'],
              isA<Map<String, dynamic>>(),
              reason: '${file.path}: missing @$key metadata',
            );
          }
        }
      }
    },
  );
}
