import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'every ng_sidebar_agents_* key exists in all 14 ARBs and is translated',
    () {
      final dir = Directory('lib/l10n');
      final enFile = File('${dir.path}/app_en.arb');
      final en = jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;
      final keys = en.keys
          .where((k) => k.startsWith('ng_sidebar_agents_'))
          .toList();
      expect(keys.length, greaterThanOrEqualTo(10));

      final placeholder = RegExp(r'\{(\w+)\}');
      final arbs =
          dir
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.arb'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(arbs.length, 14);

      for (final file in arbs) {
        if (file.path.endsWith('app_en.arb')) continue;
        final other =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final otherOrder = other.keys.where(keys.contains).toList();
        expect(otherOrder, keys, reason: '${file.path} key order');

        for (final key in keys) {
          final enValue = en[key] as String;
          final translated = other[key];
          expect(translated, isA<String>(), reason: '${file.path} $key');
          expect(
            (translated as String).trim(),
            isNotEmpty,
            reason: '${file.path} $key',
          );
          expect(
            translated,
            isNot(enValue),
            reason: '${file.path} $key should be translated, not English',
          );
          final wantPlaceholders = placeholder
              .allMatches(enValue)
              .map((m) => m[1])
              .toSet();
          final gotPlaceholders = placeholder
              .allMatches(translated)
              .map((m) => m[1])
              .toSet();
          expect(
            gotPlaceholders,
            wantPlaceholders,
            reason: '${file.path} $key placeholders',
          );
        }
      }
    },
  );
}
