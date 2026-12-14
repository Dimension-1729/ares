import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/local_runtime_platform.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/phone_use_platform.dart';
import 'package:hermes_android/core/whats_new/release_notes.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/main.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/settings_navigation.dart';

void main() {
  test('this suite runs as a Play build', () {
    // This opt-in suite intentionally lives outside test/ so the ordinary
    // suite runs it only with ARES_PLAY_BUILD=true.
    expect(const bool.fromEnvironment('ARES_PLAY_BUILD'), isTrue);
  });

  test('Play keeps embedded Tailnet but excludes the private local runtime', () {
    expect(tailnetNativeBuildEnabled, isTrue);
    expect(isLocalRuntimeBuild, isFalse);
  });

  test('the Play build has no screen reading or control', () {
    // Google Play rejected the accessibility service; the bundle ships without it.
    final categories = PhoneUsePlatform.supportedCategoriesFor(
      platform: TargetPlatform.android,
      isWeb: false,
      parkedAutomotive: false,
    );
    expect(categories, PhoneCategories.playSupportedSet);
    expect(categories, isNot(contains(PhoneCategories.screenRead)));
    expect(categories, isNot(contains(PhoneCategories.screenControl)));

    final en = lookupAppLocalizations(const Locale('en'));
    for (final note in releaseNotes) {
      for (final item in note.items) {
        if (item.platforms != null &&
            !item.platforms!.contains(TargetPlatform.android)) {
          continue;
        }
        expect(item.text(en), isNot(contains('read the screen')));
        expect(item.text(en), isNot(contains('tap and type')));
      }
    }
  });

  testWidgets(
    'Play Settings have no update controls and keep the privacy link',
    (tester) async {
      // This opt-in suite intentionally lives outside test/ so the ordinary
      // suite runs it only with ARES_PLAY_BUILD=true.
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(HermesApp(connManager: ConnectionManager(prefs)));
      await tester.pumpAndSettle();
      unawaited(
        Navigator.of(tester.element(find.byType(NextGenHome))).push(
          MaterialPageRoute<void>(
            builder: (_) => SettingsScreen(
              connection: SavedConnection(
                id: 'play',
                label: 'Play',
                host: '127.0.0.1',
                port: 8642,
                dashboardPortOverride: 1,
                apiKey: '',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await openSettingsCategory(tester, 'security');
      await tester.ensureVisible(
        find.byKey(const ValueKey('privacy-policy-link')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Privacy policy'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSettingsCategory(tester, 'about');
      expect(find.text('Check for updates'), findsNothing);
      expect(find.text('Check for updates on launch'), findsNothing);
    },
  );
}
