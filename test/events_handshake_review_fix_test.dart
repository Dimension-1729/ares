// Regression tests for the `h1/events-handshake-fix` review pass:
// 1. Optional live-event seam (no `on UnimplementedError` swallowing in screens)
// 2. Socket & handshake audit fixes:
//    - timed-out / refused `client.hello` declares `client.capabilities` before
//      settling (and before `NextGenGateway` exposes `_ws` or enters connected)
//    - requests are not sent before `client.hello` completes on a
//      `resumed_handshake: true` socket
//    - legacy (`!resumed_handshake`) socket with `buildHelloRequest` still
//      advertises `client.capabilities` when a handler registers later
//    - `open_requests` entries delivered by `client.hello` are never delivered
//      twice by a follow-up replay or `session.resume` on the same socket
//    - folded replay window with changed session epoch is rejected and drops
//      the stale cursor instead of applying events across an epoch boundary
//    - `WsClient.close()` cancels its underlying WebSocket stream subscription
//    - `NextGenGateway._foldedReplays` stays bounded to `kMaxHelloSessions`
// 3. Debounced refreshers across screens:
//    - covered routes do not fetch on live events; popping resumes refreshes
//    - `dispose()` cancels subscriptions and prevents post-dispose fetch/`setState`
//    - replacing `widget.events` cancels the old subscription (`SkillsScreen`,
//      `CapabilityAdminScreen`)
//    - disposing `ScheduleDeskScreen` while `pane.bind` is in flight does not
//      leak a live event watcher
//    - nested `Navigator` covering `_ProjectsBrowser` suppresses overview fetches
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/core/screens/cron_screen.dart';
import 'package:hermes_android/core/screens/profile_admin_panel.dart';
import 'package:hermes_android/core/screens/schedule_desk_screen.dart';
import 'package:hermes_android/core/screens/skills_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_handshake.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/projects_page.dart';
import 'package:hermes_android/nextgen/ui/scheduled_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _BareWsFake extends Fake implements WsClient {
  _BareWsFake(this.baseUrl);

  @override
  final String baseUrl;

  @override
  int get socketEpoch => 1;

  @override
  bool get isConnected => true;

  @override
  Future<Map<String, dynamic>> waitForGatewayReady({
    Duration timeout = const Duration(seconds: 15),
  }) async => const {};
}

class _BareAdminFake extends Fake implements RemoteProfileAdmin {
  @override
  String get name => 'work';
}

class _CancellableSink extends Fake implements WebSocketSink {
  final List<dynamic> sent = [];
  bool closed = false;

  @override
  void add(dynamic data) => sent.add(data);

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    closed = true;
  }
}

class _TrackingWebSocketChannel extends Fake implements WebSocketChannel {
  _TrackingWebSocketChannel(this._controller);

  final StreamController<dynamic> _controller;
  final _CancellableSink _sink = _CancellableSink();

  @override
  Stream<dynamic> get stream => _controller.stream;

  @override
  WebSocketSink get sink => _sink;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  int? get closeCode => _sink.closed ? 1000 : null;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;
}

class _ReviewGateway {
  _ReviewGateway._(this._server, this.readyPayload, this.onRequest);

  final HttpServer _server;
  final Map<String, dynamic> readyPayload;
  final FutureOr<Map<String, dynamic>?> Function(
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

  static Future<_ReviewGateway> start({
    required Map<String, dynamic> readyPayload,
    required FutureOr<Map<String, dynamic>?> Function(
      String method,
      Map<String, dynamic> params,
      int connectionIndex,
    )
    onRequest,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gw = _ReviewGateway._(server, readyPayload, onRequest);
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
        // Null reply simulates a stalled/unanswered RPC (timeout test).
        if (reply == null || ws.readyState != WebSocket.open) return;
        try {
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
        } catch (_) {
          // Socket may close concurrently during test teardown.
        }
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
    id: 'rev-fix',
    label: 'Review fix test',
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

  void emit(String type, Map<String, dynamic> payload) {
    if (sockets.isEmpty) return;
    final ws = sockets.last;
    if (ws.readyState != WebSocket.open) return;
    ws.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'method': 'event',
        'params': {'type': type, 'payload': payload},
      }),
    );
  }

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

class _FakeNextGenGateway extends NextGenGateway {
  _FakeNextGenGateway(super.connection, {super.dashboard, this.onCall}) {
    readyFrame = const {
      'params': {
        'type': 'gateway.ready',
        'payload': {'session_authority': true, 'change_events': true},
      },
    };
  }

