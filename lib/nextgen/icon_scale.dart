import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Material's minimum touch target. Icon-only controls pad their hit area to
/// this even when the visible icon stays small.
const double kNgMinTapTarget = kMinInteractiveDimension;

/// Whether icons follow the text size (Settings > Appearance). Off by default.
final ValueNotifier<bool> nextGenScaleIconsWithText = ValueNotifier(false);

/// The one shared helper for "Scale icons with text size".
///
/// Off: every icon keeps its designed size. On: icon sizes are multiplied by
/// the app's text scale, clamped to [minFactor]..[maxFactor], so icons and
/// their touch targets grow with the user's font size without running away
/// at very large text sizes.
abstract final class NgIconScale {
  static const prefKey = 'nextgen_scale_icons_with_text';
  static const minFactor = 1.0;
  static const maxFactor = 1.3;

  static bool read(SharedPreferences prefs) {
    try {
      return prefs.getBool(prefKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static void load(SharedPreferences prefs) =>
      nextGenScaleIconsWithText.value = read(prefs);

  static Future<bool> set(SharedPreferences prefs, bool value) async {
    nextGenScaleIconsWithText.value = value;
    try {
      return await prefs.setBool(prefKey, value);
    } catch (_) {
      return false;
    }
  }

  /// The factor for a text scaler when the option is [enabled].
  static double factorFor(TextScaler scaler, {required bool enabled}) {
    if (!enabled) return 1.0;
    return (scaler.scale(14) / 14).clamp(minFactor, maxFactor).toDouble();
  }

  /// The icon factor at [context]; rebuilds the caller when the option or
  /// the text size changes (under [NgIconScaleScope]).
  static double factor(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_NgIconScaleInherited>();
    if (scope != null) return scope.factor;
    return factorFor(
      MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      enabled: nextGenScaleIconsWithText.value,
    );
  }

  /// [base] scaled by [factor].
  static double size(BuildContext context, double base) =>
      base * factor(context);
}

/// Publishes the icon factor and, when it is above 1, scales the default
/// IconButton icon size through the theme so every IconButton without an
/// explicit size follows. Explicit sizes use [NgIconScale.size].
class NgIconScaleScope extends StatelessWidget {
  const NgIconScaleScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: nextGenScaleIconsWithText,
    builder: (context, enabled, _) {
      final factor = NgIconScale.factorFor(
        MediaQuery.textScalerOf(context),
        enabled: enabled,
      );
      final theme = Theme.of(context);
      // Always the same widget shape, so toggling never remounts the app.
      return Theme(
        data: factor == 1.0 ? theme : _scaled(theme, factor),
        child: _NgIconScaleInherited(factor: factor, child: child),
      );
    },
  );

  /// IconButtons without an explicit size, and app bar icons (which AppBar
  /// sizes from its own icon themes), grow by [factor].
  static ThemeData _scaled(ThemeData theme, double factor) {
    final base = theme.iconTheme.size ?? 24;
    final bar = theme.appBarTheme;
    IconThemeData barIcons(IconThemeData? own) =>
        (own ?? const IconThemeData()).copyWith(
          size: (own?.size ?? 24) * factor,
          color: own?.color ?? bar.foregroundColor,
        );
    return theme.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          iconSize: base * factor,
        ).merge(theme.iconButtonTheme.style),
      ),
      appBarTheme: bar.copyWith(
        iconTheme: barIcons(bar.iconTheme),
        actionsIconTheme: barIcons(bar.actionsIconTheme ?? bar.iconTheme),
      ),
    );
  }
}

class _NgIconScaleInherited extends InheritedWidget {
  const _NgIconScaleInherited({required this.factor, required super.child});

  final double factor;

  @override
  bool updateShouldNotify(_NgIconScaleInherited old) => old.factor != factor;
}
