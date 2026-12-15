import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/data/sidebar_shortcuts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const d = ngDefaultSidebarShortcuts;

  test('defaults: Scheduled, Insights, Capabilities, Discover', () {
    expect(d, [
      NgSidebarShortcut.scheduled,
      NgSidebarShortcut.insights,
      NgSidebarShortcut.capabilities,
      NgSidebarShortcut.discover,
    ]);
    expect(normaliseSidebarShortcuts(null), d);
    expect(normaliseSidebarShortcuts(const []), d);
  });

  test('stored lists are read leniently and stay four distinct tiles', () {
    expect(
      normaliseSidebarShortcuts(const ['kanban', 'agents', 'memory', 'skills']),
      [
        NgSidebarShortcut.kanban,
        NgSidebarShortcut.agents,
        NgSidebarShortcut.memory,
        NgSidebarShortcut.skills,
      ],
    );
    // Unknown names (a newer app's shortcut) fall back to that slot's default.
    expect(normaliseSidebarShortcuts(const ['kanban', 'future-thing']), [
      NgSidebarShortcut.kanban,
      NgSidebarShortcut.insights,
      NgSidebarShortcut.capabilities,
      NgSidebarShortcut.discover,
    ]);
    // Repeats are dropped; the default for the slot fills in when free...
    expect(normaliseSidebarShortcuts(const ['kanban', 'kanban', 'kanban']), [
      NgSidebarShortcut.kanban,
      NgSidebarShortcut.insights,
      NgSidebarShortcut.capabilities,
      NgSidebarShortcut.discover,
    ]);
    // ...or the first unused shortcut when the default is taken.
    final r = normaliseSidebarShortcuts(const [
      'insights',
      'scheduled',
      'scheduled',
      'capabilities',
    ]);
    expect(r.toSet().length, 4);
    expect(r, [
      NgSidebarShortcut.insights,
      NgSidebarShortcut.scheduled,
      NgSidebarShortcut.discover,
      NgSidebarShortcut.capabilities,
    ]);
    // Extra entries are ignored; More and Settings are not shortcuts.
    expect(
      normaliseSidebarShortcuts(const [
        'more',
        'settings',
        'kanban',
        'agents',
        'memory',
        'skills',
      ]),
      [
        NgSidebarShortcut.scheduled,
        NgSidebarShortcut.insights,
        NgSidebarShortcut.kanban,
        NgSidebarShortcut.agents,
      ],
    );
  });

  test('choosing a shortcut already shown swaps the two tiles', () {
    expect(withSidebarShortcut(d, 0, NgSidebarShortcut.discover), [
      NgSidebarShortcut.discover,
      NgSidebarShortcut.insights,
      NgSidebarShortcut.capabilities,
      NgSidebarShortcut.scheduled,
    ]);
    expect(withSidebarShortcut(d, 3, NgSidebarShortcut.kanban), [
      NgSidebarShortcut.scheduled,
      NgSidebarShortcut.insights,
      NgSidebarShortcut.capabilities,
      NgSidebarShortcut.kanban,
    ]);
    expect(withSidebarShortcut(d, 1, NgSidebarShortcut.insights), d);
    expect(withSidebarShortcut(d, 9, NgSidebarShortcut.kanban), d);
  });

  test(
    'save stores non-defaults, clears defaults, and load reads back',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await saveSidebarShortcuts(
        prefs,
        withSidebarShortcut(d, 2, NgSidebarShortcut.kanban),
      );
      expect(prefs.getStringList(ngSidebarShortcutsKey), [
        'scheduled',
        'insights',
        'kanban',
        'discover',
      ]);
      nextGenSidebarShortcuts.value = d;
      loadSidebarShortcuts(prefs);
      expect(nextGenSidebarShortcuts.value[2], NgSidebarShortcut.kanban);
      await saveSidebarShortcuts(prefs, d);
      expect(prefs.containsKey(ngSidebarShortcutsKey), isFalse);
      expect(nextGenSidebarShortcuts.value, d);

      SharedPreferences.setMockInitialValues({ngSidebarShortcutsKey: 'broken'});
      expect(readSidebarShortcuts(await SharedPreferences.getInstance()), d);
    },
  );
}
