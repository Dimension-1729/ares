// #409: embedded Tailscale stuck on "Connecting…". The dashboard REST client
// honoured the connection's tailnet transport, but NextGen's `/api/ws`
// sockets (live chat and the connection check) and the check's server probe
// used the system network. These tests run a real loopback gateway that is
// ONLY reachable through a SOCKS5 forwarder standing in for the in-app node:
// the saved host (`*.invalid`) cannot resolve directly, so any path that
// bypasses the node fails.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/dashboard_api_client.dart';
import 'package:hermes_android/core/services/gateway_audio_stream.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/memory_repository.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:hermes_android/l10n/app_localizations_en.dart';
import 'package:hermes_android/nextgen/data/connection_check.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _token = 'tailnet-deployment-token';
const _tailnetHost = 'ares-gateway.invalid';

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

final class _Backend implements TailnetNodeBackend {
  _Backend(this.proxyPort);
  int proxyPort;
  String proxyPassword = 'proxy-secret';
  Completer<void>? closeBarrier;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  }) async => TailnetNativeStartResult(
    status: const TailnetNodeStatus(
      state: 'running',
      tailscaleIps: <String>['100.64.0.9'],
    ),
    proxyHost: '127.0.0.1',
    proxyPort: proxyPort,
    proxyUsername: 'ares',
    proxyPassword: proxyPassword,
  );

  @override
  Future<TailnetNodeStatus> status() async =>
      const TailnetNodeStatus(state: 'running');
  @override
  Future<void> close() async {
    final barrier = closeBarrier;
    if (barrier != null) await barrier.future;
  }
  @override
  Future<void> logout() async {}
}

/// Minimal SOCKS5 (user/pass, domain CONNECT) that forwards every accepted
/// CONNECT to [targetPort] on loopback and records the requested destination.
final class _ForwardingSocks {
  _ForwardingSocks(this.targetPort);
  final int targetPort;
  late final ServerSocket server;
  final destinations = <String>[];
  final passwords = <String>[];
  final _sockets = <Socket>[];

  Future<void> start() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handle);
  }

  Future<void> _handle(Socket client) async {
    _sockets.add(client);
    final buffer = BytesBuilder(copy: false);
    final waiters = <Completer<void>>[];
    var done = false;
    late StreamSubscription<Uint8List> sub;
    Socket? upstream;
    sub = client.listen(
      (chunk) {
        if (upstream != null) {
          upstream.add(chunk);
          return;
        }
        buffer.add(chunk);
        for (final w in waiters) {
          if (!w.isCompleted) w.complete();
        }
        waiters.clear();
      },
      onDone: () {
        done = true;
        upstream?.destroy();
        for (final w in waiters) {
          if (!w.isCompleted) w.complete();
        }
      },
      onError: (_) => done = true,
    );
    Future<Uint8List> read(int n) async {
      while (buffer.length < n) {
        if (done) throw StateError('closed');
        final w = Completer<void>();
        waiters.add(w);
        await w.future;
      }
      final all = buffer.takeBytes();
      if (all.length > n) buffer.add(all.sublist(n));
      return Uint8List.fromList(all.sublist(0, n));
    }

    try {
      final greeting = await read(2);
      await read(greeting[1]);
      client.add(<int>[5, 2]);
      await read(1);
      await read((await read(1)).single);
      passwords.add(utf8.decode(await read((await read(1)).single)));
      client.add(<int>[1, 0]);
      final request = await read(4);
      if (request[3] != 3) throw StateError('domain CONNECT expected');
      final host = utf8.decode(await read((await read(1)).single));
      final portBytes = await read(2);
      destinations.add('$host:${(portBytes[0] << 8) | portBytes[1]}');
      final target = await Socket.connect(
        InternetAddress.loopbackIPv4,
        targetPort,
      );
      _sockets.add(target);
      client.add(<int>[5, 0, 0, 1, 127, 0, 0, 1, 0, 1]);
      final leftover = buffer.takeBytes();
      upstream = target;
      if (leftover.isNotEmpty) target.add(leftover);
      target.listen(
        client.add,
        onDone: () => client.destroy(),
        onError: (_) => client.destroy(),
      );
    } catch (_) {
      await sub.cancel();
      client.destroy();
    }
  }

  Future<void> close() async {
    for (final s in _sockets) {
      s.destroy();
    }
    await server.close();
  }
}

/// Token-authenticated gateway: REST + `/api/ws` greeting.
final class _Gateway {
  _Gateway._(this.server);
  final HttpServer server;
  final restCalls = <String>[];
  final upgrades = <Uri>[];
  final hosts = <String?>[];

