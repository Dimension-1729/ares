// Settings > Chat switches for how replies render (maths typesetting,
// session links).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/render/latex_math_preference.dart';
import '../data/session_links.dart';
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

/// "Open session links in chat": default on; off leaves `@session:` chips
/// as plain text and `conduit://session/` links inert, as before.
class NgSessionLinksSetting extends StatelessWidget {
  const NgSessionLinksSetting({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: nextGenSessionLinksInChat,
    builder: (context, enabled, _) => Card(
      child: SwitchListTile(
        key: const ValueKey('ng-session-links-setting'),
        title: Text(ngL.ng_render_session_links),
        subtitle: Text(ngL.ng_render_session_links_hint),
        value: enabled,
        onChanged: (value) => NgSessionLinksPreference.set(prefs, value),
      ),
    ),
  );
}
