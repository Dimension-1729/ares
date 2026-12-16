import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../parked_automotive.dart';
import '../play_build.dart';
import 'auto_messaging_service.dart';
import 'turn_notification_service.dart';

/// Whether finished replies are offered to Android Auto as car-readable
/// conversation notifications. Default ON (the shipped behaviour); loaded at
/// startup. Only meaningful where [AndroidAutoNotifications.available].
final ValueNotifier<bool> androidAutoNotificationsEnabled = ValueNotifier(true);

/// How a finished reply may be announced when the phone itself would not
/// alert (Ares on screen, a stopped turn, or server push owning the phone).
typedef ReplyAlertRoute = ({String? skip, String? carOnlyElse});

/// Android Auto conversation notifications: availability, the user switch,
/// car-projection detection and the reply-alert decision.
abstract final class AndroidAutoNotifications {
  static const storageKey = 'ares_android_auto_notifications';

  /// Skip reasons recorded in "Recent notifications" (already localised by
  /// [TurnNotificationService.localizedAttemptDetail]).
  static const onScreen = 'Ares was on screen';
  static const stopped = 'the turn was stopped';
  static const serverPush = 'server push delivers replies';

  @visibleForTesting
  static bool? debugAvailable;
  @visibleForTesting
  static MethodChannel? debugChannel;

  static MethodChannel get _channel =>
      debugChannel ?? AutoMessagingService.platform;

  /// Builds that carry the Android Auto extensions: Android, not the Play
  /// phone bundle (which omits them since 5.0.6) and not parked Automotive.
  static bool get available =>
      debugAvailable ??
      (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          !isPlayBuild &&
          !isParkedAutomotive);

  /// The car path is compiled in and the user has it on.
  static bool get active => available && androidAutoNotificationsEnabled.value;

  /// Phone conversation notifications are car-readable, so a build with the
  /// Auto extensions honours the switch; other builds keep their behaviour.
  static bool get conversationsAllowed =>
      !available || androidAutoNotificationsEnabled.value;

  static bool _read(SharedPreferences prefs) {
    try {
      final raw = prefs.get(storageKey);
      return raw is bool ? raw : true;
    } catch (_) {
      return true;
    }
  }

  static void loadFromPrefs(SharedPreferences prefs) {
    androidAutoNotificationsEnabled.value = _read(prefs);
  }

  static Future<void> load() async {
    try {
      loadFromPrefs(await SharedPreferences.getInstance());
    } catch (_) {
      // Keep the default if preferences cannot be opened.
    }
  }

  /// Applies the switch immediately, persists it, and on Android builds with
  /// the extensions creates the channel (on) or withdraws posted car
  /// conversations (off). The channel itself is left in place when off.
  static Future<void> setEnabled(
    bool enabled, [
    SharedPreferences? prefs,
  ]) async {
    androidAutoNotificationsEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(storageKey, enabled);
    } catch (_) {
      // Live state already updated.
    }
    if (!available) return;
    if (enabled) {
      await ensureChannel();
    } else {
      try {
        await _channel.invokeMethod<void>('cancelAll');
      } catch (_) {
        // No native owner: nothing was posted through it.
      }
    }
  }

  /// Creates the conversation channel eagerly, so it exists before the first
  /// reply (and a missing channel on a device means "never enabled").
  static Future<void> ensureChannel() async {
    if (!active) return;
    try {
      await _channel.invokeMethod<void>('ensureChannel', {
        'channelLabel': TurnNotificationService.turnChannel.name,
      });
    } catch (_) {
      // Posting creates it as well; never fail startup over this.
    }
  }

  /// Whether Android Auto is projecting from this phone, as last reported by
  /// the native owner (the androidx.car.app connection provider and its
  /// update broadcast). False until proven, and on builds without the path.
  static final ValueNotifier<bool> carProjected = ValueNotifier(false);

  /// The car path is on and a car is projecting now.
  static bool get carActive => active && carProjected.value;

  /// Asks the native owner for the current projection state.
  static Future<void> refreshCarConnection() async {
    if (!available) return;
    try {
      carProjected.value =
          await _channel.invokeMethod<bool>('carConnected') == true;
    } catch (_) {
      carProjected.value = false;
    }
  }

  /// Decides a finished reply's alert. [skip] names why nothing is posted;
  /// [carOnlyElse] means "post only the car conversation (a car is
  /// projecting), otherwise skip for this reason".
  static ReplyAlertRoute replyRoute({
    required bool onScreen,
    required bool stopped,
    required bool serverPush,
    required bool failed,
  }) {
    final phoneBlock = onScreen
        ? AndroidAutoNotifications.onScreen
        : stopped
        ? AndroidAutoNotifications.stopped
        : serverPush
        ? AndroidAutoNotifications.serverPush
        : null;
    if (phoneBlock == null) return (skip: null, carOnlyElse: null);
    return carActive && !stopped && !failed
        ? (skip: null, carOnlyElse: phoneBlock)
        : (skip: phoneBlock, carOnlyElse: null);
  }
}
