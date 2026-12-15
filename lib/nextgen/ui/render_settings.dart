// Settings > Chat switches for how replies render (maths typesetting).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/render/latex_math_preference.dart';
import '../nextgen_l10n.dart';

/// "Typeset maths (LaTeX)": default on; off shows `$…$` as plain Markdown.
class NgTypesetMathsSetting extends StatelessWidget {
  const NgTypesetMathsSetting({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: latexMathTypesetting,
    builder: (context, enabled, _) => Card(
      child: SwitchListTile(
        key: const ValueKey('ng-typeset-maths-setting'),
        title: Text(ngL.ng_render_typeset_maths),
        subtitle: Text(ngL.ng_render_typeset_maths_hint),
        value: enabled,
        onChanged: (value) => LatexMathPreference.set(prefs, value),
      ),
    ),
  );
}
