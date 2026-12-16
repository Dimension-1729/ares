import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/config_backup.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _MemoryCredentials implements CredentialStore {
  final values = <String, String>{};
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

final class _FakeBackend implements TailnetNodeBackend {
  int starts = 0;
  int closes = 0;
  int logouts = 0;
  String? lastAuthKey;
  TailnetNativeException? failure;
  TailnetNativeException? logoutFailure;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  }) async {
    starts++;
    lastAuthKey = authKey;
    if (failure != null) throw failure!;
    return const TailnetNativeStartResult(
      status: TailnetNodeStatus(
        state: 'running',
        tailscaleIps: <String>['100.64.0.8'],
      ),
      proxyHost: '127.0.0.1',
      proxyPort: 1042,
      proxyUsername: 'ares',
      proxyPassword: 'proxy-secret',
    );
  }

  @override
  Future<TailnetNodeStatus> status() async => const TailnetNodeStatus(
    state: 'running',
    tailscaleIps: <String>['100.64.0.8'],
  );

  @override
  Future<void> close() async => closes++;

  @override
  Future<void> logout() async {
    logouts++;
    if (logoutFailure != null) throw logoutFailure!;
  }
}

SavedConnection _connection() => SavedConnection(
  id: 'connection-1',
  label: 'Tailnet gateway',
  host: 'gateway.tailnet.example',
  port: 8642,
  apiKey: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const authKey = 'tskey-unit-test-secret-value';
  const settings = TailnetConnectionSettings(
    enabled: true,
    hostname: 'ares-test',
    ephemeral: true,
  );

  test(
    'auth key is secure-store-only, masked, and absent from maps/exports',
    () async {
      final credentials = _MemoryCredentials();
      final store = TailnetSettingsStore(credentials);
      await store.write('connection-1', settings, authKey: authKey);
      final stored = await store.read('connection-1');
      expect(stored.hasAuthKey, isTrue);
      expect(stored.maskedAuthKey, '••••••••••••');
      expect(stored.maskedAuthKey, isNot(contains('tskey')));
      expect(stored.maskedAuthKey, isNot(contains('secret-value')));
      expect(jsonEncode(settings.toJson()), isNot(contains(authKey)));

      final connection = _connection();
      final plaintext = jsonEncode(connection.toMap());
      final backup = jsonEncode(
        ConfigBackup(
          createdAt: DateTime.utc(2026),
          appVersion: 'test',
          connections: <SavedConnection>[connection],
          preferences: const <String, Object>{},
        ).toJson(),
      );
      expect(plaintext, isNot(contains(authKey)));
      expect(backup, isNot(contains(authKey)));
      expect(plaintext, isNot(contains('auth_key')));
      expect(backup, isNot(contains('auth_key')));
    },
  );

  test(
    'successful registration preserves key until the UI clears it transactionally',
    () async {
      final credentials = _MemoryCredentials();
      final store = TailnetSettingsStore(credentials);
      await store.write('connection-1', settings, authKey: authKey);
      final backend = _FakeBackend();
      final node = TailnetNodeService(
        backend: backend,
        settingsStore: store,
        stateDirectory: '/no-backup/tailscale',
      );
      final result = await node.start(_connection());
      expect(result.isRunning, isTrue);
      expect(backend.lastAuthKey, authKey);
      // The connection card clears this through ConnectionManager after success;
      // the node must not overwrite a newer disable/re-enable configuration.
      final stored = await store.read('connection-1');
      expect(stored.hasAuthKey, isTrue);
      expect(stored.settings.enabled, isTrue);
      expect(await store.authKeyForStart('connection-1'), authKey);
      expect(jsonEncode(node.status.toJson()), isNot(contains(authKey)));
      expect(
        node.tlsClientFactoryFor(_connection()).tailnetDialerProvider,
        isNotNull,
      );
      await node.close();
      expect(backend.closes, 1);
    },
  );

  test('native failures expose fixed codes and never the auth key', () async {
    final credentials = _MemoryCredentials();
    final store = TailnetSettingsStore(credentials);
    await store.write('connection-1', settings, authKey: authKey);
    final backend = _FakeBackend()
      ..failure = const TailnetNativeException('registration_failed');
    final node = TailnetNodeService(
      backend: backend,
      settingsStore: store,
      stateDirectory: '/no-backup/tailscale',
    );
    final result = await node.start(_connection());
    expect(result.lastError, 'registration_failed');
    expect(jsonEncode(result.toJson()), isNot(contains(authKey)));
    expect((await store.read('connection-1')).hasAuthKey, isTrue);
    expect(backend.closes, 1);
    expect(() => node.tlsClientFactoryFor(_connection()), throwsStateError);
  });

  test(
    'Forget node logs out and erases per-connection secure settings',
    () async {
      final credentials = _MemoryCredentials();
      final store = TailnetSettingsStore(credentials);
      await store.write('connection-1', settings, authKey: authKey);
      final backend = _FakeBackend();
      final node = TailnetNodeService(
        backend: backend,
        settingsStore: store,
        stateDirectory: '/no-backup/tailscale',
      );
      await node.start(_connection());
      await node.forgetNode('connection-1');
      expect(backend.logouts, 1);
      expect((await store.read('connection-1')).settings.enabled, isFalse);
      expect((await store.read('connection-1')).hasAuthKey, isFalse);
      expect(() => node.tlsClientFactoryFor(_connection()), throwsStateError);
    },
  );

  test(
    'background suspend closes and foreground resumes the same saved origin',
    () async {
      final credentials = _MemoryCredentials();
      final store = TailnetSettingsStore(credentials);
      await store.write('connection-1', settings, authKey: authKey);
      final backend = _FakeBackend();
      final node = TailnetNodeService(
        backend: backend,
        settingsStore: store,
        stateDirectory: '/no-backup/tailscale',
      );
      await node.start(_connection());
      await node.suspendForBackground();
      expect(backend.closes, 1);
      expect(node.status.state, 'stopped');
      expect(node.activeConnectionId, isNull);
      await node.resumeFromBackground();
      expect(backend.starts, 2);
      expect(node.activeConnectionId, 'connection-1');
      expect(node.isRunningFor(_connection()), isTrue);
    },
  );

  test(
    'failed logout retains settings but detaches the local transport',
    () async {
      final credentials = _MemoryCredentials();
      final store = TailnetSettingsStore(credentials);
      await store.write('connection-1', settings, authKey: authKey);
      final backend = _FakeBackend()
        ..logoutFailure = const TailnetNativeException('logout_failed');
      final node = TailnetNodeService(
        backend: backend,
        settingsStore: store,
        stateDirectory: '/no-backup/tailscale',
      );
      await node.start(_connection());
      await expectLater(
        node.forgetNode('connection-1'),
        throwsA(isA<TailnetNativeException>()),
      );
      expect((await store.read('connection-1')).settings.enabled, isTrue);
      expect(() => node.tlsClientFactoryFor(_connection()), throwsStateError);
    },
  );

  test('account import clears opt-in and secure tailnet state', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final credentials = _MemoryCredentials();
    final manager = ConnectionManager(
      prefs,
      credentialStore: credentials,
      nativePushSupported: false,
    );
    await manager.saveConnection('Tailnet', 'gateway.example', 8642, '');
    final connection = manager.getConnections().single;
    final runtime = TailnetRuntime.instance;
    runtime.resetForTesting();
    await runtime.configureForTesting(
      TailnetNodeService(
        backend: _FakeBackend(),
        settingsStore: TailnetSettingsStore(credentials),
        stateDirectory: '/no-backup/tailscale',
      ),
    );
    await manager.updateTailnetConfiguration(
      connection.id,
      settings,
      authKey: authKey,
    );
    await manager.importConnections(<SavedConnection>[
      connection.copyWith(tailnetEnabled: true),
    ], replaceExisting: true);
    expect(manager.getConnections().single.tailnetEnabled, isFalse);
    expect(
      (await manager.readTailnetSettings(connection.id)).hasAuthKey,
      isFalse,
    );
    runtime.resetForTesting();
  });

  test(
    'account deletion clears secure tailnet state and closes its node',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final credentials = _MemoryCredentials();
      final manager = ConnectionManager(
        prefs,
        credentialStore: credentials,
        nativePushSupported: false,
      );
      await manager.saveConnection('Tailnet', 'gateway.example', 8642, '');
      final connection = manager.getConnections().single;
      final backend = _FakeBackend();
      final node = TailnetNodeService(
        backend: backend,
        settingsStore: TailnetSettingsStore(credentials),
        stateDirectory: '/no-backup/tailscale',
      );
      final runtime = TailnetRuntime.instance;
      runtime.resetForTesting();
      await runtime.configureForTesting(node);
      final enabled = await manager.updateTailnetConfiguration(
        connection.id,
        settings,
        authKey: authKey,
      );
      await runtime.start(enabled);
      await manager.deleteConnection(connection.id);
      expect(manager.getConnections(), isEmpty);
      expect(backend.closes, greaterThan(0));
      expect(node.activeConnectionId, isNull);
      expect(
        (await manager.readTailnetSettings(connection.id)).hasAuthKey,
        isFalse,
      );
      runtime.resetForTesting();
    },
  );

  test(
    'settings validation rejects invalid keys and credentialed control URLs',
    () async {
      final store = TailnetSettingsStore(_MemoryCredentials());
      expect(
        () => store.write(
          'connection-1',
          const TailnetConnectionSettings(),
          authKey: 'not-a-tailscale-key',
        ),
        throwsFormatException,
      );
      expect(
        () => store.write(
          'connection-1',
          const TailnetConnectionSettings(
            controlUrl: 'https://user:password@headscale.example',
          ),
        ),
        throwsFormatException,
      );
    },
  );
}
