// Settings switch: "Show chats that need you first" (PR #478).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/settings/settings_browser.dart';
import '../data/sidebar_attention_first_setting.dart';
import '../nextgen_l10n.dart';

SettingsItem ngSidebarAttentionFirstSettingsItem(SharedPreferences prefs) =>
    SettingsItem(
      id: 'ng.chat.sidebarAttentionFirst',
      category: SettingsCategory.chat,
      title: (l) => l.ng_sidebar_attention_first_title,
      summary: (l) => l.ng_sidebar_attention_first_subtitle,
      terms: (l) => '${l.approval_needed} ${l.input_needed}',
      builder: (_) => ValueListenableBuilder<bool>(
        valueListenable: nextGenSidebarAttentionFirst,
        builder: (context, enabled, _) => Card(
          child: SwitchListTile(
            key: const ValueKey('ng-sidebar-attention-first-setting'),
            title: Text(ngL.ng_sidebar_attention_first_title),
            subtitle: Text(ngL.ng_sidebar_attention_first_subtitle),
            value: enabled,
            onChanged: (value) => ngSetSidebarAttentionFirst(prefs, value),
          ),
        ),
      ),
    );