  final Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )?
  onCall;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => WsClient('http://127.0.0.1:8765');

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => onCall != null ? onCall!(method, params) : const {};
}

SavedConnection _localConn({String id = 'fix-local'}) => SavedConnection(
  id: id,
  label: 'Local',
  host: '127.0.0.1',
  port: 8765,
  dashboardPortOverride: 8765,
  apiKey: 'test-key',
  desktopGatewayUrl: 'http://127.0.0.1:8765',
  singleLogin: true,
  signInMethod: 'token',
  deploymentToken: 'tok',
);

Widget _wrapScope({
  required NextGenGateway gateway,
  required ConnectionManager connManager,
  required Widget child,
}) => NgScope(
  connManager: connManager,
  gateway: gateway,
  connections: [gateway.connection],
  switchTo: (_) async {},
  addGateway: () async {},
  signOut: (_) async {},
  reload: () async {},
  signInAgain: () async {},
  child: child,
);

Future<void> _waitFor(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for condition');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpOverrides? previousHttp;

  setUp(() {
    previousHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.wheelModelPickerKey: false,
    });
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  tearDown(() {
    WsClient.debugDial = null;
    HermesSignInVault.resetForTesting();
    HttpOverrides.global = previousHttp;
  });

  group('Item 1: optional live-event seam (no UnimplementedError catches)', () {
    test(
      'returns null without throwing on bare fakes and closed WsClient, and serves live events on an open WsClient',
      () async {
        // 1. Bare WsClient fake lacking watchEvents -> null, never throws.
        final fakeSocket = _BareWsFake('http://127.0.0.1:9');
        expect(fakeSocket.liveEventWatcher, isNull);

        // 2. Bare RemoteProfileAdmin fake lacking watchEvents -> null, never throws.
        final fakeAdmin = _BareAdminFake();
        expect(fakeAdmin.liveEventWatcher, isNull);

        // 3. WorkspaceTarget backed by a bare WsClient fake -> null, never throws.
        final dashboard = DashboardClient(
          host: '127.0.0.1',
          port: 9,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final owner = RemoteWorkspaceOwner(
          connectionId: 'seam-fake',
          expectedBaseUrl: dashboard.baseUrl,
          profile: null,
          dashboard: dashboard,
          connect: () async => fakeSocket,
          ownsSocket: (ws) => identical(ws, fakeSocket),
        );
        addTearDown(() async {
          await owner.close();
          dashboard.close();
        });
        final pane = owner.pane();
        final target = await pane.bind(owner.route());
        expect(target.liveEventWatcher, isNull);
        pane.close();

        // 4. Real open WsClient -> non-null watcher; once closed -> null.
        final gw = await _ReviewGateway.start(
          readyPayload: const {'change_events': true},
          onRequest: (_, _, _) => const <String, dynamic>{},
        );
        final realWs = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(() async {
          realWs.close();
          await gw.close();
        });
        await realWs.connect();
        await realWs.waitForGatewayReady();
        expect(realWs.liveEventWatcher, isNotNull);

        final received = <String>[];
        final unwatch = realWs.liveEventWatcher!.call((event) {
          received.add(event.type);
        });
        gw.emit('cron.changed', const {});
        await _waitFor(() => received.contains('cron.changed'));
        unwatch();

        realWs.close();
        expect(realWs.liveEventWatcher, isNull);
      },
    );

    testWidgets(
      'ProfileAdminPanel mounts cleanly with a bare RemoteProfileAdmin fake',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ProfileAdminPanel(
                admin: _BareAdminFake(),
                label: 'Test',
                connection: _localConn(id: 'admin-fake'),
                nextGen: true,
                onRosterChanged: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Item 2: socket and folded handshake audit fixes', () {
    test(
      'timed-out client.hello declares client.capabilities on the same socket before handshakeCompleted settles',
      () async {
        final order = <String>[];
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-timeout',
          },
          onRequest: (method, params, _) {
            order.add('server:$method');
            if (method == 'client.hello') {
              // Simulate a stalled client.hello (never answers).
              return null;
            }
            if (method == 'client.capabilities') {
              return const {
                'server_requests': ['approval', 'clarify'],
                'client_activity': true,
              };
            }
            return const <String, dynamic>{};
          },
        );
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
          helloTimeout: const Duration(milliseconds: 120),
        );
        addTearDown(() async {
          client.close();
          await gw.close();
        });
        client.onServerRequest = (_) => true;
        client.onHelloUnsupported = () => order.add('callback:unsupported');

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;

        // Same single connection, capabilities declared BEFORE unsupported callback.
        expect(gw.connectionCount, 1);
        expect(order, [
          'server:client.hello',
          'server:client.capabilities',
          'callback:unsupported',
        ]);
        expect(client.acceptsWindowActivity, isTrue);
        expect(client.clientCapabilities?.clientActivity, isTrue);
      },
    );

    test(
      'refused client.hello declares client.capabilities before onHelloUnsupported and handshakeCompleted',
      () async {
        final order = <String>[];
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-refuse',
          },
          onRequest: (method, params, _) {
            order.add('server:$method');
            if (method == 'client.hello') {
              return const {
                'error': {'code': -32601, 'message': 'Method not found'},
              };
            }
            if (method == 'client.capabilities') {
              return const {
                'server_requests': ['approval'],
                'client_activity': true,
              };
            }
            return const <String, dynamic>{};
          },
        );
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(() async {
          client.close();
          await gw.close();
        });
        client.onServerRequest = (_) => true;
        client.onHelloUnsupported = () => order.add('callback:unsupported');

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;

        expect(gw.connectionCount, 1);
        expect(order, [
          'server:client.hello',
          'server:client.capabilities',
          'callback:unsupported',
        ]);
        expect(client.acceptsWindowActivity, isTrue);
      },
    );

    test(
      'requests sent on a resumed_handshake socket wait for client.hello to complete before going on the wire',
      () async {
        final helloGate = Completer<void>();
        final wireMethods = <String>[];
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-order',
          },
          onRequest: (method, params, _) async {
            wireMethods.add(method);
            if (method == 'client.hello') {
              await helloGate.future;
              return const {
                'capabilities_result': {
                  'server_requests': ['approval'],
                  'client_activity': true,
                },
                'skin_etag': 's1',
                'per_session_replay': <Object>[],
                'open_requests': <Object>[],
              };
            }
            return const {'sessions': <Object>[], 'scope': 'live'};
          },
        );
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(() async {
          client.close();
          await gw.close();
        });
        client.onServerRequest = (_) => true;

        await client.connect();
        await client.waitForGatewayReady();

        // Fire a normal RPC immediately while client.hello is still pending.
        final listFuture = client.send('session.list', const {'scope': 'live'});
        await _waitFor(() => wireMethods.contains('client.hello'));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Nothing other than client.hello may have reached the wire yet.
        expect(wireMethods, ['client.hello']);

        helloGate.complete();
        await listFuture;
        expect(wireMethods, ['client.hello', 'session.list']);
      },
    );

    test(
      'NextGenGateway does not expose socket or complete connected() until client.hello (and fallback capabilities) finish',
      () async {
        final helloGate = Completer<void>();
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-ng-gate',
          },
          onRequest: (method, params, _) async {
            if (method == 'client.hello') {
              await helloGate.future;
              return const {
                'error': {'code': -32601, 'message': 'Method not found'},
              };
            }
            if (method == 'client.capabilities') {
              return const {
                'server_requests': ['approval'],
                'client_activity': true,
              };
            }
            return const <String, dynamic>{};
          },
        );
        final ng = NextGenGateway(gw.connection());
        addTearDown(() async {
          ng.dispose();
          await gw.close();
        });

        ng.start();
        final connectedFuture = ng.connected();
        await _waitFor(() => gw.frames.any((f) => f.method == 'client.hello'));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // While client.hello is pending, socket is not yet published.
        expect(ng.socket, isNull);
        expect(ng.state.isConnected, isFalse);

        helloGate.complete();
        await connectedFuture;
        expect(ng.state.isConnected, isTrue);
        // Fallback client.capabilities already ran before connected() resolved.
        expect(gw.frames.any((f) => f.method == 'client.capabilities'), isTrue);
        expect(ng.clientCapabilities?.clientActivity, isTrue);
      },
    );

    test(
      'non-resumed_handshake socket with buildHelloRequest still advertises capabilities when a handler registers later',
      () async {
        final gw = await _ReviewGateway.start(
          readyPayload: const {'session_authority': true},
          onRequest: (method, params, _) {
            if (method == 'client.capabilities') {
              return const {
                'server_requests': ['display.install.sudo'],
                'client_activity': true,
              };
            }
            return const <String, dynamic>{};
          },
        );
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(() async {
          client.close();
          await gw.close();
        });
        client.buildHelloRequest = () => const ClientHelloRequest();

        await client.connect();
        await client.waitForGatewayReady();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(gw.frames, isEmpty);

        // Registering a scoped handler later must now send client.capabilities.
        final unhandle = client.handleServerRequests(
          'display.install.sudo',
          (_) => true,
        );
        addTearDown(unhandle);
        await _waitFor(
          () => gw.frames.any((f) => f.method == 'client.capabilities'),
        );
        expect(
          gw.frames.where((f) => f.method == 'client.capabilities'),
          hasLength(1),
        );
      },
    );

    test(
      'open_requests entry delivered by client.hello is never delivered twice by follow-up replay or resume on the same socket, but redelivers after reconnect',
      () async {
        final openEntry = const {
          'id': 'srq-once-1',
          'method': 'approval',
          'params': {
            'session_id': 'rt-1',
            'request_id': 'srq-once-1',
            'command': 'ls',
          },
        };
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-dedup',
          },
          onRequest: (method, params, _) {
            if (method == 'client.hello') {
              return {
                'capabilities_result': const {
                  'server_requests': ['approval'],
                },
                'skin_etag': '',
                'per_session_replay': const <Object>[],
                'open_requests': [openEntry],
              };
            }
            return const <String, dynamic>{};
          },
        );
        final client = WsClient(
          gw.baseUrl,
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        addTearDown(() async {
          client.close();
          await gw.close();
        });

        final delivered = <String>[];
        client.onServerRequest = (req) {
          delivered.add(req.id);
          return true;
        };

        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;
        expect(delivered, ['srq-once-1']);

        // Follow-up replay / session.resume returning the same open_requests on
        // the SAME socket must NOT deliver srq-once-1 a second time.
        client.deliverOpenRequests([openEntry]);
        expect(delivered, ['srq-once-1']);

        // NextGenGateway.reconcileOpenRequests also skips already-open ids.
        final ng = _FakeNextGenGateway(_localConn());
        addTearDown(ng.dispose);
        final emitted = <String>[];
        final sub = ng.serverRequests.listen((r) => emitted.add(r.id));
        addTearDown(sub.cancel);
        ng.acceptServerRequest(
          GatewayServerRequest.forTesting(
            id: 'srq-once-1',
            method: 'approval',
            params: const {'session_id': 'rt-1', 'command': 'ls'},
          ),
        );
        ng.reconcileOpenRequests([openEntry], known: const {'srq-once-1'});
        await Future<void>.delayed(Duration.zero);
        expect(emitted, ['srq-once-1']);

        // After socket close & reconnect (new generation), srq-once-1 IS
        // delivered once again on the new socket.
        client.close();
        await client.connect();
        await client.waitForGatewayReady();
        await client.handshakeCompleted;
        expect(delivered, ['srq-once-1', 'srq-once-1']);
      },
    );

    test(
      'folded replay window for a session whose epoch changed is not applied, drops the stale cursor, and reconciles via session.resume',
      () async {
        // Also verify SessionReplaySnapshot.tryParse prefers non-empty epoch
        // when replay_epoch is empty string.
        final parsed = SessionReplaySnapshot.tryParse(const {
          'session_id': 'rt-1',
          'events': <Object>[],
          'latest_seq': 1,
          'replay_epoch': '',
          'epoch': 'ep-fallback',
          'truncated': false,
          'snapshot_required': false,
        });
        expect(parsed?.replayEpoch, 'ep-fallback');

        var resumeCalls = 0;
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'proc-1',
          },
          onRequest: (method, params, connIdx) {
            if (method == 'client.hello') {
              if (connIdx == 1) {
                return const {
                  'capabilities_result': {
                    'server_requests': ['approval'],
                  },
                  'skin_etag': '',
                  'per_session_replay': <Object>[],
                  'open_requests': <Object>[],
                };
              }
              // Reconnect: return a window whose epoch changed from ep-1 -> ep-2
              // carrying an event that MUST NOT be applied.
              return const {
                'capabilities_result': {
                  'server_requests': ['approval'],
                },
                'skin_etag': '',
                'per_session_replay': [
                  {
                    'session_id': 'rt-1',
                    'events': [
                      {
                        'type': 'message.delta',
                        'session_id': 'rt-1',
                        'replay_epoch': 'ep-2',
                        'seq': 6,
                        'payload': {'text': 'WRONG-EPOCH-TOKEN'},
                      },
                    ],
                    'latest_seq': 6,
                    'last_sequence': 6,
                    'epoch': 'ep-2',
                    'replay_epoch': 'ep-2',
                    'truncated': false,
                    'snapshot_required': false,
                    'count': 1,
                    'open_requests': null,
                  },
                ],
                'open_requests': <Object>[],
              };
            }
            if (method == 'session.resume') {
              resumeCalls++;
              return {
                'session_id': 'rt-1',
                'stored_session_id': 'stored-1',
                'messages': const <Object>[],
                'message_count': 0,
                'running': false,
                'authority_epoch': connIdx,
                'replay_epoch': connIdx == 1 ? 'ep-1' : 'ep-2',
                'last_sequence': connIdx == 1 ? 5 : 0,
                'subscription_id': 'sub-$connIdx',
                'revision': connIdx,
                'execution_generation': connIdx,
                'pending': const <Object>[],
                'prompts': const <Object>[],
                'info': const {'desktop_protocol': 'hermes-gateway-v1'},
              };
            }
            return const <String, dynamic>{};
          },
        );

        final ng = NextGenGateway(gw.connection());
        NgChatController? chat;
        addTearDown(() async {
          chat?.dispose();
          ng.dispose();
          await gw.close();
        });

        ng.start();
        await ng.connected();
        chat = NgChatController(ng, sessionId: 'stored-1');
        await chat.open();
        expect(resumeCalls, 1);
        expect(chat.helloReplayCursor?.epoch, 'ep-1');
        expect(chat.helloReplayCursor?.lastSeen, 5);

        // Drop and reconnect -> folded replay carries ep-2 (epoch changed!).
        final reconnected = ng.reconnected.first;
        await gw.dropLatestSocket();
        await reconnected;
        // Receipt arrival at the fixture is earlier than applying its response.
        await _waitFor(
          () => resumeCalls >= 2 && chat!.helloReplayCursor?.epoch == 'ep-2',
        );

        // Wrong-epoch delta was NOT applied; session reconciled onto ep-2.
        expect(
          chat.items.whereType<NgAssistantItem>().any(
            (m) => m.text.contains('WRONG-EPOCH-TOKEN'),
          ),
          isFalse,
        );
        expect(chat.helloReplayCursor?.epoch, 'ep-2');
      },
    );

    test(
      'WsClient.close() cancels its WebSocket stream subscription',
      () async {
        var cancelled = false;
        final controller = StreamController<dynamic>(
          onCancel: () {
            cancelled = true;
          },
        );
        addTearDown(controller.close);
        WsClient.debugDial = (_) => _TrackingWebSocketChannel(controller);

        final client = WsClient(
          'http://127.0.0.1:9999',
          heartbeatInterval: Duration.zero,
        );
        await client.connect();
        expect(cancelled, isFalse);

        client.close();
        await Future<void>.delayed(Duration.zero);
        expect(cancelled, isTrue);
      },
    );

    test(
      'NextGenGateway caps _foldedReplays at kMaxHelloSessions and clears on session.reclaimed / stop',
      () async {
        final gw = await _ReviewGateway.start(
          readyPayload: const {
            'session_authority': true,
            'resumed_handshake': true,
            'replay_epoch': 'ep-cap',
          },
          onRequest: (method, params, _) {
            if (method == 'client.hello') {
              return {
                'capabilities_result': const {
                  'server_requests': ['approval'],
                },
                'skin_etag': '',
                'per_session_replay': [
                  for (var i = 0; i < kMaxHelloSessions + 40; i++)
                    {
                      'session_id': 'rt-$i',
                      'events': const <Object>[],
                      'latest_seq': 1,
                      'last_sequence': 1,
                      'epoch': 'ep-$i',
                      'replay_epoch': 'ep-$i',
                      'truncated': false,
                      'snapshot_required': false,
                    },
                ],
                'open_requests': const <Object>[],
              };
            }
            return const <String, dynamic>{};
          },
        );
        final ng = NextGenGateway(gw.connection());
        addTearDown(() async {
          ng.dispose();
          await gw.close();
        });

        ng.start();
        await ng.connected();
        expect(ng.foldedReplayCount, kMaxHelloSessions);

        // session.reclaimed evicts that session's unconsumed folded replay.
        ng.debugEmit(
          StreamEvent(
            type: 'session.reclaimed',
            data: const {
              'session_id': 'rt-0',
              'stored_session_id': 'stored-0',
              'reason': 'idle_timeout',
            },
          ),
        );
        expect(ng.foldedReplayCount, kMaxHelloSessions - 1);

        // stop() clears all unconsumed folded replays.
        ng.stop();
        expect(ng.foldedReplayCount, 0);
      },
    );
  });

  group('Item 3: debounced refreshers lifecycle & route visibility', () {
    testWidgets(
      'NgScheduledPage does not fetch while covered by another route and resumes after pop',
      (tester) async {
        var reads = 0;
        final conn = _localConn(id: 'sched-cover');
        final mockHttp = MockClient((req) async {
          if (req.url.path == '/api/cron/jobs') {
            reads++;
            return http.Response(
              jsonEncode([
                {
                  'id': 'j-$reads',
                  'name': 'Job $reads',
                  'enabled': true,
                  'schedule_display': 'Daily',
                },
              ]),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });
        final dashboard = DashboardClient.fromConnection(
          conn,
          httpClient: mockHttp,
        );
        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final gw = _FakeNextGenGateway(conn, dashboard: dashboard);
        addTearDown(gw.dispose);

        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _wrapScope(
              gateway: gw,
              connManager: connManager,
              child: NgScheduledPage(onOpenSession: (_) {}),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(reads, 1);

        // Push a covering route on top of NgScheduledPage.
        navKey.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Covering route')),
          ),
        );
        await tester.pumpAndSettle();

        // Emit cron.changed while covered -> MUST NOT fetch.
        gw.debugEmit(StreamEvent(type: 'cron.changed', data: const {}));
        await tester.pump(const Duration(milliseconds: 450));
        expect(reads, 1);

        // Pop the covering route -> live refresh works again.
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        gw.debugEmit(StreamEvent(type: 'cron.changed', data: const {}));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 50));
        expect(reads, 2);
        expect(find.text('Job 2'), findsOneWidget);
      },
    );

    testWidgets(
      'CronScreen cancels subscription on dispose and ignores events while covered',
      (tester) async {
        var reads = 0;
        final events = StreamController<StreamEvent>.broadcast();
        addTearDown(events.close);
        final mockHttp = MockClient((req) async {
          if (req.url.path == '/api/cron/jobs') {
            reads++;
            return http.Response(
              jsonEncode(const <Object>[]),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });

        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CronScreen(
              connection: _localConn(id: 'cron-dis'),
              testDashboardHttpClient: mockHttp,
              events: events.stream,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(reads, 1);
        expect(events.hasListener, isTrue);

        // Cover CronScreen with another route -> no fetch on cron.changed.
        navKey.currentState!.push<void>(
          MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Top'))),
        );
        await tester.pumpAndSettle();
        events.add(StreamEvent(type: 'cron.changed', data: const {}));
        await tester.pump(const Duration(milliseconds: 450));
        expect(reads, 1);

        // Return, emit cron.changed, then dispose BEFORE debounce fires.
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        events.add(StreamEvent(type: 'cron.changed', data: const {}));
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pump(const Duration(milliseconds: 450));

        expect(events.hasListener, isFalse);
        expect(reads, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SkillsScreen and CapabilityAdminScreen cancel old subscription when widget.events changes or on dispose',
      (tester) async {
        final eventsA = StreamController<StreamEvent>.broadcast();
        final eventsB = StreamController<StreamEvent>.broadcast();
        addTearDown(() async {
          await eventsA.close();
          await eventsB.close();
        });

        var skillReads = 0;
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills' || path == '/api/skills') {
              skillReads++;
              return const CapabilityResponse(200, '{"skills":[]}');
            }
            return const CapabilityResponse(200, '{}');
          },
          rpc: (_, _) async => const <String, dynamic>{},
        );

        // 1. CapabilityAdminScreen (_SkillsTab) swaps events stream.
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CapabilityAdminScreen(admin: admin, events: eventsA.stream),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(skillReads, 1);
        expect(eventsA.hasListener, isTrue);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CapabilityAdminScreen(admin: admin, events: eventsB.stream),
          ),
        );
        await tester.pump();
        expect(eventsA.hasListener, isFalse);
        expect(eventsB.hasListener, isTrue);

        eventsB.add(StreamEvent(type: 'skills.changed', data: const {}));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 50));
        expect(skillReads, 2);

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pump();
        expect(eventsB.hasListener, isFalse);

        // 2. SkillsScreen swaps events stream and cancels on dispose.
        final conn = _localConn(id: 'skills-swap');
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SkillsScreen(connection: conn, events: eventsA.stream),
          ),
        );
        await tester.pump();
        expect(eventsA.hasListener, isTrue);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SkillsScreen(connection: conn, events: eventsB.stream),
          ),
        );
        await tester.pump();
        expect(eventsA.hasListener, isFalse);
        expect(eventsB.hasListener, isTrue);

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pump();
        expect(eventsB.hasListener, isFalse);
      },
    );

    testWidgets(
      'ScheduleDeskScreen disposed while pane.bind is pending does not leak a live event watcher',
      (tester) async {
        final wsStream = StreamController<dynamic>.broadcast();
        addTearDown(wsStream.close);
        WsClient.debugDial = (_) => _TrackingWebSocketChannel(wsStream);

        final realWs = WsClient(
          'http://127.0.0.1:8765',
          token: 'tok',
          heartbeatInterval: Duration.zero,
        );
        await realWs.connect();
        wsStream.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'method': 'event',
            'params': {
              'type': 'gateway.ready',
              'payload': {'change_events': true},
            },
          }),
        );
        await realWs.waitForGatewayReady();

        var scheduleHttpReads = 0;
        final connectGate = Completer<WsClient>();
        final dashboard = DashboardClient(
          host: '127.0.0.1',
          port: 8765,
          httpClient: MockClient((_) async {
            scheduleHttpReads++;
            return http.Response('[]', 200);
          }),
        );
        final owner = RemoteWorkspaceOwner(
          connectionId: 'sched-race',
          expectedBaseUrl: dashboard.baseUrl,
          profile: null,
          dashboard: dashboard,
          connect: () => connectGate.future,
          ownsSocket: (ws) => identical(ws, realWs),
        );
        addTearDown(() async {
          await owner.close();
          dashboard.close();
          realWs.close();
        });

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ScheduleDeskScreen(
              owner: owner,
              route: owner.route(),
              connection: _localConn(id: 'sched-race'),
            ),
          ),
        );
        await tester.pump();

        // Dispose ScheduleDeskScreen BEFORE pane.bind resolves.
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pump();

        // Complete connect after dispose -> must NOT attach a leaked watcher or
        // trigger a refresh or setState.
        connectGate.complete(realWs);
        await tester.pump(const Duration(milliseconds: 50));

        wsStream.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'method': 'event',
            'params': {'type': 'cron.changed', 'payload': const {}},
          }),
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(scheduleHttpReads, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NgProjectsPage does not refresh overview when covered by a nested ProjectDetailScreen route',
      (tester) async {
        var projectReads = 0;
        final conn = _localConn(id: 'proj-nested');
        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final mockHttp = MockClient((_) async => http.Response('{}', 200));
        final dashboard = DashboardClient.fromConnection(
          conn,
          httpClient: mockHttp,
        );
        final gw = _FakeNextGenGateway(
          conn,
          dashboard: dashboard,
          onCall: (method, _) async {
            if (method == 'projects.list') {
              projectReads++;
              return const {
                'projects': [
                  {
                    'id': 'p1',
                    'slug': 'alpha',
                    'name': 'Alpha',
                    'primary_path': '/srv/alpha',
                    'folders': <Object>[],
                  },
                ],
              };
            }
            if (method == 'projects.tree') {
              return const {
                'projects': [
                  {'id': 'p1', 'label': 'Alpha', 'sessionCount': 1},
                ],
              };
            }
            if (method == 'projects.project_sessions') {
              return const {
                'project': {
                  'id': 'p1',
                  'label': 'Alpha',
                  'sessionCount': 0,
                  'repos': <Object>[],
                },
              };
            }
            return const <String, dynamic>{};
          },
        );
        addTearDown(gw.dispose);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _wrapScope(
              gateway: gw,
              connManager: connManager,
              child: NgProjectsPage(
                onOpenSession: (_) {},
                onNewProjectChat: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Alpha'), findsOneWidget);
        final readsAfterOpen = projectReads;

        // Open Alpha -> pushes ProjectDetailScreen onto nested _navigator.
        await tester.tap(find.text('Alpha'));
        await tester.pumpAndSettle();

        // Emit projects.changed while covered by ProjectDetailScreen -> NO fetch.
        gw.debugEmit(
          StreamEvent(
            type: 'projects.changed',
            data: const {'broadcast_id': 'b-1'},
          ),
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(projectReads, readsAfterOpen);

        // Pop ProjectDetailScreen -> overview resumes live refresh.
        await tester.pageBack();
        await tester.pumpAndSettle();
        gw.debugEmit(
          StreamEvent(
            type: 'projects.changed',
            data: const {'broadcast_id': 'b-2'},
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 50));
        expect(projectReads, greaterThan(readsAfterOpen));
      },
    );
  });
}
