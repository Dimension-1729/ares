import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sidebar order labels are translated in all 14 shipped ARBs', () {
    final arbs = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'))
        .toList();
    expect(arbs, hasLength(15));
    const keys = [
      'ng_sidebar_order',
      'ng_sidebar_groups_first',
      'ng_sidebar_agents_first',
    ];
    final english =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    for (final arb in arbs) {
      final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '${arb.path}: $key');
        expect((data[key] as String).trim(), isNotEmpty);
        expect(
          data[key],
          isNot(contains('{')),
          reason: 'No unresolved placeholders',
        );
        if (!arb.path.endsWith('app_en.arb')) {
          expect(
            data[key],
            isNot(english[key]),
            reason: '${arb.path}: untranslated $key',
          );
        }
      }
    }
  });
}
