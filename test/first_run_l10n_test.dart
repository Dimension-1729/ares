// First-run onboarding strings: present in every catalogue, translated,
// placeholder-matched, and the generated getters return them.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';

import 'support/l10n_test_utils.dart';

/// Words that are correctly the same as English in some languages.
const _sameAsEnglish = {
  'de': {'ng_fr_cmd_windows', 'ng_fr_agent_name'},
  'es': {'ng_fr_cmd_windows'},
  'fr': {'ng_fr_cmd_windows', 'ng_fr_tab_command'},
  'pl': {'ng_fr_cmd_windows'},
  'pt': {'ng_fr_cmd_windows'},
  'pt_BR': {'ng_fr_cmd_windows'},
  'ar': {'ng_fr_cmd_windows'},
  'ja': {'ng_fr_cmd_windows'},
  'ko': {'ng_fr_cmd_windows'},
  'ru': {'ng_fr_cmd_windows'},
  'uk': {'ng_fr_cmd_windows'},
  'zh': {'ng_fr_cmd_windows'},
  'zh_Hans': {'ng_fr_cmd_windows'},
  'zh_Hant': {'ng_fr_cmd_windows'},
};

void main() {
  final english =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
  final keys = english.keys
      .whereType<String>()
      .where((k) => k.startsWith('ng_fr_'))
      .toList();
  Set<String> holes(String text) =>
      RegExp(r'\{(\w+)\}').allMatches(text).map((m) => m[1]!).toSet();

  test('every first-run string has a translator description', () {
    expect(keys.length, 82);
    for (final key in keys) {
      final meta = english['@$key'];
      expect(meta, isA<Map>(), reason: key);
      expect((meta as Map)['description'], isA<String>(), reason: key);
    }
  });

  for (final locale in AppLocalizations.supportedLocales) {
    final id = [
      locale.languageCode,
      ?locale.scriptCode,
      ?locale.countryCode,
    ].join('_');
    test('first-run strings are translated in $id', () async {
      final arb =
          jsonDecode(File('lib/l10n/app_$id.arb').readAsStringSync()) as Map;
      final l = await loadTestL10n(locale);
      for (final key in keys) {
        final text = arb[key];
        expect(text, isA<String>(), reason: '$id $key');
        expect((text as String).trim(), isNotEmpty, reason: '$id $key');
        expect(holes(text), holes(english[key] as String), reason: '$id $key');
        if (id != 'en' && !(_sameAsEnglish[id]?.contains(key) ?? false)) {
          expect(text, isNot(english[key]), reason: '$id $key');
        }
      }
      // Spot-check the generated getters read this catalogue.
      expect(l.ng_fr_get_started, arb['ng_fr_get_started']);
      expect(
        l.ng_fr_done_body('X'),
        (arb['ng_fr_done_body'] as String).replaceAll('{name}', 'X'),
      );
      expect(
        l.ng_fr_ssh_done('h'),
        (arb['ng_fr_ssh_done'] as String).replaceAll('{host}', 'h'),
      );
    });
  }
}
