import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/sidebar_shortcuts.dart';
import '../nextgen_l10n.dart';
import 'sessions_sidebar.dart' show NgDestination;

/// What a sidebar shortcut tile shows and opens.
typedef NgSidebarShortcutInfo = ({
  IconData icon,
  String label,
  NgDestination destination,
});

/// Discover is not offered on parked Android Automotive; a slot holding it
/// shows Agents there instead, as the fixed grid did before.
NgSidebarShortcut effectiveSidebarShortcut(
  NgSidebarShortcut shortcut, {
  required bool parkedAutomotive,
}) => parkedAutomotive && shortcut == NgSidebarShortcut.discover
    ? NgSidebarShortcut.agents
    : shortcut;

NgSidebarShortcutInfo sidebarShortcutInfo(NgSidebarShortcut shortcut) =>
    switch (shortcut) {
      NgSidebarShortcut.scheduled => (
        icon: Icons.schedule,
        label: ngL.ng_scheduled,
        destination: NgDestination.scheduled,
      ),
      NgSidebarShortcut.insights => (
        icon: Icons.insights_outlined,
        label: ngL.ng_insights,
        destination: NgDestination.insights,
      ),
      NgSidebarShortcut.capabilities => (
        icon: Icons.extension_outlined,
        label: ngL.ng_capabilities,
        destination: NgDestination.capabilities,
      ),
      NgSidebarShortcut.discover => (
        icon: Icons.explore_outlined,
        label: ngL.ng_discover_title,
        destination: NgDestination.discover,
      ),
      NgSidebarShortcut.agents => (
        icon: Icons.smart_toy_outlined,
        label: ngL.ng_agents,
        destination: NgDestination.agents,
      ),
      NgSidebarShortcut.kanban => (
        icon: Icons.view_kanban_outlined,
        label: ngL.ng_more_kanban,
        destination: NgDestination.kanban,
      ),
      NgSidebarShortcut.projects => (
        icon: Icons.folder_outlined,
        label: ngL.ng_projects,
        destination: NgDestination.projects,
      ),
      NgSidebarShortcut.archived => (
        icon: Icons.archive_outlined,
        label: ngL.ng_archived_chats,
        destination: NgDestination.archived,
      ),
      NgSidebarShortcut.memory => (
        icon: Icons.memory,
        label: ngL.ng_memory,
        destination: NgDestination.memory,
      ),
      NgSidebarShortcut.skills => (
        icon: Icons.auto_fix_high_outlined,
        label: ngL.ng_skills_library,
        destination: NgDestination.skills,
      ),
      NgSidebarShortcut.models => (
        icon: Icons.tune,
        label: ngL.ng_model_management,
        destination: NgDestination.models,
      ),
    };

/// Shortcuts offered in the picker on this device.
List<NgSidebarShortcut> offeredSidebarShortcuts({
  required bool parkedAutomotive,
}) => [
  for (final s in NgSidebarShortcut.values)
    if (!(parkedAutomotive && s == NgSidebarShortcut.discover)) s,
];

/// Bottom sheet to choose what tile [slot] opens. Choosing a shortcut that is
/// already on another tile swaps the two.
Future<void> showSidebarShortcutPicker(
  BuildContext context, {
  required SharedPreferences prefs,
  required int slot,
  required bool parkedAutomotive,
}) async {
  final current = nextGenSidebarShortcuts.value;
  final selected = effectiveSidebarShortcut(
    current[slot],
    parkedAutomotive: parkedAutomotive,
  );
  final choice = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        key: const ValueKey('ng-sidebar-shortcut-picker'),
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              ngL.ng_sidebar_shortcuts_change,
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            subtitle: Text(ngL.ng_sidebar_shortcuts_fixed),
          ),
          for (final s in offeredSidebarShortcuts(
            parkedAutomotive: parkedAutomotive,
          ))
            () {
              final info = sidebarShortcutInfo(s);
              return ListTile(
                key: ValueKey('ng-sidebar-shortcut-choice-${s.name}'),
                leading: Icon(info.icon),
                title: Text(info.label),
                trailing: s == selected ? const Icon(Icons.check) : null,
                selected: s == selected,
                onTap: () => Navigator.of(sheetContext).pop(s),
              );
            }(),
          const Divider(),
          ListTile(
            key: const ValueKey('ng-sidebar-shortcut-reset'),
            leading: const Icon(Icons.restart_alt),
            title: Text(ngL.ng_sidebar_shortcuts_reset),
            onTap: () => Navigator.of(sheetContext).pop(#reset),
          ),
        ],
      ),
    ),
  );
  if (choice == #reset) {
    await saveSidebarShortcuts(prefs, ngDefaultSidebarShortcuts);
  } else if (choice is NgSidebarShortcut) {
    await saveSidebarShortcuts(
      prefs,
      withSidebarShortcut(nextGenSidebarShortcuts.value, slot, choice),
    );
  }
}

/// Settings row: one compact line listing the four tiles. Tapping it opens a
/// sheet with one row per changeable tile, plus reset. Kept to a single row so
/// the Chat & sessions settings below it stay where they were.
class NgSidebarShortcutsSetting extends StatelessWidget {
  const NgSidebarShortcutsSetting({
    super.key,
    required this.prefs,
    required this.parkedAutomotive,
  });

  final SharedPreferences prefs;
  final bool parkedAutomotive;

  String _labels(List<NgSidebarShortcut> shortcuts) => [
    for (final s in shortcuts)
      sidebarShortcutInfo(
        effectiveSidebarShortcut(s, parkedAutomotive: parkedAutomotive),
      ).label,
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<NgSidebarShortcut>>(
      valueListenable: nextGenSidebarShortcuts,
      builder: (context, shortcuts, _) => Card(
        child: ListTile(
          key: const ValueKey('ng-sidebar-shortcuts-setting'),
          title: Text(ngL.ng_sidebar_shortcuts_title),
          subtitle: Text(
            _labels(shortcuts),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openSlots(context),
        ),
      ),
    );
  }

  Future<void> _openSlots(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ValueListenableBuilder<List<NgSidebarShortcut>>(
        valueListenable: nextGenSidebarShortcuts,
        builder: (context, shortcuts, _) => ListView(
          key: const ValueKey('ng-sidebar-shortcuts-slots'),
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                ngL.ng_sidebar_shortcuts_title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(ngL.ng_sidebar_shortcuts_subtitle),
            ),
            for (var i = 0; i < shortcuts.length; i++)
              () {
                final info = sidebarShortcutInfo(
                  effectiveSidebarShortcut(
                    shortcuts[i],
                    parkedAutomotive: parkedAutomotive,
                  ),
                );
                return ListTile(
                  key: ValueKey('ng-sidebar-shortcut-slot-$i'),
                  leading: Icon(info.icon),
                  title: Text(info.label),
                  subtitle: Text(ngL.ng_sidebar_shortcuts_slot(i + 1)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showSidebarShortcutPicker(
                    context,
                    prefs: prefs,
                    slot: i,
                    parkedAutomotive: parkedAutomotive,
                  ),
                );
              }(),
            const Divider(),
            ListTile(
              key: const ValueKey('ng-sidebar-shortcuts-reset'),
              leading: const Icon(Icons.restart_alt),
              title: Text(ngL.ng_sidebar_shortcuts_reset),
              onTap: () =>
                  saveSidebarShortcuts(prefs, ngDefaultSidebarShortcuts),
            ),
          ],
        ),
      ),
    ),
  );
}
