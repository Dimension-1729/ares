import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'shared bot setup/receipts are present in all 14 ARBs with identical placeholders',
    () {
      final files = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.arb'))
          .toList();
      expect(files, hasLength(15));
      final template =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
      final keys = template.keys
          .whereType<String>()
          .where((k) => k.startsWith('ng_shared_'))
          .toSet();
      expect(keys, hasLength(22));
      Set<String> placeholders(String text) => RegExp(
        r'\{([A-Za-z_][A-Za-z_0-9]*)\}',
      ).allMatches(text).map((m) => m[1]!).toSet();
      for (final file in files) {
        final values = jsonDecode(file.readAsStringSync()) as Map;
        expect(
          values.keys.toSet().containsAll(keys),
          isTrue,
          reason: file.path,
        );
        for (final key in keys) {
          expect(
            values[key],
            isA<String>().having(
              (v) => v.trim().isNotEmpty,
              'translated value',
              isTrue,
            ),
            reason: '${file.path}:$key',
          );
          expect(
            placeholders(values[key] as String),
            placeholders(template[key] as String),
            reason: '${file.path}:$key',
          );
        }
      }
      expect(
        (template['@ng_shared_receipt'] as Map)['placeholders'].keys.toSet(),
        {'rows', 'tokens', 'attachments'},
      );
      expect(
        (template['@ng_shared_omitted'] as Map)['placeholders'].keys.toSet(),
        {'count'},
      );
      expect(
        (template['@ng_shared_refused'] as Map)['placeholders'].keys.toSet(),
        {'reason'},
      );
    },
  );
}
