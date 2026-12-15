// Settings > Voice read-aloud switches: default, on, off, persistence across
// a restart (NextGenPreferences.load) and settings search.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/read_aloud_preference.dart';
import 'package:hermes_android/core/widgets/read_aloud_settings_card.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';
import 'support/settings_navigation.dart';

bool _switchValue(WidgetTester tester, Key key) =>
    tester.widget<SwitchListTile>(find.byKey(key)).value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    notificationPrefs.value = NotificationPrefs.defaults;
    readAloudSegmentsEnabled.value = true;
    readAloudHighlightEnabled.value = true;
  });

  group('ReadAloudPreferenceStore', () {
    test(
      'defaults to on when nothing is stored or the value is corrupt',
      () async {
        readAloudSegmentsEnabled.value = false;
        SharedPreferences.setMockInitialValues({});
        ReadAloudPreferenceStore.loadFromPrefs(
          await SharedPreferences.getInstance(),
        );
        expect(readAloudSegmentsEnabled.value, isTrue);

        SharedPreferences.setMockInitialValues({
          ReadAloudPreferenceStore.segmentsStorageKey: 'nope',
        });
        readAloudSegmentsEnabled.value = false;
        ReadAloudPreferenceStore.loadFromPrefs(
          await SharedPreferences.getInstance(),
        );
        expect(readAloudSegmentsEnabled.value, isTrue);
      },
    );

    test(
      'off persists and survives a restart through NextGenPreferences',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await ReadAloudPreferenceStore.setSegmentsEnabled(false, prefs);
        expect(readAloudSegmentsEnabled.value, isFalse);
        expect(
          prefs.getBool(ReadAloudPreferenceStore.segmentsStorageKey),
          false,
        );

        readAloudSegmentsEnabled.value = true; // A fresh process.
        NextGenPreferences.load(prefs);
        expect(readAloudSegmentsEnabled.value, isFalse);

        await ReadAloudPreferenceStore.setSegmentsEnabled(true, prefs);
        readAloudSegmentsEnabled.value = false;
        NextGenPreferences.load(prefs);
        expect(readAloudSegmentsEnabled.value, isTrue);
      },
    );
  });

  test('highlight off persists independently of segments', () async {
    final prefs = await SharedPreferences.getInstance();
    await ReadAloudPreferenceStore.setHighlightEnabled(false, prefs);
    expect(prefs.getBool(ReadAloudPreferenceStore.highlightStorageKey), false);
    readAloudHighlightEnabled.value = true; // A fresh process.
    NextGenPreferences.load(prefs);
    expect(readAloudHighlightEnabled.value, isFalse);
    expect(readAloudSegmentsEnabled.value, isTrue);
  });

  testWidgets('Settings > Voice highlight switch turns off and on again', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'voice');
    const key = ReadAloudSettingsCard.highlightSwitchKey;
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isTrue);
    expect(find.text('Highlight the sentence being read'), findsOneWidget);
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isFalse);
    expect(prefs.getBool(ReadAloudPreferenceStore.highlightStorageKey), false);
    expect(
      _switchValue(tester, ReadAloudSettingsCard.segmentsSwitchKey),
      isTrue,
    );
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isTrue);
  });

  testWidgets('settings search finds the highlight switch', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-search')),
      'highlight the sentence',
    );
    await tester.pumpAndSettle();
    final result = find.byKey(
      const ValueKey('settings-result-voice.read-aloud.highlight'),
    );
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(
      find.byKey(ReadAloudSettingsCard.highlightSwitchKey).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('Settings > Voice switch turns segments off and on again', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'voice');

    const key = ReadAloudSettingsCard.segmentsSwitchKey;
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isTrue);
    expect(find.text('Start speaking sooner'), findsOneWidget);

    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isFalse);
    expect(readAloudSegmentsEnabled.value, isFalse);
    expect(prefs.getBool(ReadAloudPreferenceStore.segmentsStorageKey), false);

    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(_switchValue(tester, key), isTrue);
    expect(prefs.getBool(ReadAloudPreferenceStore.segmentsStorageKey), true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings search finds the segments switch', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-search')),
      'speaking sooner',
    );
    await tester.pumpAndSettle();
    final result = find.byKey(
      const ValueKey('settings-result-voice.read-aloud.segments'),
    );
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(
      find.byKey(ReadAloudSettingsCard.segmentsSwitchKey).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('the card fits 320 px at 2x text with 48 dp switches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(child: ReadAloudSettingsCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final key in [
      ReadAloudSettingsCard.segmentsSwitchKey,
      ReadAloudSettingsCard.highlightSwitchKey,
    ]) {
      expect(tester.getSize(find.byKey(key)).height, greaterThanOrEqualTo(48));
    }
  });
}
