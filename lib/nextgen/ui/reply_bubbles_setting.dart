// Settings › Appearance › "Separate bubble for each message" (off by
// default): stored by [NextGenPreferences.setSeparateReplyBubbles]; open
// transcripts re-draw as soon as it flips.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/settings/settings_browser.dart';
import '../nextgen_l10n.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

SettingsItem ngSeparateReplyBubblesSettingsItem(
  SharedPreferences prefs,
) => SettingsItem(
  id: 'ng.appearance.separateReplyBubbles',
  category: SettingsCategory.appearance,
  title: (l) => l.ng_bubbles_setting_title,
  summary: (l) => l.ng_bubbles_setting_subtitle,
  terms: (l) =>
      '${l.ng_bubbles_setting_title} ${l.ng_bubbles_copy_all} ${l.ng_copy} bubbles',
  builder: (_) => ValueListenableBuilder<bool>(
    valueListenable: nextGenSeparateReplyBubbles,
    builder: (context, enabled, _) {
      final c = NgColors.of(context);
      return NgCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile.adaptive(
          key: const ValueKey('ng-separate-reply-bubbles-setting'),
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
          title: Text(
            ngL.ng_bubbles_setting_title,
            style: NgType.body.copyWith(color: c.text),
          ),
          subtitle: Text(
            ngL.ng_bubbles_setting_subtitle,
            style: NgType.bodySmall.copyWith(color: c.text3),
          ),
          value: enabled,
          onChanged: (value) =>
              NextGenPreferences.setSeparateReplyBubbles(prefs, value),
        ),
      );
    },
  ),
);
