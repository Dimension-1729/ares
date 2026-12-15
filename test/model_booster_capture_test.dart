// Opt-in captures of the Models page's quota booster section. Writes PNGs only
// when HERMES_WORKSPACE_PREVIEW_DIR is set; otherwise it is an ordinary
// render-without-errors test.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/models_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/models_page_fixture.dart';

const _font = 'Roboto';
const _captureKey = ValueKey('booster-capture');

InlineSpan _readable(InlineSpan span) {
  if (span is! TextSpan) return span;
  return TextSpan(
    text: span.text,
    style: (span.style ?? const TextStyle()).copyWith(
      fontFamily: span.style?.fontFamily ?? _font,
    ),
    children: span.children?.map(_readable).toList(),
    locale: span.locale,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final status =
      jsonDecode(
            File('test/fixtures/model_booster_status.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  for (final brightness in Brightness.values) {
    for (final paused in [false, true]) {
      final name =
          'booster-${brightness.name}-${paused ? 'paused' : 'boosting'}';
      testWidgets('capture $name', (tester) async {
        tester.view.physicalSize = const Size(390, 1500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        NextGenLook.instance
          ..themeMode = brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light
          ..accent = NgAccent.violet
          ..pureBlack = false
          ..glow = true;
        await tester.runAsync(() async {
          final root =
              Platform.environment['FLUTTER_ROOT'] ??
              '/opt/homebrew/share/flutter';
          for (final font in {
            'Roboto':
                '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
            'MaterialIcons':
                '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            'Geist': 'assets/fonts/geist/Geist-Regular.ttf',
          }.entries) {
            final file = File(font.value);
            if (await file.exists()) {
              await (FontLoader(font.key)..addFont(
                    Future.value(
                      ByteData.sublistView(await file.readAsBytes()),
                    ),
                  ))
                  .load();
            }
          }
        });
        final fixture = ModelsFixture()
          ..booster = paused
              ? {
                  ...status,
                  'paused': true,
                  'status': {
                    ...status['status'] as Map<String, dynamic>,
                    'active': null,
                    'baseline_model': null,
                  },
                }
              : status;
        addTearDown(fixture.client.close);
        await tester.pumpWidget(
          RepaintBoundary(
            key: _captureKey,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: nextGenTheme(brightness, NextGenLook.instance),
              builder: (context, child) => NgLocalizationScope(child: child!),
              home: NgModelsPage(
                connection: modelsConnection,
                client: fixture.client,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('ng-booster')), findsOneWidget);
        expect(tester.takeException(), isNull);
        final dir = Platform.environment['HERMES_WORKSPACE_PREVIEW_DIR'];
        if (dir == null) return;
        for (final p in tester.allRenderObjects.whereType<RenderParagraph>()) {
          p.text = _readable(p.text);
        }
        await tester.pump();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(_captureKey),
        );
        await tester.runAsync(() async {
          await Directory(dir).create(recursive: true);
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }
}
