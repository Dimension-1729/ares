import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/space_loading_bar.dart';

import 'support/discover_responsive_capture.dart';

Widget _harness({
  GlobalKey? capture,
  bool reduced = false,
  bool enabled = true,
  TextDirection direction = TextDirection.ltr,
  Brightness brightness = Brightness.dark,
  bool classic = false,
}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: classic
      ? ThemeData(brightness: brightness)
      : nextGenTheme(brightness, NextGenLook.instance),
  home: MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduced,
      textScaler: TextScaler.linear(2),
    ),
    child: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            child: RepaintBoundary(
              key: capture,
              child: TickerMode(
                enabled: enabled,
                child: const SpaceLoadingBar(),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);
SpaceLoadingPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<SpaceLoadingPainter>()
    .single;

void main() {
  setUpAll(loadResponsiveCaptureFonts);
  testWidgets('segment travels and stars change without widget rebuilds', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(_harness(capture: key));
    await tester.pump(const Duration(milliseconds: 250));
    final painter = _painter(tester);
    final bounds = painter.segmentBounds(const Size(280, 10));
    final phase = painter.phase.value;
    final firstFrame = await captureResponsiveWidget(
      tester,
      key,
      'loader-frame-250',
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(_painter(tester), same(painter));
    expect(
      painter.segmentBounds(const Size(280, 10)).left,
      greaterThan(bounds.left),
    );
    expect(painter.phase.value, greaterThan(phase));
    final secondFrame = await captureResponsiveWidget(
      tester,
      key,
      'loader-frame-900',
    );
    expect(firstFrame, isNot(orderedEquals(secondFrame)));
    final clock = Stopwatch()..start();
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_painter(tester), same(painter));
    }
    clock.stop();
    debugPrint(
      'RESPONSIVE loader 120 repaint-only frames: ${clock.elapsedMicroseconds}us host elapsed',
    );
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });
  testWidgets('reduced motion is stationary with indeterminate semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(_harness(reduced: true));
    final painter = _painter(tester);
    final phase = painter.phase.value;
    await tester.pump(const Duration(seconds: 2));
    expect(painter.phase.value, phase);
    expect(painter.segmentBounds(const Size(280, 10)).center.dx, 140);
    expect(tester.binding.transientCallbackCount, 0);
    final node = tester.getSemantics(find.byType(SpaceLoadingBar));
    expect(node.getSemanticsData().label, 'Loading');
    expect(node.getSemanticsData().value, isEmpty);
    expect(node.getSemanticsData().increasedValue, isEmpty);
    semantics.dispose();
  });
  testWidgets('ticker mode and lifecycle stop work and resume live', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(_harness(enabled: false));
    var painter = _painter(tester);
    var phase = painter.phase.value;
    await tester.pump(const Duration(seconds: 2));
    expect(painter.phase.value, phase);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(_harness());
    await tester.pump(const Duration(milliseconds: 300));
    expect(_painter(tester).phase.value, isNot(phase));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    painter = _painter(tester);
    phase = painter.phase.value;
    await tester.pump(const Duration(seconds: 2));
    expect(painter.phase.value, phase);
    expect(tester.binding.transientCallbackCount, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(painter.phase.value, isNot(phase));
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });
  testWidgets('offscreen sliver releases its animation', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListView.builder(
            controller: controller,
            itemCount: 100,
            itemExtent: 60,
            itemBuilder: (_, index) =>
                index == 0 ? const SpaceLoadingBar() : Text('row $index'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    controller.jumpTo(3000);
    await tester.pump();
    await tester.pump();
    expect(find.byType(SpaceLoadingBar), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  testWidgets('RTL mirrors the moving segment', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump(const Duration(milliseconds: 650));
    final ltr = _painter(tester).segmentBounds(const Size(280, 10));
    await tester.pumpWidget(_harness(direction: TextDirection.rtl));
    final rtl = _painter(tester).segmentBounds(const Size(280, 10));
    expect(rtl.left, closeTo(280 - ltr.right, 0.001));
    expect(rtl.width, ltr.width);
    await tester.pumpWidget(const SizedBox());
  });
  for (final brightness in Brightness.values) {
    for (final classic in [false, true]) {
      testWidgets('narrow 2x RTL ${brightness.name} classic=$classic', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(240, 100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          _harness(
            capture: key,
            reduced: true,
            direction: TextDirection.rtl,
            brightness: brightness,
            classic: classic,
          ),
        );
        expect(tester.getSize(find.byType(SpaceLoadingBar)).height, 10);
        expect(tester.takeException(), isNull);
        final palette = _painter(tester).colors;
        expect(palette.track, isNot(palette.mid));
        expect(palette.star, isNot(palette.mid));
        expect(
          palette.star.computeLuminance(),
          brightness == Brightness.light ? lessThan(0.5) : greaterThan(0.5),
        );
        await captureResponsiveWidget(
          tester,
          key,
          'loader-${brightness.name}-classic-$classic',
        );
      });
    }
  }
}
