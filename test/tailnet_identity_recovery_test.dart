// 5.5.1: an embedded Tailscale node must not lose its identity because the
// gateway behind it failed, and must not drop while Ares is in the background.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_onboarding.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/tailnet_setup_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SetupCredentials credentials;
  late SetupBackend backend;
  late ConnectionManager manager;
  late TailnetNodeService service;
  late Directory directory;
  final url = GatewayUrl.parse('http://first-gateway.invalid:9119');
  const key = 'tskey-identity-recovery-fixture';

  TailnetConnectionSettings settingsFor(String controlUrl) =>
      TailnetConnectionSettings(
        enabled: true,
        hostname: 'fixture',
        controlUrl: controlUrl,
      );

  Future<TailnetOnboarding> open({
    String controlUrl = '',
    String authKey = key,
  }) => TailnetOnboarding.open(
    manager: manager,
    url: url,
    settings: settingsFor(controlUrl),
    authKey: authKey,
    isCurrent: () => true,
    onStaged: (_) {},
  );

  File stateIn(String dir) => File('$dir/${TailnetNodeService.nodeStateFile}');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting();
    credentials = SetupCredentials();
    manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: credentials,
    );
    backend = SetupBackend()..writesState = true;
    directory = await Directory.systemTemp.createTemp('tailnet-identity-');
    service = TailnetNodeService(
      backend: backend,
      settingsStore: TailnetSettingsStore(credentials),
      stateDirectory: directory.path,
    );
    await TailnetRuntime.instance.configureForTesting(service);
  });

  tearDown(() async {
    await service.close();
    TailnetRuntime.instance.resetForTesting();
    await directory.delete(recursive: true);
  });

  test('new nodes are not ephemeral by default', () {
    expect(const TailnetConnectionSettings().ephemeral, isFalse);
  });

  test('a setup cancelled after registration keeps the node identity and the '
      'next setup reuses it instead of registering a second node', () async {
    final first = await open();
    final firstDir = backend.directory!;
    expect(await stateIn(firstDir).readAsString(), 'node-identity-1');
    // The gateway probe failed (or the address changed): setup is cancelled.
    await first.cancel();
    expect(await Directory(firstDir).exists(), isFalse);
    expect(
      await stateIn(service.parkedDirectory).readAsString(),
      'node-identity-1',
    );
    // The single-use key is spent; a new registration would get a new node.
    backend.identity = 'node-identity-2';
    final second = await open();
    final secondDir = backend.directory!;
    expect(secondDir, isNot(firstDir));
    expect(await stateIn(secondDir).readAsString(), 'node-identity-1');
    expect(await Directory(service.parkedDirectory).exists(), isFalse);
    await second.cancel();
  });

  test('a parked identity for another control server is not adopted', () async {
    final first = await open(controlUrl: 'https://headscale.example');
    await first.cancel();
    backend.identity = 'node-identity-2';
    final second = await open();
    expect(await stateIn(backend.directory!).readAsString(), 'node-identity-2');
    expect(
      await stateIn(service.parkedDirectory).readAsString(),
      'node-identity-1',
    );
    await second.cancel();
  });

  test('a failed registration parks nothing', () async {
    backend.fail = true;
    await expectLater(open(), throwsA(isA<TailnetRegistrationFailed>()));
    expect(await Directory(service.parkedDirectory).exists(), isFalse);
    expect(manager.getConnections(), isEmpty);
  });

  test('Forget node also erases a parked identity', () async {
    final first = await open();
    await first.cancel();
    expect(await Directory(service.parkedDirectory).exists(), isTrue);
    final saved = await manager.saveSingleLoginConnection(
      url: GatewayUrl.parse('http://legacy.invalid:9119'),
      signInMethod: 'none',
    );
    await manager.updateTailnetConfiguration(
      saved.id,
      settingsFor(''),
      authKey: key,
    );
    await service.forgetNode(saved.id);
    expect(await Directory(service.parkedDirectory).exists(), isFalse);
  });

  group('background', () {
    late SavedConnection saved;

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 20));

    setUp(() async {
      saved = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://saved.invalid:9119'),
        signInMethod: 'none',
      );
      saved = await manager.updateTailnetConfiguration(
        saved.id,
        settingsFor(''),
        authKey: key,
      );
      await TailnetRuntime.instance.ensureStarted(saved);
      expect(backend.starts, 1);
    });

    test('going to the background keeps the node running', () async {
      final runtime = TailnetRuntime.instance;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        runtime.didChangeAppLifecycleState(state);
      }
      await settle();
      expect(backend.closes, 0);
      expect(service.isRunningFor(saved), isTrue);
      // A reply streaming in the background can still reconnect.
      await runtime.ensureStarted(saved);
      expect(backend.starts, 1);
      runtime.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(backend.starts, 1);
      expect(backend.closes, 0);
      expect(service.isRunningFor(saved), isTrue);
    });

    test('returning leaves a node that is reconnecting by itself', () async {
      final runtime = TailnetRuntime.instance;
      runtime.didChangeAppLifecycleState(AppLifecycleState.paused);
      await settle();
      backend.nodeState = 'Starting';
      runtime.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(backend.closes, 0);
      expect(backend.starts, 1);
    });

    test('returning restarts a node Android stopped meanwhile', () async {
      final runtime = TailnetRuntime.instance;
      runtime.didChangeAppLifecycleState(AppLifecycleState.paused);
      await settle();
      backend.nodeState = 'Stopped';
      runtime.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(backend.closes, 1);
      expect(backend.starts, 2);
      expect(service.isRunningFor(saved), isTrue);
    });
  });
}
