import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all ng_discover_* keys exist in all 14 ARB files with clean copy', () {
    const locales = [
      'en',
      'ar',
      'de',
      'es',
      'fr',
      'ja',
      'ko',
      'pt',
      'pt_BR',
      'ru',
      'uk',
      'zh',
      'zh_Hans',
      'zh_Hant',
    ];
    final enRaw =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final discoverKeys = enRaw.keys
        .where((k) => k.startsWith('ng_discover_'))
        .toList();
    expect(discoverKeys.length, greaterThanOrEqualTo(60));

    for (final locale in locales) {
      final path = 'lib/l10n/app_$locale.arb';
      final decoded =
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
      for (final key in discoverKeys) {
        final value = decoded[key];
        expect(value, isA<String>(), reason: '$path is missing $key');
        final text = (value as String).trim();
        expect(text, isNotEmpty, reason: '$path:$key is empty');
        // Play policy guard: Android copy must never contain these phrases.
        expect(text.toLowerCase(), isNot(contains('tap and type')));
        expect(text.toLowerCase(), isNot(contains('read the screen')));
        if (locale != 'en') {
          expect(
            decoded.containsKey('@$key'),
            isFalse,
            reason: '$path must not duplicate @$key metadata',
          );
        }
      }
    }
  });
}
