import 'package:flutter/material.dart';

import '../../core/services/connector_push.dart';
import '../../core/services/mobile_push_service.dart';
import '../../core/services/notification_prefs.dart';
import '../../l10n/app_localizations.dart';
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

/// Opt-in message previews for server push (docs/push-previews.md). Both
/// switches default off. Previews off: notifications stay activity-only.
/// Lock screen off: the lock screen gets the redacted public version.
class NgPushPreviewSettings extends StatelessWidget {
  const NgPushPreviewSettings({
    required this.connectionId,
    this.connector,
    this.companion,
    super.key,
  });

  final String connectionId;

  /// Injectable for tests; default to the app-wide instances.
  final ConnectorPush? connector;
  final MobilePushService? companion;

  ConnectorPush get _connector => connector ?? ConnectorPush.instance;
  MobilePushService get _companion => companion ?? MobilePushService.shared;

  /// Server push for this connection that can carry a preview: the connector
  /// seals its own previews; the companion advertises `previews` (schema 1).
  bool _serverSupports() =>
      _connector.state.value.deliversRepliesFor(connectionId) ||
      (_companion.enabled &&
          _companion.connectionId == connectionId &&
          _companion.serverPreviews == true);

  Future<void> _set(Future<void> Function(bool) store, bool value) async {
    await store(value);
    // Take down notifications that already show text when either switch
    // goes off. The companion path does this on its native preference sync.
    if (!value) await _connector.cancelVisible();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final c = NgColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        notificationPrefs,
        _connector.state,
        _companion,
      ]),
      builder: (context, _) {
        final prefs = notificationPrefs.value;
        final supported = _serverSupports();
        final previews = prefs.pushPreviews;
        final lock = prefs.pushLockScreen;
        return NgCard(
          key: const ValueKey('ng-push-previews-card'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                key: const ValueKey('ng-push-previews'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.ng_push_previews_title),
                // The privacy wording follows what is shown: never claims
                // "activity only" while text is included, or vice versa.
                // Previews default on, so without server support the
                // switch reads on while notifications stay activity-only.
                subtitle: Text(
                  previews && supported
                      ? l.ng_push_previews_on_hint
                      : l.ng_push_previews_off_hint,
                ),
                value: previews,
                // Turning off always works; turning on needs server support.
                onChanged: previews || supported
                    ? (v) => _set(NotificationPrefsStore.setPushPreviews, v)
                    : null,
              ),
              SwitchListTile(
                key: const ValueKey('ng-push-previews-lock'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.ng_push_previews_lock_title),
                subtitle: Text(
                  lock
                      ? l.ng_push_previews_lock_on_hint
                      : l.ng_push_previews_lock_off_hint,
                ),
                value: lock,
                onChanged: lock || (previews && supported)
                    ? (v) => _set(
                        NotificationPrefsStore.setPushPreviewsLockScreen,
                        v,
                      )
                    : null,
              ),
              if (!supported)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l.ng_push_previews_unavailable,
                    key: const ValueKey('ng-push-previews-unavailable'),
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Search terms for the notifications settings item.
String ngPushPreviewTerms(AppLocalizations l) =>
    '${l.ng_push_previews_title} ${l.ng_push_previews_lock_title}';
