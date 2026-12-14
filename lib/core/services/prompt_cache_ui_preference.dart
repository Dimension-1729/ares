import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the compact prompt-cache warm/cold status row is shown above the
/// composer context meter. Default ON; loaded at startup.
final ValueNotifier<bool> promptCacheStatusEnabled = ValueNotifier(true);

/// Whether the flame/snowflake icon in the prompt-cache status row animates.
/// Default ON; loaded at startup. Preserved independently of
/// [promptCacheStatusEnabled].
final ValueNotifier<bool> promptCacheAnimationEnabled = ValueNotifier(true);

/// Reads and persists the per-device prompt-cache UI preferences.
abstract final class PromptCacheUiPreferenceStore {
  static const statusStorageKey = 'hermes_prompt_cache_status_enabled';
  static const animationStorageKey = 'hermes_prompt_cache_animation_enabled';

  static bool _readBoolOrDefault(
    SharedPreferences prefs,
    String key, {
    bool fallback = true,
  }) {
    try {
      final raw = prefs.get(key);
      return raw is bool ? raw : fallback;
    } catch (_) {
      return fallback;
    }
  }

  /// Synchronously hydrates both notifiers from an already-loaded
  /// [SharedPreferences] instance. Corrupt or missing entries keep defaults.
  static void loadFromPrefs(SharedPreferences prefs) {
    promptCacheStatusEnabled.value = _readBoolOrDefault(
      prefs,
      statusStorageKey,
    );
    promptCacheAnimationEnabled.value = _readBoolOrDefault(
      prefs,
      animationStorageKey,
    );
  }

  /// Reads persisted values into [promptCacheStatusEnabled] and
  /// [promptCacheAnimationEnabled]. Never throws on storage errors.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      loadFromPrefs(prefs);
    } catch (_) {
      // Keep current/default values if preferences cannot be opened.
    }
  }

  /// Updates [promptCacheStatusEnabled] immediately and persists it to device
  /// storage without modifying [promptCacheAnimationEnabled].
  static Future<void> setStatusEnabled(
    bool enabled, [
    SharedPreferences? prefs,
  ]) async {
    promptCacheStatusEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(statusStorageKey, enabled);
    } catch (_) {
      // Live UI already updated; persistence can retry on next write.
    }
  }

  /// Updates [promptCacheAnimationEnabled] immediately and persists it to
  /// device storage.
  static Future<void> setAnimationEnabled(
    bool enabled, [
    SharedPreferences? prefs,
  ]) async {
    promptCacheAnimationEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(animationStorageKey, enabled);
    } catch (_) {
      // Live UI already updated; persistence can retry on next write.
    }
  }
}
