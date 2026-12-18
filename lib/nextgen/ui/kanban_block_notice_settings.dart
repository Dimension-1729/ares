// Settings switch: "Warn when Kanban is unavailable" (#546).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/settings/settings_browser.dart';
import '../data/kanban_block_notice_setting.dart';
import '../nextgen_l10n.dart';

SettingsItem ngKanbanBlockNoticeSettingsItem(SharedPreferences prefs) =>
    SettingsItem(
      id: 'ng.chat.kanbanBlockNotice',
      category: SettingsCategory.chat,
      title: (l) => l.ng_cards_kanban_notice_setting_title,
      summary: (l) => l.ng_cards_kanban_notice_setting_subtitle,
      terms: (l) => '${l.ng_more_kanban} ${l.ng_kanban_block_insecure}',
      builder: (_) => ValueListenableBuilder<bool>(
        valueListenable: nextGenKanbanBlockNotice,
        builder: (context, enabled, _) => Card(
          child: SwitchListTile(
            key: const ValueKey('ng-kanban-block-notice-setting'),
            title: Text(ngL.ng_cards_kanban_notice_setting_title),
            subtitle: Text(ngL.ng_cards_kanban_notice_setting_subtitle),
            value: enabled,
            onChanged: (value) => ngSetKanbanBlockNotice(prefs, value),
          ),
        ),
      ),
    );
