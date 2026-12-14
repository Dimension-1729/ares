import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_onboarding.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
  const settings = TailnetConnectionSettings(
    enabled: true,
    hostname: 'fixture',
  );
  const key = 'tskey-onboarding-contract-fixture';
  bool current = true;

  Future<TailnetOnboarding> open({void Function(TailnetOnboarding)? staged}) =>
      TailnetOnboarding.open(
        manager: manager,
        url: url,
        settings: settings,
        authKey: key,
        isCurrent: () => current,
        onStaged: staged ?? (_) {},
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting();
    current = true;
    credentials = SetupCredentials();
    manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: credentials,
    );
    backend = SetupBackend();
    directory = await Directory.systemTemp.createTemp('tailnet-setup-');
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

  test(
    'enrolls before real SOCKS gateway probe and authenticates before same-owner commit',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final gateway = SetupSocksGateway()..authRequired = true;
      await gateway.start();
      addTearDown(gateway.close);
      backend.port = gateway.server.port;
      gateway.onRequest = (path) => backend.events.add(path);
      final lease = await open();
      expect(manager.getConnections(), isEmpty);
      expect(
        (await manager.readTailnetSettings(lease.connection.id)).hasAuthKey,
        isFalse,
      );
      expect(
        backend.directory,
        '${directory.path}/owners/${lease.connection.id}',
      );
      final probe = await GatewayProbe(
        clientFactory: lease.createClient,
      ).probe(url);
      expect(probe, isA<ProbeReachable>());
      expect(backend.events.take(3), ['enroll', 'native-ready', '/api/status']);
      final auth = await HermesSignIn(
        clientFactory: lease.createClient,
      ).passwordSignIn(url, username: 'fixture', password: 'fixture-password');
      expect(auth, isA<SignInOk>());
      final saved = await manager.saveSingleLoginConnection(
        url: url,
        signInMethod: 'password',
        username: 'fixture',
        password: 'fixture-password',
        tailnetBootstrapId: lease.provisionalId,
        isCurrent: () => lease.isCurrent,
      );
      lease.handOff(saved);
      expect(saved.id, lease.connection.id);
      expect(saved.tailnetEnabled, isTrue);
      expect(service.isRunningFor(saved), isTrue);
      expect(backend.starts, 1);
      expect(gateway.destinations, everyElement('first-gateway.invalid:9119'));
      expect(jsonEncode(saved.toMap()), isNot(contains('fixture-password')));
      expect(jsonEncode(saved.toMap()), isNot(contains(key)));
      expect(
        credentials.values.values.join(),
        isNot(contains('fixture-proxy-secret')),
      );
      expect(credentials.values.values.join(), isNot(contains(key)));
      await lease.cancel();
      expect(backend.closes, 0);
      expect(service.isRunningFor(saved), isTrue);
      final updated = await manager.saveSingleLoginConnection(
        url: url,
        signInMethod: 'password',
        username: 'fixture',
        password: 'fixture-password',
        profile: 'another-profile',
      );
      expect(updated.id, saved.id);
      expect(updated.tailnetEnabled, isTrue);
      expect(service.isRunningFor(updated), isTrue);
    }, SetupRealHttp()),
  );

  test(
    'cancelling held enrollment fences late native response and blocks replacement until drain',
    () async {
      backend.held = Completer<void>();
      TailnetOnboarding? lease;
      final opened = open(staged: (value) => lease = value);
      final rejected = expectLater(opened, throwsStateError);
      while (backend.starts == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      current = false;
      final cancelled = lease!.cancel();
      expect(lease!.isCurrent, isFalse);
      expect(service.activeConnectionId, isNull);
      current = true;
      await expectLater(open(), throwsStateError);
      expect(backend.starts, 1);
      current = false;
      backend.held!.complete();
      await rejected;
      await cancelled;
      expect(manager.getConnections(), isEmpty);
      expect(credentials.values, isEmpty);
      expect(backend.logouts, 0);
      expect(backend.closes, 1);
      current = true;
      backend.held = null;
      final retry = await open();
      expect(backend.starts, 2);
      await retry.cancel();
    },
  );

  test(
    'cancel during held secure staging cannot enroll or retain credentials',
    () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      credentials.onWrite = (name, value) async {
        if (!entered.isCompleted) {
          entered.complete();
          await release.future;
        }
      };
      final opened = open();
      final rejected = expectLater(opened, throwsStateError);
      await entered.future;
      current = false;
      release.complete();
      await rejected;
      expect(backend.starts, 0);
      expect(credentials.values, isEmpty);
      expect(manager.getConnections(), isEmpty);
    },
  );

  test(
    'cancel while gateway credentials are held rolls back metadata and staged secrets',
    () async {
      final lease = await open();
      final entered = Completer<void>();
      final release = Completer<void>();
      credentials.onWrite = (name, value) async {
        if (value.contains('fixture-password') && !entered.isCompleted) {
          entered.complete();
          await release.future;
        }
      };
      final saving = manager.saveSingleLoginConnection(
        url: url,
        signInMethod: 'password',
        username: 'fixture',
        password: 'fixture-password',
        tailnetBootstrapId: lease.provisionalId,
        isCurrent: () => lease.isCurrent,
      );
      final rejected = expectLater(
        saving,
        throwsA(isA<CredentialStorageException>()),
      );
      await entered.future;
      current = false;
      final cancelled = lease.cancel();
      release.complete();
      await rejected;
      await cancelled;
      expect(manager.getConnections(), isEmpty);
      expect(credentials.values, isEmpty);
    },
  );

  test(
    'new gateway cannot close or erase another running legacy owner',
    () async {
      final legacy = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://legacy.invalid:9119'),
        signInMethod: 'none',
      );
      await manager.updateTailnetConfiguration(
        legacy.id,
        settings,
        authKey: key,
      );
      await service.start(legacy);
      expect(backend.directory, directory.path);
      final sentinel = File('${directory.path}/legacy-state')
        ..writeAsStringSync('identity');
      await expectLater(open(), throwsStateError);
      expect(service.isRunningFor(legacy), isTrue);
      expect(backend.starts, 1);
      expect(backend.closes, 0);
      expect(backend.logouts, 0);
      expect(await sentinel.readAsString(), 'identity');
      expect((await manager.readTailnetSettings(legacy.id)).hasAuthKey, isTrue);
      expect(manager.getConnections().single.id, legacy.id);
    },
  );

  test(
    'collision introduced after enrollment cannot overwrite a saved owner',
    () async {
      final lease = await open();
      final other = await manager.saveSingleLoginConnection(
        url: url,
        signInMethod: 'none',
        label: 'existing',
      );
      await expectLater(
        manager.saveSingleLoginConnection(
          url: url,
          signInMethod: 'none',
          tailnetBootstrapId: lease.provisionalId,
          isCurrent: () => lease.isCurrent,
        ),
        throwsStateError,
      );
      await lease.cancel();
      expect(manager.getConnections().single.id, other.id);
      expect(manager.getConnections().single.label, 'existing');
    },
  );

  test(
    'scoped client rejects foreign host, port, scheme and post-cancel requests',
    () async {
      final lease = await open();
      final client = lease.createClient(null);
      for (final address in [
        'http://evil.invalid:9119',
        'http://first-gateway.invalid:9120',
        'https://first-gateway.invalid:9119',
      ]) {
        expect(
          () => client.send(http.Request('GET', Uri.parse(address))),
          throwsStateError,
        );
      }
      await lease.cancel();
      expect(
        () => client.send(http.Request('GET', Uri.parse(url.value))),
        throwsStateError,
      );
      expect(credentials.values, isEmpty);
    },
  );

  test('native registration failure cleans up and retry is usable', () async {
    backend.fail = true;
    await expectLater(open(), throwsStateError);
    expect(manager.getConnections(), isEmpty);
    expect(credentials.values, isEmpty);
    backend.fail = false;
    final lease = await open();
    await lease.cancel();
    expect(backend.starts, 2);
  });

  test(
    'unavailable runtime does no staging, native work or gateway networking',
    () async {
      await TailnetRuntime.instance.configureForTesting(
        service,
        available: false,
      );
      await expectLater(open(), throwsStateError);
      expect(backend.starts, 0);
      expect(credentials.values, isEmpty);
    },
  );

  test(
    'cancel while native auth-key read is held cannot start native late',
    () async {
      final staged = await manager.stageTailnetBootstrap(
        url,
        settings,
        authKey: key,
        isCurrent: () => current,
      );
      final entered = Completer<void>();
      final release = Completer<void>();
      var reads = 0;
      credentials.onRead = (_) async {
        reads++;
        if (reads == 2) {
          entered.complete();
          await release.future;
        }
      };
      final starting = service.start(staged);
      await entered.future;
      await service.close();
      release.complete();
      await starting;
      await manager.discardTailnetBootstrap(staged.id);
      expect(backend.starts, 0);
      expect(credentials.values, isEmpty);
    },
  );

  test(
    'cancelling a suspended provisional owner prevents lifecycle resurrection',
    () async {
      final lease = await open();
      await service.suspendForBackground();
      expect(service.ownsConnection(lease.connection.id), isTrue);
      await lease.cancel();
      await service.resumeFromBackground();
      expect(backend.starts, 1);
      expect(service.hasOwner, isFalse);
      expect(credentials.values, isEmpty);
    },
  );

  test(
    'cancel during held background close waits for drain and prevents resumed enrollment',
    () async {
      final lease = await open();
      final ownerDirectory = Directory(backend.directory!);
      await ownerDirectory.create(recursive: true);
      final sentinel = File('${ownerDirectory.path}/state');
      await sentinel.writeAsString('fixture-node-identity');
      backend.heldClose = Completer<void>();
      final suspending = service.suspendForBackground();
      final cancelled = lease.cancel();
      expect(await sentinel.exists(), isTrue);
      await expectLater(open(), throwsA(isA<TailnetOnboardingBusy>()));
      backend.heldClose!.complete();
      await suspending;
      await cancelled;
      await service.resumeFromBackground();
      expect(backend.starts, 1);
      expect(service.hasOwner, isFalse);
      expect(await ownerDirectory.exists(), isFalse);
      expect(credentials.values, isEmpty);
    },
  );

  test(
    'factory-created probe clients close on timeout and preserve caller-owned injection',
    () async {
      final held = Completer<http.Response>();
      final owned = _TrackingClient((_) => held.future);
      final result = await GatewayProbe(
        clientFactory: (_) => owned,
        timeout: const Duration(milliseconds: 1),
      ).probe(url);
      expect(result, isA<ProbeUnreachable>());
      expect(owned.closed, isTrue);
      held.complete(http.Response('{}', 200));
      final caller = _TrackingClient((_) async => http.Response('{}', 404));
      await GatewayProbe(client: caller).probe(url);
      expect(caller.closed, isFalse);
      caller.close();
    },
  );

  test('factory-created sign-in clients close after invalid auth', () async {
    final owned = _TrackingClient((_) async => http.Response('{}', 401));
    final result = await HermesSignIn(
      clientFactory: (_) => owned,
    ).passwordSignIn(url, username: 'fixture', password: 'fixture-password');
    expect(result, isA<SignInInvalidCredentials>());
    expect(owned.closed, isTrue);
  });
}

class _TrackingClient extends MockClient {
  _TrackingClient(super.fn);
  bool closed = false;
  @override
  void close() {
    closed = true;
    super.close();
  }
}
