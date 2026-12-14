import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_bridge.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_models.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_script.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_controller.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_engine.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/agent_browser_pane.dart';

import 'support/fake_agent_browser_engine.dart';

final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Widget _wrap(Widget child, {Size size = const Size(1100, 760)}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook()),
      builder: (context, inner) => NgLocalizationScope(child: inner!),
      home: Scaffold(body: child),
    ),
  );
}

Future<bool> _hasNode() async {
  final which = await Process.run('which', ['node']);
  return which.exitCode == 0;
}

void main() {
  // ── Finding 1: Bridge raw payload bounds & linear HTML redaction ──────────
  group('Finding 1: bridge bounds and linear/bounded HTML redaction', () {
    test(
      'rejects oversized raw JSON strings and deeply nested JSON before decode while accepting valid double-encoded Android JSON',
      () {
        final oversized =
            '{"events":[{"type":"pick-area","rect":{"x":1,"y":1,"width":10,"height":10},"pad":"${'a' * (AgentBrowserAnnotateBridge.maxRawDrainChars + 1024)}"}]}';
        expect(
          AgentBrowserAnnotateBridge.parseDrainPayload(
            oversized,
            annotateActive: true,
            currentPinCount: 0,
          ),
          isEmpty,
        );

        final deeplyNested = '${'[' * 64}${']' * 64}';
        expect(
          AgentBrowserAnnotateBridge.parseDrainPayload(
            deeplyNested,
            annotateActive: true,
            currentPinCount: 0,
          ),
          isEmpty,
        );

        // Oversized double-encoded string is also rejected before decode.
        final hugeDoubleEncoded = jsonEncode(oversized);
        expect(
          AgentBrowserAnnotateBridge.parseDrainPayload(
            hugeDoubleEncoded,
            annotateActive: true,
            currentPinCount: 0,
          ),
          isEmpty,
        );

        // Valid double-encoded Android payload within limit still parses.
        final innerJson = jsonEncode(<String, Object?>{
          'events': <Object?>[
            <String, Object?>{
              'type': 'pick-area',
              'rect': <String, Object?>{
                'x': 5,
                'y': 6,
                'width': 40,
                'height': 30,
              },
              'coversSecret': false,
            },
          ],
        });
        final parsed = AgentBrowserAnnotateBridge.parseDrainPayload(
          jsonEncode(innerJson),
          annotateActive: true,
          currentPinCount: 0,
        );
        expect(parsed, hasLength(1));
        expect(parsed.single, isA<AnnotatePickAreaEvent>());
      },
    );

    test(
      'handles platform-decoded Map with huge extra keys, many entries, and oversize scalar strings without full traversal',
      () {
        final hugeCss = <String, Object?>{
          for (var i = 0; i < 20000; i++) 'x-junk-$i': 'v$i',
          'color': 'rgb(1, 2, 3) ${'z' * 500000}',
        };
        final hugeHtml =
            '<input type="password" value="hunter2" ${'name=a ' * 40000}';
        final manyEvents = <Object?>[
          <String, Object?>{
            'type': 'pick-element',
            'rect': <String, Object?>{
              'x': 10,
              'y': 10,
              'width': 100,
              'height': 30,
            },
            'coversSecret': false,
            'identity': <String, Object?>{
              'tag': 'input',
              'selector': '#pw${'x' * 500000}',
              'text': 'hello ${'y' * 500000}',
              'html': hugeHtml,
              'css': hugeCss,
            },
          },
          for (var i = 0; i < 50000; i++)
            <String, Object?>{
              'type': 'pick-area',
              'rect': <String, Object?>{
                'x': 1,
                'y': 1,
                'width': 20,
                'height': 20,
              },
            },
        ];
        final hostileMap = <String, Object?>{
          for (var i = 0; i < 20000; i++) 'extra_$i': i,
          'events': manyEvents,
        };

        final parsed = AgentBrowserAnnotateBridge.parseDrainPayload(
          hostileMap,
          annotateActive: true,
          currentPinCount: 0,
        );
        expect(parsed, hasLength(annotateMaxPins));
        final first = parsed.first as AnnotatePickElementEvent;
        expect(first.coversSecret, isTrue);
        expect(first.identity.html, isNot(contains('hunter2')));
        expect(first.identity.html, contains('[redacted]'));
        expect(
          first.identity.html.length,
          lessThanOrEqualTo(annotateHtmlBudget),
        );
        expect(
          first.identity.selector.length,
          lessThanOrEqualTo(annotateMaxSelector),
        );
        expect(first.identity.text.length, lessThanOrEqualTo(annotateMaxText));
        expect(
          first.identity.css['color']!.length,
          lessThanOrEqualTo(annotateMaxCssValue),
        );
      },
    );

    test(
      'redacts unterminated secret tags/textareas and proves sub-quadratic scaling across 16x growth in unterminated HTML',
      () {
        // Correctness on malformed / unterminated HTML.
        final unterminatedInput =
            '<input type="password" value="my-pass-123" name="pw" ';
        final scrubbedInput = AgentBrowserAnnotateBridge.redactUntrustedHtml(
          unterminatedInput,
        );
        expect(scrubbedInput, isNot(contains('my-pass-123')));
        expect(scrubbedInput, contains('[redacted]'));

        final unterminatedTextarea =
            '<textarea name="api_token">SUPER_SECRET_BODY_NO_CLOSE';
        final scrubbedTextarea = AgentBrowserAnnotateBridge.redactUntrustedHtml(
          unterminatedTextarea,
        );
        expect(scrubbedTextarea, isNot(contains('SUPER_SECRET_BODY_NO_CLOSE')));
        expect(scrubbedTextarea, contains('[redacted]'));

        // Warm up JIT.
        for (var i = 0; i < 5; i++) {
          AgentBrowserAnnotateBridge.redactUntrustedHtml(
            '<input ${'name=a ' * 400}',
          );
        }

        // Measure 1x (14 KB), 4x (56 KB), and 16x (224 KB) unterminated tags
        // across 20 entries in a platform-decoded Map payload.
        // Quadratic regex backtracking would grow by ~256x from 1x to 16x
        // (from ~0.9s to >2 minutes per entry). Bounded/linear redaction stays
        // nearly constant/linear.
        int measureMicros(int repeats) {
          final big = '<input ${'name=a ' * repeats}';
          final payload = <String, Object?>{
            'events': <Object?>[
              for (var i = 0; i < 20; i++)
                <String, Object?>{
                  'type': 'pick-element',
                  'rect': <String, Object?>{
                    'x': 1,
                    'y': 1,
                    'width': 10,
                    'height': 10,
                  },
                  'identity': <String, Object?>{'tag': 'div', 'html': big},
                },
            ],
          };
          final sw = Stopwatch()..start();
          final out = AgentBrowserAnnotateBridge.parseDrainPayload(
            payload,
            annotateActive: true,
            currentPinCount: 0,
          );
          sw.stop();
          expect(out, hasLength(20));
          return sw.elapsedMicroseconds;
        }

        final tSmall = measureMicros(2000); // ~14 KB x 20 entries
        final tLarge = measureMicros(32000); // ~224 KB x 20 entries (16x)

        // Compare scaling ratio against quadratic (256x). Using a generous
        // ceiling of max(tSmall * 8, 50_000us) avoids CI flake while strictly
        // rejecting O(n^2) blowups (which would take hundreds of seconds here).
        expect(
          tLarge,
          lessThan(tSmall * 8 + 50000),
          reason:
              '16x payload scaled unsafely: 1x=${tSmall}us vs 16x=${tLarge}us',
        );
      },
    );
  });

  // ── Finding 2: Windows screenshot viewport/zoom validation & secret pad ───
  group('Finding 2: capture-time viewport/zoom validation and padded secret check', () {
    test(
      'mapAnnotateCssRectToCaptureRect fails closed on page zoom, pinch zoom, visual offset, or missing metrics',
      () {
        const rect = AnnotateRect(x: 20, y: 30, width: 100, height: 40);
        const boundary = Size(600, 800);

        // Unzoomed 1:1 viewport maps cleanly with 12px padding.
        final ok = mapAnnotateCssRectToCaptureRect(
          cssRect: rect,
          viewport: const AnnotateViewportMetrics(
            innerWidth: 600,
            innerHeight: 800,
            visualViewportScale: 1.0,
            visualViewportOffsetLeft: 0.0,
            visualViewportOffsetTop: 0.0,
          ),
          boundaryLogicalSize: boundary,
        );
        expect(ok, const Rect.fromLTWH(8, 18, 124, 64));

        // Page zoom out (Ctrl+- -> ZoomFactor 0.8 -> innerWidth 750 vs 600).
        expect(
          mapAnnotateCssRectToCaptureRect(
            cssRect: rect,
            viewport: const AnnotateViewportMetrics(
              innerWidth: 750,
              innerHeight: 1000,
              visualViewportScale: 1.0,
              visualViewportOffsetLeft: 0.0,
              visualViewportOffsetTop: 0.0,
            ),
            boundaryLogicalSize: boundary,
          ),
          isNull,
        );

        // Pinch zoom (visualViewport.scale = 1.5).
        expect(
          mapAnnotateCssRectToCaptureRect(
            cssRect: rect,
            viewport: const AnnotateViewportMetrics(
              innerWidth: 600,
              innerHeight: 800,
              visualViewportScale: 1.5,
              visualViewportOffsetLeft: 0.0,
              visualViewportOffsetTop: 0.0,
            ),
            boundaryLogicalSize: boundary,
          ),
          isNull,
        );

        // Visual viewport panned offset.
        expect(
          mapAnnotateCssRectToCaptureRect(
            cssRect: rect,
            viewport: const AnnotateViewportMetrics(
              innerWidth: 600,
              innerHeight: 800,
              visualViewportScale: 1.0,
              visualViewportOffsetLeft: 20.0,
              visualViewportOffsetTop: 0.0,
            ),
            boundaryLogicalSize: boundary,
          ),
          isNull,
        );

        // Missing or non-positive viewport metrics.
        expect(
          mapAnnotateCssRectToCaptureRect(
            cssRect: rect,
            viewport: null,
            boundaryLogicalSize: boundary,
          ),
          isNull,
        );
        expect(
          AnnotateViewportMetrics.tryParse(const <String, Object?>{
            'innerWidth': 0,
            'innerHeight': 800,
            'visualViewportScale': 1.0,
          }),
          isNull,
        );
      },
    );

    testWidgets(
      'controller fails closed with ambiguousGeometry when page is zoomed and reports omission in UI and prompt',
      (tester) async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        final fakeEngine = FakeAgentBrowserEngine(
          supportsRegionScreenshot: true,
          captureHandler: (_) async => _samplePng,
          jsHandler: (script) async {
            if (script.contains('.beginCapture(') ||
                script.contains('.checkCaptureReady(')) {
              // Report 80% zoomed CSS viewport (innerWidth >> logical boundary).
              return jsonEncode(<String, Object?>{
                'ok': true,
                'ready': true,
                'coversSecret': false,
                'viewport': <String, Object?>{
                  'innerWidth': 1200.0,
                  'innerHeight': 1500.0,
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
        final controller = AgentBrowserController(
          initiallyMounted: true,
          annotatePollInterval: Duration.zero,
          annotateCaptureReadyPollInterval: Duration.zero,
        );
        addTearDown(controller.dispose);

        await controller.openUrl('https://example.com/zoomed');
        fakeEngine.finishLoad('https://example.com/zoomed', title: 'Zoomed');

        await tester.pumpWidget(
          _wrap(
            AgentBrowserLayout(
              controller: controller,
              chat: const Center(child: Text('CHAT')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(await controller.startAnnotate(), isTrue);
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-area',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 20,
                  'width': 100,
                  'height': 40,
                },
                'coversSecret': false,
              },
            ],
          }),
        );
        await tester.pumpAndSettle();

        expect(fakeEngine.capturedRects, isEmpty);
        expect(controller.annotatePins, hasLength(1));
        final pin = controller.annotatePins.single;
        expect(pin.hasScreenshot, isFalse);
        expect(
          pin.screenshotStatus,
          AnnotateScreenshotStatus.ambiguousGeometry,
        );

        expect(
          find.text('Screenshot skipped (page zoom or viewport mismatch)'),
          findsOneWidget,
        );
        final prompt = packageAnnotatePin(pin).prompt;
        expect(
          prompt,
          contains(
            'Screenshot: omitted (page zoom or viewport geometry mismatch).',
          ),
        );
      },
    );

    test(
      'capture-time coversSecret from beginCapture fails closed with redactedSecret without capturing',
      () async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        final fakeEngine = FakeAgentBrowserEngine(
          supportsRegionScreenshot: true,
          captureHandler: (_) async => _samplePng,
          jsHandler: (script) async {
            if (script.contains('.beginCapture(')) {
              return jsonEncode(<String, Object?>{
                'ok': false,
                'coversSecret': true,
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
        final controller = AgentBrowserController(
          initiallyMounted: true,
          annotatePollInterval: Duration.zero,
          annotateCaptureReadyPollInterval: Duration.zero,
        );
        addTearDown(controller.dispose);

        await controller.openUrl('https://example.com/secret-pad');
        expect(await controller.startAnnotate(), isTrue);
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-area',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 20,
                  'width': 100,
                  'height': 40,
                },
                'coversSecret': false,
              },
            ],
          }),
        );

        expect(fakeEngine.capturedRects, isEmpty);
        expect(controller.annotatePins, hasLength(1));
        expect(controller.annotatePins.single.coversSecret, isTrue);
        expect(
          controller.annotatePins.single.screenshotStatus,
          AnnotateScreenshotStatus.redactedSecret,
        );
      },
    );
  });

  // ── Finding 3: Install failure/timeout teardown & forged stale rejection ──
  group('Finding 3: install failure/timeout teardown and forged stale rejection', () {
    test(
      'install timeout invalidates session, tears down immediately, and tears down again if JS install finishes late',
      () async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        final installCompleter = Completer<Object?>();
        var teardownCalls = 0;

        final fakeEngine = FakeAgentBrowserEngine(
          jsHandler: (script) {
            if (script.contains('api.install()')) {
              return installCompleter.future;
            }
            if (script.contains('.teardown()')) {
              teardownCalls++;
              return Future<Object?>.value(
                jsonEncode(<String, Object?>{'ok': true}),
              );
            }
            return Future<Object?>.value(
              jsonEncode(<String, Object?>{'ok': true}),
            );
          },
        );
        AgentBrowserPlatform.instance = AgentBrowserPlatform(
          engineFactory: () => fakeEngine,
          supportedOverride: true,
          linuxOverride: false,
        );
        final controller = AgentBrowserController(
          initiallyMounted: true,
          annotateInstallTimeout: const Duration(milliseconds: 25),
          annotatePollInterval: Duration.zero,
        );
        addTearDown(controller.dispose);

        await controller.openUrl('https://example.com/slow');
        final ok = await controller.startAnnotate();
        expect(ok, isFalse);
        expect(controller.isAnnotating, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(teardownCalls, greaterThanOrEqualTo(1));

        // Now the timed-out JS install completes late -> triggers follow-up teardown.
        final beforeLate = teardownCalls;
        installCompleter.complete(
          jsonEncode(<String, Object?>{'ok': true, 'installed': true}),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(teardownCalls, greaterThan(beforeLate));
        expect(controller.isAnnotating, isFalse);
      },
    );

    test(
      'rejects forged stale or uninstalled install responses and triggers teardown',
      () async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        final responses = <Map<String, Object?>>[
          <String, Object?>{'ok': true, 'stale': true},
          <String, Object?>{'ok': true, 'installed': false},
          <String, Object?>{'ok': true, 'installed': true, 'session': 99999},
        ];

        for (final forged in responses) {
          var teardowns = 0;
          final fakeEngine = FakeAgentBrowserEngine(
            jsHandler: (script) async {
              if (script.contains('api.install()')) {
                return jsonEncode(forged);
              }
              if (script.contains('.teardown()')) {
                teardowns++;
              }
              return jsonEncode(<String, Object?>{'ok': true});
            },
          );
          AgentBrowserPlatform.instance = AgentBrowserPlatform(
            engineFactory: () => fakeEngine,
            supportedOverride: true,
            linuxOverride: false,
          );
          final controller = AgentBrowserController(
            initiallyMounted: true,
            annotatePollInterval: Duration.zero,
          );

          await controller.openUrl('https://example.com/forged');
          final started = await controller.startAnnotate();
          await Future<void>.delayed(const Duration(milliseconds: 5));
          expect(started, isFalse, reason: 'should reject $forged');
          expect(controller.isAnnotating, isFalse);
          expect(teardowns, greaterThanOrEqualTo(1));
          controller.dispose();
        }
      },
    );

    test(
      'JS install/teardown ignores hostile window.__aresAnnotateSession globals',
      () async {
        if (!await _hasNode()) return;
        final installCode = AgentBrowserAnnotateScript.buildInstallCall(1);
        final teardownCode = AgentBrowserAnnotateScript.buildTeardownCall(2);
        final runner =
            '''
class FakeEl {
  constructor(tag) {
    this.tagName = tag.toUpperCase();
    this.children = [];
    this.isConnected = true;
    this.style = { setProperty() {}, getPropertyValue() { return ''; } };
  }
  setAttribute() {}
  appendChild(c) { this.children.push(c); return c; }
  addEventListener() {}
  removeEventListener() {}
  attachShadow() { return new FakeEl('shadow'); }
  remove() { this.isConnected = false; }
}
const hosts = [];
const root = new FakeEl('html');
const document = {
  documentElement: root,
  body: new FakeEl('body'),
  createElement(tag) {
    const el = new FakeEl(tag);
    if (tag === 'ares-annotate') hosts.push(el);
    return el;
  },
  querySelectorAll(sel) {
    if (sel === 'ares-annotate') return hosts.filter(h => h.isConnected);
    return [];
  },
  addEventListener() {},
  removeEventListener() {}
};
const window = {
  __aresAnnotateSession: 1e300,
  addEventListener() {},
  removeEventListener() {},
  requestAnimationFrame() { return 1; },
  cancelAnimationFrame() {}
};
const installed = JSON.parse(eval(${jsonEncode(installCode)}));
// Hostile page wipes window.__aresAnnotate reference before teardown.
window.__aresAnnotate = null;
window.__aresAnnotateSession = 1e300;
const tornDown = JSON.parse(eval(${jsonEncode(teardownCode)}));
const remainingHosts = document.querySelectorAll('ares-annotate').length;
process.stdout.write(JSON.stringify({ installed, tornDown, remainingHosts }));
''';
        final proc = await Process.run('node', ['-e', runner]);
        expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
        final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;
        final installed = out['installed'] as Map<String, dynamic>;
        expect(installed['ok'], isTrue);
        expect(installed['installed'], isTrue);
        expect(installed['stale'], isNull);
        expect(out['remainingHosts'], 0);
      },
    );
  });

  // ── Finding 4: Stop polling/capture on unmount or app background ──────────
  group(
    'Finding 4: lifecycle stop and generation fences on background/unmount',
    () {
      test(
        'setAppForeground(false) and setViewMounted(false) stop poll timer, teardown overlay, and refuse startAnnotate',
        () async {
          final originalPlatform = AgentBrowserPlatform.instance;
          addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

          var drainCalls = 0;
          var teardownCalls = 0;
          final fakeEngine = FakeAgentBrowserEngine(
            jsHandler: (script) async {
              if (script.contains('.drain()')) {
                drainCalls++;
                return jsonEncode(<String, Object?>{
                  'events': const <Object?>[],
                });
              }
              if (script.contains('.teardown()')) {
                teardownCalls++;
              }
              return jsonEncode(<String, Object?>{
                'ok': true,
                'installed': true,
              });
            },
          );
          AgentBrowserPlatform.instance = AgentBrowserPlatform(
            engineFactory: () => fakeEngine,
            supportedOverride: true,
            linuxOverride: false,
          );
          final controller = AgentBrowserController(
            initiallyMounted: true,
            initiallyForeground: true,
            annotatePollInterval: const Duration(milliseconds: 10),
          );
          addTearDown(controller.dispose);

          await controller.openUrl('https://example.com/live');
          expect(await controller.startAnnotate(), isTrue);
          await Future<void>.delayed(const Duration(milliseconds: 35));
          expect(drainCalls, greaterThanOrEqualTo(1));

          // Backgrounding immediately stops Annotate and halts polling.
          controller.setAppForeground(false);
          expect(controller.isAnnotating, isFalse);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(teardownCalls, greaterThanOrEqualTo(1));
          final drainsAfterBackground = drainCalls;
          await Future<void>.delayed(const Duration(milliseconds: 35));
          expect(drainCalls, drainsAfterBackground);
          expect(await controller.startAnnotate(), isFalse);

          // Resume foreground and restart, then unmount view.
          controller.setAppForeground(true);
          expect(await controller.startAnnotate(), isTrue);
          final teardownsBeforeUnmount = teardownCalls;
          controller.setViewMounted(false);
          expect(controller.isAnnotating, isFalse);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(teardownCalls, greaterThan(teardownsBeforeUnmount));
          final drainsAfterUnmount = drainCalls;
          await Future<void>.delayed(const Duration(milliseconds: 35));
          expect(drainCalls, drainsAfterUnmount);
          expect(await controller.startAnnotate(), isFalse);
        },
      );

      test(
        'backgrounding mid-capture cancels pending capture via generation fence without adding a pin',
        () async {
          final originalPlatform = AgentBrowserPlatform.instance;
          addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

          final beginCompleter = Completer<Object?>();
          final fakeEngine = FakeAgentBrowserEngine(
            supportsRegionScreenshot: true,
            captureHandler: (_) async => _samplePng,
            jsHandler: (script) {
              if (script.contains('.beginCapture(')) {
                return beginCompleter.future;
              }
              return Future<Object?>.value(
                jsonEncode(<String, Object?>{'ok': true, 'installed': true}),
              );
            },
          );
          AgentBrowserPlatform.instance = AgentBrowserPlatform(
            engineFactory: () => fakeEngine,
            supportedOverride: true,
            linuxOverride: false,
          );
          final controller = AgentBrowserController(
            initiallyMounted: true,
            annotatePollInterval: Duration.zero,
            annotateCaptureReadyPollInterval: Duration.zero,
          );
          addTearDown(controller.dispose);

          await controller.openUrl('https://example.com/mid');
          expect(await controller.startAnnotate(), isTrue);

          final pendingIngest = controller.ingestAnnotateDrainPayload(
            jsonEncode(<String, Object?>{
              'events': <Object?>[
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 10,
                    'y': 10,
                    'width': 50,
                    'height': 50,
                  },
                  'coversSecret': false,
                },
              ],
            }),
          );

          // Background while beginCapture is in flight.
          controller.setAppForeground(false);
          beginCompleter.complete(
            jsonEncode(<String, Object?>{
              'ok': true,
              'ready': true,
              'coversSecret': false,
              'viewport': <String, Object?>{
                'innerWidth': 600,
                'innerHeight': 800,
                'visualViewportScale': 1.0,
              },
            }),
          );
          await pendingIngest;

          expect(fakeEngine.capturedRects, isEmpty);
          expect(controller.annotatePins, isEmpty);
        },
      );
    },
  );

  // ── Finding 5: No lost pins during async staging & preserve on failure ────
  group(
    'Finding 5: preserve newly picked pins during async staging and on failure',
    () {
      test(
        'completeAnnotateFlush(flushedPinIds) removes only flushed pins and keeps newer pins',
        () async {
          final originalPlatform = AgentBrowserPlatform.instance;
          addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

          final fakeEngine = FakeAgentBrowserEngine(
            supportsRegionScreenshot: false,
            jsHandler: (_) async =>
                jsonEncode(<String, Object?>{'ok': true, 'installed': true}),
          );
          AgentBrowserPlatform.instance = AgentBrowserPlatform(
            engineFactory: () => fakeEngine,
            supportedOverride: true,
            linuxOverride: false,
          );
          final controller = AgentBrowserController(
            initiallyMounted: true,
            annotatePollInterval: Duration.zero,
          );
          addTearDown(controller.dispose);

          await controller.openUrl('https://example.com/a');
          expect(await controller.startAnnotate(), isTrue);
          await controller.ingestAnnotateDrainPayload(
            jsonEncode(<String, Object?>{
              'events': <Object?>[
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 1,
                    'y': 1,
                    'width': 20,
                    'height': 20,
                  },
                },
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 30,
                    'y': 30,
                    'width': 20,
                    'height': 20,
                  },
                },
              ],
            }),
          );
          expect(controller.annotatePins.map((p) => p.id), [
            'annotate-1',
            'annotate-2',
          ]);

          await controller.completeAnnotateFlush(
            flushedPinIds: const <String>['annotate-1'],
          );
          expect(controller.annotatePins.map((p) => p.id), ['annotate-2']);
        },
      );

      testWidgets(
        'AgentBrowserPane freezes pick ingestion while staging and preserves pins when staging fails',
        (tester) async {
          final originalPlatform = AgentBrowserPlatform.instance;
          addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

          final fakeEngine = FakeAgentBrowserEngine(
            supportsRegionScreenshot: false,
            jsHandler: (_) async =>
                jsonEncode(<String, Object?>{'ok': true, 'installed': true}),
          );
          AgentBrowserPlatform.instance = AgentBrowserPlatform(
            engineFactory: () => fakeEngine,
            supportedOverride: true,
            linuxOverride: false,
          );
          final controller = AgentBrowserController(
            initiallyMounted: true,
            annotatePollInterval: Duration.zero,
          );
          addTearDown(controller.dispose);

          await controller.openUrl('https://example.com/stage');
          fakeEngine.finishLoad('https://example.com/stage', title: 'Stage');
          expect(await controller.startAnnotate(), isTrue);
          await controller.ingestAnnotateDrainPayload(
            jsonEncode(<String, Object?>{
              'events': <Object?>[
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 1,
                    'y': 1,
                    'width': 20,
                    'height': 20,
                  },
                },
              ],
            }),
          );

          final stageGate = Completer<void>();
          await tester.pumpWidget(
            _wrap(
              AgentBrowserLayout(
                controller: controller,
                onAddAnnotationsToChat: (_, _) => stageGate.future,
                chat: const Center(child: Text('CHAT')),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Tap Add to chat -> enters staging freeze.
          await tester.tap(
            find.byKey(const ValueKey('agent-browser-annotate-add-to-chat')),
          );
          await tester.pump();

          // While staging is awaiting, incoming picks are frozen (ignored, not lost later).
          await controller.ingestAnnotateDrainPayload(
            jsonEncode(<String, Object?>{
              'events': <Object?>[
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 50,
                    'y': 50,
                    'width': 20,
                    'height': 20,
                  },
                },
              ],
            }),
          );
          expect(controller.annotatePins, hasLength(1));

          // Fail staging -> pin #1 is preserved and annotate unfreezes.
          stageGate.completeError(
            const AttachmentDraftException('Composer busy'),
          );
          await tester.pumpAndSettle();
          expect(controller.annotatePins, hasLength(1));
          expect(controller.annotatePins.single.id, 'annotate-1');
          expect(controller.isAnnotating, isTrue);

          // After failed staging unfreezes, new picks work again.
          await controller.ingestAnnotateDrainPayload(
            jsonEncode(<String, Object?>{
              'events': <Object?>[
                <String, Object?>{
                  'type': 'pick-area',
                  'rect': <String, Object?>{
                    'x': 60,
                    'y': 60,
                    'width': 20,
                    'height': 20,
                  },
                },
              ],
            }),
          );
          expect(controller.annotatePins, hasLength(2));
        },
      );
    },
  );

  // ── Finding 6: Recheck LIVE attachment count & byte cap before commit ─────
  group('Finding 6: live draft cap recheck and cache cleanup on failure', () {
    AttachmentDraft fakeDraft(int index, {int bytes = 1024}) => AttachmentDraft(
      id: 'existing-$index',
      name: 'photo-$index.png',
      mediaType: 'image/png',
      kind: AttachmentDraftKind.image,
      byteLength: bytes,
      cachedPath: '/tmp/does-not-exist-$index.png',
    );

    AnnotatePin capturedPin(int n) => AnnotatePin(
      id: 'annotate-$n',
      number: n,
      kind: AnnotatePinKind.area,
      rect: const AnnotateRect(x: 10, y: 10, width: 40, height: 40),
      pageUrl: 'https://example.com/',
      pageTitle: 'Ex',
      pngBytes: _samplePng,
      screenshotStatus: AnnotateScreenshotStatus.captured,
    );

    test(
      'rechecks live draft count right before commit and cleans up all prepared cache files when concurrent paste pushes count over cap',
      () async {
        final tmp = await Directory.systemTemp.createTemp(
          'ares_live_count_race_',
        );
        addTearDown(() async {
          if (await tmp.exists()) await tmp.delete(recursive: true);
        });
        final service = AttachmentDraftService(
          cacheDirectoryProvider: () async => tmp,
        );

        final liveDrafts = <AttachmentDraft>[
          for (var i = 0; i < 8; i++) fakeDraft(i),
        ];
        var checkCount = 0;
        var committed = false;

        await expectLater(
          () => stageAgentBrowserAnnotations(
            pins: <AnnotatePin>[capturedPin(1), capturedPin(2)],
            pageUrl: 'https://example.com/',
            service: service,
            existing: List<AttachmentDraft>.of(liveDrafts),
            liveExisting: () => liveDrafts,
            check: () {
              checkCount++;
              // Right before commit (3rd check: after both crops prepared),
              // a concurrent paste adds one more draft -> 9 + 2 = 11 > 10!
              if (checkCount == 3) {
                liveDrafts.add(fakeDraft(99));
              }
            },
            commit: (_, _) => committed = true,
          ),
          throwsA(isA<AttachmentDraftException>()),
        );

        expect(committed, isFalse);
        expect(tmp.listSync(), isEmpty);
      },
    );

    test(
      'rechecks live aggregate byte cap right before commit and deletes prepared cache files on overflow',
      () async {
        final tmp = await Directory.systemTemp.createTemp(
          'ares_live_bytes_race_',
        );
        addTearDown(() async {
          if (await tmp.exists()) await tmp.delete(recursive: true);
        });
        final service = AttachmentDraftService(
          cacheDirectoryProvider: () async => tmp,
        );

        final liveDrafts = <AttachmentDraft>[fakeDraft(0, bytes: 100)];
        var checkCount = 0;
        var committed = false;

        await expectLater(
          () => stageAgentBrowserAnnotations(
            pins: <AnnotatePin>[capturedPin(1)],
            pageUrl: 'https://example.com/',
            service: service,
            existing: List<AttachmentDraft>.of(liveDrafts),
            liveExisting: () => liveDrafts,
            maxTotalBytes: 2048,
            check: () {
              checkCount++;
              // After crop prepared, a concurrent drop fills the byte cap.
              if (checkCount == 2) {
                liveDrafts.add(fakeDraft(1, bytes: 2000));
              }
            },
            commit: (_, _) => committed = true,
          ),
          throwsA(isA<AttachmentDraftException>()),
        );

        expect(committed, isFalse);
        expect(tmp.listSync(), isEmpty);
      },
    );
  });

  // ── Finding 7: Negative/offscreen rect intersection & JS/Dart consistency ─
  group('Finding 7: offscreen rect intersection and JS/Dart geometry consistency', () {
    test(
      'Dart parseBoundedRect and AnnotateRect.padded intersect negative edges and reject non-finite/empty/offscreen rects',
      () {
        // Tall element scrolled 800px above viewport: visible slice is y 0..200.
        final clipped = AgentBrowserAnnotateBridge.parseBoundedRect(
          const <String, Object?>{
            'x': 0,
            'y': -800,
            'width': 600,
            'height': 1000,
          },
        );
        expect(
          clipped,
          const AnnotateRect(x: 0, y: 0, width: 600, height: 200),
        );

        final corner = AgentBrowserAnnotateBridge.parseBoundedRect(
          const <String, Object?>{
            'x': -50,
            'y': -20,
            'width': 200,
            'height': 100,
          },
        );
        expect(corner, const AnnotateRect(x: 0, y: 0, width: 150, height: 80));

        // Fully offscreen, empty, negative size, non-finite, or overflowing.
        expect(
          AgentBrowserAnnotateBridge.parseBoundedRect(const <String, Object?>{
            'x': 0,
            'y': -1200,
            'width': 600,
            'height': 1000,
          }),
          isNull,
        );
        expect(
          AgentBrowserAnnotateBridge.parseBoundedRect(const <String, Object?>{
            'x': 10,
            'y': 10,
            'width': -20,
            'height': 20,
          }),
          isNull,
        );
        expect(
          AgentBrowserAnnotateBridge.parseBoundedRect(<String, Object?>{
            'x': double.nan,
            'y': 10,
            'width': 20,
            'height': 20,
          }),
          isNull,
        );
        expect(
          AgentBrowserAnnotateBridge.parseBoundedRect(<String, Object?>{
            'x': double.infinity,
            'y': 10,
            'width': 20,
            'height': 20,
          }),
          isNull,
        );

        // Padding near origin intersects instead of shifting right/down.
        final paddedNearOrigin = const AnnotateRect(
          x: 4,
          y: 4,
          width: 100,
          height: 40,
        ).padded(12, 500, 500);
        expect(
          paddedNearOrigin,
          const AnnotateRect(x: 0, y: 0, width: 116, height: 56),
        );
      },
    );

    test(
      'JS box() and padViewportRect() match Dart geometry for negative/offscreen and invalid elements',
      () async {
        if (!await _hasNode()) return;
        final runner =
            '''
const factory = ${AgentBrowserAnnotateScript.source};
class FakeEl {
  constructor(tag, rect) {
    this.nodeType = 1;
    this.tagName = tag.toUpperCase();
    this._rect = rect;
    this.children = [];
    this.listeners = {};
    this.isConnected = true;
    this.style = { props: {}, setProperty(k, v) { this.props[k] = String(v); }, getPropertyValue(k) { return this.props[k] || ''; } };
  }
  get textContent() { return 'Section'; }
  set textContent(v) {}
  getAttribute() { return null; }
  setAttribute() {}
  hasAttribute() { return false; }
  getAttributeNames() { return []; }
  appendChild(c) { this.children.push(c); return c; }
  addEventListener(t, fn) { (this.listeners[t] = this.listeners[t] || []).push(fn); }
  removeEventListener() {}
  dispatch(t, ev) { for (const fn of (this.listeners[t] || []).slice()) fn(ev); }
  attachShadow() { return new FakeEl('shadow', { left: 0, top: 0, width: 0, height: 0 }); }
  getBoundingClientRect() { return this._rect; }
  cloneNode() { return this; }
  querySelectorAll() { return []; }
  get outerHTML() { return '<section>Section</section>'; }
}
const root = new FakeEl('html', { left: 0, top: 0, width: 800, height: 600 });
const body = new FakeEl('body', { left: 0, top: 0, width: 800, height: 600 });
root.appendChild(body);
const partial = new FakeEl('section', { left: 0, top: -800, width: 600, height: 1000 });
const offscreen = new FakeEl('div', { left: 0, top: -1200, width: 600, height: 1000 });
const empty = new FakeEl('div', { left: 10, top: 10, width: 0, height: 20 });
body.appendChild(partial);
body.appendChild(offscreen);
body.appendChild(empty);

let hostEl = null;
let hit = partial;
const doc = {
  documentElement: root,
  body,
  scrollingElement: { scrollLeft: 0, scrollTop: 0 },
  createElement(tag) {
    const e = new FakeEl(tag, { left: 0, top: 0, width: 0, height: 0 });
    if (tag === 'ares-annotate') hostEl = e;
    return e;
  },
  querySelectorAll() { return []; },
  elementFromPoint() { return hit; },
  addEventListener() {},
  removeEventListener() {}
};
const win = {
  innerWidth: 800,
  innerHeight: 600,
  scrollX: 0,
  scrollY: 0,
  addEventListener() {},
  removeEventListener() {},
  requestAnimationFrame() { return 1; },
  cancelAnimationFrame() {}
};
const api = factory(doc, win);
api.install();
for (const target of [partial, offscreen, empty]) {
  hit = target;
  hostEl.dispatch('mousedown', { button: 0, clientX: 50, clientY: 50, preventDefault() {}, stopPropagation() {} });
  hostEl.dispatch('mouseup', { button: 0, clientX: 51, clientY: 51, preventDefault() {}, stopPropagation() {} });
}
const events = api.drain();
const begin = api.beginCapture({ x: 4, y: 4, width: 100, height: 40 }, 1, 7);
api.teardown();
process.stdout.write(JSON.stringify({ events, paddedRect: begin.paddedRect }));
''';
        final proc = await Process.run('node', ['-e', runner]);
        expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
        final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;
        final events = (out['events'] as List).cast<Map<String, dynamic>>();
        // Only the partially visible element emits an event; offscreen & empty are rejected.
        expect(events, hasLength(1));
        final rect = events.single['rect'] as Map<String, dynamic>;
        expect(rect['x'], 0);
        expect(rect['y'], 0);
        expect(rect['width'], 600);
        expect(rect['height'], 200);

        final padded = out['paddedRect'] as Map<String, dynamic>;
        expect(padded['x'], 0);
        expect(padded['y'], 0);
        expect(padded['width'], 116);
        expect(padded['height'], 56);
      },
    );
  });

  // ── Finding 8: Bounded paint-ready handshake + Flutter paint consideration ─
  group('Finding 8: paint-ready handshake and Flutter paint fail-closed', () {
    test(
      'JS beginCapture requires two animation frames before checkCaptureReady reports ready, and endCapture cancels pending rAFs',
      () async {
        if (!await _hasNode()) return;
        final runner =
            '''
const factory = ${AgentBrowserAnnotateScript.source};
class FakeEl {
  constructor(tag) {
    this.tagName = tag.toUpperCase();
    this.children = [];
    this.isConnected = true;
    this.style = { setProperty() {}, getPropertyValue() { return ''; } };
  }
  setAttribute() {}
  appendChild(c) { this.children.push(c); return c; }
  addEventListener() {}
  removeEventListener() {}
  attachShadow() { return new FakeEl('shadow'); }
  remove() { this.isConnected = false; }
}
const root = new FakeEl('html');
const rafQueue = [];
const doc = {
  documentElement: root,
  body: new FakeEl('body'),
  createElement(tag) { return new FakeEl(tag); },
  querySelectorAll() { return []; },
  addEventListener() {},
  removeEventListener() {}
};
const win = {
  innerWidth: 800,
  innerHeight: 600,
  addEventListener() {},
  removeEventListener() {},
  requestAnimationFrame(fn) { rafQueue.push(fn); return rafQueue.length; },
  cancelAnimationFrame() {}
};
const api = factory(doc, win);
api.install();
// Drain loop's initial rAF separately.
rafQueue.length = 0;

const rect = { x: 20, y: 20, width: 100, height: 40 };
const b1 = api.beginCapture(rect, 1, 42);
const c0 = api.checkCaptureReady(42, rect);
// Run 1st rAF -> still NOT ready.
rafQueue.shift()();
const c1 = api.checkCaptureReady(42, rect);
// Run 2nd rAF -> now READY!
rafQueue.shift()();
const c2 = api.checkCaptureReady(42, rect);

// Start a 2nd capture and cancel with endCapture before 2nd rAF -> stays stale/unready.
const b2 = api.beginCapture(rect, 2, 43);
rafQueue.shift()();
api.endCapture();
if (rafQueue.length) rafQueue.shift()();
const cCancelled = api.checkCaptureReady(43, rect);

api.teardown();
process.stdout.write(JSON.stringify({ b1, c0, c1, c2, b2, cCancelled }));
''';
        final proc = await Process.run('node', ['-e', runner]);
        expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
        final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;
        expect((out['b1'] as Map)['ready'], isFalse);
        expect((out['c0'] as Map)['ready'], isFalse);
        expect((out['c1'] as Map)['ready'], isFalse);
        expect((out['c2'] as Map)['ready'], isTrue);
        expect((out['c2'] as Map)['captureId'], 42);
        expect((out['cCancelled'] as Map)['ready'], isFalse);
      },
    );

    test(
      'controller polls until paint ready, fails closed when page never becomes ready, and fails closed when Flutter paint times out',
      () async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        // Case A: becomes ready on 3rd checkCaptureReady poll.
        var readyChecks = 0;
        var flutterWaitCalls = 0;
        var viewportCaptureCalls = 0;
        final fakeEngine = FakeAgentBrowserEngine(
          supportsRegionScreenshot: true,
          captureHandler: (_) async => null, // force _viewportCapture path
          jsHandler: (script) async {
            if (script.contains('.beginCapture(')) {
              return jsonEncode(<String, Object?>{
                'ok': true,
                'ready': false,
                'coversSecret': false,
                'viewport': <String, Object?>{
                  'innerWidth': 600,
                  'innerHeight': 800,
                  'visualViewportScale': 1.0,
                },
              });
            }
            if (script.contains('.checkCaptureReady(')) {
              readyChecks++;
              return jsonEncode(<String, Object?>{
                'ok': true,
                'ready': readyChecks >= 3,
                'coversSecret': false,
                'viewport': <String, Object?>{
                  'innerWidth': 600,
                  'innerHeight': 800,
                  'visualViewportScale': 1.0,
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
        final controller = AgentBrowserController(
          initiallyMounted: true,
          annotatePollInterval: Duration.zero,
          annotateCaptureReadyPollInterval: Duration.zero,
          waitForFlutterFrame: (_) async {
            flutterWaitCalls++;
            return true;
          },
        );
        addTearDown(controller.dispose);
        controller.registerViewportCapture((_) async {
          viewportCaptureCalls++;
          return _samplePng;
        }, logicalSizeProvider: () => const Size(600, 800));

        await controller.openUrl('https://example.com/paint');
        expect(await controller.startAnnotate(), isTrue);
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-area',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 20,
                  'width': 100,
                  'height': 40,
                },
                'coversSecret': false,
              },
            ],
          }),
        );
        expect(readyChecks, 3);
        expect(flutterWaitCalls, 1);
        expect(viewportCaptureCalls, 1);
        expect(controller.annotatePins.single.hasScreenshot, isTrue);

        // Case B: page NEVER reports ready -> fails closed without calling capture.
        fakeEngine.jsHandler = (script) async {
          if (script.contains('.beginCapture(')) {
            return jsonEncode(<String, Object?>{
              'ok': true,
              'ready': false,
              'coversSecret': false,
              'viewport': <String, Object?>{
                'innerWidth': 600,
                'innerHeight': 800,
                'visualViewportScale': 1.0,
              },
            });
          }
          if (script.contains('.checkCaptureReady(')) {
            return jsonEncode(<String, Object?>{'ok': true, 'ready': false});
          }
          return jsonEncode(<String, Object?>{'ok': true, 'installed': true});
        };
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-area',
                'rect': <String, Object?>{
                  'x': 40,
                  'y': 40,
                  'width': 100,
                  'height': 40,
                },
                'coversSecret': false,
              },
            ],
          }),
        );
        expect(viewportCaptureCalls, 1); // unchanged
        expect(
          controller.annotatePins.last.screenshotStatus,
          AnnotateScreenshotStatus.captureFailed,
        );

        // Case C: Flutter frame wait fails/times out -> fails closed before _viewportCapture.
        final controllerNoPaint = AgentBrowserController(
          initiallyMounted: true,
          annotatePollInterval: Duration.zero,
          annotateCaptureReadyPollInterval: Duration.zero,
          waitForFlutterFrame: (_) async => false,
        );
        addTearDown(controllerNoPaint.dispose);
        var captureCalledOnNoPaint = false;
        controllerNoPaint.registerViewportCapture((_) async {
          captureCalledOnNoPaint = true;
          return _samplePng;
        }, logicalSizeProvider: () => const Size(600, 800));
        fakeEngine.jsHandler = (script) async {
          if (script.contains('.beginCapture(')) {
            return jsonEncode(<String, Object?>{
              'ok': true,
              'ready': true,
              'coversSecret': false,
              'viewport': <String, Object?>{
                'innerWidth': 600,
                'innerHeight': 800,
                'visualViewportScale': 1.0,
              },
            });
          }
          return jsonEncode(<String, Object?>{'ok': true, 'installed': true});
        };
        await controllerNoPaint.openUrl('https://example.com/nopaint');
        expect(await controllerNoPaint.startAnnotate(), isTrue);
        await controllerNoPaint.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-area',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 20,
                  'width': 100,
                  'height': 40,
                },
                'coversSecret': false,
              },
            ],
          }),
        );
        expect(captureCalledOnNoPaint, isFalse);
        expect(
          controllerNoPaint.annotatePins.single.screenshotStatus,
          AnnotateScreenshotStatus.captureFailed,
        );
      },
    );
  });

  // ── Finding 9: Fail closed for iframe/frame/embed/object/custom/shadow DOM ─
  group(
    'Finding 9: fail closed on opaque/embedded/custom/shadow DOM surfaces',
    () {
      test(
        'flags iframe, frame, embed, object, custom elements, and shadow DOM hosts/children overlapping padded capture rect',
        () async {
          if (!await _hasNode()) return;
          final runner =
              '''
const factory = ${AgentBrowserAnnotateScript.source};
class FakeEl {
  constructor(tag, attrs = {}, rect = null, styleDisplay = 'block') {
    this.nodeType = 1;
    this.tagName = tag.toUpperCase();
    this.attrs = Object.assign({}, attrs);
    this.id = attrs.id || '';
    this.type = attrs.type || '';
    this._rect = rect || { left: 0, top: 0, width: 0, height: 0 };
    this._display = styleDisplay;
    this.children = [];
    this.listeners = {};
    this.isConnected = true;
    this.shadowRoot = null;
    this.style = { props: {}, setProperty(k, v) { this.props[k] = String(v); }, getPropertyValue(k) { return this.props[k] || ''; } };
  }
  get textContent() { return ''; }
  set textContent(v) {}
  getAttribute(k) { return Object.prototype.hasOwnProperty.call(this.attrs, k) ? this.attrs[k] : null; }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  hasAttribute(k) { return Object.prototype.hasOwnProperty.call(this.attrs, k); }
  getAttributeNames() { return Object.keys(this.attrs); }
  appendChild(c) { this.children.push(c); return c; }
  addEventListener(t, fn) { (this.listeners[t] = this.listeners[t] || []).push(fn); }
  removeEventListener() {}
  dispatch(t, ev) { for (const fn of (this.listeners[t] || []).slice()) fn(ev); }
  attachShadow() {
    const s = new FakeEl('shadow');
    this.shadowRoot = s;
    return s;
  }
  getBoundingClientRect() { return this._rect; }
  cloneNode() { return this; }
  querySelectorAll() { return []; }
  get outerHTML() { return '<' + this.tagName.toLowerCase() + '></' + this.tagName.toLowerCase() + '>'; }
}
const root = new FakeEl('html', {}, { left: 0, top: 0, width: 1000, height: 1000 });
const body = new FakeEl('body', {}, { left: 0, top: 0, width: 1000, height: 1000 });
root.appendChild(body);

// Opaque surfaces at distinct coordinates:
body.appendChild(new FakeEl('iframe', { src: 'https://js.stripe.com/v3/' }, { left: 20, top: 20, width: 200, height: 40 }));
body.appendChild(new FakeEl('frame', {}, { left: 300, top: 20, width: 200, height: 40 }));
body.appendChild(new FakeEl('embed', {}, { left: 20, top: 120, width: 200, height: 40 }));
body.appendChild(new FakeEl('object', {}, { left: 20, top: 220, width: 200, height: 40 }));
// Custom element with closed shadow root (shadowRoot === null).
body.appendChild(new FakeEl('x-card-input', {}, { left: 20, top: 320, width: 200, height: 40 }));
// Open shadow DOM host with zero-sized host box (display: contents), secret input inside shadowRoot.
const shadowHost = new FakeEl('div', { id: 'host' }, { left: 0, top: 0, width: 0, height: 0 });
const openShadow = new FakeEl('shadow');
openShadow.appendChild(new FakeEl('input', { type: 'text', name: 'api_key', value: 'sk-live' }, { left: 20, top: 420, width: 200, height: 40 }));
shadowHost.shadowRoot = openShadow;
body.appendChild(shadowHost);
// Hidden iframe at safe button area (display: none -> must NOT false-positive).
body.appendChild(new FakeEl('iframe', {}, { left: 600, top: 600, width: 120, height: 40 }, 'none'));
const safeBtn = new FakeEl('button', { id: 'ok' }, { left: 600, top: 600, width: 120, height: 40 });
body.appendChild(safeBtn);

const doc = {
  documentElement: root,
  body,
  scrollingElement: { scrollLeft: 0, scrollTop: 0 },
  createElement(tag) { return new FakeEl(tag); },
  querySelectorAll() { return []; },
  addEventListener() {},
  removeEventListener() {}
};
const win = {
  innerWidth: 1000,
  innerHeight: 1000,
  getComputedStyle(el) { return { display: el._display || 'block', visibility: 'visible', opacity: '1' }; },
  addEventListener() {},
  removeEventListener() {},
  requestAnimationFrame() { return 1; },
  cancelAnimationFrame() {}
};
const api = factory(doc, win);
api.install();

const results = {
  overIframe: api.beginCapture({ x: 30, y: 25, width: 80, height: 30 }, 1, 1),
  overFrame: api.beginCapture({ x: 310, y: 25, width: 80, height: 30 }, 2, 2),
  overEmbed: api.beginCapture({ x: 30, y: 125, width: 80, height: 30 }, 3, 3),
  overObject: api.beginCapture({ x: 30, y: 225, width: 80, height: 30 }, 4, 4),
  overCustomClosedShadow: api.beginCapture({ x: 30, y: 325, width: 80, height: 30 }, 5, 5),
  overOpenShadowChild: api.beginCapture({ x: 30, y: 425, width: 80, height: 30 }, 6, 6),
  // Padded capture rect reaches 12px down to y=420 (rect ends at y=412 -> padded ends at 424).
  paddedTouchesShadowSecret: api.beginCapture({ x: 30, y: 382, width: 80, height: 30 }, 7, 7),
  safeArea: api.beginCapture({ x: 600, y: 600, width: 120, height: 40 }, 8, 8)
};
api.teardown();
process.stdout.write(JSON.stringify(results));
''';
          final proc = await Process.run('node', ['-e', runner]);
          expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
          final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;

          for (final key in const [
            'overIframe',
            'overFrame',
            'overEmbed',
            'overObject',
            'overCustomClosedShadow',
            'overOpenShadowChild',
            'paddedTouchesShadowSecret',
          ]) {
            final res = out[key] as Map<String, dynamic>;
            expect(res['ok'], isFalse, reason: '$key must fail closed');
            expect(
              res['coversSecret'],
              isTrue,
              reason: '$key must report coversSecret: true',
            );
          }
          final safe = out['safeArea'] as Map<String, dynamic>;
          expect(safe['ok'], isTrue);
          expect(safe['coversSecret'], isFalse);
        },
      );
    },
  );

  // ── Finding 10: Cross-origin pin isolation & accurate URL attribution ─────
  group('Finding 10: cross-origin pin isolation and per-pin URL attribution', () {
    test(
      'annotateOriginOf normalises valid origins and fails closed on invalid/opaque origins',
      () {
        expect(
          annotateOriginOf('https://BANK.EXAMPLE:443/accounts?tab=1'),
          'https://bank.example',
        );
        expect(
          annotateOriginOf('http://bank.example:80/'),
          'http://bank.example',
        );
        expect(
          annotateOriginOf('https://bank.example:8443/'),
          'https://bank.example:8443',
        );
        expect(annotateOriginOf('about:blank'), isNull);
        expect(annotateOriginOf('data:text/html,<b>hi</b>'), isNull);
        expect(annotateOriginOf('javascript:alert(1)'), isNull);
        expect(annotateOriginOf('file:///etc/passwd'), isNull);
        expect(annotateOriginOf('https://user:pass@bank.example/'), isNull);
        expect(annotateOriginOf(''), isNull);
        expect(annotateOriginOf('not a url'), isNull);
      },
    );

    test(
      'never syncs origin A selectors/rects into origin B page and attributes prompt to real pin URLs',
      () async {
        final originalPlatform = AgentBrowserPlatform.instance;
        addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

        final syncedCallsByUrl = <String, List<String>>{};
        String activeHostUrl = 'https://bank.example/accounts';

        final fakeEngine = FakeAgentBrowserEngine(
          supportsRegionScreenshot: false,
          jsHandler: (script) async {
            if (script.contains('.showPins(')) {
              syncedCallsByUrl
                  .putIfAbsent(activeHostUrl, () => <String>[])
                  .add(script);
            }
            return jsonEncode(<String, Object?>{'ok': true, 'installed': true});
          },
        );
        AgentBrowserPlatform.instance = AgentBrowserPlatform(
          engineFactory: () => fakeEngine,
          supportedOverride: true,
          linuxOverride: false,
        );
        final controller = AgentBrowserController(
          initiallyMounted: true,
          annotatePollInterval: Duration.zero,
        );
        addTearDown(controller.dispose);

        // 1. Pin a sensitive selector on Origin A (bank.example).
        await controller.openUrl('https://bank.example/accounts');
        fakeEngine.finishLoad('https://bank.example/accounts', title: 'Bank');
        expect(await controller.startAnnotate(), isTrue);
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-element',
                'rect': <String, Object?>{
                  'x': 12,
                  'y': 34,
                  'width': 180,
                  'height': 32,
                },
                'coversSecret': false,
                'identity': <String, Object?>{
                  'tag': 'div',
                  'selector': '#bank-account-routing-991',
                  'text': 'Account summary',
                  'html': '<div id="bank-account-routing-991">Account</div>',
                  'css': <String, Object?>{},
                },
              },
            ],
          }),
        );
        expect(controller.annotatePins, hasLength(1));
        expect(
          controller.annotatePins.single.pageOrigin,
          'https://bank.example',
        );

        // 2. Navigate to Origin B (evil.example) and turn Annotate back on.
        activeHostUrl = 'https://evil.example/trap';
        await controller.openUrl('https://evil.example/trap');
        fakeEngine.finishLoad('https://evil.example/trap', title: 'Evil');
        expect(await controller.startAnnotate(), isTrue);

        // ZERO bank.example selectors or rects may ever be sent to evil.example.
        final evilSyncs =
            syncedCallsByUrl['https://evil.example/trap'] ?? const <String>[];
        expect(evilSyncs, isNotEmpty);
        for (final call in evilSyncs) {
          expect(call, isNot(contains('bank-account-routing-991')));
          expect(call, contains('showPins([])'));
        }

        // 3. Flushing bank pin while browser is on evil.example attributes it
        // to bank.example, NEVER evil.example.
        final tmp = await Directory.systemTemp.createTemp('ares_origin_test_');
        addTearDown(() async {
          if (await tmp.exists()) await tmp.delete(recursive: true);
        });
        final service = AttachmentDraftService(
          cacheDirectoryProvider: () async => tmp,
        );
        late String singleOriginPrompt;
        await stageAgentBrowserAnnotations(
          pins: controller.annotatePins,
          pageUrl: controller.url, // currently evil.example!
          service: service,
          existing: const <AttachmentDraft>[],
          commit: (prompt, _) => singleOriginPrompt = prompt,
        );
        expect(singleOriginPrompt, contains('https://bank.example/accounts'));
        expect(singleOriginPrompt, isNot(contains('https://evil.example')));

        // 4. Add a second pin on evil.example -> sync on evil.example shows ONLY
        // pin #2, and mixed-origin flush attributes each pin to its own page.
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-element',
                'rect': <String, Object?>{
                  'x': 5,
                  'y': 5,
                  'width': 90,
                  'height': 24,
                },
                'coversSecret': false,
                'identity': <String, Object?>{
                  'tag': 'button',
                  'selector': '#evil-btn',
                  'text': 'Click',
                  'html': '<button id="evil-btn">Click</button>',
                  'css': <String, Object?>{},
                },
              },
            ],
          }),
        );
        final lastEvilSync =
            syncedCallsByUrl['https://evil.example/trap']!.last;
        expect(lastEvilSync, contains('#evil-btn'));
        expect(lastEvilSync, isNot(contains('bank-account-routing-991')));

        late String mixedPrompt;
        await stageAgentBrowserAnnotations(
          pins: controller.annotatePins,
          pageUrl: controller.url,
          service: service,
          existing: const <AttachmentDraft>[],
          commit: (prompt, _) => mixedPrompt = prompt,
        );
        expect(mixedPrompt, contains('across 2 pages'));
        expect(mixedPrompt, contains('Page: https://bank.example/accounts'));
        expect(mixedPrompt, contains('Page: https://evil.example/trap'));
      },
    );
  });

  // ── Native WKWebView lifecycle regression (stateful persistent DOM) ────
  group('Annotate native install/teardown lifecycle (stateful DOM)', () {
    test(
      'ordinary immediate and async install survives microtask ordering with overlay intact',
      () async {
        // 1. Immediate microtask completion (default FakeAgentBrowserEngine timing).
        final domImmediate = _StatefulAnnotateDom();
        final immediateSetup = _createStatefulAnnotateController(domImmediate);
        addTearDown(immediateSetup.controller.dispose);

        await immediateSetup.controller.openUrl('https://example.com/immediate');
        expect(await immediateSetup.controller.startAnnotate(), isTrue);
        // Flush microtasks and zero-duration timers to ensure no deferred
        // listener tears down the freshly installed overlay.
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(immediateSetup.controller.isAnnotating, isTrue);
        expect(domImmediate.overlayInstalled, isTrue);
        expect(domImmediate.hostCount, 1);
        expect(domImmediate.teardownCalls, 0);

        // 2. Async delayed completion (simulating real WKWebView platform channel).
        final domAsync = _StatefulAnnotateDom(
          onInstallAfterDom: (_) =>
              Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        final asyncSetup = _createStatefulAnnotateController(
          domAsync,
          pollInterval: const Duration(milliseconds: 10),
        );
        addTearDown(asyncSetup.controller.dispose);

        await asyncSetup.controller.openUrl('https://example.com/async');
        expect(await asyncSetup.controller.startAnnotate(), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 25));

        expect(asyncSetup.controller.isAnnotating, isTrue);
        expect(domAsync.overlayInstalled, isTrue);
        expect(domAsync.hostCount, 1);
        expect(domAsync.teardownCalls, 0);

        // Verify the surviving overlay actually accepts and delivers picks.
        domAsync.queuedEvents.add(<String, Object?>{
          'type': 'pick-element',
          'rect': <String, Object?>{
            'x': 12,
            'y': 16,
            'width': 120,
            'height': 36,
          },
          'coversSecret': false,
          'identity': <String, Object?>{
            'tag': 'button',
            'selector': '#start-btn',
            'text': 'Start Trial',
            'html': '<button id="start-btn">Start Trial</button>',
            'css': <String, Object?>{},
          },
        });
        await Future<void>.delayed(const Duration(milliseconds: 35));
        expect(asyncSetup.controller.annotatePinCount, 1);
        expect(
          asyncSetup.controller.annotatePins.single.identity?.selector,
          '#start-btn',
        );
      },
    );

    test(
      'install timeout followed by late completion tears down orphan overlay',
      () async {
        final lateGate = Completer<void>();
        final dom = _StatefulAnnotateDom(
          onInstallBeforeDom: (_) => lateGate.future,
        );
        final setup = _createStatefulAnnotateController(
          dom,
          installTimeout: const Duration(milliseconds: 25),
        );
        addTearDown(setup.controller.dispose);

        await setup.controller.openUrl('https://example.com/slow');
        expect(await setup.controller.startAnnotate(), isFalse);
        expect(setup.controller.isAnnotating, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(dom.overlayInstalled, isFalse);
        expect(dom.hostCount, 0);
        expect(dom.teardownCalls, 1);

        // Late JS install finally executes and inserts an orphan host; Dart's
        // late-install cleanup must detach it automatically.
        lateGate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(setup.controller.isAnnotating, isFalse);
        expect(dom.overlayInstalled, isFalse);
        expect(dom.hostCount, 0);
        expect(dom.teardownCalls, greaterThanOrEqualTo(2));
      },
    );

    test(
      'cancel and restart: stale install completion never destroys newer active or starting overlay',
      () async {
        final gate1 = Completer<void>();
        final gate2 = Completer<void>();
        var callIndex = 0;
        final dom = _StatefulAnnotateDom(
          onInstallAfterDom: (_) {
            callIndex++;
            if (callIndex == 1) return gate1.future;
            if (callIndex == 2) return Future<void>.value();
            return gate2.future;
          },
        );
        final setup = _createStatefulAnnotateController(
          dom,
          installTimeout: const Duration(milliseconds: 200),
        );
        addTearDown(setup.controller.dispose);

        await setup.controller.openUrl('https://example.com/restart');

        // 1. Start attempt 1, cancel with stopAnnotate, restart attempt 2 (succeeds).
        final attempt1 = setup.controller.startAnnotate();
        await setup.controller.stopAnnotate();
        expect(dom.overlayInstalled, isFalse);

        final attempt2Ok = await setup.controller.startAnnotate();
        expect(attempt2Ok, isTrue);
        expect(setup.controller.isAnnotating, isTrue);
        expect(dom.overlayInstalled, isTrue);
        expect(dom.hostCount, 1);
        final session2 = dom.installedSession;
        expect(session2, isNotNull);

        // Now stale attempt 1 completes -> must NOT destroy attempt 2's overlay!
        gate1.complete();
        expect(await attempt1, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(setup.controller.isAnnotating, isTrue);
        expect(dom.overlayInstalled, isTrue);
        expect(dom.hostCount, 1);
        expect(dom.installedSession, session2);

        // 2. Also verify timeout of stale attempt while a newer attempt is
        // currently starting/active never clobbers the newer overlay.
        await setup.controller.stopAnnotate();
        callIndex = 0;
        final timeoutGate1 = Completer<void>();
        final startGate2 = Completer<void>();
        final domTimeoutRace = _StatefulAnnotateDom(
          onInstallAfterDom: (session) {
            callIndex++;
            if (callIndex == 1) return timeoutGate1.future;
            return startGate2.future;
          },
        );
        final raceSetup = _createStatefulAnnotateController(
          domTimeoutRace,
          installTimeout: const Duration(milliseconds: 25),
        );
        addTearDown(raceSetup.controller.dispose);

        await raceSetup.controller.openUrl('https://example.com/timeout-race');
        expect(await raceSetup.controller.startAnnotate(), isFalse);
        expect(raceSetup.controller.isAnnotating, isFalse);

        // Start newer attempt (still pending), then let timed-out attempt 1 finish.
        final newerAttempt = raceSetup.controller.startAnnotate();
        timeoutGate1.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Now complete newer attempt -> overlay must survive.
        startGate2.complete();
        expect(await newerAttempt, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(raceSetup.controller.isAnnotating, isTrue);
        expect(domTimeoutRace.overlayInstalled, isTrue);
        expect(domTimeoutRace.hostCount, 1);
      },
    );

    test(
      'navigation, background, unmount, and dispose detach late install overlays safely',
      () async {
        // 1. Navigation while install is pending detaches late overlay.
        final navGate = Completer<void>();
        final navDom = _StatefulAnnotateDom(
          onInstallBeforeDom: (_) => navGate.future,
        );
        final navSetup = _createStatefulAnnotateController(navDom);
        addTearDown(navSetup.controller.dispose);

        await navSetup.controller.openUrl('https://example.com/page1');
        final navAttempt = navSetup.controller.startAnnotate();
        navSetup.engine.emitNav(
          const AgentBrowserNavEvent(
            kind: AgentBrowserNavEventKind.started,
            url: 'https://example.com/page2',
          ),
        );
        navGate.complete();
        expect(await navAttempt, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(navSetup.controller.isAnnotating, isFalse);
        expect(navDom.overlayInstalled, isFalse);
        expect(navDom.hostCount, 0);

        // 2. Background & unmount while install is pending detach late overlay.
        final bgGate = Completer<void>();
        final bgDom = _StatefulAnnotateDom(
          onInstallBeforeDom: (_) => bgGate.future,
        );
        final bgSetup = _createStatefulAnnotateController(bgDom);
        addTearDown(bgSetup.controller.dispose);

        await bgSetup.controller.openUrl('https://example.com/bg');
        final bgAttempt = bgSetup.controller.startAnnotate();
        bgSetup.controller.setAppForeground(false);
        bgGate.complete();
        expect(await bgAttempt, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(bgSetup.controller.isAnnotating, isFalse);
        expect(bgDom.overlayInstalled, isFalse);
        expect(bgDom.hostCount, 0);

        final unmountGate = Completer<void>();
        final unmountDom = _StatefulAnnotateDom(
          onInstallBeforeDom: (_) => unmountGate.future,
        );
        final unmountSetup = _createStatefulAnnotateController(unmountDom);
        addTearDown(unmountSetup.controller.dispose);

        await unmountSetup.controller.openUrl('https://example.com/unmount');
        final unmountAttempt = unmountSetup.controller.startAnnotate();
        unmountSetup.controller.setViewMounted(false);
        unmountGate.complete();
        expect(await unmountAttempt, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(unmountSetup.controller.isAnnotating, isFalse);
        expect(unmountDom.overlayInstalled, isFalse);
        expect(unmountDom.hostCount, 0);

        // 3. Dispose while install is pending returns false without post-dispose JS calls.
        final disposeGate = Completer<void>();
        final disposeDom = _StatefulAnnotateDom(
          onInstallBeforeDom: (_) => disposeGate.future,
        );
        final disposeSetup = _createStatefulAnnotateController(disposeDom);

        await disposeSetup.controller.openUrl('https://example.com/dispose');
        final disposeAttempt = disposeSetup.controller.startAnnotate();
        disposeSetup.controller.dispose();
        disposeGate.complete();
        expect(await disposeAttempt, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(disposeSetup.controller.isDisposed, isTrue);
        expect(disposeSetup.controller.isAnnotating, isFalse);
        expect(disposeSetup.engine.disposed, isTrue);
        expect(disposeDom.postDisposeJsCalls, 0);
      },
    );
  });
}

class _StatefulAnnotateDom {
  _StatefulAnnotateDom({
    this.onInstallBeforeDom,
    this.onInstallAfterDom,
  });

  final Future<void> Function(int session)? onInstallBeforeDom;
  final Future<void> Function(int session)? onInstallAfterDom;

  bool overlayInstalled = false;
  int hostCount = 0;
  int? installedSession;
  int installCalls = 0;
  int teardownCalls = 0;
  int drainCalls = 0;
  int postDisposeJsCalls = 0;
  final List<Map<String, Object?>> queuedEvents = <Map<String, Object?>>[];
  final List<int> syncedMarkers = <int>[];
}

({AgentBrowserController controller, FakeAgentBrowserEngine engine})
_createStatefulAnnotateController(
  _StatefulAnnotateDom dom, {
  Duration installTimeout = const Duration(seconds: 4),
  Duration pollInterval = Duration.zero,
}) {
  final originalPlatform = AgentBrowserPlatform.instance;
  addTearDown(() => AgentBrowserPlatform.instance = originalPlatform);

  late final FakeAgentBrowserEngine engine;
  engine = FakeAgentBrowserEngine(
    supportsRegionScreenshot: false,
    jsHandler: (script) async {
      if (engine.disposed) {
        dom.postDisposeJsCalls++;
        return null;
      }
      if (script.contains('api.install()')) {
        final match = RegExp(r'session:(\d+)').firstMatch(script);
        final session = match != null ? int.parse(match.group(1)!) : 0;
        if (dom.onInstallBeforeDom != null) {
          await dom.onInstallBeforeDom!(session);
        }
        dom.installCalls++;
        dom.overlayInstalled = true;
        dom.hostCount = 1;
        dom.installedSession = session;
        dom.queuedEvents.clear();
        dom.syncedMarkers.clear();
        if (dom.onInstallAfterDom != null) {
          await dom.onInstallAfterDom!(session);
        }
        return jsonEncode(<String, Object?>{
          'ok': true,
          'installed': true,
          'session': session,
        });
      }
      if (script.contains('.teardown()')) {
        dom.teardownCalls++;
        dom.overlayInstalled = false;
        dom.hostCount = 0;
        dom.installedSession = null;
        dom.queuedEvents.clear();
        dom.syncedMarkers.clear();
        return jsonEncode(<String, Object?>{'ok': true});
      }
      if (script.contains('.drain()')) {
        dom.drainCalls++;
        if (!dom.overlayInstalled) {
          return jsonEncode(<String, Object?>{'events': const <Object?>[]});
        }
        final drained = List<Map<String, Object?>>.from(dom.queuedEvents);
        dom.queuedEvents.clear();
        return jsonEncode(<String, Object?>{'events': drained});
      }
      if (script.contains('.showPins(')) {
        if (!dom.overlayInstalled) {
          return jsonEncode(<String, Object?>{'ok': false});
        }
        return jsonEncode(<String, Object?>{
          'ok': true,
          'markers': dom.syncedMarkers,
        });
      }
      return jsonEncode(<String, Object?>{'ok': true});
    },
  );

  AgentBrowserPlatform.instance = AgentBrowserPlatform(
    engineFactory: () => engine,
    supportedOverride: true,
    linuxOverride: false,
  );
  final controller = AgentBrowserController(
    initiallyMounted: true,
    initiallyForeground: true,
    annotateInstallTimeout: installTimeout,
    annotatePollInterval: pollInterval,
  );
  return (controller: controller, engine: engine);
}
