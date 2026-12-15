import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';
import '../chat_toolbar_selection.dart';
import '../nextgen_l10n.dart';
import 'widgets.dart';

/// Settings > Chat card for the chat toolbar: the two switches and the
/// per-icon choice. Kept out of settings_page.dart so it stays small.
class NgChatToolbarSettingsCard extends StatelessWidget {
  const NgChatToolbarSettingsCard({super.key, required this.prefs});

  final SharedPreferences prefs;

  static String actionLabel(BuildContext context, String id) => switch (id) {
    NgChatToolbarAction.find =>
      context.sharedL10n.release_chat_find_in_transcript,
    NgChatToolbarAction.files =>
      context.sharedL10n.release_core_session_files_view_session_files,
    NgChatToolbarAction.wake => ngL.wake_word_title,
    NgChatToolbarAction.voice => ngL.voice_engine_title,
    NgChatToolbarAction.palette => ngL.palette_open,
    NgChatToolbarAction.browser =>
      context.sharedL10n.release_chat_open_browser_preview,
    NgChatToolbarAction.queue =>
      context.sharedL10n.release_core_gateway_queue_screen_gateway_queue,
    NgChatToolbarAction.workers => ngL.workspace_workers,
    NgChatToolbarAction.history => ngL.ng_session_history,
    _ => ngL.ng_usage,
  };

  @override
  Widget build(BuildContext context) {
    final selection = NgChatToolbarSelection.forPrefs(prefs);
    void failed(bool ok) {
      if (!ok && context.mounted) {
        ngToast(context, context.sharedL10n.appearance_save_failed);
      }
    }

    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) => Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              key: const ValueKey('ng-toolbar-show-title'),
              title: Text(ngL.ng_shell_toolbar_show_title),
              subtitle: Text(ngL.ng_shell_toolbar_show_title_hint),
              value: selection.showTitle,
              onChanged: (value) async =>
                  failed(await selection.setShowTitle(value)),
            ),
            SwitchListTile(
              key: const ValueKey('ng-toolbar-customisable'),
              title: Text(ngL.ng_shell_toolbar_customisable),
              subtitle: Text(ngL.ng_shell_toolbar_customisable_hint),
              value: selection.customisable,
              onChanged: (value) async =>
                  failed(await selection.setCustomisable(value)),
            ),
            if (selection.customisable)
              for (final id in NgChatToolbarAction.ordered)
                CheckboxListTile(
                  key: ValueKey('ng-toolbar-$id'),
                  title: Text(actionLabel(context, id)),
                  value: selection.selected.contains(id),
                  onChanged: selection.busy
                      ? null
                      : (value) async {
                          // A queued callback can outlive the enabled
                          // build; busy rejection is not an I/O error.
                          if (selection.busy) return;
                          failed(
                            await selection.setSelected(id, value ?? false),
                          );
                        },
                ),
          ],
        ),
      ),
    );
  }
}
