import 'support/settings_navigation.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'dart:async';
import 'package:hermes_android/core/services/locale_preference.dart';
import 'package:hermes_android/core/l10n/l10n.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/services/config_backup.dart';
import 'package:hermes_android/core/services/config_backup_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/theme/hermes_theme.dart';
import 'package:hermes_android/main.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpRoot(
  WidgetTester tester,
  SharedPreferences prefs,
  GlobalKey<HermesAppState> key,
) async {
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(),
      child: HermesApp(key: key, connManager: ConnectionManager(prefs)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'ng_first_run_done': true,
    });
    PackageInfo.setMockInitialValues(
      appName: 'Hermes',
      packageName: 'com.nous.hermes',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => <Object>[],
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  testWidgets(
    'language follows Ukrainian device and explicit choice survives relaunch',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [
        Locale('uk'),
        Locale('ru'),
      ];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey<HermesAppState>();
      await _pumpRoot(tester, prefs, key);
      expect(find.text('Ласкаво просимо до Ares'), findsOneWidget);
      await key.currentState!.setLocale(const Locale('en'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Ares'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpRoot(tester, prefs, GlobalKey<HermesAppState>());
      expect(find.text('Welcome to Ares'), findsOneWidget);
      expect(LocalePreference.read(prefs), const Locale('en'));
      for (final locale in preferredSupportedLocales()) {
        await LocalePreference.save(prefs, locale);
        expect(LocalePreference.read(prefs), locale);
        expect(LocalePreference.name(locale), isNotEmpty);
      }
      await LocalePreference.save(prefs, null);
      expect(LocalePreference.read(prefs), isNull);
      expect(
        resolvePreferredLocale(const [
          Locale('uk'),
          Locale('ru'),
        ], preferredSupportedLocales()),
        const Locale('uk'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpRoot(tester, prefs, GlobalKey<HermesAppState>());
      expect(find.text('Ласкаво просимо до Ares'), findsOneWidget);
    },
  );

  testWidgets(
    'Polish runtime choice survives relaunch with current Core copy',
    (tester) async {
      tester.binding.platformDispatcher.localesTestValue = const [Locale('en')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey<HermesAppState>();
      await _pumpRoot(tester, prefs, key);
      await key.currentState!.setLocale(const Locale('pl'));
      await tester.pumpAndSettle();
      expect(LocalePreference.read(prefs), const Locale('pl'));
      expect(LocalePreference.name(const Locale('pl')), 'Polski');
      final localizedContext = tester.element(find.byType(Navigator).first);
      expect(Localizations.localeOf(localizedContext), const Locale('pl'));
      expect(
        localizedContext.l10n.ng_core_handoff_title,
        'Kończenie zadań grupowych',
      );
      expect(localizedContext.l10n.ng_core_handoff_update, contains('Core'));
      expect(localizedContext.l10n.ng_wheel_list_view, 'Widok listy');
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpRoot(tester, prefs, GlobalKey<HermesAppState>());
      final relaunchedContext = tester.element(find.byType(Navigator).first);
      expect(Localizations.localeOf(relaunchedContext), const Locale('pl'));
      expect(relaunchedContext.l10n.ng_wheel_next, 'Następny');
    },
  );

  testWidgets(
    'settings language picker lists every catalogue and switches in place',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 860);
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        final fonts =
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
        for (final entry in {
          'Roboto': 'Roboto-Regular.ttf',
          'MaterialIcons': 'MaterialIcons-Regular.otf',
        }.entries) {
          await (FontLoader(entry.key)..addFont(
                Future.value(
                  ByteData.sublistView(
                    await File('$fonts/${entry.value}').readAsBytes(),
                  ),
                ),
              ))
              .load();
        }
      });
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey<HermesAppState>();
      await _pumpRoot(tester, prefs, key);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(
            builder: (routeContext) => Theme(
              data: Theme.of(routeContext).copyWith(
                textTheme: Theme.of(
                  routeContext,
                ).textTheme.apply(fontFamily: 'Roboto'),
              ),
              child: RepaintBoundary(
                key: const Key('language-preview'),
                child: SettingsScreen(
                  connection: SavedConnection(
                    id: 'fixture',
                    label: 'Fixture',
                    host: 'fixture.local',
                    port: 8642,
                    apiKey: '',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await openSettingsCategory(tester, 'general');
      final picker = find.byKey(const ValueKey('app-language-system'));
      expect(picker, findsOneWidget);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      final ukrainian = find.text('Українська').last;
      await tester.ensureVisible(ukrainian);
      await tester.tap(ukrainian);
      await tester.pumpAndSettle();
      expect(find.text('Налаштування'), findsOneWidget);
      expect(prefs.getString(LocalePreference.key), 'uk');
      expect(
        tester.state<NavigatorState>(find.byType(Navigator).first),
        same(navigator),
      );
      expect(tester.takeException(), isNull);
      if (Platform.environment['HERMES_WORKSPACE_PREVIEW_DIR']
          case final String previewDirectory) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('language-preview')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '$previewDirectory/settings-uk.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'HermesHeader follows palette surfaces and keeps Cinzel branding',
    (tester) async {
      for (final brightness in Brightness.values) {
        for (final palette in HermesPalette.values) {
          final theme = hermesTheme(brightness, palette: palette);
          final tokens = theme.extension<HermesTokens>()!;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: const Scaffold(
                body: HermesHeader(subtitle: 'Header subtitle'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final header = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('ARES'),
                  matching: find.byType(Container),
                )
                .first,
          );
          final decoration = header.decoration! as BoxDecoration;
          expect(decoration.color, tokens.surface);
          expect((decoration.border! as Border).bottom.color, tokens.accent);
          final title = tester.widget<Text>(find.text('ARES'));
          expect(title.style!.color, tokens.accent);
          expect(title.style!.fontFamily, 'Cinzel');
          expect(title.style!.letterSpacing, 6);
          expect(
            tester.widget<Text>(find.text('Header subtitle')).style!.color,
            tokens.muted,
          );
        }
      }
    },
  );

  testWidgets(
    'restored locale updates the current root without replacing navigation',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey<HermesAppState>();
      await _pumpRoot(tester, prefs, key);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      final result =
          await ConfigBackupService(
            connectionManager: key.currentState!.widget.connManager,
            preferences: prefs,
          ).import(
            ConfigBackup(
              createdAt: DateTime.utc(2026),
              appVersion: 'fixture',
              connections: const [],
              preferences: const {'app_locale': 'uk'},
            ),
            mode: ConfigImportMode.merge,
          );
      key.currentState!.refreshAppearancePreferences();
      await tester.pumpAndSettle();
      expect(result.preferencesApplied, 1);
      expect(LocalePreference.read(prefs), const Locale('uk'));
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp).first).locale,
        const Locale('uk'),
      );
      expect(
        tester.state<NavigatorState>(find.byType(Navigator).first),
        same(navigator),
      );
    },
  );
}
