import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_auto_notifications.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/android_auto_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('android-auto-settings-test');
  late List<String> native;
  const toggle = ValueKey('ng-auto-notifications-toggle');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    androidAutoNotificationsEnabled.value = true;
    AndroidAutoNotifications.debugAvailable = true;
    AndroidAutoNotifications.debugChannel = channel;
    native = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      native.add(call.method);
      return null;
    });
  });
  tearDown(() {
    AndroidAutoNotifications.debugAvailable = null;
    AndroidAutoNotifications.debugChannel = null;
    androidAutoNotificationsEnabled.value = true;
    messenger.setMockMethodCallHandler(channel, null);
  });

  Widget wrap(
    Widget child, {
    double scale = 1,
    Locale locale = const Locale('en'),
  }) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nextGenTheme(Brightness.dark, NextGenLook()),
    builder: (context, inner) => NgLocalizationScope(
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: inner!,
      ),
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  testWidgets('defaults ON; off and on persist and rebuild the switch', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      wrap(AndroidAutoNotificationsSettingsCard(preferences: prefs)),
    );
    expect(find.text(ngL.ng_auto_notifications_title), findsOneWidget);
    expect(find.text(ngL.ng_auto_notifications_hint), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isTrue);

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isFalse);
    expect(prefs.getBool(AndroidAutoNotifications.storageKey), isFalse);
    expect(native, ['cancelAll']);

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isTrue);
    expect(prefs.getBool(AndroidAutoNotifications.storageKey), isTrue);
    expect(native, ['cancelAll', 'ensureChannel']);

    // An external change (startup load) also rebuilds it.
    androidAutoNotificationsEnabled.value = false;
    await tester.pump();
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isFalse);
  });

  testWidgets('fits 320 px at 2.0x text with a 48 dp target', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final locale in const [Locale('en'), Locale('de'), Locale('ru')]) {
      await tester.pumpWidget(
        wrap(
          const AndroidAutoNotificationsSettingsCard(),
          scale: 2,
          locale: locale,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$locale');
      expect(
        tester.getSize(find.byKey(toggle)).height,
        greaterThanOrEqualTo(48),
      );
    }
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrap(const AndroidAutoNotificationsSettingsCard()));
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.byKey(toggle));
    // The switch announces its title, not just "switch".
    expect(node.label, contains('Android Auto message notifications'));
    semantics.dispose();
  });

  group('Settings catalogue', () {
    Future<SettingsFixture> pump(WidgetTester tester) async {
      SettingsFixture.platforms();
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      return fixture;
    }

    testWidgets('builds with the extensions list it under Notifications and '
        'search finds it', (tester) async {
      await pump(tester);
      final browser = tester.widget<SettingsBrowser>(
        find.byType(SettingsBrowser),
      );
      final item = browser.items
          .where((i) => i.id == 'ng.notifications.androidAuto')
          .single;
      expect(item.category, SettingsCategory.notifications);
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'android auto',
      );
      await tester.pumpAndSettle();
      expect(find.text(ngL.ng_auto_notifications_title), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('builds without the extensions (Play, parked, other '
        'platforms) show no switch', (tester) async {
      AndroidAutoNotifications.debugAvailable = false;
      await pump(tester);
      final browser = tester.widget<SettingsBrowser>(
        find.byType(SettingsBrowser),
      );
      expect(
        browser.items.where((i) => i.id == 'ng.notifications.androidAuto'),
        isEmpty,
      );
    });
  });
}
