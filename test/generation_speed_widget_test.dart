import 'dart:io';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/composer/generation_speed.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/core/widgets/generation_speed.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'generation_speed_test.dart' show snapshot;

Widget app({
  GenerationSpeed? speed,
  double scale = 1,
  Brightness brightness = Brightness.light,
  double? avgTps,
}) => MaterialApp(
  theme: ThemeData(brightness: brightness, fontFamily: 'Geist'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(
      body: RepaintBoundary(
        key: const ValueKey('capture'),
        child: ColoredBox(
          color: brightness == Brightness.dark
              ? const Color(0xff121212)
              : Colors.white,
          child: Column(
            children: [
              const Text('Fixture measurements — not inference'),
              GenerationSpeedScope(
                speed: speed,
                child: ComposerContextStatus(
                  compact: true,
                  showMenu: false,
                  layout: StatusBarLayout.defaults().setVisible(
                    'context-usage',
                    true,
                  ),
                  usage: UsageReading(contextPercent: 25, avgTps: avgTps),
                  breakdown: const ContextReading(
                    usable: true,
                    categories: [
                      ContextCategory(
                        id: 'system',
                        label: 'System prompt',
                        tokens: 2000,
                      ),
                    ],
                  ),
                  onLayout: (_) {},
                  maxHeight: 550,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final bytes = File(
      'assets/fonts/geist/Geist-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader(
      'Geist',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });
  for (final brightness in Brightness.values) {
    testWidgets('right speed and jointly expanded stats ${brightness.name}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        app(
          speed: GenerationSpeed.fromJson(snapshot()),
          brightness: brightness,
        ),
      );
      final speed = find.byKey(const ValueKey('composer-generation-speed'));
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      expect(tester.getTopRight(speed).dx, greaterThan(250));
      expect(find.textContaining('Session avg'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('composer-context-breakdown-toggle')),
      );
      await tester.pump();
      expect(find.text('System prompt 2,000'), findsOneWidget);
      expect(find.text('Session avg · 20.0 tok/s'), findsOneWidget);
      expect(find.text('openai / a · 10.0 tok/s'), findsOneWidget);
      // Keep the SAME state while usage/model snapshots change.
      await tester.pumpWidget(
        app(
          speed: GenerationSpeed.fromJson(snapshot(revision: 2)),
          brightness: brightness,
        ),
      );
      expect(find.text('Session avg · 20.0 tok/s'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('docs/generation-speed-images').create(recursive: true);
        await File(
          'docs/generation-speed-images/fixture-${brightness.name}.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
    testWidgets(
      '320px 2x unknown and huge rate no overflow ${brightness.name}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(app(scale: 2, brightness: brightness));
        expect(find.text('— tok/s'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final data = snapshot();
        (data['latest'] as Map)['output_tokens'] = 999999999;
        (data['models'] as List).first['model'] = 'a-very-long-model-name-' * 8;
        await tester.pumpWidget(
          app(
            speed: GenerationSpeed.fromJson(data),
            scale: 2,
            brightness: brightness,
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('composer-context-breakdown-toggle')),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        // The bar stops before the right-justified tok/s readout but keeps a
        // usable minimum width on a 320px pane at 2x text.
        final bar = tester.getRect(find.byType(ContextUsageBar));
        final readout = tester.getRect(
          find.byKey(const ValueKey('composer-generation-speed')),
        );
        expect(bar.width, greaterThanOrEqualTo(96));
        expect(bar.right, lessThanOrEqualTo(readout.left - 8));
      },
    );
  }
  testWidgets('stock Hermes: avg_tps fills the readout when no measured '
      'speed is sent', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(avgTps: 42.37));
    expect(find.text('Avg 42.4 tok/s'), findsOneWidget);
    expect(
      find.byTooltip(RegExp('Average of the last few model calls')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('composer-context-breakdown-toggle')),
    );
    await tester.pump();
    expect(find.text('Recent avg · 42.4 tok/s'), findsOneWidget);
    expect(find.textContaining('not reported by this server'), findsNothing);

    // Measured speed, when a server sends it, still wins.
    await tester.pumpWidget(
      app(speed: GenerationSpeed.fromJson(snapshot()), avgTps: 42.37),
    );
    expect(find.text('Last 30.0 tok/s'), findsOneWidget);

    // Nothing reported at all stays honest.
    await tester.pumpWidget(app(avgTps: 0));
    expect(find.text('— tok/s'), findsOneWidget);
  });

  for (final rate in [0, 5, 15, 40]) {
    testWidgets('visible colour boundary $rate', (tester) async {
      final data = snapshot();
      (data['latest'] as Map)['output_tokens'] = rate * 10;
      await tester.pumpWidget(app(speed: GenerationSpeed.fromJson(data)));
      final text = tester.widget<Text>(
        find.byKey(const ValueKey('composer-generation-speed')),
      );
      final colors = {
        0: Colors.red.shade800,
        5: Colors.orange.shade900,
        15: Colors.green.shade800,
        40: Colors.blue.shade800,
      };
      expect(text.style!.color, colors[rate]);
      expect(
        find.byTooltip(RegExp(RegExp.escape(speedBand(rate.toDouble())))),
        findsOneWidget,
      );
    });
  }
}
