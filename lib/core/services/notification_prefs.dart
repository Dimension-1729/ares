import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The native-notification kinds, mirroring the desktop app's seven toggles.
///
/// [approval] and [input] are "attention" kinds: they exist so a blocking
/// prompt cannot be missed while the app is away. The rest describe work that
/// finished in the background.
enum HermesNotificationKind {
  approval,
  input,
  turnDone,
  turnError,
  backgroundDone,
  credits,
  plugin,
  newFreeModels,
  assignedFreeModelUnavailable,
}

enum WindowsCompletionSound { system, mail, reminder, silent }

/// Per-device notification preferences: one master switch and a toggle per
/// kind. Stored in [SharedPreferences] so they survive restarts and never
/// leave the device.
@immutable
class NotificationPrefs {
  final bool enabled;

  /// Device-local enrolment generation; off/on cycles invalidate old polls.
  final int freeModelsRevision;
  final Map<HermesNotificationKind, bool> kinds;

  final WindowsCompletionSound completionSound;
  final bool shareWindowActivity;

  /// Silences the completion sound Ares plays in the app while it is in
  /// front (Desktop's "Mute interface sounds"). Notifications keep theirs.
  final bool muteAppSounds;

  /// Server push may show the start of a reply (docs/push-previews.md).
  /// On by default. Off: notifications say only that there is new activity.
  final bool pushPreviews;

  /// Lets [pushPreviews] text show on the lock screen; see [pushLockScreen].
  final bool pushPreviewsLockScreen;

  /// The lock-screen opt-in only counts while previews themselves are on.
  bool get pushLockScreen => pushPreviews && pushPreviewsLockScreen;

  const NotificationPrefs({
    required this.enabled,
    required this.kinds,
    this.freeModelsRevision = 0,
    this.completionSound = WindowsCompletionSound.system,
    this.shareWindowActivity = false,
    this.muteAppSounds = false,
    this.pushPreviews = true,
    this.pushPreviewsLockScreen = false,
  });

  static const defaults = NotificationPrefs(
    enabled: true,
    kinds: {
      HermesNotificationKind.approval: true,
      HermesNotificationKind.input: true,
      HermesNotificationKind.turnDone: true,
      HermesNotificationKind.turnError: true,
      HermesNotificationKind.backgroundDone: true,
      HermesNotificationKind.credits: true,
      HermesNotificationKind.plugin: true,
      HermesNotificationKind.newFreeModels: false,
      HermesNotificationKind.assignedFreeModelUnavailable: false,
    },
  );

  /// Whether [kind] may post: the master switch gates every kind.
  bool kindEnabled(HermesNotificationKind kind) =>
      enabled && kinds[kind] == true;

  NotificationPrefs copyWith({
    bool? enabled,
    HermesNotificationKind? kind,
    bool? kindValue,
    WindowsCompletionSound? completionSound,
    bool? shareWindowActivity,
    bool? muteAppSounds,
    bool? pushPreviews,
    bool? pushPreviewsLockScreen,
  }) {
    final nextKinds = Map<HermesNotificationKind, bool>.from(kinds);
    if (kind != null && kindValue != null) {
      nextKinds[kind] = kindValue;
    }
    return NotificationPrefs(
      enabled: enabled ?? this.enabled,
      freeModelsRevision:
          freeModelsRevision +
          ((enabled != null && enabled != this.enabled) ||
                  ((kind == HermesNotificationKind.newFreeModels ||
                          kind ==
                              HermesNotificationKind
                                  .assignedFreeModelUnavailable) &&
                      kindValue != null &&
                      kinds[kind] != kindValue)
              ? 1
              : 0),
      kinds: nextKinds,
      completionSound: completionSound ?? this.completionSound,
      shareWindowActivity: shareWindowActivity ?? this.shareWindowActivity,
      muteAppSounds: muteAppSounds ?? this.muteAppSounds,
      pushPreviews: pushPreviews ?? this.pushPreviews,
      pushPreviewsLockScreen:
          pushPreviewsLockScreen ?? this.pushPreviewsLockScreen,
    );
  }

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) {
    final kinds = Map<HermesNotificationKind, bool>.from(defaults.kinds);
    final rawKinds = json['kinds'];
    if (rawKinds is Map) {
      for (final kind in HermesNotificationKind.values) {
        final value = rawKinds[kind.name];
        if (value is bool) {
          kinds[kind] = value;
        }
      }
    }
    return NotificationPrefs(
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      freeModelsRevision:
          json['freeModelsRevision'] is int &&
              (json['freeModelsRevision'] as int) >= 0
          ? json['freeModelsRevision'] as int
          : 0,
      kinds: kinds,
      shareWindowActivity: json['shareWindowActivity'] == true,
      muteAppSounds: json['muteAppSounds'] == true,
      pushPreviews: json['pushPreviews'] != false,
      pushPreviewsLockScreen: json['pushPreviewsLockScreen'] == true,
      completionSound:
          WindowsCompletionSound.values
              .where((s) => s.name == json['windowsSound'])
              .firstOrNull ??
          WindowsCompletionSound.system,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    if (freeModelsRevision != 0) 'freeModelsRevision': freeModelsRevision,
    if (shareWindowActivity) 'shareWindowActivity': true,
    if (muteAppSounds) 'muteAppSounds': true,
    // Native push code reads these two keys headlessly from this same JSON.
    if (!pushPreviews) 'pushPreviews': false,
    if (pushPreviewsLockScreen) 'pushPreviewsLockScreen': true,
    if (completionSound != WindowsCompletionSound.system)
      'windowsSound': completionSound.name,
    'kinds': {for (final entry in kinds.entries) entry.key.name: entry.value},
  };
}

