import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/client_certificate.dart';
import 'package:hermes_android/core/services/chat_density_preference.dart';
import 'package:hermes_android/core/services/client_certificate_service.dart';
import 'package:hermes_android/core/services/config_backup.dart';
import 'package:hermes_android/core/services/config_backup_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/nextgen/chat_toolbar_selection.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryCredentialStore implements CredentialStore {
  final Map<String, String> values = <String, String>{};
  final Map<String, String> _cache = <String, String>{};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
    _cache.remove(key);
  }

  @override
  Future<String?> read(String key) async {
    final value = values[key];
    if (value == null) {
      _cache.remove(key);
    } else {
      _cache[key] = value;
    }
    return value;
  }

  @override
  String? readCached(String key) => _cache[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

Future<(ConfigBackupService, ConnectionManager, SharedPreferences)>
buildService(
  Map<String, Object> initialPrefs, {
  ClientCertificateService? certificates,
}) async {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = await SharedPreferences.getInstance();
  final manager = await ConnectionManager.create(
    prefs,
    credentialStore: _MemoryCredentialStore(),
    certificateFiles: certificates,
  );
  return (
    ConfigBackupService(
      connectionManager: manager,
      preferences: prefs,
      certificates: certificates,
    ),
    manager,
    prefs,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConfigBackupService.export', () {
    test('captures every saved connection with its secrets', () async {
      final (service, manager, _) = await buildService(<String, Object>{});
      await manager.saveConnection(
        'Miniserver',
        'https://carlos-miniserver.ts.net',
        8642,
        'sk-live-key',
        dashboardUsername: 'carlos',
        dashboardPassword: 'dash-pass',
        dashboardPort: 9119,
      );

      final backup = await service.export(appVersion: '2.0.1+2131');

      expect(backup.connections, hasLength(1));
      expect(backup.connections.single.label, 'Miniserver');
      expect(backup.connections.single.apiKey, 'sk-live-key');
      expect(backup.connections.single.dashboardPassword, 'dash-pass');
      expect(backup.appVersion, '2.0.1+2131');
    });

    test('captures user preferences that belong in a backup', () async {
      final (service, _, _) = await buildService(<String, Object>{
        'theme_mode': 'dark',
        'theme_palette': 'purple',
        'verbose_mode': true,
        'app_text_size_preference': 1.15,
        'voice_name': 'fr-CH-x-fra',
        'session_search.abc.mode': 'ai',
      });

      final backup = await service.export(appVersion: 'test');

      expect(backup.preferences['theme_mode'], 'dark');
      expect(backup.preferences['theme_palette'], 'purple');
      expect(backup.preferences['verbose_mode'], true);
      expect(backup.preferences['app_text_size_preference'], 1.15);
      expect(backup.preferences['voice_name'], 'fr-CH-x-fra');
      expect(backup.preferences['session_search.abc.mode'], 'ai');
    });

    test('never exports the raw connection list or transient state', () async {
      final (service, manager, prefs) = await buildService(<String, Object>{
        'last_connection_id': 'conn-9',
        'gateway_turn_journal_v2': 'huge-blob',
        'flutter.some_plugin_cache': 'noise',
      });
      await manager.saveConnection('L', 'host', 8642, 'k');

      final backup = await service.export(appVersion: 'test');

      // saved_connections is rebuilt from `connections`; re-importing the raw
      // list would resurrect stale metadata alongside it.
      expect(backup.preferences.containsKey('saved_connections'), isFalse);
      expect(backup.preferences.containsKey('last_connection_id'), isFalse);
      expect(
        backup.preferences.containsKey('gateway_turn_journal_v2'),
        isFalse,
      );
      expect(prefs.getStringList('saved_connections'), isNotNull);
    });
  });

  group('NextGen settings in backups', () {
    // Every NextGen user setting must survive a device change; device-local
    // state (which chat is open, first-run flags, dismissed notices, usage
    // history) must not.
    const nextGenUserSettings = <String, Object>{
      'nextgen_theme_mode': 'dark',
      'nextgen_accent': 'violet',
      'nextgen_pure_black': true,
      'nextgen_glow': false,
      'nextgen_scale_icons_with_text': true,
      'nextgen_asks_you_highlight': false,
      'nextgen_highlight_replies': true,
      'nextgen_separate_reply_bubbles': false,
      'nextgen_reply_start_in_view': true,
      'nextgen_typeset_maths': false,
      'nextgen_history_line_position': 'left',
      'nextgen_chat_toolbar_actions': <String>['model', 'microphone'],
      'nextgen_chat_toolbar_customisable': false,
      'nextgen_chat_toolbar_show_title': false,
      'nextgen_wheel_model_picker': true,
      'nextgen_session_links_in_chat': true,
      'nextgen_agent_browser_enabled': true,
      'nextgen_host_browser_in_chat': true,
      'nextgen_reopen_last_chat': true,
      'nextgen_sidebar_agents': false,
      'nextgen_sidebar_agents_collapsed': true,
      'nextgen_sidebar_groups_first': true,
      'nextgen_sidebar_attention_first': true,
      'nextgen_sidebar_shortcuts': <String>['model', 'reasoning'],
      'nextgen_starred_models': <String>['claude-opus'],
      'nextgen_sidebar_agents_folded.conn-1': <String>['alpha', 'beta'],
      'nextgen.sidebar.groups_collapsed.conn-1': true,
    };

    test('export carries every NextGen user setting', () async {
      final (service, _, _) = await buildService(nextGenUserSettings);

      final backup = await service.export(appVersion: 'test');

      for (final entry in nextGenUserSettings.entries) {
        expect(
          backup.preferences.containsKey(entry.key),
          isTrue,
          reason: '${entry.key} must be backed up',
        );
        // Carrying the key is not enough: a mangling export (e.g. List
        // .toString) would still pass a containsKey check.
        expect(
          backup.preferences[entry.key],
          entry.value,
          reason: '${entry.key} must survive with its value',
        );
      }
    });

    test('export drops device-local NextGen state', () async {
      final (service, _, _) = await buildService(<String, Object>{
        'nextgen_current_connection': 'conn-1',
        'nextgen_last_session.conn-1': 'session-9',
        'ng_first_run_done': true,
        'nextgen_discover_notice_accepted': true,
        'nextgen_kanban_block_notice': true,
        'nextgen_recent_models': <String>['gpt-4o'],
      });

      final backup = await service.export(appVersion: 'test');

      for (final key in <String>[
        'nextgen_current_connection',
        'nextgen_last_session.conn-1',
        'ng_first_run_done',
        'nextgen_discover_notice_accepted',
        'nextgen_kanban_block_notice',
        'nextgen_recent_models',
      ]) {
        expect(
          backup.preferences.containsKey(key),
          isFalse,
          reason: '$key is device-local and must not be backed up',
        );
      }
    });

    test(
      'import restores NextGen settings and applies the look live',
      () async {
        // The live look singleton is global; hand it back afterwards.
        final look = NextGenLook.instance;
        final savedLook = (
          look.themeMode,
          look.accent,
          look.pureBlack,
          look.glow,
        );
        addTearDown(() {
          look.themeMode = savedLook.$1;
          look.accent = savedLook.$2;
          look.pureBlack = savedLook.$3;
          look.glow = savedLook.$4;
        });
        look.accent = NgAccent.blue;
        var restyled = 0;
        void countRestyle() => restyled++;
        look.addListener(countRestyle);
        addTearDown(() => look.removeListener(countRestyle));

        final (source, _, _) = await buildService(nextGenUserSettings);
        final backup = await source.export(appVersion: 'test');

        final (target, _, targetPrefs) = await buildService(<String, Object>{});
        await target.import(backup, mode: ConfigImportMode.replace);

        expect(targetPrefs.getString('nextgen_accent'), 'violet');
        expect(targetPrefs.getBool('nextgen_pure_black'), true);
        expect(targetPrefs.getString('nextgen_history_line_position'), 'left');
        expect(
          targetPrefs.getStringList('nextgen_chat_toolbar_actions'),
          <String>['model', 'microphone'],
        );
        expect(
          targetPrefs.getStringList('nextgen_sidebar_agents_folded.conn-1'),
          <String>['alpha', 'beta'],
        );
        expect(
          targetPrefs.getBool('nextgen.sidebar.groups_collapsed.conn-1'),
          true,
        );
        // The restored look is live, not just on disk: the theme listens to the
        // singleton, so the import must push it through.
        expect(look.accent, NgAccent.violet);
        expect(restyled, greaterThan(0), reason: 'import must broadcast');
      },
    );

    test(
      'a future backup restores what it knows and defaults the rest',
      () async {
        // Forward compatibility: a backup written by a newer Ares may carry
        // keys this build never heard of and enum values it cannot parse. The
        // restore must apply everything it understands and fall back to the
        // defaults for the rest — never reject the whole file.
        final look = NextGenLook.instance;
        final savedLook = (
          look.themeMode,
          look.accent,
          look.pureBlack,
          look.glow,
        );
        addTearDown(() {
          look.themeMode = savedLook.$1;
          look.accent = savedLook.$2;
          look.pureBlack = savedLook.$3;
          look.glow = savedLook.$4;
        });
        // Not the default, so the blue assertion below proves the import's
        // re-read actually ran and fell back on the unknown accent value.
        look.accent = NgAccent.green;

        final backup = ConfigBackup(
          createdAt: DateTime.utc(2027),
          appVersion: '9.9.9',
          connections: const <SavedConnection>[],
          preferences: const <String, Object>{
            'nextgen_pure_black': true,
            // An accent this build's enum does not contain.
            'nextgen_accent': 'chartreuse',
            // A setting that does not exist yet.
            'nextgen_quantum_mode': true,
          },
        );

        final (service, _, targetPrefs) = await buildService(
          <String, Object>{},
        );
        final result = await service.import(
          backup,
          mode: ConfigImportMode.merge,
        );

        expect(targetPrefs.getBool('nextgen_pure_black'), true);
        expect(targetPrefs.containsKey('nextgen_quantum_mode'), isFalse);
        expect(result.preferencesApplied, 2);
        expect(result.preferencesSkipped, 1);
        // The unparseable accent falls back to the default instead of throwing.
        expect(look.accent, NgAccent.blue);
      },
    );

    test('import reloads the chat toolbar store live', () async {
      // The toolbar store is memoized per SharedPreferences instance, so an
      // import that writes the keys without reloading the store leaves the
      // chat and the settings card showing pre-import values.
      final (source, _, _) = await buildService(<String, Object>{
        'nextgen_chat_toolbar_actions': <String>['find', 'usage'],
        'nextgen_chat_toolbar_customisable': false,
        'nextgen_chat_toolbar_show_title': false,
      });
      final backup = await source.export(appVersion: 'test');

      final (target, _, targetPrefs) = await buildService(<String, Object>{
        'nextgen_chat_toolbar_actions': <String>['find'],
      });
      final store = NgChatToolbarSelection.forPrefs(targetPrefs);
      expect(store.selected, <String>{'find'});
      var rebroadcast = 0;
      void count() => rebroadcast++;
      store.addListener(count);
      addTearDown(() => store.removeListener(count));

      await target.import(backup, mode: ConfigImportMode.replace);

      expect(store.selected, <String>{'find', 'usage'});
      expect(store.customisable, false);
      expect(store.showTitle, false);
      expect(rebroadcast, greaterThan(0), reason: 'toolbar must rebroadcast');
    });

    test('a newer-version file with unreadable entries still parses', () {
      // The file layer must not reject a whole backup because one preference
      // uses a type tag this build never saw or carries a mismatched value:
      // the owner asked for graceful fallback, not a dead file. A newer
      // version number alone must not refuse the restore either.
      final backup = ConfigBackup.fromJson(<String, dynamic>{
        'format': ConfigBackup.format,
        'version': ConfigBackup.currentVersion + 1,
        'created_at': '2027-01-01T00:00:00Z',
        'app_version': '9.9.9',
        'connections': <Map<String, dynamic>>[],
        'preferences': <String, dynamic>{
          'nextgen_pure_black': <String, dynamic>{
            'type': 'bool',
            'value': true,
          },
          'nextgen_quantum': <String, dynamic>{'type': 'quantum', 'value': 42},
          'nextgen_mismatch': <String, dynamic>{
            'type': 'bool',
            'value': 'not-a-bool',
          },
        },
      });

      expect(backup.preferences['nextgen_pure_black'], true);
      expect(backup.preferences.containsKey('nextgen_quantum'), isFalse);
      expect(backup.preferences.containsKey('nextgen_mismatch'), isFalse);
    });
  });

  group('ConfigBackupService.import', () {
    test('restores connections and preferences onto a blank install', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{
        'theme_mode': 'dark',
        'theme_palette': 'purple',
        'verbose_mode': true,
      });
      await sourceManager.saveConnection(
        'Miniserver',
        'https://carlos-miniserver.ts.net',
        8642,
        'sk-live-key',
        dashboardUsername: 'carlos',
        dashboardPassword: 'dash-pass',
      );
      final backup = await source.export(appVersion: 'test');

      final (target, targetManager, targetPrefs) = await buildService(
        <String, Object>{},
      );
      final result = await target.import(backup, mode: ConfigImportMode.merge);

      expect(result.connectionsAdded, 1);
      expect(result.connectionsUpdated, 0);
      expect(targetPrefs.getString('theme_mode'), 'dark');
      expect(targetPrefs.getString('theme_palette'), 'purple');
      expect(targetPrefs.getBool('verbose_mode'), true);

      final restored = await targetManager.loadConnectionsWithSecrets();
      expect(restored, hasLength(1));
      expect(restored.single.apiKey, 'sk-live-key');
      expect(restored.single.dashboardPassword, 'dash-pass');
      expect(restored.single.host, 'carlos-miniserver.ts.net');
      expect(restored.single.useHttps, isTrue);
    });

    test('import re-broadcasts a restored chat density', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{
        ChatDensity.preferenceKey: 'compact',
      });
      await sourceManager.saveConnection('Restored host', 'host', 8642, 'key');
      final backup = await source.export(appVersion: 'test');

      // The device was on the default before the import.
      chatDensitySelection.value = ChatDensity.comfortable;
      final (target, _, targetPrefs) = await buildService(<String, Object>{});

      await target.import(backup, mode: ConfigImportMode.merge);

      expect(targetPrefs.getString(ChatDensity.preferenceKey), 'compact');
      expect(chatDensitySelection.value, ChatDensity.compact);
    });

    test('merge updates a connection already present by id', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{});
      await sourceManager.saveConnection('New label', 'host', 8642, 'new-key');
      final backup = await source.export(appVersion: 'test');
      final importedId = backup.connections.single.id;

      final (target, targetManager, _) = await buildService(<String, Object>{});
      await targetManager.saveConnection('Old label', 'host', 8642, 'old-key');
      // Force an id collision the way a re-import onto the same device would.
      final existing = targetManager.getConnections().single;
      await targetManager.deleteConnection(existing.id);
      await targetManager.importConnections([
        backup.connections.single.copyWith(label: 'Old label', apiKey: 'old'),
      ], replaceExisting: false);

      final result = await target.import(backup, mode: ConfigImportMode.merge);

      expect(result.connectionsAdded, 0);
      expect(result.connectionsUpdated, 1);
      final restored = await targetManager.loadConnectionsWithSecrets();
      expect(restored, hasLength(1));
      expect(restored.single.id, importedId);
      expect(restored.single.label, 'New label');
      expect(restored.single.apiKey, 'new-key');
    });

    test('merge keeps connections that are not in the backup', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{});
      await sourceManager.saveConnection('Imported', 'a', 8642, 'k1');
      final backup = await source.export(appVersion: 'test');

      final (target, targetManager, _) = await buildService(<String, Object>{});
      await targetManager.saveConnection('Local only', 'b', 8642, 'k2');

      await target.import(backup, mode: ConfigImportMode.merge);

      final labels = targetManager
          .getConnections()
          .map((connection) => connection.label)
          .toList();
      expect(labels, containsAll(<String>['Imported', 'Local only']));
      expect(labels, hasLength(2));
    });

    test('replace drops connections that are not in the backup', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{});
      await sourceManager.saveConnection('Imported', 'a', 8642, 'k1');
      final backup = await source.export(appVersion: 'test');

      final (target, targetManager, _) = await buildService(<String, Object>{});
      await targetManager.saveConnection('Local only', 'b', 8642, 'k2');

      final result = await target.import(
        backup,
        mode: ConfigImportMode.replace,
      );

      expect(result.connectionsRemoved, 1);
      final restored = await targetManager.loadConnectionsWithSecrets();
      expect(restored, hasLength(1));
      expect(restored.single.label, 'Imported');
      expect(restored.single.apiKey, 'k1');
    });

    test('never writes a preference key the app does not own', () async {
      final backup = ConfigBackup(
        createdAt: DateTime.utc(2026),
        appVersion: 'test',
        connections: const <SavedConnection>[],
        preferences: const <String, Object>{
          'theme_mode': 'dark',
          'saved_connections': 'hostile',
          'gateway_turn_journal_v2': 'hostile',
          'totally_unknown_key': 'hostile',
        },
      );

      final (service, _, prefs) = await buildService(<String, Object>{});
      final result = await service.import(backup, mode: ConfigImportMode.merge);

      expect(prefs.getString('theme_mode'), 'dark');
      // saved_connections is owned by ConnectionManager. It may legitimately be
      // rewritten by the import, but never with the hostile payload.
      expect(prefs.get('saved_connections'), isNot(contains('hostile')));
      expect(prefs.get('gateway_turn_journal_v2'), isNull);
      expect(prefs.get('totally_unknown_key'), isNull);
      expect(result.preferencesSkipped, 3);
      expect(result.preferencesApplied, 1);
    });

    test(
      'a backup from 4.0.17 with update preferences still restores',
      () async {
        final backup = ConfigBackup(
          createdAt: DateTime.utc(2026, 11, 25),
          appVersion: '4.0.17',
          connections: const <SavedConnection>[],
          preferences: const <String, Object>{
            'theme_mode': 'light',
            'app_update_check_on_launch_v1': false,
            'app_update_skipped_version_v1': '4.0.16',
          },
        );

        final (service, _, prefs) = await buildService(<String, Object>{});
        final result = await service.import(
          backup,
          mode: ConfigImportMode.merge,
        );

        expect(prefs.getString('theme_mode'), 'light');
        expect(prefs.containsKey('app_update_check_on_launch_v1'), isFalse);
        expect(prefs.containsKey('app_update_skipped_version_v1'), isFalse);
        expect(result.preferencesApplied, 1);
        expect(result.preferencesSkipped, 2);
      },
    );

    test('survives a full export → import → export round trip', () async {
      final (source, sourceManager, _) = await buildService(<String, Object>{
        'theme_mode': 'dark',
        'app_text_size_preference': 1.15,
      });
      await sourceManager.saveConnection(
        'Miniserver',
        'https://host.ts.net',
        8642,
        'sk-key',
        dashboardPassword: 'dash',
      );
      final original = await source.export(appVersion: 'test');

      final (target, _, _) = await buildService(<String, Object>{});
      await target.import(original, mode: ConfigImportMode.replace);
      final reexported = await target.export(appVersion: 'test');

      expect(reexported.connections.single.apiKey, 'sk-key');
      expect(reexported.connections.single.dashboardPassword, 'dash');
      expect(reexported.connections.single.id, original.connections.single.id);
      expect(reexported.preferences['theme_mode'], 'dark');
      expect(reexported.preferences['app_text_size_preference'], 1.15);
    });

    test('preserves an mTLS identity through export → import', () async {
      final sourceSupport = await Directory.systemTemp.createTemp(
        'hermes-backup-source',
      );
      final targetSupport = await Directory.systemTemp.createTemp(
        'hermes-backup-target',
      );
      addTearDown(() async {
        if (sourceSupport.existsSync()) {
          await sourceSupport.delete(recursive: true);
        }
        if (targetSupport.existsSync()) {
          await targetSupport.delete(recursive: true);
        }
      });
      final sourceCertificates = ClientCertificateService(
        supportDirectory: () async => sourceSupport,
      );
      final targetCertificates = ClientCertificateService(
        supportDirectory: () async => targetSupport,
      );

      final (source, sourceManager, _) = await buildService(
        <String, Object>{},
        certificates: sourceCertificates,
      );
      final identity = await sourceCertificates.commit(
        await sourceCertificates.importPkcs12(
          bytes: await File('test/fixtures/client-test.p12').readAsBytes(),
          password: 'test-password',
          label: 'proxy.p12',
        ),
      );
      await sourceManager.saveConnection(
        'mTLS proxy',
        'https://host.ts.net',
        443,
        'sk-key',
        clientCertificate: identity,
      );

      final backup = await source.export(appVersion: 'test');
      expect(backup.clientCertificates, hasLength(1));
      final bundled = backup.clientCertificates.values.single;
      expect(bundled.label, 'proxy.p12');
      expect(bundled.certificatePem, contains('BEGIN CERTIFICATE'));
      expect(bundled.privateKeyPem, contains('PRIVATE KEY'));
      // The throwaway container password has no remaining use.
      expect(bundled.password, isNull);

      final (target, targetManager, _) = await buildService(
        <String, Object>{},
        certificates: targetCertificates,
      );
      await target.import(backup, mode: ConfigImportMode.replace);

      final restored =
          (await targetManager.loadConnectionsWithSecrets()).single;
      final restoredCertificate = restored.clientCertificate;
      expect(restoredCertificate, isNotNull);
      expect(restoredCertificate!.label, 'proxy.p12');
      expect(
        restoredCertificate.certificatePemPath,
        startsWith(targetSupport.path),
      );
      expect(
        restoredCertificate.privateKeyPemPath,
        startsWith(targetSupport.path),
      );
      expect(File(restoredCertificate.certificatePemPath).existsSync(), isTrue);
      expect(File(restoredCertificate.privateKeyPemPath).existsSync(), isTrue);

      // Re-exporting the restored profile keeps the identity available.
      final reexported = await target.export(appVersion: 'test');
      expect(reexported.clientCertificates, hasLength(1));
    });

    test(
      'merge-import on the same device restores mTLS instead of dropping it',
      () async {
        final support = await Directory.systemTemp.createTemp(
          'hermes-backup-merge',
        );
        addTearDown(() async {
          if (support.existsSync()) await support.delete(recursive: true);
        });
        final certificates = ClientCertificateService(
          supportDirectory: () async => support,
        );

        final (service, manager, _) = await buildService(
          <String, Object>{},
          certificates: certificates,
        );
        final identity = await certificates.commit(
          await certificates.importPkcs12(
            bytes: await File('test/fixtures/client-test.p12').readAsBytes(),
            password: 'test-password',
            label: 'proxy.p12',
          ),
        );
        await manager.saveConnection(
          'mTLS proxy',
          'https://host.ts.net',
          443,
          'sk-key',
          clientCertificate: identity,
        );
        final backup = await service.export(appVersion: 'test');
        final id = backup.connections.single.id;

        // Simulate a same-id profile already on the device without the identity.
        await manager.updateConnection(
          id,
          'mTLS proxy',
          'https://host.ts.net',
          443,
          'sk-key',
          clearClientCertificate: true,
        );
        expect(manager.getConnections().single.clientCertificate, isNull);

        await service.import(backup, mode: ConfigImportMode.merge);

        final restored = manager.getConnections().single;
        expect(restored.id, id);
        expect(restored.clientCertificate, isNotNull);
        expect(
          File(restored.clientCertificate!.certificatePemPath).existsSync(),
          isTrue,
        );
      },
    );

    test(
      'rejects a backup that claims a certificate it does not carry',
      () async {
        final backup = ConfigBackup(
          createdAt: DateTime.utc(2026),
          appVersion: 'test',
          connections: [
            SavedConnection(
              id: 'conn-1',
              label: 'mTLS',
              host: 'host',
              port: 443,
              apiKey: 'key',
              useHttps: true,
              clientCertificate: const ClientCertificateConfig(
                label: 'missing',
                certificatePemPath: '/tmp/certificate.pem',
                privateKeyPemPath: '/tmp/private-key.pem',
              ),
            ),
          ],
          preferences: const <String, Object>{},
        );
        final json = backup.toJson();
        expect(
          () => ConfigBackup.fromJson(json),
          throwsA(
            isA<ConfigBackupException>().having(
              (e) => e.message,
              'message',
              contains('complete restore is not possible'),
            ),
          ),
        );
      },
    );
  });
}
