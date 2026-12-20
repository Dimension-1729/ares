import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

const _preview = ValueKey('context-spacing-preview');

Widget _app({required double width, double scale = 1, bool rtl = false}) =>
    MaterialApp(
      theme: ThemeData.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _preview,
            child: SizedBox(
              width: width,
              child: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: ColoredBox(
                    color: const Color(0xff202020),
                    child: ComposerContextStatus(
                      layout: StatusBarLayout.defaults().setVisible(
                        'context-usage',
                        true,
                      ),
                      usage: const UsageReading(
                        contextUsed: 64000,
                        contextMax: 100000,
                        contextPercent: 64,
                      ),
                      breakdown: const ContextReading(
                        usable: true,
                        contextUsed: 64000,
                        contextMax: 100000,
                        contextPercent: 64,
                        categories: [
                          ContextCategory(
                            id: 'system',
                            label: 'System prompt',
                            tokens: 19039,
                          ),
                          ContextCategory(
                            id: 'tools',
                            label: 'Tool definitions',
                            tokens: 9247,
                          ),
                        ],
                      ),
                      compact: false,
                      // These checks are about the open breakdown.
                      initiallyExpanded: true,
                      showMenu: false,
                      onLayout: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  for (final width in [320.0, 393.0, 800.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'context track runs from the start inset to the tok/s readout at '
        '$width rtl=$rtl',
        (tester) async {
          await tester.pumpWidget(_app(width: width, scale: 2, rtl: rtl));
          final meter = tester.getRect(
            find.byKey(const ValueKey('composer-context-meter')),
          );
          final track = tester.getRect(find.byType(ContextUsageBar));
          final speed = tester.getRect(
            find.byKey(const ValueKey('composer-generation-speed')),
          );
          final heading = tester.getRect(find.text('Context'));
          if (rtl) {
            expect(track.right, closeTo(meter.right - 16, 0.1));
            expect(track.left, greaterThanOrEqualTo(speed.right + 8));
          } else {
            expect(track.left, closeTo(meter.left + 16, 0.1));
            expect(track.right, lessThanOrEqualTo(speed.left - 8));
          }
          expect(track.width, greaterThanOrEqualTo(96));
          // The heading is inside the track, which grows with large text
          // rather than clipping it.
          expect(heading.top, greaterThanOrEqualTo(track.top));
          expect(heading.bottom, lessThanOrEqualTo(track.bottom));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('expanded details have the same comfortable content inset', (
    tester,
  ) async {
    await tester.pumpWidget(_app(width: 393));
    final pane = tester.getRect(find.byKey(_preview));
    final text = tester.getRect(find.text('System prompt 19,039'));
    expect(text.left - pane.left, closeTo(16, 0.1));
    final track = tester.getRect(find.byType(ContextUsageBar));
    expect(text.top - track.bottom, greaterThanOrEqualTo(8));
  });

  testWidgets('spacing preview renders without overflow', (tester) async {
    for (final width in [320.0, 393.0, 600.0]) {
      await tester.pumpWidget(_app(width: width));
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
  });

  // Pixel goldens depend on the host's font rasteriser. This reference was
  // made on macOS, so CI (Linux) checks layout above and skips the pixels.
  testWidgets('spacing preview matches the macOS golden', (tester) async {
    await tester.pumpWidget(_app(width: 393));
    await expectLater(
      find.byKey(_preview),
      matchesGoldenFile('goldens/context-spacing.png'),
    );
  }, skip: !Platform.isMacOS);
}
