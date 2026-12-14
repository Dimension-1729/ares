// Wire-shape, capability-gating, lifecycle and widget tests for Hermes 1.0
// streaming speech-to-text (`/api/audio/transcribe-stream`, `/api/audio/stt-lease`,
// `stt.streaming` in `/api/audio/voice-config`).
//
// Contract authority (Hermes Agent v1.0.0):
// - hermes-agent/hermes_cli/web_routers/audio.py:492-525 (POST /api/audio/stt-lease)
// - hermes-agent/hermes_cli/web_routers/audio.py:527-608 (WS /api/audio/transcribe-stream)
// - hermes-agent/speech/voice/client_config.py:252-259 (GET /api/audio/voice-config stt.streaming)
// - hermes-agent/hermes_cli/web_models.py:290-296 (STTLeaseRequest)
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/client_direct_voice.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_audio_stream.dart';
import 'package:hermes_android/core/services/streaming_stt_voice_adapter.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_voice_composer_adapter.dart';

class _FakePcmMicSession implements PcmMicSession {
  final controller = StreamController<Uint8List>();
  bool stopped = false;

  @override
  Stream<Uint8List> get pcmInt16Le => controller.stream;

  void emitPcm(List<int> bytes) {
    if (!controller.isClosed) {
      controller.add(Uint8List.fromList(bytes));
    }
  }

  @override
  Future<void> stop() async {
    stopped = true;
    if (!controller.isClosed) {
      await controller.close();
    }
  }
}

class _FakePcmMicSource implements PcmMicSource {
  bool supported = true;
  bool permitted = true;
  int startCount = 0;
  final List<_FakePcmMicSession> sessions = [];
  _FakePcmMicSession? get lastSession =>
      sessions.isEmpty ? null : sessions.last;

  @override
  Future<bool> isPcmStreamSupported() async => supported;

  @override
  Future<bool> hasPermission({bool request = false}) async => permitted;

  @override
  Future<PcmMicSession> startStream({required int sampleRate}) async {
    startCount++;
    final session = _FakePcmMicSession();
    sessions.add(session);
    return session;
  }
}

/// Local fake Hermes 1.0 audio HTTP + WebSocket server speaking the exact wire
/// format from `hermes_cli/web_routers/audio.py`.
class _FakeHermesSttServer {
  _FakeHermesSttServer._(this._server);

  final HttpServer _server;
  int voiceConfigStatus = 200;
  bool sttStreamingFlag = true;
  int sttLeaseStatus = 200;
  int transcribeUpgradeStatus = 101;
  bool requireTicket = true;
  String expectedToken = 'secret-token';
  String mintedTicket = 'stt-ticket-123';
  String? errorOnConnect;
  String? errorMidStream;
  bool disconnectMidStream = false;
  List<String> partialsToSend = ['hello', 'hello world'];
  String finalTranscript = 'Hello world.';
  String finalProvider = 'openai';

  final List<Uri> wsUris = [];
  final List<String?> wsProtocols = [];
  final List<Map<String, dynamic>> leaseRequests = [];
  final List<Map<String, dynamic>> receivedHandshakeFrames = [];
  final List<Uint8List> receivedPcmFrames = [];
  bool receivedEos = false;
  bool serverSocketClosed = false;
  Completer<void> handshakeReceived = Completer<void>();
  Completer<void> firstPcmReceived = Completer<void>();
  Completer<void> socketClosed = Completer<void>();

  int get port => _server.port;
  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  DashboardClient createDashboard({
    String? gatewayProfile,
    String? deploymentToken,
  }) => DashboardClient(
    host: '127.0.0.1',
    port: _server.port,
    proxied: deploymentToken == null,
    gatewayProfile: gatewayProfile,
    deploymentToken: deploymentToken,
  );

