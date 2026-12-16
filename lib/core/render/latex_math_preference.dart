import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether replies typeset `$…$` / `$$…$$` LaTeX maths (#418). Default ON.
/// Off leaves the source to plain Markdown, exactly as before maths support.
/// Loaded at startup by `NextGenPreferences.load`.
final ValueNotifier<bool> latexMathTypesetting = ValueNotifier(true);

abstract final class LatexMathPreference {
  static const storageKey = 'nextgen_typeset_maths';

  static bool read(SharedPreferences prefs) {
    try {
      final raw = prefs.get(storageKey);
      return raw is bool ? raw : true;
    } catch (_) {
      return true;
    }
  }

  static void loadFromPrefs(SharedPreferences prefs) {
    latexMathTypesetting.value = read(prefs);
  }

  static Future<void> set(SharedPreferences prefs, bool value) async {
    latexMathTypesetting.value = value;
    try {
      await prefs.setBool(storageKey, value);
    } catch (_) {
      // The choice still holds for this run if storage fails.
    }
  }
}
