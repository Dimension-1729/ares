import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../icon_scale.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

/// Settings > Appearance: "Scale icons with text size" (#541). Off by default.
class NgIconScaleSetting extends StatelessWidget {
  const NgIconScaleSetting({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return NgCard(
      padding: EdgeInsets.zero,
      child: ValueListenableBuilder<bool>(
        valueListenable: nextGenScaleIconsWithText,
        builder: (context, enabled, _) => SwitchListTile.adaptive(
          key: const ValueKey('ng-scale-icons-with-text'),
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
          title: Text(
            ngL.ng_shell_scale_icons,
            style: NgType.body.copyWith(color: c.text),
          ),
          subtitle: Text(
            ngL.ng_shell_scale_icons_hint,
            style: NgType.bodySmall.copyWith(color: c.text3),
          ),
          value: enabled,
          onChanged: (value) => NgIconScale.set(prefs, value),
        ),
      ),
    );
  }
}