  static Future<_FakeHermesSttServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeHermesSttServer._(server);
    unawaited(fake._serve());
    return fake;
  }

  Future<void> _serve() async {
    await for (final req in _server) {
      final path = req.uri.path;
      if (path == '/api/session/token' && req.method == 'GET') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'token': 'session-token-1'}));
        await req.response.close();
        continue;
      }
      if (path == '/api/auth/ws-ticket' && req.method == 'POST') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ticket': mintedTicket, 'ttl_seconds': 30}));
        await req.response.close();
        continue;
      }
      if (path == '/api/audio/voice-config' && req.method == 'GET') {
        req.response.statusCode = voiceConfigStatus;
        req.response.headers.contentType = ContentType.json;
        if (voiceConfigStatus == 200) {
          req.response.write(
            jsonEncode({
              'ok': true,
              'stt': {'mode': 'relay', 'streaming': sttStreamingFlag},
              'tts': {'mode': 'relay'},
            }),
          );
        } else {
          req.response.write(jsonEncode({'detail': 'Not Found'}));
        }
        await req.response.close();
        continue;
      }
      if (path == '/api/audio/stt-lease' && req.method == 'POST') {
        try {
          final rawBody = await utf8.decoder.bind(req).join();
          if (rawBody.isNotEmpty) {
            leaseRequests.add({
              'query': req.uri.queryParameters,
              'body': jsonDecode(rawBody),
            });
          }
          req.response.statusCode = sttLeaseStatus;
          req.response.headers.contentType = ContentType.json;
          if (sttLeaseStatus == 200) {
            req.response.write(jsonEncode({'ok': true}));
          } else {
            req.response.write(jsonEncode({'detail': 'Not Found'}));
          }
          await req.response.close();
        } catch (_) {}
        continue;
      }
      if (path == '/api/audio/transcribe-stream') {
        wsUris.add(req.uri);
        final protoHeader = req.headers.value('sec-websocket-protocol');
        wsProtocols.add(protoHeader);
        if (transcribeUpgradeStatus != 101) {
          req.response
            ..statusCode = transcribeUpgradeStatus
            ..write('Not Found');
          await req.response.close();
          continue;
        }
        if (requireTicket) {
          final expectedSub = '${WsClient.ticketProtocolPrefix}$mintedTicket';
          if (protoHeader == null || !protoHeader.contains(expectedSub)) {
            req.response.statusCode = 401;
            await req.response.close();
            continue;
          }
        } else {
          if (req.uri.queryParameters['token'] != expectedToken) {
            req.response.statusCode = 401;
            await req.response.close();
            continue;
          }
        }
        final ws = await WebSocketTransformer.upgrade(
          req,
          protocolSelector: (protocols) =>
              protocols.contains(WsClient.gatewayProtocol)
              ? WsClient.gatewayProtocol
              : null,
        );
        unawaited(_handleTranscribeSocket(ws));
        continue;
      }
      req.response.statusCode = 404;
      await req.response.close();
    }
  }

  Future<void> _handleTranscribeSocket(WebSocket ws) async {
    try {
      if (errorOnConnect != null) {
        ws.add(jsonEncode({'type': 'error', 'message': errorOnConnect}));
        await ws.close();
        return;
      }
      var gotHandshake = false;
      var partialsSent = false;
      await for (final message in ws) {
        if (!gotHandshake && message is String) {
          gotHandshake = true;
          final parsed = Map<String, dynamic>.from(jsonDecode(message) as Map);
          receivedHandshakeFrames.add(parsed);
          if (!handshakeReceived.isCompleted) handshakeReceived.complete();
          continue;
        }
        if (message is List<int>) {
          receivedPcmFrames.add(Uint8List.fromList(message));
          if (!firstPcmReceived.isCompleted) firstPcmReceived.complete();
          if (!partialsSent) {
            partialsSent = true;
            for (final partial in partialsToSend) {
              ws.add(jsonEncode({'type': 'partial', 'text': partial}));
            }
            if (disconnectMidStream) {
              await ws.close(1011, 'mid-stream drop');
              return;
            }
            if (errorMidStream != null) {
              ws.add(jsonEncode({'type': 'error', 'message': errorMidStream}));
              await ws.close();
              return;
            }
          }
          continue;
        }
        if (message is String) {
          final parsed = jsonDecode(message);
          if (parsed is Map && parsed['eos'] == true) {
            receivedEos = true;
            ws.add(
              jsonEncode({
                'type': 'final',
                'transcript': finalTranscript,
                'provider': finalProvider,
              }),
            );
            await ws.close();
            return;
          }
        }
      }
    } finally {
      serverSocketClosed = true;
      if (!socketClosed.isCompleted) socketClosed.complete();
    }
  }

  Future<void> close() => _server.close(force: true);
}

