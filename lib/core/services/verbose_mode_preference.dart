import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether chats display verbose details (expanded thinking/tool disclosures
/// and turn metadata). Stored in [SharedPreferences] under `'verbose_mode'`.
final ValueNotifier<bool> verboseModeEnabled = ValueNotifier(false);

abstract final class VerboseModePreferenceStore {
  static const storageKey = 'verbose_mode';

  static bool read(SharedPreferences prefs) {
    final value = prefs.getBool(storageKey) ?? false;
    verboseModeEnabled.value = value;
    return value;
  }

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      read(prefs);
    } catch (_) {
      // Never block startup on a preference read error.
    }
  }

  static Future<void> setEnabled(
    bool enabled, {
    SharedPreferences? prefs,
  }) async {
    verboseModeEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(storageKey, enabled);
    } catch (_) {
      // In-memory state already updated; persistence can retry on next write.
    }
  }
}
