import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pages the four changeable sidebar shortcut tiles can open. More and
/// Settings always sit beside them and are not part of this list.
enum NgSidebarShortcut {
  scheduled,
  insights,
  capabilities,
  discover,
  agents,
  kanban,
  projects,
  archived,
  memory,
  skills,
  models,
}

/// The four changeable tiles, in order (first row, then the start of the
/// second row). Their values are always distinct.
const List<NgSidebarShortcut> ngDefaultSidebarShortcuts = [
  NgSidebarShortcut.scheduled,
  NgSidebarShortcut.insights,
  NgSidebarShortcut.capabilities,
  NgSidebarShortcut.discover,
];

const ngSidebarShortcutsKey = 'nextgen_sidebar_shortcuts';

final ValueNotifier<List<NgSidebarShortcut>> nextGenSidebarShortcuts =
    ValueNotifier(ngDefaultSidebarShortcuts);

/// Reads a stored list leniently: unknown or repeated names fall back to the
/// default for that slot, or to the first unused shortcut, so a list from a
/// newer or older app still gives four distinct tiles.
List<NgSidebarShortcut> normaliseSidebarShortcuts(List<String>? stored) {
  final byName = {for (final s in NgSidebarShortcut.values) s.name: s};
  final slots = List<NgSidebarShortcut?>.filled(
    ngDefaultSidebarShortcuts.length,
    null,
  );
  final used = <NgSidebarShortcut>{};
  for (var i = 0; i < slots.length; i++) {
    final value = (stored != null && i < stored.length)
        ? byName[stored[i]]
        : null;
    if (value != null && used.add(value)) slots[i] = value;
  }
  for (var i = 0; i < slots.length; i++) {
    if (slots[i] != null) continue;
    final fallback = ngDefaultSidebarShortcuts[i];
    slots[i] = used.add(fallback)
        ? fallback
        : NgSidebarShortcut.values.firstWhere(used.add);
  }
  return List.unmodifiable(slots.cast<NgSidebarShortcut>());
}

List<NgSidebarShortcut> readSidebarShortcuts(SharedPreferences prefs) {
  try {
    final raw = prefs.get(ngSidebarShortcutsKey);
    return normaliseSidebarShortcuts(
      raw is List ? raw.whereType<String>().toList() : null,
    );
  } catch (_) {
    return ngDefaultSidebarShortcuts;
  }
}

void loadSidebarShortcuts(SharedPreferences prefs) {
  nextGenSidebarShortcuts.value = readSidebarShortcuts(prefs);
}

/// Puts [shortcut] in [slot]. If it is already in another slot the two swap,
/// so every tile stays distinct.
List<NgSidebarShortcut> withSidebarShortcut(
  List<NgSidebarShortcut> current,
  int slot,
  NgSidebarShortcut shortcut,
) {
  final next = normaliseSidebarShortcuts([for (final s in current) s.name]);
  final list = [...next];
  if (slot < 0 || slot >= list.length) return next;
  final existing = list.indexOf(shortcut);
  if (existing >= 0) list[existing] = list[slot];
  list[slot] = shortcut;
  return List.unmodifiable(list);
}

Future<void> saveSidebarShortcuts(
  SharedPreferences prefs,
  List<NgSidebarShortcut> shortcuts,
) async {
  final value = normaliseSidebarShortcuts([for (final s in shortcuts) s.name]);
  nextGenSidebarShortcuts.value = value;
  try {
    if (listEquals(value, ngDefaultSidebarShortcuts)) {
      await prefs.remove(ngSidebarShortcutsKey);
    } else {
      await prefs.setStringList(ngSidebarShortcutsKey, [
        for (final s in value) s.name,
      ]);
    }
  } catch (_) {
    // The choice still holds for this visit if storage fails.
  }
}
