import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/sidebar_shortcuts.dart';
import 'package:hermes_android/nextgen/ui/sidebar_shortcuts_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => nextGenSidebarShortcuts.value = ngDefaultSidebarShortcuts);

  testWidgets(
    'Settings shows one compact row; its sheet changes a tile and resets',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      loadSidebarShortcuts(prefs);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                NgSidebarShortcutsSetting(
                  prefs: prefs,
                  parkedAutomotive: false,
                ),
                const ListTile(key: ValueKey('next-setting'), title: Text('x')),
              ],
            ),
          ),
        ),
      );
      final row = find.byKey(const ValueKey('ng-sidebar-shortcuts-setting'));
      expect(row, findsOneWidget);
      // A single list row: the next setting starts right below it, so the
      // Chat & sessions list does not move down.
      final rowHeight = tester.getSize(row).height;
      expect(rowHeight, lessThan(100));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('next-setting'))).dy,
        lessThan(110),
      );
      expect(
        find.descendant(
          of: row,
          matching: find.text('Scheduled · Insights · Capabilities · Discover'),
        ),
        findsOneWidget,
      );
      // The slot rows live in the sheet, not in the settings list.
      expect(
        find.byKey(const ValueKey('ng-sidebar-shortcut-slot-0')),
        findsNothing,
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('ng-sidebar-shortcut-slot-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('ng-sidebar-shortcut-choice-kanban')),
      );
      await tester.pumpAndSettle();
      expect(nextGenSidebarShortcuts.value.first, NgSidebarShortcut.kanban);
      expect(readSidebarShortcuts(prefs).first, NgSidebarShortcut.kanban);
      expect(
        find.descendant(
          of: row,
          matching: find.text('Kanban · Insights · Capabilities · Discover'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('ng-sidebar-shortcuts-reset')),
      );
      await tester.pumpAndSettle();
      expect(nextGenSidebarShortcuts.value, ngDefaultSidebarShortcuts);
      expect(readSidebarShortcuts(prefs), ngDefaultSidebarShortcuts);
    },
  );
}
