// The "Match system" entry of the accent picker (#544). Selecting it makes
// the accent follow the platform colour; selecting a named accent switches
// back. Where the platform has no colour the entry is disabled and the
// caption below the picker explains why.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nextgen_l10n.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import '../theme/system_accent.dart';

/// The swatch button, sized and styled like the named accents beside it.
class NgSystemAccentOption extends StatelessWidget {
  const NgSystemAccentOption({
    super.key,
    required this.prefs,
    required this.brightness,
  });

  final SharedPreferences prefs;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        NextGenLook.instance,
        NgSystemAccent.instance.available,
      ]),
      builder: (context, _) {
        final c = NgColors.of(context);
        final look = NextGenLook.instance;
        final seed = look.systemSeed;
        final unavailable = NgSystemAccent.instance.available.value == false;
        final selected = look.matchSystem;
        return Semantics(
          selected: selected,
          child: IconButton(
            key: const ValueKey('ng-accent-system'),
            tooltip: unavailable
                ? '${ngL.ng_misc_accent_match_system}: '
                      '${ngL.ng_misc_accent_match_system_unavailable}'
                : ngL.ng_misc_accent_match_system,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: unavailable && !selected
                ? null
                : () => NextGenPreferences.setMatchSystem(prefs),
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: seed == null
                  ? c.surface3
                  : ngSystemAccentSwatch(seed, brightness),
              child: Icon(
                selected ? Icons.check : Icons.wallpaper_outlined,
                size: 18,
                color: seed == null
                    ? (unavailable ? c.text3 : c.text)
                    : ngSystemAccentInk(seed, brightness),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Explains a disabled "Match system" entry; empty while it is usable.
class NgSystemAccentCaption extends StatelessWidget {
  const NgSystemAccentCaption({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool?>(
      valueListenable: NgSystemAccent.instance.available,
      builder: (context, available, _) {
        if (available != false) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            ngL.ng_misc_accent_match_system_unavailable,
            key: const ValueKey('ng-accent-system-unavailable'),
            style: NgType.caption.copyWith(color: NgColors.of(context).text3),
          ),
        );
      },
    );
  }
}
