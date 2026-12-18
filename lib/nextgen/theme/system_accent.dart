// "Match system" accent (#544): reads the platform colour that NextGen's
// accent follows when the user picks Match system. Android 12+ provides the
// wallpaper (Material You) palette; macOS, Windows and GTK Linux provide an
// accent colour. iOS, web and older Android provide nothing, and the accent
// falls back to the default blue.
import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/widgets.dart';

import '../nextgen_preferences.dart';
import 'nextgen_theme.dart';

/// Reads the platform seed, or null when the platform has none.
typedef NgSystemSeedReader = Future<Color?> Function();

Future<Color?> _readPlatformSeed() async {
  try {
    final palette = await DynamicColorPlugin.getCorePalette();
    // Tone 40 of the wallpaper's primary palette is Material You's own
    // primary; the theme re-derives every role from it.
    if (palette != null) {
      return ngSystemSeedFromArgb(palette.primary.get(40));
    }
    return await DynamicColorPlugin.getAccentColor();
  } catch (_) {
    // A missing or failing plugin means no system colour, never a crash.
    return null;
  }
}

/// Keeps [NextGenLook.systemSeed] current: once at start and whenever the app
/// returns to the foreground (the wallpaper or accent may have changed).
class NgSystemAccent with WidgetsBindingObserver {
  NgSystemAccent._();
  static final NgSystemAccent instance = NgSystemAccent._();

  NgSystemSeedReader _reader = _readPlatformSeed;
  bool _started = false;
  int _generation = 0;

  /// Whether the platform reported a colour on the last read; null before
  /// the first read finishes.
  final ValueNotifier<bool?> available = ValueNotifier<bool?>(null);

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final seed = await _reader();
    if (generation != _generation) return;
    NextGenLook.instance.updateSystemSeed(seed);
    available.value = seed != null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @visibleForTesting
  void debugReset({NgSystemSeedReader? reader}) {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = false;
    _generation++;
    _reader = reader ?? _readPlatformSeed;
    available.value = null;
    NextGenLook.instance.updateSystemSeed(null);
  }
}
