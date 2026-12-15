import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';

import 'support/l10n_test_utils.dart';

const _s = 'SENTINEL';

Map<String, String> values(AppLocalizations l) => {
  'ng_booster_title': l.ng_booster_title,
  'ng_booster_intro': l.ng_booster_intro(24),
  'ng_booster_state_boosting': l.ng_booster_state_boosting,
  'ng_booster_state_watching': l.ng_booster_state_watching,
  'ng_booster_state_observe': l.ng_booster_state_observe,
  'ng_booster_state_paused': l.ng_booster_state_paused,
  'ng_booster_pause': l.ng_booster_pause,
  'ng_booster_resume': l.ng_booster_resume,
  'ng_booster_paused_toast': l.ng_booster_paused_toast,
  'ng_booster_resumed_toast': l.ng_booster_resumed_toast,
  'ng_booster_action_failed': l.ng_booster_action_failed,
  'ng_booster_unavailable': l.ng_booster_unavailable,
  'ng_booster_active': l.ng_booster_active(_s, _s),
  'ng_booster_active_reason': l.ng_booster_active_reason(_s, _s, _s),
  'ng_booster_returns_to': l.ng_booster_returns_to(_s),
  'ng_booster_not_run': l.ng_booster_not_run,
  'ng_booster_observe_note': l.ng_booster_observe_note,
  'ng_booster_usage_stale': l.ng_booster_usage_stale,
  'ng_booster_error': l.ng_booster_error(_s),
  'ng_booster_watched': l.ng_booster_watched,
  'ng_booster_eligible': l.ng_booster_eligible,
  'ng_booster_left': l.ng_booster_left(_s),
  'ng_booster_resets': l.ng_booster_resets(_s),
  'ng_booster_unknown': l.ng_booster_unknown,
  'ng_booster_recent': l.ng_booster_recent,
  'ng_booster_event_start': l.ng_booster_event_start,
  'ng_booster_event_switch': l.ng_booster_event_switch,
  'ng_booster_event_revert': l.ng_booster_event_revert,
  'ng_booster_event_abandon': l.ng_booster_event_abandon,
  'ng_booster_event_heal': l.ng_booster_event_heal,
  'ng_booster_event_would': l.ng_booster_event_would,
  'ng_booster_event_error': l.ng_booster_event_error,
};

/// Translations that are correctly spelled the same as English.
const _sameAsEnglish = {
  'de': {'ng_booster_event_error'},
  'pl': {'ng_booster_event_error'},
};

void main() {
  final english =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
  Set<String> holes(String text) =>
      RegExp(r'\{(\w+)\}').allMatches(text).map((m) => m[1]!).toSet();

  for (final locale in AppLocalizations.supportedLocales) {
    final id = [
      locale.languageCode,
      ?locale.scriptCode,
      ?locale.countryCode,
    ].join('_');
    test(
      'every booster key is translated with matching placeholders in $id',
      () async {
        final arb =
            jsonDecode(File('lib/l10n/app_$id.arb').readAsStringSync()) as Map;
        final actual = values(await loadTestL10n(locale));
        final declared = english.keys.where(
          (k) => k is String && k.startsWith('ng_booster_'),
        );
        expect(actual.keys.toSet(), declared.toSet());
        for (final entry in actual.entries) {
          final text = arb[entry.key];
          expect(text, isA<String>(), reason: '$id ${entry.key}');
          expect((text as String).trim(), isNotEmpty);
          expect(
            holes(text),
            holes(english[entry.key] as String),
            reason: '$id ${entry.key}',
          );
          if (id != 'en' &&
              !(_sameAsEnglish[id]?.contains(entry.key) ?? false)) {
            expect(text, isNot(english[entry.key]), reason: '$id ${entry.key}');
          }
          // The generated getter returns this catalogue's text, filled in.
          final filled = text
              .replaceAll('{hours}', '24')
              .replaceAll(
                RegExp(r'\{(model|effort|window|percent|time|message)\}'),
                _s,
              );
          expect(entry.value, filled, reason: '$id ${entry.key}');
        }
      },
    );
  }

  // The SSH installer's strings: present, non-empty and placeholder-matched in
  // every catalogue (the page tests check the English wording).
  for (final locale in AppLocalizations.supportedLocales) {
    final id = [
      locale.languageCode,
      ?locale.scriptCode,
      ?locale.countryCode,
    ].join('_');
    test('every installer key is translated in $id', () {
      final arb =
          jsonDecode(File('lib/l10n/app_$id.arb').readAsStringSync()) as Map;
      final keys = english.keys.whereType<String>().where(
        (k) => k.startsWith('ng_boosterhost_'),
      );
      expect(keys.length, 42);
      for (final key in keys) {
        final text = arb[key];
        expect(text, isA<String>(), reason: '$id $key');
        expect((text as String).trim(), isNotEmpty, reason: '$id $key');
        expect(
          holes(text),
          holes(english[key] as String),
          reason: '$id $key',
        );
      }
    });
  }
}
