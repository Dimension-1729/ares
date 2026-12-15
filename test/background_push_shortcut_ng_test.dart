// #543: the keep-alive switch is turn-scoped; push enrolment (notifications
// after Ares is closed) lives under Notifications → Server push. Background
// work links straight to it, and settings search finds it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

void main() {
  const shortcut = ValueKey('background-work-push-shortcut');
  const serverPush = ValueKey('ng-notify-server-push');

  testWidgets(
    'Background work opens Notifications at Server push',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      SettingsFixture.platforms();
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app(category: SettingsCategory.device));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(shortcut),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(serverPush), findsNothing);
      await tester.ensureVisible(find.byKey(shortcut));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(shortcut));
      await tester.pumpAndSettle();
      expect(find.byKey(serverPush), findsOneWidget);
      expect(find.byKey(serverPush).hitTestable(), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(serverPush),
          matching: find.textContaining(
            RegExp('server push', caseSensitive: false),
          ),
        ),
        findsOneWidget,
      );
      expect(find.byKey(shortcut), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('settings search finds Server push', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    final fixture = SettingsFixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-search')),
      'server push',
    );
    await tester.pumpAndSettle();
    final result = find.byKey(
      const ValueKey('settings-result-ng.notifications.server_push'),
    );
    expect(result, findsOneWidget);
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.byKey(serverPush), findsOneWidget);
  });

  testWidgets(
    'no shortcut where Background work does not exist',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      SettingsFixture.platforms();
      final fixture = SettingsFixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app(category: SettingsCategory.device));
      await tester.pumpAndSettle();
      expect(find.byKey(shortcut), findsNothing);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }),
  );
}
