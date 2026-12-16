import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/text_size_preference.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';
import 'support/settings_navigation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    notificationPrefs.value = NotificationPrefs.defaults;
  });

  test('baseline inventory IDs and intended scope cannot disappear', () {
    final baseline =
        jsonDecode(
              File('test/fixtures/settings_inventory.json').readAsStringSync(),
            )
            as List;
    final lines = File('docs/settings-inventory.md').readAsLinesSync().where(
      (line) =>
          line.startsWith('| ') &&
          !line.startsWith('| Stable') &&
          !line.startsWith('| ---'),
    );
    final actual = {
      for (final line in lines)
        line.split('|')[1].trim(): line
            .split('|')
            .map((s) => s.trim())
            .toList(),
    };
    expect(actual.length, lines.length, reason: 'Unique stable IDs');
    expect(actual.keys.toSet(), baseline.map((e) => e['id']).toSet());
    for (final entry in baseline) {
      final row = actual[entry['id']]!;
      expect(row[3], entry['category'], reason: entry['id']);
      expect(row[4], entry['scope'], reason: entry['id']);
      expect(row[5], isNotEmpty);
    }
  });

  test(
    'all 14 translated variants include new settings strings in source order',
    () {
      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
      final keys = en.keys
          .where((key) => key.toString().startsWith('settings_'))
          .toList();
      final arbs = Directory('lib/l10n').listSync().whereType<File>().where(
        (file) =>
            file.path.endsWith('.arb') && !file.path.endsWith('app_en.arb'),
      );
      expect(arbs.length, 14);
      for (final arb in arbs) {
        final values = jsonDecode(arb.readAsStringSync()) as Map;
        expect(
          values.keys.where(keys.contains).toList(),
          keys,
          reason: arb.path,
        );
        for (final key in keys) {
          expect(values[key], isNotEmpty, reason: '${arb.path}: $key');
        }
      }
    },
  );

  testWidgets(
    'nextgen search catalog has expected items and search retains query on back',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      final browser = tester.widget<SettingsBrowser>(
        find.byType(SettingsBrowser),
      );
      final items = browser.items;
      expect(items.map((e) => e.id).toSet().length, items.length);
      expect(items.any((e) => e.id == 'classic.chat.density'), isFalse);
      expect(items.any((e) => e.id == 'ng.theme'), isTrue);
      final baseline =
          jsonDecode(
                File(
                  'test/fixtures/settings_inventory.json',
                ).readAsStringSync(),
              )
              as List;
      final expected =
          baseline
              .where((e) => e['scope'] == 'shared' || e['scope'] == 'nextgen')
              .map((e) => e['target'])
              .toSet()
            ..removeAll({
              'desktop',
              'shortcuts',
              'interface.mode',
              'notifications',
              'notifications.push',
              'connection.info',
            })
            ..add('ng.notifications');
      expect(
        items.map((e) => e.id).toSet(),
        containsAll(expected),
        reason:
            'Every baseline control has a live category host in its intended experience',
      );
      await openSettingsCategory(tester, 'chat');
      final reopen = find.byKey(const ValueKey('ng-reopen-chat'));
      await tester.scrollUntilVisible(
        reopen,
        180,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('settings-list-chat')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(reopen.hitTestable(), findsOneWidget);
      await tester.tap(reopen);
      await tester.pumpAndSettle();
      expect(prefs.getBool(NextGenPreferences.reopenKey), isFalse);
      expect(prefs.getString('verbose_mode'), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'terminal font',
      );
      await tester.pumpAndSettle();
      final result = find.byKey(
        const ValueKey('settings-result-presentation.font.terminal'),
      );
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('presentation-terminal-font')).hitTestable(),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(result, findsOneWidget, reason: 'Back retains search');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'nested text size and notification changes survive reopening settings',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      await openSettingsCategory(tester, 'appearance');
      final textSize = find.descendant(
        of: find.byKey(const ValueKey('settings-control-text-size')),
        matching: find.byType(ListTile),
      );
      await tester.ensureVisible(textSize);
      await tester.pumpAndSettle();
      await tester.tap(textSize);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Large').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Large').last);
      await tester.pumpAndSettle();
      expect(TextSizePreferenceStore(prefs).read(), TextSizePreference.large);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        fixture.app(category: SettingsCategory.appearance),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Large'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSettingsCategory(tester, 'notifications');
      final mute = find.byKey(const ValueKey('mute-app-sounds'));
      await tester.ensureVisible(mute);
      // New notification rows put this control below the initial viewport.
      // Complete the scroll/layout before deriving the pointer hit target.
      await tester.pumpAndSettle();
      expect(mute.hitTestable(), findsOneWidget);
      await tester.tap(mute);
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.muteAppSounds, isTrue);
      expect(
        prefs.getString(NotificationPrefsStore.storageKey),
        contains('muteAppSounds'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        fixture.app(category: SettingsCategory.notifications),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(mute).value, isTrue);
      expect(prefs.getKeys().where((k) => k.contains('notification')), {
        NotificationPrefsStore.storageKey,
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('appearance writes NextGen pure black store', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app(category: SettingsCategory.appearance));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pure black'));
    await tester.pumpAndSettle();
    expect(prefs.getBool(NextGenPreferences.pureBlackKey), isTrue);
    expect(prefs.getString('theme_mode'), isNull);
  });

  testWidgets(
    'NextGen theme supports keyboard activation with a 48dp themed target',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(
        fixture.app(category: SettingsCategory.appearance),
      );
      await tester.pumpAndSettle();
      final dark = find.text('Dark');
      final context = tester.element(dark);
      final c = NgColors.of(context);
      expect(
        Theme.of(context).segmentedButtonTheme.style!.backgroundColor!.resolve({
          WidgetState.selected,
        }),
        c.accentSoft,
      );
      expect(
        Theme.of(context).radioTheme.fillColor!.resolve({WidgetState.selected}),
        c.accent,
      );
      Focus.of(context).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(prefs.getString(NextGenPreferences.themeModeKey), 'dark');
      expect(
        tester.getSize(find.byKey(const ValueKey('ng-theme-mode'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(prefs.getString('theme_mode'), isNull);
    },
  );

  testWidgets('gateway owner change ignores delayed signed-in identity', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final held = Completer<http.Response>();
    final old = SettingsFixture(
      prefs,
      id: 'old',
      reply: (request) => request.url.path.endsWith('auth/me')
          ? held.future
          : Future.value(http.Response('{}', 503)),
    );
    final current = SettingsFixture(prefs, id: 'current');
    addTearDown(old.dispose);
    addTearDown(current.dispose);
    await tester.pumpWidget(old.app(category: SettingsCategory.connections));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpWidget(
      current.app(category: SettingsCategory.connections),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    held.complete(
      http.Response(
        '{"username":"stale-person","display_name":"Stale owner"}',
        200,
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.textContaining('Stale owner'), findsNothing);
    expect(find.textContaining('stale-person'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final category in SettingsCategory.values) {
    testWidgets('nextgen ${category.name} at 320px, large text, RTL', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(
        fixture.app(category: category, locale: const Locale('ar'), scale: 2.0),
      );
      if (category == SettingsCategory.connections) {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      } else {
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      if (category == SettingsCategory.connections) {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      } else {
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