class _StubGateway extends NextGenGateway {
  _StubGateway(super.connection, {super.dashboard});

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => <String, dynamic>{};

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => throw StateError('not connected');

  @override
  Stream<StreamEvent> get events => const Stream.empty();
}

/// Allows real loopback HTTP and WebSocket connections inside `testWidgets`
/// (which otherwise installs a mock HTTP client returning 400 when
/// `HttpOverrides.global == null`).
class _RealLoopbackHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? savedHttpOverrides;
  setUp(() {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = _RealLoopbackHttpOverrides();
  });
  tearDown(() => HttpOverrides.global = savedHttpOverrides);

  group('VoiceClientConfig stt.streaming parsing', () {
    test('parses stt.streaming flag alongside relay/direct modes', () {
      // Shape from hermes-agent/speech/voice/client_config.py:252-259
      final streamingRelay = parseVoiceClientConfig({
        'ok': true,
        'stt': {'mode': 'relay', 'reason': 'local provider', 'streaming': true},
        'tts': {'mode': 'relay'},
      });
      expect(streamingRelay, isNotNull);
      expect(streamingRelay!.sttIsDirect, isFalse);
      expect(streamingRelay.sttStreaming, isTrue);

      final olderGateway = parseVoiceClientConfig({
        'ok': true,
        'stt': {'mode': 'relay'},
        'tts': {'mode': 'relay'},
      });
      expect(olderGateway, isNotNull);
      expect(olderGateway!.sttStreaming, isFalse);
    });
  });

  group('GatewayAudioTransport & StreamingSttVoiceComposerAdapter wire tests', () {
    late _FakeHermesSttServer server;
    late DashboardClient dashboard;
    late GatewayAudioTransport transport;

    setUp(() async {
      server = await _FakeHermesSttServer.start();
    });

    tearDown(() async {
      transport.dispose();
      dashboard.close();
      await server.close();
    });

    test(
      'streams sample_rate handshake, binary PCM, live partials, eos and final over ticket auth',
      () async {
        dashboard = server.createDashboard(gatewayProfile: 'work');
        transport = GatewayAudioTransport(
          connectionId: 'conn-1',
          dashboard: dashboard,
          profile: 'work',
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final results = <({String transcript, bool isFinal})>[];
        final statuses = <String>[];
        final streamingEvents = <bool>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
          leaseId: 'ares:voice-input:test-1',
          onStreamingChanged: streamingEvents.add,
        );
        addTearDown(adapter.dispose);

        final ok = await adapter.initialize(
          onStatus: statuses.add,
          onError: (_) {},
        );
        expect(ok, isTrue);

        await adapter.listen(
          onResult: ({required transcript, required isFinal}) =>
              results.add((transcript: transcript, isFinal: isFinal)),
        );
        await server.handshakeReceived.future.timeout(
          const Duration(seconds: 3),
        );

        expect(server.wsUris.single.path, '/api/audio/transcribe-stream');
        expect(server.wsUris.single.queryParameters['profile'], 'work');
        expect(
          server.wsProtocols.single,
          contains('${WsClient.ticketProtocolPrefix}stt-ticket-123'),
        );
        expect(server.receivedHandshakeFrames.single, {'sample_rate': 16000});

        // Push raw s16le mono PCM frames.
        mic.lastSession!.emitPcm([0, 1, 2, 3, 4, 5, 6, 7]);
        await server.firstPcmReceived.future.timeout(
          const Duration(seconds: 3),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(
          results.where((r) => !r.isFinal).map((r) => r.transcript).toList(),
          ['hello', 'hello world'],
        );
        expect(streamingEvents, [true]);

        await adapter.stop();
        await server.socketClosed.future.timeout(const Duration(seconds: 3));

        expect(server.receivedEos, isTrue);
        expect(mic.lastSession!.stopped, isTrue);
        expect(results.last, (transcript: 'Hello world.', isFinal: true));
        expect(fallback.listenCount, 0);
        expect(streamingEvents, [true, false]);

        // STT lease acquired and released with exact wire shape.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(
          server.leaseRequests.map((r) => r['body']).toList(),
          containsAllInOrder([
            {'lease': 'ares:voice-input:test-1', 'active': true},
            {'lease': 'ares:voice-input:test-1', 'active': false},
          ]),
        );
      },
    );

    test('authenticates with ?token= in token mode', () async {
      server.requireTicket = false;
      dashboard = server.createDashboard(
        deploymentToken: 'secret-token',
        gatewayProfile: 'ops',
      );
      transport = GatewayAudioTransport(
        connectionId: 'conn-token',
        dashboard: dashboard,
        profile: 'ops',
        useSubprotocolTicket: false,
      );

      final partials = <String>[];
      final session = await transport.openTranscribeStream(
        sampleRate: 16000,
        onPartial: partials.add,
      );
      expect(session, isNotNull);
      await server.handshakeReceived.future.timeout(const Duration(seconds: 3));
      expect(server.wsUris.single.queryParameters['token'], 'secret-token');
      expect(server.wsUris.single.queryParameters['profile'], 'ops');
      expect(server.wsProtocols.single, isNull);

      await session!.cancel();
      await server.socketClosed.future.timeout(const Duration(seconds: 3));
      expect(server.receivedEos, isFalse);
    });

    test(
      'older gateway (404 voice-config) silently uses fallback with no error',
      () async {
        server.voiceConfigStatus = 404;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-old',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final errors = <String>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        final ok = await adapter.initialize(
          onStatus: (_) {},
          onError: errors.add,
        );
        expect(ok, isTrue);
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) {},
        );
        expect(server.wsUris, isEmpty);
        expect(mic.startCount, 0);
        expect(fallback.listenCount, 1);
        expect(errors, isEmpty);
        expect(transport.capabilities.sttStreamSupported, isFalse);
      },
    );

    test(
      'HTTP 404 upgrade refusal caches unsupported and silently falls back',
      () async {
        server.transcribeUpgradeStatus = 404;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-404-ws',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final errors = <String>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: errors.add),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) {},
        );
        expect(transport.capabilities.sttStreamSupported, isFalse);
        expect(mic.lastSession!.stopped, isTrue);
        expect(fallback.listenCount, 1);
        expect(errors, isEmpty);
      },
    );

    test(
      'server error frame "no live STT" silently falls back and caches unsupported',
      () async {
        server.errorOnConnect = 'no live STT for the configured provider';
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-no-live',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final errors = <String>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: errors.add),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) {},
        );
        await server.socketClosed.future.timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(transport.capabilities.sttStreamSupported, isFalse);
        expect(mic.lastSession!.stopped, isTrue);
        expect(fallback.listenCount, 1);
        expect(errors, isEmpty);
      },
    );

    test(
      'mid-stream disconnect releases mic and socket cleanly while keeping partial',
      () async {
        server.disconnectMidStream = true;
        server.partialsToSend = ['partial before drop'];
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-drop',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final results = <({String transcript, bool isFinal})>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: (_) {}),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) =>
              results.add((transcript: transcript, isFinal: isFinal)),
        );
        await server.handshakeReceived.future.timeout(
          const Duration(seconds: 3),
        );

        mic.lastSession!.emitPcm([1, 2, 3, 4]);
        await server.socketClosed.future.timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(mic.lastSession!.stopped, isTrue);
        expect(adapter.isStreamingActive, isFalse);
        expect(results.last, (
          transcript: 'partial before drop',
          isFinal: true,
        ));
      },
    );

    test(
      'mid-stream server error frame releases mic and socket cleanly without throwing',
      () async {
        server.errorMidStream = 'upstream provider timeout';
        server.partialsToSend = ['already spoken'];
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-err-mid',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();
        final results = <({String transcript, bool isFinal})>[];

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: (_) {}),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) =>
              results.add((transcript: transcript, isFinal: isFinal)),
        );
        await server.handshakeReceived.future.timeout(
          const Duration(seconds: 3),
        );

        mic.lastSession!.emitPcm([1, 2, 3, 4]);
        await server.socketClosed.future.timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(mic.lastSession!.stopped, isTrue);
        expect(adapter.isStreamingActive, isFalse);
        expect(results.last, (transcript: 'already spoken', isFinal: true));
      },
    );

    test(
      'platform without PCM stream support silently uses fallback',
      () async {
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-no-pcm',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource()..supported = false;
        final fallback = FakeVoiceComposerAdapter();

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: (_) {}),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) {},
        );
        expect(mic.startCount, 0);
        expect(fallback.listenCount, 1);
      },
    );

    test(
      'cancel closes socket without eos and releases mic immediately',
      () async {
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'conn-cancel',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final mic = _FakePcmMicSource();
        final fallback = FakeVoiceComposerAdapter();

        final adapter = StreamingSttVoiceComposerAdapter(
          fallback: fallback,
          transportProvider: () => transport,
          pcmSource: mic,
        );
        addTearDown(adapter.dispose);

        expect(
          await adapter.initialize(onStatus: (_) {}, onError: (_) {}),
          isTrue,
        );
        await adapter.listen(
          onResult: ({required transcript, required isFinal}) {},
        );
        await server.handshakeReceived.future.timeout(
          const Duration(seconds: 3),
        );

        await adapter.cancel();
        await server.socketClosed.future.timeout(const Duration(seconds: 3));

        expect(server.receivedEos, isFalse);
        expect(mic.lastSession!.stopped, isTrue);
        expect(adapter.isStreamingActive, isFalse);
      },
    );

    test('caps partial text length and pre-open PCM chunk count', () async {
      server.partialsToSend = ['a' * 40000];
      dashboard = server.createDashboard();
      transport = GatewayAudioTransport(
        connectionId: 'conn-bounds',
        dashboard: dashboard,
        useSubprotocolTicket: true,
      );
      final partials = <String>[];
      final session = await transport.openTranscribeStream(
        sampleRate: 16000,
        onPartial: partials.add,
      );
      expect(session, isNotNull);
      await server.handshakeReceived.future.timeout(const Duration(seconds: 3));
      session!.pushAudio(Uint8List.fromList([1, 2, 3, 4]));
      await server.firstPcmReceived.future.timeout(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(partials, hasLength(1));
      expect(partials.single.length, 32 * 1024);
      await session.cancel();
    });
  });

  group('NgChatView streaming STT widget and lifecycle tests', () {
    Future<void> pumpUntil(
      WidgetTester tester,
      bool Function() predicate, {
      Duration timeout = const Duration(seconds: 5),
    }) async {
      final deadline = DateTime.now().add(timeout);
      while (!predicate()) {
        if (DateTime.now().isAfter(deadline)) {
          throw TimeoutException('Condition not met within $timeout');
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump();
      }
    }

    Future<
      ({
        _FakeHermesSttServer server,
        _FakePcmMicSource mic,
        FakeVoiceComposerAdapter fallback,
        NgChatController chat,
        NextGenGateway gateway,
        Future<void> Function() cleanup,
      })
    >
    pumpChat(
      WidgetTester tester, {
      Size size = const Size(320, 640),
      double textScale = 2.0,
      int voiceConfigStatus = 200,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final server = (await tester.runAsync(_FakeHermesSttServer.start))!;
      server.voiceConfigStatus = voiceConfigStatus;
      final dashboard = server.createDashboard();
      final conn = SavedConnection(
        id: 'ng-stt-widget',
        label: 'Test',
        host: '127.0.0.1',
        port: Uri.parse(server.baseUrl).port,
        apiKey: 'test-key',
      );
      final gateway = _StubGateway(conn, dashboard: dashboard);
      final chat = NgChatController(gateway, sessionId: 's1');
      final mic = _FakePcmMicSource();
      final fallback = FakeVoiceComposerAdapter();

      var cleaned = false;
      Future<void> cleanup() async {
        if (cleaned) return;
        cleaned = true;
        chat.dispose();
        gateway.dispose();
        await server.close();
      }

      addTearDown(cleanup);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [conn],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Scaffold(
              body: NgChatView(
                chat: chat,
                onOpenSidebar: () {},
                onNewChat: () {},
                fallbackVoiceComposerAdapter: fallback,
                pcmMicSource: mic,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      return (
        server: server,
        mic: mic,
        fallback: fallback,
        chat: chat,
        gateway: gateway,
        cleanup: cleanup,
      );
    }

    Future<void> unmountAndDrain(
      WidgetTester tester,
      Future<void> Function() cleanup,
    ) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.runAsync(cleanup);
      await tester.pump(const Duration(seconds: 16));
    }

    testWidgets(
      'live partials appear in composer and final replaces them at 320px @ 2.0x text',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
        );
        final field = tester.widget<TextField>(
          find.byKey(const ValueKey('ng-composer-field')),
        );

        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.handshakeReceived.isCompleted);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const ValueKey('ng-streaming-stt-badge')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        ctx.mic.lastSession!.emitPcm([0, 1, 2, 3, 4, 5]);
        await pumpUntil(tester, () => field.controller!.text == 'hello world');
        expect(field.controller!.text, 'hello world');

        await tester.tap(find.byKey(const Key('voice-stop')));
        await tester.pump();
        await pumpUntil(tester, () => field.controller!.text == 'Hello world.');
        await tester.pump(const Duration(milliseconds: 50));

        expect(field.controller!.text, 'Hello world.');
        expect(ctx.mic.lastSession!.stopped, isTrue);
        expect(
          find.byKey(const ValueKey('ng-streaming-stt-badge')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await unmountAndDrain(tester, ctx.cleanup);
      },
    );

    testWidgets(
      'older gateway hides live badge and uses fallback without error toast',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(1024, 720),
          textScale: 1.0,
          voiceConfigStatus: 404,
        );

        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.fallback.listenCount == 1);

        expect(ctx.fallback.listenCount, 1);
        expect(
          find.byKey(const ValueKey('ng-streaming-stt-badge')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await unmountAndDrain(tester, ctx.cleanup);
      },
    );

    testWidgets(
      'releases mic and socket on app background, route cover and dispose',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(1024, 720),
          textScale: 1.0,
        );

        // 1) App background tears down streaming STT.
        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.handshakeReceived.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isFalse);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.socketClosed.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isTrue);

        // Resume and test route cover (route push over chat).
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        ctx.server.handshakeReceived = Completer<void>();
        ctx.server.socketClosed = Completer<void>();

        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.handshakeReceived.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isFalse);

        final nav = Navigator.of(tester.element(find.byType(NgChatView)));
        unawaited(
          nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await pumpUntil(tester, () => ctx.server.socketClosed.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isTrue);

        // Pop back and test dispose (unmount).
        nav.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        ctx.server.handshakeReceived = Completer<void>();
        ctx.server.socketClosed = Completer<void>();

        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.handshakeReceived.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.socketClosed.isCompleted);
        expect(ctx.mic.lastSession!.stopped, isTrue);
        await tester.runAsync(ctx.cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );
  });

  test('ng_h1vs_streaming_dictation_live is translated in every locale', () {
    final en = lookupAppLocalizations(const Locale('en'));
    const locales = [
      Locale('ar'),
      Locale('de'),
      Locale('es'),
      Locale('fr'),
      Locale('ja'),
      Locale('ko'),
      Locale('pt'),
      Locale('pt', 'BR'),
      Locale('ru'),
      Locale('uk'),
      Locale('zh'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    ];
    for (final locale in locales) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.ng_h1vs_streaming_dictation_live, isNotEmpty);
      expect(
        l10n.ng_h1vs_streaming_dictation_live,
        isNot(en.ng_h1vs_streaming_dictation_live),
        reason: 'Untranslated for $locale',
      );
    }
  });
}
