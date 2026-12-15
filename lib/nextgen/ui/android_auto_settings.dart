import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/android_auto_notifications.dart';
import '../../l10n/app_localizations.dart';
import '../nextgen_l10n.dart';
import 'widgets.dart';

/// "Android Auto message notifications" switch, shown only on Android builds
/// that carry the Android Auto extensions. Default ON. Off stops car
/// conversation notifications (replies fall back to ordinary phone alerts);
/// the Android channel is left in place.
class AndroidAutoNotificationsSettingsCard extends StatelessWidget {
  const AndroidAutoNotificationsSettingsCard({super.key, this.preferences});

  final SharedPreferences? preferences;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context) ?? ngL;
    return NgCard(
      key: const ValueKey('ng-auto-notifications-card'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ValueListenableBuilder<bool>(
        valueListenable: androidAutoNotificationsEnabled,
        builder: (context, enabled, _) => SwitchListTile(
          key: const ValueKey('ng-auto-notifications-toggle'),
          contentPadding: EdgeInsets.zero,
          title: Text(l.ng_auto_notifications_title),
          subtitle: Text(l.ng_auto_notifications_hint),
          value: enabled,
          onChanged: (next) =>
              unawaited(AndroidAutoNotifications.setEnabled(next, preferences)),
        ),
      ),
    );
  }
}
