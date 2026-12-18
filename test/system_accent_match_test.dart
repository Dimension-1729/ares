// #544: a "Match system" entry in the NextGen accent picker. Default off
// (existing accents stay), persisted in the accent preference, follows the
// platform seed through ColorScheme.fromSeed(contrastLevel: 0.5), falls back
// to the default accent without a platform colour, and picking a named
// accent switches back.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/theme/system_accent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

const _wallpaper = Color(0xFF9C27B0);
const _option = ValueKey('ng-accent-system');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    final prefs = await SharedPreferences.getInstance();
    NextGenPreferences.load(prefs);
    return prefs;
  }

  tearDown(() {
    NgSystemAccent.instance.debugReset();
    NextGenLook.instance
      ..accent = NgAccent.blue
      ..matchSystem = false;
  });

  group('preference', () {
    test('default is off and an existing accent is kept', () async {
      await prefsWith({});
      expect(NextGenLook.instance.matchSystem, isFalse);
      expect(NextGenLook.instance.accent, NgAccent.blue);
      await prefsWith({NextGenPreferences.accentKey: 'green'});
      expect(NextGenLook.instance.matchSystem, isFalse);
      expect(NextGenLook.instance.accent, NgAccent.green);
    });

    test('on persists across a restart; a named accent turns it off', () async {
      final prefs = await prefsWith({NextGenPreferences.accentKey: 'pink'});
      await NextGenPreferences.setMatchSystem(prefs);
      expect(NextGenLook.instance.matchSystem, isTrue);
      expect(prefs.getString(NextGenPreferences.accentKey), 'system');

      // Restart: a fresh load reads the stored choice.
      NextGenLook.instance.matchSystem = false;
      NextGenPreferences.load(prefs);
      expect(NextGenLook.instance.matchSystem, isTrue);
      expect(NextGenLook.instance.accent, NgAccent.blue);

      await NextGenPreferences.setAccent(prefs, NgAccent.teal);
      expect(NextGenLook.instance.matchSystem, isFalse);
      NextGenPreferences.load(prefs);
      expect(NextGenLook.instance.matchSystem, isFalse);
      expect(NextGenLook.instance.accent, NgAccent.teal);
    });
  });

  group('theme', () {
    test('follows the seed through the medium-contrast pipeline', () {
      for (final brightness in Brightness.values) {
        final look = NextGenLook()
          ..matchSystem = true
          ..systemSeed = _wallpaper;
        final scheme = ColorScheme.fromSeed(
          seedColor: _wallpaper,
          brightness: brightness,
          contrastLevel: 0.5,
        );
        final c = nextGenTheme(brightness, look).extension<NgColors>()!;
        expect(c.accent, scheme.primary);
        expect(c.onAccent, scheme.onPrimary);
        expect(c.accentText, scheme.primary);
        expect(
          _contrast(c.accent, c.onAccent),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness',
        );
        expect(
          _contrast(c.accentText, c.surface),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness',
        );
      }
    });

    test('readable for very light and very dark seeds', () {
      for (final seed in const [
        Color(0xFFFFFF00),
        Color(0xFF000033),
        Color(0xFF808080),
      ]) {
        for (final brightness in Brightness.values) {
          final c = NgColors.build(
            brightness,
            NgAccent.blue,
            false,
            true,
            systemSeed: seed,
          );
          expect(
            _contrast(c.accent, c.onAccent),
            greaterThanOrEqualTo(4.5),
            reason: '$seed $brightness',
          );
          expect(
            _contrast(c.accentText, c.surface),
            greaterThanOrEqualTo(4.5),
            reason: '$seed $brightness',
          );
        }
      }
    });

    test('without a platform colour it is the default accent', () {
      for (final brightness in Brightness.values) {
        final blue = nextGenTheme(
          brightness,
          NextGenLook(),
        ).extension<NgColors>()!;
        final fallback = nextGenTheme(
          brightness,
          NextGenLook()..matchSystem = true,
        ).extension<NgColors>()!;
        expect(fallback.accent, blue.accent);
      }
    });

    test('off ignores a known platform colour', () {
      final look = NextGenLook(accent: NgAccent.green)..systemSeed = _wallpaper;
      final c = nextGenTheme(Brightness.light, look).extension<NgColors>()!;
      expect(c.accent, ngAccentSwatch(NgAccent.green, Brightness.light));
    });
  });

  group('platform read', () {
    const channel = MethodChannel('io.material.plugins/dynamic_color');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('reads the Android wallpaper palette', () async {
      // Five tonal palettes of 13 common tones; index 4 is tone 40 of the
      // primary (wallpaper) palette.
      const primary40 = 0xFF6A1B9A;
      // Android's IntArray arrives as an Int32List of signed ARGB values.
      final palette = Int32List(65)
        ..fillRange(0, 65, 0xFF808080)
        ..[4] = primary40;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == DynamicColorPlugin.methodName ? palette : null,
      );
      NgSystemAccent.instance.debugReset();
      // debugReset restores the real platform reader.
      await NgSystemAccent.instance.refresh();
      expect(NextGenLook.instance.systemSeed?.toARGB32(), primary40);
      expect(NgSystemAccent.instance.available.value, isTrue);
    });

    test('falls back to the desktop accent colour', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == DynamicColorPlugin.accentColorMethodName
            ? 0xFF0078D4
            : null,
      );
      NgSystemAccent.instance.debugReset();
      await NgSystemAccent.instance.refresh();
      expect(NextGenLook.instance.systemSeed?.toARGB32(), 0xFF0078D4);
    });

    test('no plugin answer means unavailable, not a crash', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'boom'),
      );
      NgSystemAccent.instance.debugReset();
      await NgSystemAccent.instance.refresh();
      expect(NextGenLook.instance.systemSeed, isNull);
      expect(NgSystemAccent.instance.available.value, isFalse);
    });
  });

  group('settings picker', () {
    Future<SettingsFixture> pump(
      WidgetTester tester, {
      Color? seed,
      Map<String, Object> values = const {},
      double scale = 1,
      Size size = const Size(800, 1600),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(values);
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      NextGenPreferences.load(prefs);
      NgSystemAccent.instance.debugReset(reader: () async => seed);
      await NgSystemAccent.instance.refresh();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(
        fixture.app(category: SettingsCategory.appearance, scale: scale),
      );
      await tester.pumpAndSettle();
      return fixture;
    }

    bool selected(WidgetTester tester) => find
        .descendant(of: find.byKey(_option), matching: find.byIcon(Icons.check))
        .evaluate()
        .isNotEmpty;

    testWidgets('choosing it applies the system colour; a palette reverts', (
      tester,
    ) async {
      final fixture = await pump(tester, seed: _wallpaper);
      final scheme = ColorScheme.fromSeed(
        seedColor: _wallpaper,
        brightness: Brightness.light,
        contrastLevel: 0.5,
      );
      BuildContext ctx() => tester.element(find.byKey(_option));
      expect(NgColors.of(ctx()).accent, isNot(scheme.primary));
      expect(
        tester.getSize(find.byKey(_option)).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.widget<IconButton>(find.byKey(_option)).tooltip,
        'Match system',
      );

      await tester.tap(find.byKey(_option));
      await tester.pumpAndSettle();
      expect(NextGenLook.instance.matchSystem, isTrue);
      expect(fixture.prefs.getString(NextGenPreferences.accentKey), 'system');
      expect(
        find.descendant(
          of: find.byKey(_option),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      // No named accent shows as chosen.
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.tap(find.byTooltip('Teal'));
      await tester.pumpAndSettle();
      expect(NextGenLook.instance.matchSystem, isFalse);
      expect(fixture.prefs.getString(NextGenPreferences.accentKey), 'teal');
      expect(
        find.descendant(
          of: find.byKey(_option),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      expect(NextGenLook.instance.accent, NgAccent.teal);
    });

    testWidgets('the app theme rebuilds on both transitions', (tester) async {
      await pump(tester, seed: _wallpaper);
      final scheme = ColorScheme.fromSeed(
        seedColor: _wallpaper,
        brightness: Brightness.light,
        contrastLevel: 0.5,
      );
      // The fixture's MaterialApp theme is built once; NextGen's live theme
      // is driven by NextGenLook, so assert through the look → theme path.
      var notified = 0;
      void count() => notified++;
      NextGenLook.instance.addListener(count);
      addTearDown(() => NextGenLook.instance.removeListener(count));
      await tester.tap(find.byKey(_option));
      await tester.pumpAndSettle();
      expect(notified, 1);
      expect(
        nextGenTheme(
          Brightness.light,
          NextGenLook.instance,
        ).extension<NgColors>()!.accent,
        scheme.primary,
      );
      await tester.tap(find.byTooltip('Blue'));
      await tester.pumpAndSettle();
      expect(notified, 2);
      expect(
        nextGenTheme(
          Brightness.light,
          NextGenLook.instance,
        ).extension<NgColors>()!.accent,
        ngAccentSwatch(NgAccent.blue, Brightness.light),
      );
    });

    testWidgets('restored selection shows as chosen', (tester) async {
      await pump(
        tester,
        seed: _wallpaper,
        values: {NextGenPreferences.accentKey: 'system'},
      );
      expect(selected(tester), isTrue);
    });

    testWidgets('disabled with an explanation where unsupported', (
      tester,
    ) async {
      await pump(tester);
      final button = tester.widget<IconButton>(find.byKey(_option));
      expect(button.onPressed, isNull);
      expect(button.tooltip, contains("isn't available"));
      expect(
        find.byKey(const ValueKey('ng-accent-system-unavailable')),
        findsOneWidget,
      );
      expect(NextGenLook.instance.matchSystem, isFalse);
    });

    testWidgets('no overflow at 320 px and 2x text', (tester) async {
      await pump(
        tester,
        seed: _wallpaper,
        scale: 2,
        size: const Size(320, 1400),
      );
      expect(find.byKey(_option), findsOneWidget);
      await pump(tester, scale: 2, size: const Size(320, 1400));
      expect(
        find.byKey(const ValueKey('ng-accent-system-unavailable')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('settings search finds Match system', (tester) async {
      SharedPreferences.setMockInitialValues({});
      SettingsFixture.platforms();
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'match system',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-result-ng.theme')),
        findsOneWidget,
      );
    });
  });
}
