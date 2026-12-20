import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/composer/generation_speed.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/core/widgets/generation_speed.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

/// The context meter row: the tok/s readout is right-justified (end-aligned)
/// next to the chevron, and the context label + percentage + bar run from the
/// 16px start inset up to the readout.

const _capture = ValueKey('meter-capture');
const _meter = ValueKey('composer-context-meter');
const _speedKey = ValueKey('composer-generation-speed');

GenerationSpeed _live(int outputTokens, {double duration = 10}) =>
    GenerationSpeed(
      revision: 1,
      models: const [],
      live: GenerationLive(
        'epoch',
        1,
        1,
        'call',
        false,
        GenerationSample(
          provider: 'local',
          model: 'm',
          outputTokens: outputTokens,
          duration: duration,
          calls: 1,
        ),
      ),
    );

/// 'Current 9999.9 tok/s' — the widest label the formatter produces before it
/// switches to exponent notation.
final _longest = _live(99999);

/// 'Current 12345.6 tok/s' is formatted as '1.2e+4'; still exercised.
final _huge = _live(123456);

/// 'Last 3.0 tok/s'.
final _narrow = GenerationSpeed(
  revision: 1,
  models: const [
    GenerationSample(
      provider: 'p',
      model: 'm',
      outputTokens: 30,
      duration: 10,
      calls: 1,
    ),
  ],
  latest: const GenerationSample(
    provider: 'p',
    model: 'm',
    outputTokens: 30,
    duration: 10,
    calls: 1,
  ),
);

