// Folded reconnect handshake (`client.hello`) and capability discovery
// (`runtime.describe`, `gateway.capabilities`).
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/tui_gateway/contracts/events.py:53-74` (`GatewayReadyPayload`)
// - `hermes-agent/tui_gateway/contracts/canonical_hello.py:27-88`
//   (`ClientHelloParams`, `SessionReplaySnapshot`, `SessionResumedResult`)
// - `hermes-agent/tui_gateway/contracts/canonical.py:405-425` &
//   `hermes-agent/gateway/session_controls.py:629-644` (`runtime.describe`)
// - `hermes-agent/tui_gateway/contracts/liveness.py:26-37,90-139`
//   (`gateway.capabilities`, `client.capabilities`)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/canonical_wire.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_handshake.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Strict loopback gateway asserting exact Hermes v1.0.0 wire contracts for
/// `client.hello`, `runtime.describe`, `gateway.capabilities` and
/// `client.capabilities`.
class _HandshakeTestGateway {
  _HandshakeTestGateway._(this._server, this.readyPayload, this.onRequest);

  final HttpServer _server;
  final Map<String, dynamic> readyPayload;
  final FutureOr<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
    int connectionIndex,
  )
  onRequest;

  final List<({int connection, String method, Map<String, dynamic> params})>
  frames = [];
  final List<WebSocket> sockets = [];
  int connectionCount = 0;

  String get baseUrl => 'http://127.0.0.1:${_server.port}';
  int get port => _server.port;

  static Future<_HandshakeTestGateway> start({
    required Map<String, dynamic> readyPayload,
    required FutureOr<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
      int connectionIndex,
    )
    onRequest,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gw = _HandshakeTestGateway._(server, readyPayload, onRequest);
    server.listen(gw._serve);
    return gw;
  }

  Future<void> _serve(HttpRequest request) async {
    if (request.uri.path == '/api/ws' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      final ws = await WebSocketTransformer.upgrade(request);
      final idx = ++connectionCount;
      sockets.add(ws);
      ws.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': {'type': 'gateway.ready', 'payload': readyPayload},
        }),
      );
      ws.listen((raw) async {
        final decoded = jsonDecode(raw as String) as Map<String, dynamic>;
        final id = decoded['id'];
        final method = decoded['method'];
        if (method is! String) return;
        final params = decoded['params'] is Map
            ? Map<String, dynamic>.from(decoded['params'] as Map)
            : <String, dynamic>{};
        frames.add((connection: idx, method: method, params: params));
        final reply = await onRequest(method, params, idx);
        if (ws.readyState != WebSocket.open) return;
        ws.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': id,
            if (reply.containsKey('error'))
              'error': reply['error']
            else
              'result': reply['result'] ?? reply,
          }),
        );
      });
      return;
    }
    if (request.uri.path.endsWith('/messages')) {
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'messages': const <Object>[]}));
      await request.response.close();
      return;
    }
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  SavedConnection connection({String? profile}) => SavedConnection(
    id: 'hs-test',
    label: 'Handshake test',
    host: '127.0.0.1',
    port: port,
    dashboardPortOverride: port,
    apiKey: 'k',
    desktopGatewayUrl: baseUrl,
    singleLogin: true,
    signInMethod: 'token',
    deploymentToken: 'tok',
    gatewayProfile: profile,
  );

  Future<void> dropLatestSocket() async {
    if (sockets.isNotEmpty) {
      await sockets.last.close(4000, 'test drop');
    }
  }

  Future<void> close() async {
    for (final ws in List.of(sockets)) {
      try {
        await ws.close();
      } catch (_) {}
    }
    await _server.close(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpOverrides? previousHttp;

  setUp(() {
    previousHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });

  tearDown(() {
    HermesSignInVault.resetForTesting();
    HttpOverrides.global = previousHttp;
  });

  group('Wire contracts & CanonicalWire guard', () {
    test('ClientHelloRequest builds closed ClientHelloParams capped at 256', () {
      final cursors = [
        for (var i = 0; i < 260; i++)
          HelloReplayCursor(
            sessionId: 's-$i',
            lastSeen: i,
            epoch: 'ep-$i',
            profile: i.isEven ? 'work' : 'default',
          ),
      ];
      final params = ClientHelloRequest(
        serverRequests: true,
        replayEpoch: 'proc-1',
        cursors: cursors,
      ).toParams();

      expect(params.keys.toSet(), {
        'capabilities',
        'watermarks',
        'replay_epoch',
        'session_epochs',
        'session_profiles',
      });
      expect(params.containsKey('profile'), isFalse);
      expect(params['capabilities'], {'server_requests': true});
      expect((params['watermarks'] as Map).length, kMaxHelloSessions);
      expect((params['session_epochs'] as Map).length, kMaxHelloSessions);
      // 'default' is omitted from session_profiles; named sibling profiles kept.
      final profiles = params['session_profiles'] as Map<String, String>;
      expect(profiles['s-0'], 'work');
      expect(profiles.containsKey('s-1'), isFalse);
    });

    test(
      'CanonicalWire strips accidental profile from client.hello, runtime.describe and gateway.capabilities',
      () {
        final wire = CanonicalWire(generationFor: (_) => 1);
        for (final method in const [
          'client.hello',
          'runtime.describe',
          'gateway.capabilities',
        ]) {
          final req = wire.prepare(method, {'profile': 'work'});
          expect(req.method, method);
          expect(req.params.containsKey('profile'), isFalse);
        }
      },
    );
  });

  group('WsClient folded client.hello handshake', () {
    test(
      'sends client.hello as first frame on resumed_handshake: true, adopts capabilities, skin_etag and re-delivers open_requests before onHelloResult',
      () async {
        final order = <String>[];
        final gw = await _HandshakeTestGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'change_events': true,
            'replay_epoch': 'proc-epoch-1',
            'skin_etag': 'etag-ready',
          },
          onRequest: (method, params, _) {
            if (method == 'client.hello') {
              // Closed contract: never carries `profile`.
              expect(params.containsKey('profile'), isFalse);
              expect(params['capabilities'], {'server_requests': true});
              expect(params['watermarks'], {'s1': 7});
              expect(params['session_epochs'], {'s1': 'ep-s1'});
              expect(params['session_profiles'], {'s1': 'work'});
              return {
                'capabilities_result': {
                  'server_requests': ['clarify', 'approval', 'sudo', 'secret'],
                  'declines_not_shown': true,
                  'canonical_clarify_batch': true,
                  'client_activity': true,
                  'project_sessions_paging': true,
                  'device_bridge': false,
                },
                'skin_etag': 'etag-hello',
                'per_session_replay': [
                  {
                    'session_id': 's1',
                    'events': const <Object>[],
                    'latest_seq': 7,
                    'last_sequence': 7,
                    'epoch': 'ep-s1',
                    'replay_epoch': 'ep-s1',
                    'truncated': false,
                    'snapshot_required': false,
                    'count': 0,
                    'open_requests': null,
                    'error': null,
                  },
                ],
                'open_requests': [
                  {
                    'id': 'srq-1',
                    'method': 'approval',
                    'params': {'session_id': 's1', 'command': 'ls'},
                  },
                ],
              };
            }
            fail('unexpected method: $method');
          },
        );
        addTearDown(gw.close);

        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          profile: 'work',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(client.close);

        client.onServerRequest = (req) {
          order.add('open_request:${req.id}:${req.replayed}');
          return true;
        };
        client.buildHelloRequest = () => const ClientHelloRequest(
          serverRequests: true,
          replayEpoch: 'proc-epoch-0',
          cursors: [
            HelloReplayCursor(
              sessionId: 's1',
              lastSeen: 7,
              epoch: 'ep-s1',
              profile: 'work',
            ),
          ],
        );
        SessionResumedHandshake? received;
        client.onHelloResult = (handshake) {
          order.add('hello_result');
          received = handshake;
        };

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;

        expect(gw.frames.map((f) => f.method), ['client.hello']);
        expect(client.resumedHandshake, isTrue);
        expect(client.changeEventsAvailable, isTrue);
        expect(client.skinEtag, 'etag-hello');
        expect(client.acceptsWindowActivity, isTrue);
        expect(client.supportsClarifyBatch, isTrue);
        expect(client.supportsProjectSessionsPaging, isTrue);
        expect(client.clientCapabilities?.declinesNotShown, isTrue);
        expect(received?.perSessionReplay.single.sessionId, 's1');
        // open_requests must be re-delivered BEFORE onHelloResult.
        expect(order, ['open_request:srq-1:true', 'hello_result']);
      },
    );

    test(
      'falls back to client.capabilities on the same socket when client.hello answers -32601 (never redials)',
      () async {
        final gw = await _HandshakeTestGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'proc-1',
          },
          onRequest: (method, params, _) {
            if (method == 'client.hello') {
              return {
                'error': {
                  'code': -32601,
                  'message': 'unknown method: client.hello',
                },
              };
            }
            if (method == 'client.capabilities') {
              expect(params, {'server_requests': true});
              return {
                'server_requests': ['approval', 'clarify'],
                'client_activity': true,
              };
            }
            fail('unexpected method: $method');
          },
        );
        addTearDown(gw.close);

        var unsupportedCalled = false;
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          profile: 'work',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(client.close);
        client.onServerRequest = (_) => true;
        client.onHelloUnsupported = () => unsupportedCalled = true;

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;

        expect(gw.connectionCount, 1); // never redialed
        expect(gw.frames.map((f) => f.method), [
          'client.hello',
          'client.capabilities',
        ]);
        expect(unsupportedCalled, isTrue);
        expect(client.acceptsWindowActivity, isTrue);
      },
    );

    test(
      'older gateway without resumed_handshake keeps today handshake byte for byte and hides new capabilities cleanly on -32601',
      () async {
        final gw = await _HandshakeTestGateway.start(
          readyPayload: const {
            'change_events': false,
            'replay_epoch': 'legacy-1',
          },
          onRequest: (method, params, _) {
            if (method == 'client.capabilities') {
              return {
                'server_requests': ['approval'],
                'client_activity': false,
              };
            }
            return {
              'error': {'code': -32601, 'message': 'unknown method: $method'},
            };
          },
        );
        addTearDown(gw.close);

        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          profile: 'work',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(client.close);
        client.onServerRequest = (_) => true;

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;

        // Only client.capabilities was sent on connect, with exact legacy params.
        expect(gw.frames.map((f) => f.method), ['client.capabilities']);
        expect(gw.frames.single.params, {'server_requests': true});
        expect(client.resumedHandshake, isFalse);

        // Probing runtime.describe and gateway.capabilities on older gateway
        // returns null cleanly with no throw and caches unsupported.
        expect(await client.describeRuntime(), isNull);
        expect(await client.describeRuntime(), isNull); // cached unsupported
        expect(await client.fetchGatewayCapabilities(), isNull);
        expect(
          await client.fetchGatewayCapabilities(),
          isNull,
        ); // cached unsupported
        expect(
          gw.frames.where((f) => f.method == 'runtime.describe').length,
          1,
        );
        expect(
          gw.frames.where((f) => f.method == 'gateway.capabilities').length,
          1,
        );
        expect(client.supportsPluginRpc, isFalse);
        expect(client.supportsSessionListCursor, isFalse);
        expect(client.perSessionExclusiveSubmit, isFalse);
      },
    );

    test(
      'reads runtime.describe and gateway.capabilities and exposes canonical feature gates',
      () async {
        final gw = await _HandshakeTestGateway.start(
          readyPayload: const {
            'session_authority': true,
            'replay_epoch': 'ep-1',
          },
          onRequest: (method, params, _) {
            if (method == 'client.capabilities') {
              return {
                'server_requests': const ['approval'],
                'client_activity': false,
              };
            }
            if (method == 'runtime.describe') {
              // Must carry NO params (no profile).
              expect(params, isEmpty);
              return {
                'instance_id': 'inst-42',
                'profile_id': '/home/hermes/.hermes',
                'authority_epoch': 3,
                'capabilities': [
                  'durable-admission-v1',
                  'event-replay-v1',
                  'clarify-batch-v1',
                  'plugin-rpc-v1',
                  'session-list-cursor-v1',
                  'client-activity-v1',
                ],
                'session_create': {
                  'sources': ['cli', 'gui', 'tui'],
                  'parameters': ['cwd', 'model', 'source', 'title'],
                },
                'skin': {'name': 'default'},
              };
            }
            if (method == 'gateway.capabilities') {
              expect(params, isEmpty);
              return {
                'per_session_exclusive_submit': true,
                'resumed_handshake': true,
              };
            }
            fail('unexpected method: $method');
          },
        );
        addTearDown(gw.close);

        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          profile: 'work',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(client.close);
        client.onServerRequest = (_) => true;

        await client.connect();
        await client.waitForGatewayReady();

        final desc = await client.describeRuntime();
        final caps = await client.fetchGatewayCapabilities();

        expect(desc?.instanceId, 'inst-42');
        expect(desc?.authorityEpoch, 3);
        expect(desc?.sessionCreateSources, contains('gui'));
        expect(client.supportsPluginRpc, isTrue);
        expect(client.supportsSessionListCursor, isTrue);
        expect(client.supportsClientActivity, isTrue);
        expect(client.supportsClarifyBatch, isTrue);
        expect(caps?.perSessionExclusiveSubmit, isTrue);
        expect(caps?.resumedHandshake, isTrue);
        expect(client.perSessionExclusiveSubmit, isTrue);
      },
    );
  });

  group('NextGenGateway folded reconnect end to end', () {
    test(
      'replays tracked chat via client.hello on reconnect with zero session.events.since RPCs and fetches runtime.describe + gateway.capabilities',
      () async {
        final gw = await _HandshakeTestGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'change_events': true,
            'replay_epoch': 'proc-1',
            'skin_etag': 'skin-v1',
          },
          onRequest: (method, params, connIdx) {
            if (method == 'client.hello') {
              final watermarks = params['watermarks'] as Map;
              return {
                'capabilities_result': {
                  'server_requests': ['approval', 'clarify'],
                  'client_activity': true,
                },
                'skin_etag': 'skin-v1',
                'per_session_replay': [
                  if (watermarks.containsKey('stored-1'))
                    {
                      'session_id': 'stored-1',
                      'events': [
                        {
                          'type': 'message.start',
                          'session_id': 'stored-1',
                          'seq': 2,
                          'replay_epoch': 'se-1',
                          'execution_generation': 1,
                          'payload': const <String, Object>{},
                        },
                        {
                          'type': 'message.complete',
                          'session_id': 'stored-1',
                          'seq': 3,
                          'replay_epoch': 'se-1',
                          'execution_generation': 1,
                          'payload': {
                            'text': 'Folded reply',
                            'status': 'complete',
                          },
                        },
                      ],
                      'latest_seq': 3,
                      'last_sequence': 3,
                      'epoch': 'se-1',
                      'replay_epoch': 'se-1',
                      'truncated': false,
                      'snapshot_required': false,
                      'count': 2,
                      'open_requests': null,
                      'error': null,
                    },
                ],
                'open_requests': const <Object>[],
              };
            }
            if (method == 'runtime.describe') {
              return {
                'instance_id': 'inst-1',
                'profile_id': 'work',
                'authority_epoch': 1,
                'capabilities': ['plugin-rpc-v1', 'session-list-cursor-v1'],
                'session_create': {
                  'sources': ['gui'],
                  'parameters': ['source'],
                },
              };
            }
            if (method == 'gateway.capabilities') {
              return {
                'per_session_exclusive_submit': true,
                'resumed_handshake': true,
              };
            }
            if (method == 'session.resume') {
              return {
                'session_id': 'stored-1',
                'stored_session_id': 'stored-1',
                'running': false,
                'revision': 1,
                'execution_generation': 1,
                'replay_epoch': 'se-1',
                'last_sequence': 1,
                'open_requests': const <Object>[],
                'prompts': const <Object>[],
                'info': {'model': 'gpt-test'},
              };
            }
            return const <String, dynamic>{};
          },
        );
        addTearDown(gw.close);

        final ng = NextGenGateway(gw.connection(profile: 'work'));
        addTearDown(ng.dispose);
        ng.start();
        await ng.connected();

        final chat = NgChatController(ng, sessionId: 'stored-1');
        addTearDown(chat.dispose);
        await chat.open();

        // Wait for initial describe + capabilities to settle.
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(ng.supportsPluginRpc, isTrue);
        expect(ng.supportsSessionListCursor, isTrue);
        expect(ng.perSessionExclusiveSubmit, isTrue);
        expect(chat.helloReplayCursor?.sessionId, 'stored-1');
        expect(chat.helloReplayCursor?.lastSeen, 1);

        // Drop the socket and wait for automatic reconnect + folded replay.
        final reconnected = ng.reconnected.first;
        await gw.dropLatestSocket();
        ng.retry();
        await reconnected.timeout(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 100));

        // Second connection sent client.hello with our watermark and ZERO
        // session.events.since calls!
        final conn2Hellos = gw.frames
            .where((f) => f.connection == 2 && f.method == 'client.hello')
            .toList();
        expect(conn2Hellos, hasLength(1));
        expect(conn2Hellos.single.params['watermarks'], {'stored-1': 1});
        expect(conn2Hellos.single.params['session_epochs'], {
          'stored-1': 'se-1',
        });
        expect(conn2Hellos.single.params['session_profiles'], {
          'stored-1': 'work',
        });
        expect(
          gw.frames.where((f) => f.method == 'session.events.since'),
          isEmpty,
        );
        // The folded reply landed in the chat transcript.
        expect(
          chat.items.whereType<NgAssistantItem>().any(
            (item) => item.text.contains('Folded reply'),
          ),
          isTrue,
        );
      },
    );
  });
}