  static Future<_Gateway> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gateway = _Gateway._(server);
    server.listen(gateway._handle);
    return gateway;
  }

  Future<void> _json(HttpRequest req, int status, Object body) async {
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.json;
    req.response.write(jsonEncode(body));
    await req.response.close();
  }

  Future<void> _handle(HttpRequest req) async {
    hosts.add(req.headers.host);
    final path = req.uri.path;
    if (path == '/api/ws') {
      upgrades.add(req.uri);
      if (req.uri.queryParameters['token'] != _token) {
        req.response.statusCode = 403;
        await req.response.close();
        return;
      }
      final ws = await WebSocketTransformer.upgrade(req);
      ws.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': {'type': 'gateway.ready', 'payload': <String, Object>{}},
        }),
      );
      ws.listen((raw) {
        final msg = jsonDecode(raw as String) as Map<String, dynamic>;
        if (msg['id'] != null) {
          ws.add(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': msg['id'],
              'result': <String, Object>{},
            }),
          );
        }
      });
      return;
    }
    restCalls.add('${req.method} $path');
    if (path == '/api/status') {
      return _json(req, 200, {
        'version': '0.24.0-tailnet',
        'gateway_running': true,
        'auth_required': false,
        'auth_providers': <String>[],
        'auth_flows': <String>[],
      });
    }
    if (req.headers.value('x-hermes-session-token') != _token) {
      return _json(req, 401, {'detail': 'Unauthorized'});
    }
    if (path == '/api/auth/me') {
      return _json(req, 200, {
        'user_id': 'tailnet',
        'display_name': 'Tailnet',
        'provider': 'token',
      });
    }
    if (path == '/api/sessions') {
      return _json(req, 200, {'sessions': <Object>[], 'total': 0});
    }
    return _json(req, 404, {'detail': 'Not Found'});
  }

  Future<void> close() => server.close(force: true);
}