Widget _app({
  required double width,
  GenerationSpeed? speed,
  double scale = 1,
  bool rtl = false,
  Brightness brightness = Brightness.light,
  int percent = 64,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(brightness: brightness, fontFamily: 'Geist'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _capture,
        child: SizedBox(
          width: width,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: ColoredBox(
                color: brightness == Brightness.dark
                    ? const Color(0xff121212)
                    : Colors.white,
                child: GenerationSpeedScope(
                  speed: speed,
                  child: ComposerContextStatus(
                    layout: StatusBarLayout.defaults().setVisible(
                      'context-usage',
                      true,
                    ),
                    usage: UsageReading(
                      contextUsed: percent * 1000,
                      contextMax: 100000,
                      contextPercent: percent,
                    ),
                    breakdown: ContextReading(
                      usable: true,
                      contextUsed: percent * 1000,
                      contextMax: 100000,
                      contextPercent: percent,
                      categories: const [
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
                    // Geometry and screenshots cover the open breakdown.
                    initiallyExpanded: true,
                    showMenu: false,
                    maxHeight: 600,
                    onLayout: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

class _Geometry {
  _Geometry(WidgetTester tester)
    : meter = tester.getRect(find.byKey(_meter)),
      bar = tester.getRect(find.byType(ContextUsageBar)),
      speed = tester.getRect(find.byKey(_speedKey)),
      chevron = tester.getRect(
        find.descendant(of: find.byKey(_meter), matching: find.byType(Icon)),
      );
  final Rect meter, bar, speed, chevron;
}

void main() {
  setUpAll(() async {
    final bytes = File(
      'assets/fonts/geist/Geist-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader(
      'Geist',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    // Real chevron glyphs in the screenshots (best-effort: the SDK ships the
    // icon font; without it the test renders a placeholder box).
    final root = Platform.environment['FLUTTER_ROOT'];
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (root != null && icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
          .load();
    }
  });

  for (final width in [320.0, 390.0, 600.0]) {
    for (final entry in {'longest': _longest, 'huge': _huge}.entries) {
      testWidgets('bar runs from start inset to the right-justified tok/s '
          '(${entry.key}) at $width', (tester) async {
        await tester.pumpWidget(_app(width: width, speed: entry.value));
        expect(tester.takeException(), isNull);
        final g = _Geometry(tester);
        // Context bar starts at the unchanged 16px inset.
        expect(g.bar.left, closeTo(g.meter.left + 16, 0.1));
        // ...and stops before the tok/s readout with a visible gap.
        expect(g.bar.right, lessThanOrEqualTo(g.speed.left - 8));
        // The readout is right-justified: only the chevron separates it
        // from the 16px end content edge.
        expect(g.chevron.right, closeTo(g.meter.right - 16, 0.1));
        expect(g.speed.right, closeTo(g.chevron.left - 4, 0.1));
        // Readout sits vertically within the meter, centred on the column.
        expect(g.speed.top, greaterThanOrEqualTo(g.meter.top));
        expect(g.speed.bottom, lessThanOrEqualTo(g.meter.bottom));
        // The percentage sits inside the bar at its end, not next to tok/s.
        final pct = tester.getRect(find.text('64%'));
        expect(pct.right, closeTo(g.bar.right - 10, 0.1));
        expect(pct.top, greaterThanOrEqualTo(g.bar.top));
        expect(pct.bottom, lessThanOrEqualTo(g.bar.bottom));
      });
    }
  }

  testWidgets('bar grows when the tok/s readout is narrow; unknown keeps a '
      'slot', (tester) async {
    await tester.pumpWidget(_app(width: 390, speed: _longest));
    final wide = _Geometry(tester);
    await tester.pumpWidget(_app(width: 390, speed: _narrow));
    final narrow = _Geometry(tester);
    expect(find.text('Last 3.0 tok/s'), findsOneWidget);
    expect(narrow.bar.width, greaterThan(wide.bar.width + 20));
    expect(narrow.speed.right, closeTo(wide.speed.right, 0.1));
    await tester.pumpWidget(_app(width: 390));
    final unknown = _Geometry(tester);
    expect(find.text('— tok/s'), findsOneWidget);
    // Unknown speed still occupies the readout slot at the end, so the bar
    // never spans under it and does not jump back to full width.
    expect(unknown.speed.width, greaterThan(20));
    expect(unknown.bar.right, lessThanOrEqualTo(unknown.speed.left - 8));
    expect(unknown.speed.right, closeTo(wide.speed.right, 0.1));
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0, 600.0]) {
    testWidgets('2x text scale at $width: label truncates, tok/s ellipsizes, '
        'bar keeps a minimum width, no overflow', (tester) async {
      await tester.pumpWidget(_app(width: width, speed: _longest, scale: 2));
      expect(tester.takeException(), isNull);
      final g = _Geometry(tester);
      expect(g.bar.width, greaterThanOrEqualTo(96));
      expect(g.bar.right, lessThanOrEqualTo(g.speed.left - 8));
      expect(g.speed.right, closeTo(g.chevron.left - 4, 0.1));
      expect(g.chevron.right, closeTo(g.meter.right - 16, 0.1));
    });
  }

  testWidgets('RTL mirrors: tok/s at the start-side end, bar from the RTL '
      'start inset', (tester) async {
    await tester.pumpWidget(_app(width: 390, speed: _longest, rtl: true));
    expect(tester.takeException(), isNull);
    final g = _Geometry(tester);
    expect(g.bar.right, closeTo(g.meter.right - 16, 0.1));
    expect(g.bar.left, greaterThanOrEqualTo(g.speed.right + 8));
    expect(g.chevron.left, closeTo(g.meter.left + 16, 0.1));
    expect(g.speed.left, closeTo(g.chevron.right + 4, 0.1));
  });

  testWidgets('tap target, semantics and expanded full-width breakdown kept', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(width: 390, speed: _longest));
    final meter = tester.getRect(find.byKey(_meter));
    expect(meter.height, greaterThanOrEqualTo(48));
    // The open breakdown spans the full width.
    final category = tester.getRect(find.text('System prompt 19,039'));
    expect(category.left, closeTo(meter.left + 16, 0.1));
    expect(find.textContaining('Session avg'), findsOneWidget);
    final node = tester.getSemantics(find.byKey(_meter));
    expect(node.label, contains('Context'));
    expect(node.label, contains('Current 9999.9 tok/s'));
    await tester.tap(find.byKey(_meter));
    await tester.pump();
    expect(find.text('System prompt 19,039'), findsNothing);
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('renders meter screenshot ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        _app(width: 390, speed: _longest, brightness: brightness),
      );
      expect(tester.takeException(), isNull);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_capture),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('docs/generation-speed-images').create(recursive: true);
        await File(
          'docs/generation-speed-images/meter-right-justified-'
          '${brightness.name}.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
