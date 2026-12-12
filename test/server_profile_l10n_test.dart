import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

void main() {
  final l10nDir = Directory('lib/l10n');
  final enMap =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
  final featureKeys = [
    for (final key in enMap.keys)
      if (key.startsWith('server_profile_')) key,
  ];

  test(
    'all 15 shipped ARB files include every server_profile_* key translated',
    () {
      final arbFiles =
          l10nDir
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.arb'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      expect(arbFiles, hasLength(15));
      expect(featureKeys, hasLength(14));

      for (final file in arbFiles) {
        final isEnglish = file.path.endsWith('app_en.arb');
        final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in featureKeys) {
          final value = map[key];
          expect(
            value,
            isA<String>().having((s) => s.trim(), 'non-empty', isNotEmpty),
            reason: '$key missing or empty in ${file.path}',
          );
          if (!isEnglish) {
            expect(
              value,
              isNot(enMap[key]),
              reason: '$key appears untranslated in ${file.path}',
            );
          }
          if (key == 'server_profile_server_default_subtitle') {
            expect(
              value as String,
              contains('{profile}'),
              reason: '$key lost {profile} placeholder in ${file.path}',
            );
          }
        }
      }
    },
  );

  test(
    'generated AppLocalizations resolves every supported locale cleanly',
    () {
      const sample = 'work';
      for (final locale in AppLocalizations.supportedLocales) {
        final loc = lookupAppLocalizations(locale);
        final tag = locale.toString();
        final arbPath = switch (tag) {
          'pt_BR' => 'lib/l10n/app_pt_BR.arb',
          'zh_Hans' => 'lib/l10n/app_zh_Hans.arb',
          'zh_Hant' => 'lib/l10n/app_zh_Hant.arb',
          _ => 'lib/l10n/app_${locale.languageCode}.arb',
        };
        final arb =
            jsonDecode(File(arbPath).readAsStringSync())
                as Map<String, dynamic>;
        expect(loc.server_profile_label, arb['server_profile_label']);
        expect(loc.server_profile_switch, arb['server_profile_switch']);
        expect(
          loc.server_profile_sheet_title,
          arb['server_profile_sheet_title'],
        );
        expect(
          loc.server_profile_server_default_subtitle(sample),
          (arb['server_profile_server_default_subtitle'] as String).replaceAll(
            '{profile}',
            sample,
          ),
        );
        expect(
          loc.server_profile_server_default_hint,
          arb['server_profile_server_default_hint'],
        );
        expect(
          loc.server_profile_unavailable_current,
          arb['server_profile_unavailable_current'],
        );
        expect(
          loc.server_profile_load_failed,
          arb['server_profile_load_failed'],
        );
        expect(
          loc.server_profile_unsupported,
          arb['server_profile_unsupported'],
        );
        expect(
          loc.server_profile_auth_failed,
          arb['server_profile_auth_failed'],
        );
        expect(loc.server_profile_malformed, arb['server_profile_malformed']);
        expect(
          loc.server_profile_network_failed,
          arb['server_profile_network_failed'],
        );
        expect(
          loc.server_profile_save_failed,
          arb['server_profile_save_failed'],
        );
        expect(
          loc.server_profile_switch_connection,
          arb['server_profile_switch_connection'],
        );
        expect(
          loc.server_profile_saved_connections,
          arb['server_profile_saved_connections'],
        );
      }
      expect(
        AppLocalizations.supportedLocales,
        containsAll([
          const Locale('en'),
          const Locale('de'),
          const Locale('ar'),
        ]),
      );
    },
  );
}