SavedConnection _connection({
  required String host,
  required int port,
  bool tailnet = false,
}) => SavedConnection(
  id: tailnet ? 'tailnet-conn' : 'direct-conn',
  label: 'Gateway',
  host: host,
  port: port,
  dashboardPortOverride: port,
  apiKey: '',
  desktopGatewayUrl: 'http://$host:$port',
  singleLogin: true,
  signInMethod: 'token',
  deploymentToken: _token,
  tailnetEnabled: tailnet,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Gateway gateway;
  late _ForwardingSocks socks;
  late SavedConnection tailnet;
  late SavedConnection direct;
  HttpOverrides? previousOverrides;

  Future<void> startNode({_Backend? backend}) async {
    final credentials = _MemoryCredentials();
    final settings = TailnetSettingsStore(credentials);
    await settings.write(
      tailnet.id,
      const TailnetConnectionSettings(enabled: true, hostname: 'ares-test'),
      authKey: 'tskey-test-secret',
    );
    await TailnetRuntime.instance.configureForTesting(
      TailnetNodeService(
        backend: backend ?? _Backend(socks.server.port),
        settingsStore: settings,
        stateDirectory: '/no-backup/tailscale',
      ),
    );
    await TailnetRuntime.instance.ensureStarted(tailnet);
  }

  setUp(() async {
    previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    gateway = await _Gateway.start();
    socks = _ForwardingSocks(gateway.server.port);
    await socks.start();
    tailnet = _connection(
      host: _tailnetHost,
      port: gateway.server.port,
      tailnet: true,
    );
    direct = _connection(host: '127.0.0.1', port: gateway.server.port);
  });

  tearDown(() async {
    TailnetRuntime.instance.resetForTesting();
    HermesSignInVault.resetForTesting();
    HttpOverrides.global = previousOverrides;
    await socks.close();
    await gateway.close();
  });

  test('the tailnet host is unreachable without the node', () async {
    await expectLater(
      Socket.connect(_tailnetHost, gateway.server.port),
      throwsA(isA<SocketException>()),
    );
  });

  group('embedded Tailscale connection', () {
    test('connection check reaches every stage through the node', () async {
      await startNode();
      final report = await runConnectionCheck(tailnet);
      for (final stage in CheckStage.values) {
        expect(
          report.results[stage]?.outcome,
          CheckOutcome.passed,
          reason: '$stage: ${report.results[stage]?.detail}',
        );
      }
      expect(gateway.upgrades, hasLength(1));
      expect(
        socks.destinations,
        everyElement('$_tailnetHost:${gateway.server.port}'),
      );
      // status probe + auth/me + the /api/ws upgrade, all through the node.
      expect(socks.destinations.length, greaterThanOrEqualTo(3));
    });

    test('live NextGen socket connects through the node', () async {
      await startNode();
      final ng = NextGenGateway(tailnet, desktopLocalTokenWs: false);
      addTearDown(ng.dispose);
      final connected = Completer<void>();
      void listener() {
        if (ng.state.phase == NgConnectionPhase.connected &&
            !connected.isCompleted) {
          connected.complete();
        }
      }

      ng.addListener(listener);
      ng.start();
      await connected.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => fail('stuck in ${ng.state.phase}'),
      );
      ng.removeListener(listener);
      expect(gateway.upgrades, isNotEmpty);
      expect(gateway.upgrades.last.queryParameters['token'], _token);
      expect(
        socks.destinations,
        contains('$_tailnetHost:${gateway.server.port}'),
      );
    });

    test('audio sockets use the node transport', () async {
      await startNode();
      final ng = NextGenGateway(tailnet, desktopLocalTokenWs: false);
      addTearDown(ng.dispose);
      final audio = GatewayAudioTransport.fromNextGen(
        ng,
        desktopLocalTokenWs: false,
      );
      addTearDown(audio.dispose);
      expect(audio.debugTlsClientFactory.tailnetDialerProvider, isNotNull);
    });

    test('existing dashboard uses the restarted node and fails closed', () async {
      final backend = _Backend(socks.server.port);
      await startNode(backend: backend);
      final node = TailnetRuntime.instance.service!;
      final dashboard = DashboardClient.fromConnection(tailnet);
      addTearDown(dashboard.close);
      final replacement = _ForwardingSocks(gateway.server.port);
      await replacement.start();
      addTearDown(replacement.close);

      expect((await dashboard.apiGet('sessions'))['total'], 0);
      expect(socks.destinations, hasLength(1));
      expect(socks.passwords, <String>['proxy-secret']);
      // idleTimeout is zero, but dart:io reaps an idle socket on the next timer
      // turn. Yield once so the fail-closed request must open a fresh
      // connection and call the dialer provider instead of reusing the socket.
      await Future<void>.delayed(const Duration(milliseconds: 1));

      backend.closeBarrier = Completer<void>();
      final suspending = node.suspendForBackground();
      await expectLater(dashboard.apiGet('sessions'), throwsA(anything));
      expect(socks.destinations, hasLength(1));
      backend.closeBarrier!.complete();
      await suspending;
      await expectLater(dashboard.apiGet('sessions'), throwsA(anything));
      expect(socks.destinations, hasLength(1));
      expect(replacement.destinations, isEmpty);

      backend.proxyPort = replacement.server.port;
      backend.proxyPassword = 'replacement-secret';
      await node.resumeFromBackground();
      expect((await dashboard.apiGet('sessions'))['total'], 0);
      expect(replacement.destinations, <String>[
        '$_tailnetHost:${gateway.server.port}',
      ]);
      expect(socks.destinations, hasLength(1));
      expect(replacement.passwords, <String>['replacement-secret']);
      await Future<void>.delayed(const Duration(milliseconds: 1));

      await node.close();
      await node.start(tailnet.copyWith(host: 'another.invalid'));
      await expectLater(dashboard.apiGet('sessions'), throwsA(anything));
      expect(replacement.destinations, hasLength(1));
    });

    test('dashboard health probe uses the node', () async {
      await startNode();
      final api = DashboardApiClient.fromConnection(tailnet);
      addTearDown(api.close);
      final result = await api.checkHealth();
      expect(
        result.isHealthy,
        isTrue,
        reason: '${result.endpoint} ${result.statusCode}',
      );
      expect(
        socks.destinations,
        everyElement('$_tailnetHost:${gateway.server.port}'),
      );
    });

    test('memory screen client is built on the node transport', () {
      // Node not running: a client built on the node's transport fails
      // closed; one built on the system network would not.
      expect(() => MemoryRepository.fromConnection(tailnet), throwsStateError);
    });

    test('a stopped node fails closed without touching the network', () async {
      final report = await runConnectionCheck(tailnet);
      final server = report.results[CheckStage.server]!;
      expect(server.outcome, CheckOutcome.failed);
      expect(server.detail, AppLocalizationsEn().ng_misc_tailnet_not_running);
      expect(gateway.restCalls, isEmpty);
      expect(gateway.upgrades, isEmpty);
      expect(socks.destinations, isEmpty);

      final ng = NextGenGateway(
        tailnet,
        dashboard: DashboardClient(
          host: _tailnetHost,
          port: gateway.server.port,
          deploymentToken: _token,
        ),
        desktopLocalTokenWs: false,
      );
      addTearDown(ng.dispose);
      final audio = GatewayAudioTransport.fromNextGen(
        ng,
        desktopLocalTokenWs: false,
      );
      addTearDown(audio.dispose);
      expect(audio.debugTlsClientFactory.tailnetDialer, isNull);
    });
  });

  group('ordinary connection', () {
    test('check and live socket stay on the direct network', () async {
      await startNode();
      final report = await runConnectionCheck(direct);
      expect(report.allPassed, isTrue, reason: '${report.failedStage}');
      final ng = NextGenGateway(direct, desktopLocalTokenWs: false);
      addTearDown(ng.dispose);
      final connected = Completer<void>();
      ng.addListener(() {
        if (ng.state.phase == NgConnectionPhase.connected &&
            !connected.isCompleted) {
          connected.complete();
        }
      });
      ng.start();
      await connected.future.timeout(const Duration(seconds: 10));
      final audio = GatewayAudioTransport.fromNextGen(
        ng,
        desktopLocalTokenWs: false,
      );
      addTearDown(audio.dispose);
      expect(audio.debugTlsClientFactory.tailnetDialer, isNull);
      expect(gateway.upgrades.length, greaterThanOrEqualTo(2));
      expect(socks.destinations, isEmpty);
    });
  });
}
