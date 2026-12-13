import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 14 group workspace translations preserve active count schema', () {
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.arb'))
        .toList();
    expect(files, hasLength(15));
    const keys = [
      'ng_group_workspace_no_rooms',
      'ng_group_workspace_rooms_unsupported',
      'ng_group_workspace_expand',
      'ng_group_workspace_collapse',
      'ng_group_workspace_no_active',
      'ng_group_workspace_chat_unavailable',
      'ng_group_workspace_kanban_unavailable',
      'ng_group_workspace_active',
      'ng_group_workspace_expand_groups',
      'ng_group_workspace_collapse_groups',
      'ng_group_feedback_checking',
      'ng_group_feedback_unavailable',
      'ng_group_feedback_stopping',
      'ng_group_feedback_attention',
      'ng_group_feedback_round_limit',
      'ng_group_feedback_message_limit',
      'ng_group_feedback_time_limit',
      'ng_group_feedback_provider_limit',
      'ng_group_feedback_quiescent',
      'ng_group_feedback_checked',
      'ng_group_feedback_last_activity',
      'ng_group_feedback_quiet_short',
      'ng_room_tasks_empty',
      'ng_room_tasks_failed',
    ];
    for (final file in files) {
      final source = file.readAsStringSync();
      final values = jsonDecode(source) as Map<String, dynamic>;
      for (final key in keys) {
        expect(values[key], isA<String>(), reason: '${file.path}:$key');
        expect((values[key] as String).trim(), isNotEmpty);
        expect(
          RegExp(
            '"$key"'
            r'\s*:',
          ).allMatches(source).length,
          1,
          reason: 'no duplicate key ${file.path}:$key',
        );
      }
      expect(
        RegExp(
          r'\{[^}]+\}',
        ).allMatches(values[keys[7]] as String).map((m) => m.group(0)).toList(),
        ['{count}'],
      );
      for (final (key, parameter) in [
        ('ng_group_feedback_checked', 'time'),
        ('ng_group_feedback_last_activity', 'activity'),
      ]) {
        expect(
          RegExp(r'\{[^}]+\}')
              .allMatches(values[key] as String)
              .map((match) => match.group(0))
              .toList(),
          ['{$parameter}'],
        );
        if (file.path.endsWith('app_en.arb')) {
          expect(values['@$key']['placeholders'][parameter]['type'], 'String');
        }
      }
      for (final key in ['ng_room_tasks_empty', 'ng_room_tasks_failed']) {
        expect(
          RegExp(r'\{[^}]+\}').allMatches(values[key] as String),
          isEmpty,
          reason: 'no invented placeholders ${file.path}:$key',
        );
      }
      if (file.path.endsWith('app_en.arb')) {
        expect(
          values['@ng_group_workspace_active']['placeholders']['count']['type'],
          'int',
        );
      }
    }
  });
}
