import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether provider-direct read aloud synthesises a long reply in segments,
/// so playback starts after the first segment instead of after the whole
/// reply. Default ON. Off restores whole-reply synthesis. Device-local.
final ValueNotifier<bool> readAloudSegmentsEnabled = ValueNotifier(true);

/// Whether the part of a reply being read aloud is shown, highlighted, under
/// the reply while a segmented read plays. Default ON. Device-local.
final ValueNotifier<bool> readAloudHighlightEnabled = ValueNotifier(true);

/// Reads and persists the per-device read-aloud preferences, the same way
/// the prompt-cache UI preferences are kept.
abstract final class ReadAloudPreferenceStore {
  static const segmentsStorageKey = 'hermes_read_aloud_segments_enabled';
  static const highlightStorageKey = 'hermes_read_aloud_highlight_enabled';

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

  /// Synchronously hydrates the notifiers from an already-loaded
  /// [SharedPreferences] instance. Corrupt or missing entries keep defaults.
  static void loadFromPrefs(SharedPreferences prefs) {
    readAloudSegmentsEnabled.value = _readBoolOrDefault(
      prefs,
      segmentsStorageKey,
    );
    readAloudHighlightEnabled.value = _readBoolOrDefault(
      prefs,
      highlightStorageKey,
    );
  }

  /// Updates [readAloudSegmentsEnabled] immediately and persists it.
  static Future<void> setSegmentsEnabled(
    bool enabled, [
    SharedPreferences? prefs,
  ]) async {
    readAloudSegmentsEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(segmentsStorageKey, enabled);
    } catch (_) {
      // The live value already changed; persistence can retry on next write.
    }
  }

  /// Updates [readAloudHighlightEnabled] immediately and persists it.
  static Future<void> setHighlightEnabled(
    bool enabled, [
    SharedPreferences? prefs,
  ]) async {
    readAloudHighlightEnabled.value = enabled;
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setBool(highlightStorageKey, enabled);
    } catch (_) {
      // The live value already changed; persistence can retry on next write.
    }
  }
}