/// The live value every dispatcher reads synchronously; the settings screen
/// writes through [NotificationPrefsStore] so the change persists per device.
final ValueNotifier<NotificationPrefs> notificationPrefs = ValueNotifier(
  NotificationPrefs.defaults,
);

/// Convenience for dispatchers: may [kind] post right now?
bool notificationKindEnabled(HermesNotificationKind kind) =>
    notificationPrefs.value.kindEnabled(kind);

/// Loads and persists [notificationPrefs] on this device.
abstract final class NotificationPrefsStore {
  static const storageKey = 'hermes_notification_prefs';

  /// Reads the persisted value into [notificationPrefs]. Safe to call on every
  /// startup; a corrupt value keeps the defaults instead of throwing.
  static Future<void> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final raw = store.getString(storageKey);
      if (raw == null) return;
      final parsed = jsonDecode(raw);
      if (parsed is Map<String, dynamic>) {
        notificationPrefs.value = NotificationPrefs.fromJson(parsed);
      }
    } catch (_) {
      // A corrupt value must never block startup; defaults stay in place.
    }
  }

  static Future<void> setEnabled(bool enabled) async {
    final next = notificationPrefs.value.copyWith(enabled: enabled);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setShareWindowActivity(bool value) async {
    final next = notificationPrefs.value.copyWith(shareWindowActivity: value);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setPushPreviews(bool value) async {
    final next = notificationPrefs.value.copyWith(pushPreviews: value);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setPushPreviewsLockScreen(bool value) async {
    final next = notificationPrefs.value.copyWith(
      pushPreviewsLockScreen: value,
    );
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setMuteAppSounds(bool value) async {
    final next = notificationPrefs.value.copyWith(muteAppSounds: value);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setWindowsSound(WindowsCompletionSound sound) async {
    final next = notificationPrefs.value.copyWith(completionSound: sound);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void> setKind(HermesNotificationKind kind, bool value) async {
    final next = notificationPrefs.value.copyWith(kind: kind, kindValue: value);
    notificationPrefs.value = next;
    await _persist(next);
  }

  static Future<void>? _pendingWrite;

  /// Readers which reload the shared cache must not race a synchronous
  /// preference listener with the durable write that immediately follows it.
  static Future<void> settlePendingWrites() async {
    await Future<void>.delayed(Duration.zero);
    await _pendingWrite;
  }

  static Future<void> _persist(NotificationPrefs prefs) {
    final run = _write(prefs);
    _pendingWrite = run;
    return run.whenComplete(() {
      if (identical(_pendingWrite, run)) _pendingWrite = null;
    });
  }

  static Future<void> _write(NotificationPrefs prefs) async {
    try {
      final store = await SharedPreferences.getInstance();
      await store.setString(storageKey, jsonEncode(prefs.toJson()));
    } catch (_) {
      // Persistence is best-effort: the live value already changed.
    }
  }
}
