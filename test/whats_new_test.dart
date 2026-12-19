// "What's new" after an update: which releases are shown, once, and to whom.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/whats_new/release_notes.dart';
import 'package:hermes_android/core/whats_new/whats_new_gate.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _upgraded = <String, Object>{'saved_connections': <String>[]};

Future<SharedPreferences> _prefs(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  return SharedPreferences.getInstance();
}

List<String> _versions(List<ReleaseNote> notes) => [
  for (final n in notes) n.version,
];

/// 5.3.7 changed computers only, so its notes show there and nowhere else.
bool _desktop(TargetPlatform platform) =>
    platform == TargetPlatform.macOS ||
    platform == TargetPlatform.windows ||
    platform == TargetPlatform.linux;

Widget _app(SharedPreferences prefs, {Locale? locale}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: WhatsNewGate(
    prefs: prefs,
    child: const Scaffold(body: Text('home')),
  ),
);

void main() {
  test('the newest notes entry is the version being released', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([^\s+]+)\+',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(releaseNotes.first.version, version);
    for (var i = 1; i < releaseNotes.length; i++) {
      expect(
        compareReleaseVersions(
          releaseNotes[i - 1].version,
          releaseNotes[i].version,
        ),
        greaterThan(0),
        reason: 'release notes must be newest first',
      );
    }
  });

  test(
    '5.3.0 cumulative notes and native Tailscale platform boundary',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.2.4',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(_versions(pending), [
          '5.5.6',
          '5.5.5',
          '5.5.4',
          '5.5.3',
          if (platform == TargetPlatform.android) '5.5.1',
          '5.5.0',
          '5.4.1',
          '5.4.0',
          '5.3.10',
          '5.3.9',
          '5.3.8',
          if (_desktop(platform)) '5.3.7',
          '5.3.6',
          '5.3.5',
          '5.3.4',
          '5.3.3',
          '5.3.2',
          '5.3.1',
          '5.3.0',
        ]);
        final texts = [
          for (final item
              in pending.singleWhere((n) => n.version == '5.3.0').items)
            item.text(en),
        ];
        expect(
          texts,
          containsAll([
            en.whats_new_530_rooms,
            en.whats_new_530_browser,
            en.whats_new_530_discover,
            en.whats_new_530_workspace,
            en.whats_new_530_voice,
            en.whats_new_530_models,
          ]),
        );
        expect(
          texts.contains(en.whats_new_530_tailnet),
          platform == TargetPlatform.android,
        );
      }
    },
  );

  test(
    '5.3.1 notes distinguish legacy local turns and opt-in shared features in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.0',
      });
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
            '5.3.5',
            '5.3.4',
            '5.3.3',
            '5.3.2',
            '5.3.1',
          ]);
          final note531 = pending.singleWhere((n) => n.version == '5.3.1');
          final texts = note531.items.map((item) => item.text(l)).toList();
          expect(texts.take(3), [
            l.whats_new_531_managed_server,
            l.whats_new_531_inline_bots,
            l.whats_new_531_bot_limits,
          ]);
          expect(
            texts,
            containsAll([
              l.whats_new_531_shared_context,
              l.whats_new_531_group_feedback,
              l.whats_new_531_discover_feedback,
              l.whats_new_531_html_files,
              l.whats_new_531_group_completion,
              l.whats_new_531_browser_precision,
              l.whats_new_530_rooms,
              l.whats_new_530_browser,
              l.whats_new_530_discover,
              l.whats_new_530_workspace,
              l.whats_new_530_voice,
              l.whats_new_530_models,
            ]),
          );
          expect(
            texts.contains(l.whats_new_530_tailnet),
            platform == TargetPlatform.android,
          );
        }
      }
      final en = lookupAppLocalizations(const Locale('en'));
      expect(en.whats_new_531_inline_bots, contains('own model'));
      expect(en.whats_new_531_inline_bots, contains('normal usage'));
      expect(
        en.whats_new_531_inline_bots,
        contains('main model still responds'),
      );
      expect(en.whats_new_531_bot_limits, contains('Legacy local-only'));
      expect(en.whats_new_531_bot_limits, contains('only on this device'));
      expect(en.whats_new_531_bot_limits, contains('exports'));
      expect(
        en.whats_new_531_shared_context,
        contains('compatible published server'),
      );
      expect(en.whats_new_531_shared_context, contains('consent'));
      expect(en.whats_new_531_shared_context, contains('Extra model usage'));
      expect(
        en.whats_new_531_shared_context,
        contains('PDF, Office, audio and video are refused'),
      );
      expect(
        en.whats_new_531_group_feedback,
        contains('not project completion'),
      );
      expect(en.whats_new_531_discover_feedback, contains('install/update'));
    },
  );

  test(
    '5.3.2 notes show after 5.3.1 in every locale with source-ordered ARB entries',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.1',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_532_kanban_bar, contains('Kanban'));
      expect(en.whats_new_532_kanban_bar, contains('verified worker'));
      expect(en.whats_new_532_kanban_bar, contains('compatible gateway'));
      expect(en.whats_new_532_group_activity, contains('all working agents'));
      expect(en.whats_new_532_group_activity, contains('navigation'));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
            '5.3.5',
            '5.3.4',
            '5.3.3',
            '5.3.2',
          ], reason: '$locale / $platform');
          final note532 = pending.singleWhere((n) => n.version == '5.3.2');
          final texts = note532.items.map((item) => item.text(l)).toList();
          expect(texts, [
            l.whats_new_532_kanban_bar,
            l.whats_new_532_group_activity,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_532_kanban_bar,
            isNot(en.whats_new_532_kanban_bar),
            reason: '$locale must translate whats_new_532_kanban_bar',
          );
          expect(
            l.whats_new_532_group_activity,
            isNot(en.whats_new_532_group_activity),
            reason: '$locale must translate whats_new_532_group_activity',
          );
        }
      }

      // Every shipped ARB file explicitly carries both keys in English order.
      final arbs = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path))
          .toList();
      expect(arbs, hasLength(15));
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_532_kanban_bar',
          'whats_new_532_group_activity',
        ]),
      );
      for (final arb in arbs) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.3 notes show after 5.3.2 in every locale and preserve maintenance_ux + prior keys',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.2',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(
        en.whats_new_533_guided_maintenance,
        contains('real step progress'),
      );
      expect(
        en.whats_new_533_guided_maintenance,
        contains('error explanations'),
      );
      expect(en.whats_new_533_guided_maintenance, contains('safe next action'));
      expect(en.whats_new_533_group_labels_files, contains('author labels'));
      expect(en.whats_new_533_group_labels_files, contains('cards'));
      expect(en.whats_new_533_group_labels_files, contains('Save and Share'));
      expect(en.whats_new_533_group_labels_files, isNot(contains('256')));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
            '5.3.5',
            '5.3.4',
            '5.3.3',
          ], reason: '$locale / $platform');
          final note533 = pending.singleWhere((n) => n.version == '5.3.3');
          final texts = note533.items.map((item) => item.text(l)).toList();
          expect(texts, [
            l.whats_new_533_guided_maintenance,
            l.whats_new_533_group_labels_files,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
            expect(text, isNot(contains('256')), reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_533_guided_maintenance,
            isNot(en.whats_new_533_guided_maintenance),
            reason: '$locale must translate whats_new_533_guided_maintenance',
          );
          expect(
            l.whats_new_533_group_labels_files,
            isNot(en.whats_new_533_group_labels_files),
            reason: '$locale must translate whats_new_533_group_labels_files',
          );
        }
      }

      // Every shipped ARB file carries both 5.3.3 keys in English order while
      // preserving all 141 maintenance_ux keys (128 + 12 added in 5.3.6 + 1 in 5.5.0) and prior 5.3.2/5.3.1 keys.
      final arbs = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path))
          .toList();
      expect(arbs, hasLength(15));
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(enKeys.where((k) => k.startsWith('maintenance_ux_')).length, 141);
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_532_kanban_bar',
          'whats_new_532_group_activity',
          'whats_new_533_guided_maintenance',
          'whats_new_533_group_labels_files',
        ]),
      );
      for (final arb in arbs) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.4 notes show after 5.3.3 in every locale and preserve maintenance_ux + prior keys',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.3',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(
        en.whats_new_534_free_models_deadline,
        contains('Free-model background checks'),
      );
      expect(en.whats_new_534_free_models_deadline, contains('time budget'));
      expect(en.whats_new_534_free_models_deadline, contains('bot requests'));
      expect(en.whats_new_534_free_models_deadline, isNot(contains('256')));
      expect(
        en.whats_new_534_video_cleanup,
        'Video previews clean up their temporary files safely.',
      );
      expect(en.whats_new_534_video_cleanup, isNot(contains('256')));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
            '5.3.5',
            '5.3.4',
          ], reason: '$locale / $platform');
          final note534 = pending.singleWhere((n) => n.version == '5.3.4');
          final texts = note534.items.map((item) => item.text(l)).toList();
          expect(texts, [
            l.whats_new_534_free_models_deadline,
            l.whats_new_534_video_cleanup,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
            expect(text, isNot(contains('256')), reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_534_free_models_deadline,
            isNot(en.whats_new_534_free_models_deadline),
            reason: '$locale must translate whats_new_534_free_models_deadline',
          );
          expect(
            l.whats_new_534_video_cleanup,
            isNot(en.whats_new_534_video_cleanup),
            reason: '$locale must translate whats_new_534_video_cleanup',
          );
        }
      }

      // Every shipped ARB file carries both 5.3.4 keys in English order while
      // preserving all 141 maintenance_ux keys (128 + 12 added in 5.3.6 + 1 in 5.5.0) and prior 5.3.3/5.3.2/5.3.1 keys.
      final arbs = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path))
          .toList();
      expect(arbs, hasLength(15));
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(enKeys.where((k) => k.startsWith('maintenance_ux_')).length, 141);
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_532_kanban_bar',
          'whats_new_532_group_activity',
          'whats_new_533_guided_maintenance',
          'whats_new_533_group_labels_files',
          'whats_new_534_free_models_deadline',
          'whats_new_534_video_cleanup',
        ]),
      );
      for (final arb in arbs) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.5 notes show after 5.3.4 (with 5.3.6 first) in every locale and preserve maintenance_ux + prior keys',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.4',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_535_gateway_html_preview, contains('HTML files'));
      expect(
        en.whats_new_535_gateway_html_preview,
        contains('sandboxed preview'),
      );
      expect(en.whats_new_535_status_bar_collapse, contains('context usage'));
      expect(en.whats_new_535_status_bar_collapse, contains('status bar'));
      expect(
        en.whats_new_535_custom_headers_auth,
        contains('Custom request headers'),
      );
      expect(en.whats_new_535_custom_headers_auth, contains('sign-in'));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
            '5.3.5',
          ], reason: '$locale / $platform');
          final note535 = pending.singleWhere((n) => n.version == '5.3.5');
          final texts = note535.items.map((item) => item.text(l)).toList();
          expect(texts, [
            l.whats_new_535_gateway_html_preview,
            l.whats_new_535_status_bar_collapse,
            l.whats_new_535_custom_headers_auth,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
            expect(text, isNot(contains('256')), reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_535_gateway_html_preview,
            isNot(en.whats_new_535_gateway_html_preview),
            reason: '$locale must translate whats_new_535_gateway_html_preview',
          );
          expect(
            l.whats_new_535_status_bar_collapse,
            isNot(en.whats_new_535_status_bar_collapse),
            reason: '$locale must translate whats_new_535_status_bar_collapse',
          );
          expect(
            l.whats_new_535_custom_headers_auth,
            isNot(en.whats_new_535_custom_headers_auth),
            reason: '$locale must translate whats_new_535_custom_headers_auth',
          );
        }
      }

      final arbs = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path))
          .toList();
      expect(arbs, hasLength(15));
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(enKeys.where((k) => k.startsWith('maintenance_ux_')).length, 141);
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_534_free_models_deadline',
          'whats_new_534_video_cleanup',
          'whats_new_535_gateway_html_preview',
          'whats_new_535_status_bar_collapse',
          'whats_new_535_custom_headers_auth',
        ]),
      );
      for (final arb in arbs) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.6 notes show after 5.3.5 in every locale and preserve maintenance_ux + prior keys',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.5',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_536_context_meter_default, contains('context meter'));
      expect(en.whats_new_536_context_meter_default, contains('by default'));
      expect(en.whats_new_536_context_meter_default, contains('Status'));
      expect(en.whats_new_536_status_chips_keyboard, contains('Status chips'));
      expect(en.whats_new_536_status_chips_keyboard, contains('keyboard'));
      expect(en.whats_new_536_status_chips_keyboard, contains('cut off'));
      expect(en.whats_new_536_server_update_ssh, contains('fingerprint'));
      expect(en.whats_new_536_server_update_ssh, contains('context meter'));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(prefs, platform: platform);
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
            if (platform == TargetPlatform.android) '5.5.1',
            '5.5.0',
            '5.4.1',
            '5.4.0',
            '5.3.10',
            '5.3.9',
            '5.3.8',
            if (_desktop(platform)) '5.3.7',
            '5.3.6',
          ], reason: '$locale / $platform');
          final note536 = pending.singleWhere((n) => n.version == '5.3.6');
          final texts = note536.items.map((item) => item.text(l)).toList();
          expect(texts, [
            l.whats_new_536_context_meter_default,
            l.whats_new_536_status_chips_keyboard,
            l.whats_new_536_server_update_ssh,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
            expect(text, isNot(contains('256')), reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_536_context_meter_default,
            isNot(en.whats_new_536_context_meter_default),
            reason:
                '$locale must translate whats_new_536_context_meter_default',
          );
          expect(
            l.whats_new_536_status_chips_keyboard,
            isNot(en.whats_new_536_status_chips_keyboard),
            reason:
                '$locale must translate whats_new_536_status_chips_keyboard',
          );
        }
      }

      final arbs = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path))
          .toList();
      expect(arbs, hasLength(15));
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(enKeys.where((k) => k.startsWith('maintenance_ux_')).length, 141);
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_535_gateway_html_preview',
          'whats_new_535_status_bar_collapse',
          'whats_new_535_custom_headers_auth',
          'whats_new_536_context_meter_default',
          'whats_new_536_status_chips_keyboard',
        ]),
      );
      for (final arb in arbs) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.7 notes show after 5.3.6 on computers only, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.6',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_537_enter_sends, contains('Enter'));
      expect(en.whats_new_537_enter_sends, contains('Shift+Enter'));
      expect(en.whats_new_537_enter_sends, contains('group chats'));
      expect(en.whats_new_537_enter_sends, contains('Keyboard shortcuts'));
      expect(en.whats_new_537_send_button_spacing, contains('send button'));

      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.3.7').toList();
          if (!_desktop(platform)) {
            expect(pending, isEmpty, reason: '$locale / $platform');
            continue;
          }
          expect(_versions(pending), ['5.3.7'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [
            l.whats_new_537_enter_sends,
            l.whats_new_537_send_button_spacing,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_537_enter_sends,
            isNot(en.whats_new_537_enter_sends),
            reason: '$locale must translate whats_new_537_enter_sends',
          );
          expect(
            l.whats_new_537_send_button_spacing,
            isNot(en.whats_new_537_send_button_spacing),
            reason: '$locale must translate whats_new_537_send_button_spacing',
          );
        }
      }

      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_536_server_update_ssh',
          'whats_new_537_enter_sends',
          'whats_new_537_send_button_spacing',
        ]),
      );
      for (final arb
          in Directory('lib/l10n').listSync().whereType<File>().where(
            (f) => RegExp(r'app_[\w]+\.arb$').hasMatch(f.path),
          )) {
        final data = jsonDecode(arb.readAsStringSync()) as Map<String, dynamic>;
        final keys = data.keys.where((k) => !k.startsWith('@')).toList();
        expect(keys, enKeys, reason: '${arb.path} key order');
      }
    },
  );

  test(
    '5.3.8 notes show after 5.3.7 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.7',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_538_quota_booster, contains('Quota booster'));
      expect(en.whats_new_538_quota_booster, contains('Server plugins'));
      expect(en.whats_new_538_quota_booster, contains('Models page'));
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.3.8').toList();
          expect(_versions(pending), ['5.3.8'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [l.whats_new_538_quota_booster]);
          expect(texts.single.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(texts.single), isFalse, reason: '$locale');
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_538_quota_booster,
            isNot(en.whats_new_538_quota_booster),
            reason: '$locale must translate whats_new_538_quota_booster',
          );
        }
      }
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_537_enter_sends',
          'whats_new_537_send_button_spacing',
          'whats_new_538_quota_booster',
        ]),
      );
    },
  );

  test(
    '5.3.9 notes show after 5.3.8 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.8',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_539_run_when_idle, contains('Server maintenance'));
      expect(en.whats_new_539_run_when_idle, contains('nothing running'));
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.3.9').toList();
          expect(_versions(pending), ['5.3.9'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [l.whats_new_539_run_when_idle]);
          expect(texts.single.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(texts.single), isFalse, reason: '$locale');
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_539_run_when_idle,
            isNot(en.whats_new_539_run_when_idle),
            reason: '$locale must translate whats_new_539_run_when_idle',
          );
        }
      }
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_538_quota_booster',
          'whats_new_539_run_when_idle',
        ]),
      );
    },
  );

  test(
    '5.3.10 notes show after 5.3.9 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.9',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(
        en.whats_new_5310_sidebar_shortcuts,
        contains('sidebar shortcuts'),
      );
      expect(
        en.whats_new_5310_run_when_idle_sign_in,
        contains('Run when idle'),
      );
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.3.10').toList();
          expect(_versions(pending), ['5.3.10'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [
            l.whats_new_5310_sidebar_shortcuts,
            l.whats_new_5310_run_when_idle_sign_in,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_5310_sidebar_shortcuts,
            isNot(en.whats_new_5310_sidebar_shortcuts),
            reason: '$locale must translate whats_new_5310_sidebar_shortcuts',
          );
          expect(
            l.whats_new_5310_run_when_idle_sign_in,
            isNot(en.whats_new_5310_run_when_idle_sign_in),
            reason:
                '$locale must translate whats_new_5310_run_when_idle_sign_in',
          );
        }
      }
    },
  );

  test(
    '5.4.0 notes show after 5.3.10 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.3.10',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_540_toolbar, contains('Settings › Chat'));
      expect(en.whats_new_540_push_previews, contains('message previews'));
      expect(en.whats_new_540_render, contains('[SILENT]'));
      expect(en.whats_new_540_car, contains('car'));
      List<String> everywhere(AppLocalizations l) => [
        l.whats_new_540_toolbar,
        l.whats_new_540_push_previews,
        l.whats_new_540_scroll,
        l.whats_new_540_bubbles,
        l.whats_new_540_read_aloud,
        l.whats_new_540_questions,
        l.whats_new_540_render,
        l.whats_new_540_look,
      ];
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.4.0').toList();
          expect(_versions(pending), ['5.4.0'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [
            ...everywhere(l),
            if (platform == TargetPlatform.android) ...[
              l.whats_new_540_tailnet,
              l.whats_new_540_car,
            ],
          ], reason: '$locale / $platform');
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        expect(l.whats_new_540_render, contains('[SILENT]'));
        expect(l.whats_new_540_questions, contains('Hermes'));
        expect(l.whats_new_540_tailnet, contains('Tailscale'));
        expect(l.whats_new_540_tailnet, contains('Kanban'));
        if (locale.languageCode != 'en') {
          final translated = [
            ...everywhere(l),
            l.whats_new_540_tailnet,
            l.whats_new_540_car,
          ];
          final source = [
            ...everywhere(en),
            en.whats_new_540_tailnet,
            en.whats_new_540_car,
          ];
          for (var i = 0; i < source.length; i++) {
            expect(
              translated[i],
              isNot(source[i]),
              reason: '$locale must translate whats_new_540 item $i',
            );
          }
        }
      }
      final enKeys =
          (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toList();
      expect(
        enKeys,
        containsAllInOrder([
          'whats_new_5310_run_when_idle_sign_in',
          'whats_new_540_toolbar',
          'whats_new_540_car',
        ]),
      );
    },
  );

  test(
    '5.4.1 notes show after 5.4.0 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.4.0',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(en.whats_new_541_server_update_retry, contains('tries again'));
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.4.1').toList();
          expect(_versions(pending), ['5.4.1'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [l.whats_new_541_server_update_retry]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_541_server_update_retry,
            isNot(en.whats_new_541_server_update_retry),
            reason: '$locale must translate whats_new_541_server_update_retry',
          );
        }
      }
    },
  );

  test(
    '5.5.0 notes show after 5.4.1 on every platform, in every locale',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.4.1',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      final forbidden = RegExp(
        r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
        caseSensitive: false,
      );
      expect(
        en.whats_new_550_group_tasks,
        contains('Blocked tasks show in red'),
      );
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final platform in TargetPlatform.values) {
          final pending = pendingReleaseNotes(
            prefs,
            platform: platform,
          ).where((note) => note.version == '5.5.0').toList();
          expect(_versions(pending), ['5.5.0'], reason: '$locale / $platform');
          final texts = pending.single.items
              .map((item) => item.text(l))
              .toList();
          expect(texts, [
            l.whats_new_550_group_tasks,
            l.whats_new_550_asks_you,
            l.whats_new_550_groups_profiles,
            if (platform == TargetPlatform.iOS) l.whats_new_550_local_hermes,
          ]);
          for (final text in texts) {
            expect(text.trim(), isNotEmpty, reason: '$locale');
            expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
          }
        }
        if (locale.languageCode != 'en') {
          expect(
            l.whats_new_550_group_tasks,
            isNot(en.whats_new_550_group_tasks),
            reason: '$locale must translate whats_new_550_group_tasks',
          );
          expect(l.whats_new_550_asks_you, isNot(en.whats_new_550_asks_you));
          expect(
            l.whats_new_550_groups_profiles,
            isNot(en.whats_new_550_groups_profiles),
          );
          expect(
            l.whats_new_550_local_hermes,
            isNot(en.whats_new_550_local_hermes),
          );
        }
      }
    },
  );

  test('5.5.1 notes show after 5.5.0 on the built-in Tailscale platform only, '
      'in every locale', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.5.0'});
    final en = lookupAppLocalizations(const Locale('en'));
    final forbidden = RegExp(
      r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
      caseSensitive: false,
    );
    expect(
      en.whats_new_551_tailscale,
      contains('no longer needs a new auth key'),
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        if (platform != TargetPlatform.android) {
          expect(_versions(pending), [
            '5.5.6',
            '5.5.5',
            '5.5.4',
            '5.5.3',
          ], reason: '$locale / $platform');
          continue;
        }
        expect(_versions(pending), [
          '5.5.6',
          '5.5.5',
          '5.5.4',
          '5.5.3',
          '5.5.1',
        ], reason: '$locale / $platform');
        final texts = pending
            .singleWhere((note) => note.version == '5.5.1')
            .items
            .map((item) => item.text(l))
            .toList();
        expect(texts, [l.whats_new_551_tailscale]);
        for (final text in texts) {
          expect(text.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
        }
      }
      if (locale.languageCode != 'en') {
        expect(
          l.whats_new_551_tailscale,
          isNot(en.whats_new_551_tailscale),
          reason: '$locale must translate whats_new_551_tailscale',
        );
      }
    }
  });

  test('5.5.6 notes show on every platform in every locale', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.5.5'});
    final en = lookupAppLocalizations(const Locale('en'));
    final forbidden = RegExp(
      r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
      caseSensitive: false,
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(_versions(pending), ['5.5.6'], reason: '$locale / $platform');
        final texts = pending
            .singleWhere((note) => note.version == '5.5.6')
            .items
            .map((item) => item.text(l))
            .toList();
        expect(texts, [l.whats_new_556_groups_models]);
        for (final text in texts) {
          expect(text.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
        }
      }
      if (locale.languageCode != 'en') {
        expect(
          l.whats_new_556_groups_models,
          isNot(en.whats_new_556_groups_models),
          reason: '$locale must translate whats_new_556_groups_models',
        );
      }
    }
  });

  test('5.5.5 notes show on every platform in every locale', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.5.4'});
    final en = lookupAppLocalizations(const Locale('en'));
    final forbidden = RegExp(
      r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
      caseSensitive: false,
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(_versions(pending), [
          '5.5.6',
          '5.5.5',
        ], reason: '$locale / $platform');
        final texts = pending
            .singleWhere((note) => note.version == '5.5.5')
            .items
            .map((item) => item.text(l))
            .toList();
        expect(texts, [l.whats_new_555_reliability]);
        for (final text in texts) {
          expect(text.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
        }
      }
      if (locale.languageCode != 'en') {
        expect(
          l.whats_new_555_reliability,
          isNot(en.whats_new_555_reliability),
          reason: '$locale must translate whats_new_555_reliability',
        );
      }
    }
  });

  test('5.5.4 notes show on every platform in every locale', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.5.3'});
    final en = lookupAppLocalizations(const Locale('en'));
    final forbidden = RegExp(
      r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
      caseSensitive: false,
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(_versions(pending), [
          '5.5.6',
          '5.5.5',
          '5.5.4',
        ], reason: '$locale / $platform');
        final texts = pending
            .singleWhere((note) => note.version == '5.5.4')
            .items
            .map((item) => item.text(l))
            .toList();
        expect(texts, [l.whats_new_554_commands]);
        for (final text in texts) {
          expect(text.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
        }
      }
      if (locale.languageCode != 'en') {
        expect(
          l.whats_new_554_commands,
          isNot(en.whats_new_554_commands),
          reason: '$locale must translate whats_new_554_commands',
        );
      }
    }
  });

  test('5.5.3 notes show on every platform in every locale', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.5.1'});
    final en = lookupAppLocalizations(const Locale('en'));
    final forbidden = RegExp(
      r'\b(android|ios|iphone|ipad|macos|mac|windows|linux|google play|play store|app store|microsoft store|f-droid|fdroid|github|apple|google|microsoft)\b',
      caseSensitive: false,
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(_versions(pending), [
          '5.5.6',
          '5.5.5',
          '5.5.4',
          '5.5.3',
        ], reason: '$locale / $platform');
        final texts = pending
            .singleWhere((note) => note.version == '5.5.3')
            .items
            .map((item) => item.text(l))
            .toList();
        expect(texts, [
          l.whats_new_552_first_run,
          l.whats_new_552_existing,
          l.whats_new_552_nous,
          l.whats_new_552_delete_tasks,
        ]);
        for (final text in texts) {
          expect(text.trim(), isNotEmpty, reason: '$locale');
          expect(forbidden.hasMatch(text), isFalse, reason: '$locale: $text');
        }
      }
      if (locale.languageCode != 'en') {
        for (final text in [
          l.whats_new_552_first_run,
          l.whats_new_552_existing,
          l.whats_new_552_nous,
          l.whats_new_552_delete_tasks,
        ]) {
          expect(text, isNot(en.whats_new_552_first_run));
          expect(text, isNot(en.whats_new_552_existing));
          expect(text, isNot(en.whats_new_552_nous));
          expect(text, isNot(en.whats_new_552_delete_tasks));
        }
      }
    }
  });

  test('version comparison is numeric', () {
    expect(compareReleaseVersions('5.0.10', '5.0.9'), greaterThan(0));
    expect(compareReleaseVersions('5.0.1', '5.0.1'), 0);
    expect(compareReleaseVersions('5.0', '5.0.1'), lessThan(0));
    expect(compareReleaseVersions('5.0.1-rc.1', '5.0.1'), 0);
  });

  test('a fresh install is shown nothing', () async {
    expect(pendingReleaseNotes(await _prefs({})), isEmpty);
  });

  test('an update from a build without the screen sees every entry', () async {
    final pending = pendingReleaseNotes(
      await _prefs(_upgraded),
      platform: TargetPlatform.android,
    );
    // Every entry except 5.3.7, whose items are for computers only.
    expect(_versions(pending), [
      for (final version in _versions(releaseNotes))
        if (version != '5.3.7') version,
    ]);
    expect(_versions(pending), containsAllInOrder(['5.0.1', '5.0.0']));
  });

  test('only releases newer than the one last seen are shown', () async {
    final seen500 = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '5.0.0',
    });
    expect(
      _versions(pendingReleaseNotes(seen500, platform: TargetPlatform.android)),
      [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
        '5.2.0',
        '5.1.2',
        '5.1.1',
        '5.1.0',
        '5.0.6',
        '5.0.5',
        '5.0.4',
        '5.0.3',
        '5.0.2',
        '5.0.1',
      ],
    );
    final seen501 = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '5.0.1',
    });
    expect(
      _versions(pendingReleaseNotes(seen501, platform: TargetPlatform.android)),
      [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
        '5.2.0',
        '5.1.2',
        '5.1.1',
        '5.1.0',
        '5.0.6',
        '5.0.5',
        '5.0.4',
        '5.0.3',
        '5.0.2',
      ],
    );
    final seen502 = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '5.0.2',
    });
    expect(
      _versions(pendingReleaseNotes(seen502, platform: TargetPlatform.android)),
      [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
        '5.2.0',
        '5.1.2',
        '5.1.1',
        '5.1.0',
        '5.0.6',
        '5.0.5',
        '5.0.4',
        '5.0.3',
      ],
    );
    final seen503 = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '5.0.3',
    });
    expect(
      _versions(pendingReleaseNotes(seen503, platform: TargetPlatform.android)),
      [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
        '5.2.0',
        '5.1.2',
        '5.1.1',
        '5.1.0',
        '5.0.6',
        '5.0.5',
        '5.0.4',
      ],
    );
    final seen504 = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '5.0.4',
    });
    expect(
      _versions(pendingReleaseNotes(seen504, platform: TargetPlatform.android)),
      [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
        '5.2.0',
        '5.1.2',
        '5.1.1',
        '5.1.0',
        '5.0.6',
        '5.0.5',
      ],
    );
    final current = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: releaseNotes.first.version,
    });
    expect(pendingReleaseNotes(current), isEmpty);
    final newer = await _prefs({
      ..._upgraded,
      whatsNewSeenVersionKey: '99.0.0',
    });
    expect(pendingReleaseNotes(newer), isEmpty);
  });

  test(
    '5.0.6 packaging notes apply only to Android; 5.1.0 phone use splits Android and iOS notes',
    () async {
      final prefs = await _prefs({
        ..._upgraded,
        whatsNewSeenVersionKey: '5.0.5',
      });
      final en = lookupAppLocalizations(const Locale('en'));
      for (final platform in TargetPlatform.values) {
        final pending = pendingReleaseNotes(prefs, platform: platform);
        expect(
          _versions(pending),
          platform == TargetPlatform.android
              ? [
                  '5.5.6',
                  '5.5.5',
                  '5.5.4',
                  '5.5.3',
                  '5.5.1',
                  '5.5.0',
                  '5.4.1',
                  '5.4.0',
                  '5.3.10',
                  '5.3.9',
                  '5.3.8',
                  '5.3.6',
                  '5.3.5',
                  '5.3.4',
                  '5.3.3',
                  '5.3.2',
                  '5.3.1',
                  '5.3.0',
                  '5.2.4',
                  '5.2.3',
                  '5.2.2',
                  '5.2.1',
                  '5.2.0',
                  '5.1.2',
                  '5.1.1',
                  '5.1.0',
                  '5.0.6',
                ]
              : [
                  '5.5.6',
                  '5.5.5',
                  '5.5.4',
                  '5.5.3',
                  '5.5.0',
                  '5.4.1',
                  '5.4.0',
                  '5.3.10',
                  '5.3.9',
                  '5.3.8',
                  if (_desktop(platform)) '5.3.7',
                  '5.3.6',
                  '5.3.5',
                  '5.3.4',
                  '5.3.3',
                  '5.3.2',
                  '5.3.1',
                  '5.3.0',
                  '5.2.4',
                  '5.2.3',
                  '5.2.2',
                  '5.2.1',
                  '5.2.0',
                  '5.1.2',
                  '5.1.1',
                  '5.1.0',
                ],
        );
        final note510 = pending.singleWhere((n) => n.version == '5.1.0');
        final texts = [for (final item in note510.items) item.text(en)];
        final isAndroid = platform == TargetPlatform.android;
        final isIos = platform == TargetPlatform.iOS;
        final isMobile = isAndroid || isIos;
        expect(note510.items, hasLength(isMobile ? 5 : 4), reason: '$platform');
        expect(
          texts.contains(en.whats_new_510_phone_use),
          isAndroid,
          reason: '$platform',
        );
        expect(
          texts.contains(en.whats_new_510_phone_use_ios),
          isIos,
          reason: '$platform',
        );
      }
    },
  );

  test('platform-specific items are left out elsewhere', () async {
    final prefs = await _prefs(_upgraded);
    const notes = [
      ReleaseNote('2.0.0', [
        ReleaseNoteItem(_a, platforms: {TargetPlatform.android}),
      ]),
      ReleaseNote('1.0.0', [
        ReleaseNoteItem(_a, platforms: {TargetPlatform.android}),
        ReleaseNoteItem(_a),
      ]),
    ];
    final ios = pendingReleaseNotes(
      prefs,
      notes: notes,
      platform: TargetPlatform.iOS,
    );
    expect(_versions(ios), ['1.0.0']);
    expect(ios.single.items, hasLength(1));
    final android = pendingReleaseNotes(
      prefs,
      notes: notes,
      platform: TargetPlatform.android,
    );
    expect(_versions(android), ['2.0.0', '1.0.0']);
    expect(android.last.items, hasLength(2));
  });

  test('every note has text in every language', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.whats_new_title.trim(), isNotEmpty);
      expect(l10n.whats_new_dismiss.trim(), isNotEmpty);
      for (final note in releaseNotes) {
        expect(note.items, isNotEmpty);
        for (final item in note.items) {
          expect(item.text(l10n).trim(), isNotEmpty, reason: '$locale');
        }
      }
    }
  });

  testWidgets('shows once after an update, with this and the last release', (
    tester,
  ) async {
    final prefs = await _prefs(_upgraded);
    await tester.pumpWidget(_app(prefs));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('whats-new-dialog')), findsOneWidget);
    expect(find.text("What's new in Ares"), findsOneWidget);
    expect(find.text('Version 5.0.1'), findsOneWidget);
    expect(find.text('Version 5.0.0'), findsOneWidget);
    expect(
      find.text('Parallel workspace with tabs and side-by-side chats.'),
      findsOneWidget,
    );
    expect(prefs.getString(whatsNewSeenVersionKey), releaseNotes.first.version);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('whats-new-dialog')), findsNothing);
    expect(find.text('home'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(prefs));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('whats-new-dialog')), findsNothing);
  });

  testWidgets('a fresh install records the version without a dialog', (
    tester,
  ) async {
    final prefs = await _prefs({});
    await tester.pumpWidget(_app(prefs));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('whats-new-dialog')), findsNothing);
    expect(prefs.getString(whatsNewSeenVersionKey), releaseNotes.first.version);

    // Connecting later must not bring the dialog up for the same release.
    await prefs.setStringList('saved_connections', ['{}']);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(prefs));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('whats-new-dialog')), findsNothing);
  });

  testWidgets('fits a small phone at large text in a long language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final prefs = await _prefs(_upgraded);
    await tester.pumpWidget(_app(prefs, locale: const Locale('de')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('whats-new-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('5.2.4 question fixes reach every platform', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.2.3'});
    final en = lookupAppLocalizations(const Locale('en'));
    for (final platform in TargetPlatform.values) {
      final pending = pendingReleaseNotes(prefs, platform: platform);
      expect(_versions(pending), [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        if (platform == TargetPlatform.android) '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        if (_desktop(platform)) '5.3.7',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
      ], reason: '$platform');
      expect(
        [
          for (final item
              in pending.singleWhere((n) => n.version == '5.2.4').items)
            item.text(en),
        ],
        [en.whats_new_524_questions],
      );
    }
  });
  test('5.2.3 @ mention notes reach every platform', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.2.2'});
    final en = lookupAppLocalizations(const Locale('en'));
    for (final platform in TargetPlatform.values) {
      final pending = pendingReleaseNotes(prefs, platform: platform);
      expect(_versions(pending), [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        if (platform == TargetPlatform.android) '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        if (_desktop(platform)) '5.3.7',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
      ], reason: '$platform');
      expect(
        [
          for (final item
              in pending.singleWhere((n) => n.version == '5.2.3').items)
            item.text(en),
        ],
        [en.whats_new_523_mentions],
      );
    }
  });
  test('5.2.2 notes reach every platform', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.2.1'});
    final en = lookupAppLocalizations(const Locale('en'));
    for (final platform in TargetPlatform.values) {
      final pending = pendingReleaseNotes(prefs, platform: platform);
      expect(_versions(pending), [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        if (platform == TargetPlatform.android) '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        if (_desktop(platform)) '5.3.7',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
      ], reason: '$platform');
      expect(
        [
          for (final item
              in pending.singleWhere((n) => n.version == '5.2.2').items)
            item.text(en),
        ],
        [en.whats_new_522_fallbacks, en.whats_new_522_fixes],
      );
    }
  });
  test('5.2.1 notes reach only the platforms that have each feature', () async {
    final prefs = await _prefs({..._upgraded, whatsNewSeenVersionKey: '5.2.0'});
    final en = lookupAppLocalizations(const Locale('en'));
    for (final platform in TargetPlatform.values) {
      final pending = pendingReleaseNotes(prefs, platform: platform);
      expect(_versions(pending), [
        '5.5.6',
        '5.5.5',
        '5.5.4',
        '5.5.3',
        if (platform == TargetPlatform.android) '5.5.1',
        '5.5.0',
        '5.4.1',
        '5.4.0',
        '5.3.10',
        '5.3.9',
        '5.3.8',
        if (_desktop(platform)) '5.3.7',
        '5.3.6',
        '5.3.5',
        '5.3.4',
        '5.3.3',
        '5.3.2',
        '5.3.1',
        '5.3.0',
        '5.2.4',
        '5.2.3',
        '5.2.2',
        '5.2.1',
      ], reason: '$platform');
      final note521 = pending.singleWhere((n) => n.version == '5.2.1');
      final texts = [for (final item in note521.items) item.text(en)];
      expect(texts, contains(en.whats_new_521_agents_status));
      expect(
        texts.contains(en.whats_new_521_bubbles),
        platform != TargetPlatform.iOS && platform != TargetPlatform.fuchsia,
        reason: '$platform',
      );
      expect(
        texts.contains(en.whats_new_521_local_models),
        platform == TargetPlatform.windows || platform == TargetPlatform.linux,
        reason: '$platform',
      );
      expect(
        texts.contains(en.whats_new_521_return_key),
        platform == TargetPlatform.android || platform == TargetPlatform.iOS,
        reason: '$platform',
      );
    }
  });
}

String _a(AppLocalizations l) => l.whats_new_dismiss;
