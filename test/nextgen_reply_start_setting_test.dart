// The "Keep the start of new replies in view" setting (#494): default on,
// persisted across restarts, reachable from Settings and its search, and
// usable at 320 px with 2x text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

const _layouts = <({String name, Size size, double scale})>[
  (name: 'phone', size: Size(390, 700), scale: 1),
  (name: '320px 2x text', size: Size(320, 640), scale: 2),
];

void main() {
  tearDown(() => nextGenReplyStartInView.value = true);

  group('Keep the start of new replies in view setting', () {
    setUp(SettingsFixture.platforms);

    test('defaults on and survives a restart', () async {
      SharedPreferences.setMockInitialValues({});
      var prefs = await SharedPreferences.getInstance();
      expect(NextGenPreferences.replyStartInView(prefs), isTrue);
      NextGenPreferences.load(prefs);
      expect(nextGenReplyStartInView.value, isTrue);

      await NextGenPreferences.setReplyStartInView(prefs, false);
      expect(nextGenReplyStartInView.value, isFalse);
      expect(prefs.getBool(NextGenPreferences.replyStartInViewKey), isFalse);

      // A fresh start reads the stored value.
      nextGenReplyStartInView.value = true;
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.replyStartInViewKey: false,
      });
      prefs = await SharedPreferences.getInstance();
      NextGenPreferences.load(prefs);
      expect(nextGenReplyStartInView.value, isFalse);
    });

    for (final layout in _layouts) {
      testWidgets('switch toggles, persists and fits (${layout.name})', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        NextGenPreferences.load(prefs);
        final fixture = SettingsFixture(prefs);
        addTearDown(fixture.dispose);
        await tester.binding.setSurfaceSize(layout.size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          fixture.app(scale: layout.scale, target: 'ng.chat.replyStartInView'),
        );
        await tester.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('ng-reply-start-in-view'));
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(
          find.text('Keep the start of new replies in view'),
          findsWidgets,
        );

        await tester.tap(
          find.descendant(of: toggle, matching: find.byType(Switch)),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        expect(prefs.getBool(NextGenPreferences.replyStartInViewKey), isFalse);
        expect(nextGenReplyStartInView.value, isFalse);

        await tester.tap(
          find.descendant(of: toggle, matching: find.byType(Switch)),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(prefs.getBool(NextGenPreferences.replyStartInViewKey), isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('settings search finds the switch', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      for (final query in ['start of new replies', 'first line']) {
        await tester.enterText(
          find.byKey(const ValueKey('settings-search')),
          query,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('settings-result-ng.chat.replyStartInView'),
          ),
          findsOneWidget,
          reason: query,
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  });
}
