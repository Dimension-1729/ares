// Wire-shape, capability-gating, barge-in, lifecycle and widget tests for
// Hermes 1.0 streaming text-to-speech (`/api/audio/speak-stream`,
// `/api/audio/tts-lease`) and in-memory PCM/WAV playback.
//
// Contract authority (Hermes Agent v1.0.0):
// - hermes-agent/hermes_cli/web_routers/audio.py:355-396 (POST /api/audio/tts-lease)
// - hermes-agent/hermes_cli/web_routers/audio.py:610-791 (WS /api/audio/speak-stream)
// - hermes-agent/hermes_cli/web_models.py:284-289 (TTSLeaseRequest)
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import 'package:hermes_android/core/services/auto_speak_replies.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_audio_stream.dart';
import 'package:hermes_android/core/services/hands_free_speech.dart';
import 'package:hermes_android/core/services/in_memory_audio_player.dart';
import 'package:hermes_android/core/services/streaming_tts_speaker.dart';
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

class _RealLoopbackHttpOverrides extends HttpOverrides {}

class _FakeSegmentSink implements InMemoryAudioSegmentSink {
  final List<({Uint8List bytes, String mimeType})> played = [];
  bool gated = false;
  Completer<HandsFreeSpeechOutcome>? gate;
  int stopCount = 0;
  bool disposed = false;
  Completer<void> firstPlayStarted = Completer<void>();

  @override
  Future<HandsFreeSpeechOutcome> playSegment(
    Uint8List bytes, {
    required String mimeType,
  }) async {
    played.add((bytes: bytes, mimeType: mimeType));
    if (!firstPlayStarted.isCompleted) firstPlayStarted.complete();
    if (gated) {
      final c = gate = Completer<HandsFreeSpeechOutcome>();
      return c.future;
    }
    return HandsFreeSpeechOutcome.completed;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    final c = gate;
    gate = null;
    if (c != null && !c.isCompleted) {
      c.complete(HandsFreeSpeechOutcome.canceled);
    }
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await stop();
  }
}

class _FakeFallbackSpeaker implements VoiceReplySpeaker {
  final List<String> spoken = [];
  int stopCount = 0;
  bool prepareResult = true;

  @override
  Future<bool> prepare() async => prepareResult;

  @override
  Future<HandsFreeSpeechOutcome> speak(
    String text, {
    required bool Function() isCurrent,
  }) async {
    spoken.add(text);
    return HandsFreeSpeechOutcome.completed;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

/// Local fake Hermes 1.0 audio HTTP + WebSocket server speaking the exact
/// `/api/audio/speak-stream` and `/api/audio/tts-lease` wire contracts.
class _FakeHermesTtsServer {
  _FakeHermesTtsServer._(this._server);

  final HttpServer _server;
  int speakUpgradeStatus = 101;
  int ttsLeaseStatus = 200;
  bool requireTicket = true;
  String mintedTicket = 'tts-ticket-456';
  String expectedToken = 'tts-token';
  int sampleRate = 24000;
  int channels = 1;
  bool sendFallbackFrame = false;
  bool sendErrorFrame = false;
  bool disconnectBeforeAudio = false;
  bool disconnectAfterFirstPcm = false;
  bool holdAfterFirstPcm = false;
  bool splitOddByteFrames = false;
  int pcmBytesPerText = 20000; // >350ms at 24 kHz mono (~16,800 bytes)

  final List<Uri> wsUris = [];
  final List<String?> wsProtocols = [];
  final List<Map<String, dynamic>> receivedFrames = [];
  final List<Map<String, dynamic>> leaseRequests = [];
  bool receivedDone = false;
  bool receivedStop = false;
  Completer<void> firstTextReceived = Completer<void>();
  Completer<void> stopFrameReceived = Completer<void>();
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

  static Future<_FakeHermesTtsServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeHermesTtsServer._(server);
    unawaited(fake._serve());
    return fake;
  }

  Future<void> _serve() async {
    await for (final req in _server) {
      final path = req.uri.path;
      if (path == '/api/auth/ws-ticket' && req.method == 'POST') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ticket': mintedTicket, 'ttl_seconds': 30}));
        await req.response.close();
        continue;
      }
      if (path == '/api/audio/voice-config' && req.method == 'GET') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'ok': true,
              'stt': {'mode': 'relay'},
              'tts': {'mode': 'relay'},
            }),
          );
        await req.response.close();
        continue;
      }
      if (path == '/api/audio/tts-lease' && req.method == 'POST') {
        try {
          final rawBody = await utf8.decoder.bind(req).join();
          if (rawBody.isNotEmpty) {
            leaseRequests.add({
              'query': req.uri.queryParameters,
              'body': jsonDecode(rawBody),
            });
          }
          req.response.statusCode = ttsLeaseStatus;
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode(
              ttsLeaseStatus == 200 ? {'ok': true} : {'detail': 'Not Found'},
            ),
          );
          await req.response.close();
        } catch (_) {}
        continue;
      }
      if (path == '/api/audio/speak-stream') {
        wsUris.add(req.uri);
        final protoHeader = req.headers.value('sec-websocket-protocol');
        wsProtocols.add(protoHeader);
        if (speakUpgradeStatus != 101) {
          req.response
            ..statusCode = speakUpgradeStatus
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
        } else if (req.uri.queryParameters['token'] != expectedToken) {
          req.response.statusCode = 401;
          await req.response.close();
          continue;
        }
        final ws = await WebSocketTransformer.upgrade(
          req,
          protocolSelector: (protocols) =>
              protocols.contains(WsClient.gatewayProtocol)
              ? WsClient.gatewayProtocol
              : null,
        );
        unawaited(_handleSpeakSocket(ws));
        continue;
      }
      req.response.statusCode = 404;
      await req.response.close();
    }
  }

  Future<void> _handleSpeakSocket(WebSocket ws) async {
    var startSent = false;
    try {
      await for (final message in ws) {
        if (message is! String) continue;
        final frame = Map<String, dynamic>.from(jsonDecode(message) as Map);
        receivedFrames.add(frame);

        if (frame['stop'] == true) {
          receivedStop = true;
          if (!stopFrameReceived.isCompleted) stopFrameReceived.complete();
          await ws.close();
          return;
        }
        if (frame['text'] != null) {
          if (!firstTextReceived.isCompleted) firstTextReceived.complete();
          if (disconnectBeforeAudio) {
            await ws.close(1011, 'early drop');
            return;
          }
          if (sendFallbackFrame) {
            ws.add(jsonEncode({'type': 'fallback'}));
            await ws.close();
            return;
          }
          if (sendErrorFrame) {
            ws.add(jsonEncode({'type': 'error', 'message': 'tts boom'}));
            await ws.close();
            return;
          }
          if (!startSent) {
            startSent = true;
            ws.add(
              jsonEncode({
                'type': 'start',
                'sample_rate': sampleRate,
                'channels': channels,
              }),
            );
          }
          final pcm = Uint8List(pcmBytesPerText);
          for (var i = 0; i < pcm.length; i++) {
            pcm[i] = i & 0xFF;
          }
          if (splitOddByteFrames && pcm.length > 5) {
            // Deliberately send odd-length binary frames to verify carry-byte
            // alignment across WebSocket frame boundaries.
            ws.add(Uint8List.sublistView(pcm, 0, 1001));
            ws.add(Uint8List.sublistView(pcm, 1001));
          } else {
            ws.add(pcm);
          }
          if (disconnectAfterFirstPcm) {
            await ws.close(1011, 'mid-stream drop');
            return;
          }
        }
        if (frame['done'] == true) {
          receivedDone = true;
          if (!holdAfterFirstPcm) {
            ws.add(jsonEncode({'type': 'end'}));
            await ws.close();
            return;
          }
        }
      }
    } finally {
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? savedHttpOverrides;

  setUp(() {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = _RealLoopbackHttpOverrides();
  });
  tearDown(() => HttpOverrides.global = savedHttpOverrides);

  group('In-memory PCM WAV and loopback HTTP audio server', () {
    test('buildPcmWavBytes writes valid 44-byte RIFF/WAVE header', () {
      final pcm = Uint8List.fromList([1, 2, 3, 4, 5]); // odd byte trimmed
      final wav = buildPcmWavBytes(pcm, sampleRate: 24000, channels: 1);
      expect(wav.length, 44 + 4);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(ascii.decode(wav.sublist(12, 16)), 'fmt ');
      expect(ascii.decode(wav.sublist(36, 40)), 'data');
      final view = ByteData.sublistView(wav);
      expect(view.getUint32(4, Endian.little), 36 + 4);
      expect(view.getUint16(20, Endian.little), 1); // PCM
      expect(view.getUint16(22, Endian.little), 1); // mono
      expect(view.getUint32(24, Endian.little), 24000);
      expect(view.getUint16(34, Endian.little), 16); // 16-bit
      expect(view.getUint32(40, Endian.little), 4);
      expect(wav.sublist(44), [1, 2, 3, 4]);
    });

    test(
      'InMemoryLoopbackAudioServer serves 200, 206 Range, 404 wrong nonce and clears RAM',
      () async {
        final server = InMemoryLoopbackAudioServer();
        addTearDown(server.dispose);
        final payload = Uint8List.fromList(List.generate(64, (i) => i));
        final uri = await server.stage(payload, mimeType: 'audio/wav');
        expect(server.isRunning, isTrue);
        expect(server.hasBufferedBytes, isTrue);

        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        // Full GET -> 200
        final req1 = await client.getUrl(uri);
        final res1 = await req1.close();
        expect(res1.statusCode, 200);
        expect(res1.headers.value(HttpHeaders.contentTypeHeader), 'audio/wav');
        expect(res1.headers.value(HttpHeaders.acceptRangesHeader), 'bytes');
        final full = await res1.fold<List<int>>([], (a, b) => a..addAll(b));
        expect(full, payload);

        // Byte-range GET -> 206 Partial Content (AVPlayer probe)
        final req2 = await client.getUrl(uri);
        req2.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1');
        final res2 = await req2.close();
        expect(res2.statusCode, 206);
        expect(
          res2.headers.value(HttpHeaders.contentRangeHeader),
          'bytes 0-1/64',
        );
        final rangeBytes = await res2.fold<List<int>>(
          [],
          (a, b) => a..addAll(b),
        );
        expect(rangeBytes, [0, 1]);

        // Wrong nonce -> 404
        final badReq = await client.getUrl(uri.replace(path: '/a/wrong.wav'));
        final badRes = await badReq.close();
        expect(badRes.statusCode, 404);
        await badRes.drain<void>();

        // Clear removes bytes from RAM immediately.
        server.clear();
        expect(server.hasBufferedBytes, isFalse);
        final clearedReq = await client.getUrl(uri);
        final clearedRes = await clearedReq.close();
        expect(clearedRes.statusCode, 404);
        await clearedRes.drain<void>();

        await server.dispose();
        expect(server.isRunning, isFalse);
      },
    );
  });

  group('GatewayStreamingTtsSpeaker wire, barge-in and fallback tests', () {
    late _FakeHermesTtsServer server;
    late DashboardClient dashboard;
    late GatewayAudioTransport transport;

    setUp(() async {
      server = await _FakeHermesTtsServer.start();
    });

    tearDown(() async {
      transport.dispose();
      dashboard.close();
      await server.close();
    });

    test(
      'starts playing PCM before reply synthesis finishes and aligns odd frames',
      () async {
        server.splitOddByteFrames = true;
        dashboard = server.createDashboard(gatewayProfile: 'studio');
        transport = GatewayAudioTransport(
          connectionId: 'tts-1',
          dashboard: dashboard,
          profile: 'studio',
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final stream = await speaker.openLiveStream(isCurrent: () => true);
        expect(stream, isNotNull);

        // Append first delta BEFORE finishing the reply.
        stream!.append('First sentence.');
        await sink.firstPlayStarted.future.timeout(const Duration(seconds: 3));

        // Speech already started before `done: true` was even sent!
        expect(stream.hasStartedAudio, isTrue);
        expect(server.receivedDone, isFalse);
        expect(sink.played.first.mimeType, 'audio/wav');
        expect(sink.played.first.bytes.length, 44 + server.pcmBytesPerText);
        expect(server.wsUris.single.path, '/api/audio/speak-stream');
        expect(server.wsUris.single.queryParameters['profile'], 'studio');
        expect(
          server.wsProtocols.single,
          contains('${WsClient.ticketProtocolPrefix}tts-ticket-456'),
        );

        // Now send the remaining delta and finish.
        stream.append(' Second sentence.');
        stream.finish();
        final outcome = await stream.done.timeout(const Duration(seconds: 3));
        expect(outcome, HandsFreeSpeechOutcome.completed);
        expect(server.receivedDone, isTrue);
        expect(fallback.spoken, isEmpty);
        expect(
          server.receivedFrames,
          containsAllInOrder([
            {'text': 'First sentence.'},
            {'text': ' Second sentence.'},
            {'done': true},
          ]),
        );
      },
    );

    test(
      'barge-in stop() halts local playback immediately and sends {"stop": true}',
      () async {
        server.holdAfterFirstPcm = true;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'tts-barge',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink()..gated = true;
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final speakFuture = speaker.speak(
          'Long reply to interrupt.',
          isCurrent: () => true,
        );
        await sink.firstPlayStarted.future.timeout(const Duration(seconds: 3));
        expect(sink.stopCount, 0);

        await speaker.stop();
        await server.stopFrameReceived.future.timeout(
          const Duration(seconds: 3),
        );
        await server.socketClosed.future.timeout(const Duration(seconds: 3));

        expect(await speakFuture, HandsFreeSpeechOutcome.canceled);
        expect(sink.stopCount, greaterThanOrEqualTo(1));
        expect(server.receivedStop, isTrue);
      },
    );

    test(
      'older gateway (HTTP 404 upgrade refusal) caches unsupported and silently falls back',
      () async {
        server.speakUpgradeStatus = 404;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'tts-old',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final outcome = await speaker.speak(
          'Hello old gateway.',
          isCurrent: () => true,
        );
        expect(outcome, HandsFreeSpeechOutcome.completed);
        expect(transport.capabilities.ttsStreamSupported, isFalse);
        expect(sink.played, isEmpty);
        expect(fallback.spoken, ['Hello old gateway.']);

        // Second call does not dial `/api/audio/speak-stream` again.
        await speaker.speak('Second turn.', isCurrent: () => true);
        expect(server.wsUris, hasLength(1));
        expect(fallback.spoken, ['Hello old gateway.', 'Second turn.']);
      },
    );

    test(
      'server {"type": "fallback"} frame before audio silently delegates to fallback',
      () async {
        server.sendFallbackFrame = true;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'tts-fallback-frame',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final outcome = await speaker.speak(
          'Needs fallback.',
          isCurrent: () => true,
        );
        expect(outcome, HandsFreeSpeechOutcome.completed);
        expect(sink.played, isEmpty);
        expect(fallback.spoken, ['Needs fallback.']);
      },
    );

    test(
      'mid-stream disconnect before audio falls back; after audio drains cleanly',
      () async {
        // 1) Disconnect before audio -> fallback.
        server.disconnectBeforeAudio = true;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'tts-drop',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        expect(
          await speaker.speak('Early drop.', isCurrent: () => true),
          HandsFreeSpeechOutcome.completed,
        );
        expect(fallback.spoken, ['Early drop.']);

        // 2) Disconnect AFTER first PCM -> drains without replaying via fallback.
        server.disconnectBeforeAudio = false;
        server.disconnectAfterFirstPcm = true;
        fallback.spoken.clear();
        expect(
          await speaker.speak('Mid drop.', isCurrent: () => true),
          HandsFreeSpeechOutcome.completed,
        );
        expect(sink.played, hasLength(1));
        expect(fallback.spoken, isEmpty);
      },
    );

    test(
      'server error frame before audio falls back cleanly without throwing',
      () async {
        server.sendErrorFrame = true;
        dashboard = server.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'tts-err',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final fallback = _FakeFallbackSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: fallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        expect(
          await speaker.speak('Error frame.', isCurrent: () => true),
          HandsFreeSpeechOutcome.completed,
        );
        expect(fallback.spoken, ['Error frame.']);
      },
    );

    test('caps queued PCM bytes when sink is paused (bounded buffer)', () async {
      server.pcmBytesPerText = 4096;
      dashboard = server.createDashboard();
      transport = GatewayAudioTransport(
        connectionId: 'tts-cap',
        dashboard: dashboard,
        useSubprotocolTicket: true,
      );
      final sink = _FakeSegmentSink()..gated = true;
      final fallback = _FakeFallbackSpeaker();
      final speaker = GatewayStreamingTtsSpeaker(
        transportProvider: () => transport,
        fallback: fallback,
        sink: sink,
        firstFlushMs: 50,
        maxBufferedPcmBytes: 4096, // tight 4 KiB cap
      );
      addTearDown(speaker.dispose);

      final stream = await speaker.openLiveStream(isCurrent: () => true);
      expect(stream, isNotNull);
      stream!.append('chunk 1');
      await sink.firstPlayStarted.future.timeout(const Duration(seconds: 3));

      // Push multiple additional chunks while segment 1 is held in the sink.
      stream.append('chunk 2');
      stream.append('chunk 3');
      stream.append('chunk 4');
      stream.finish();
      await Future<void>.delayed(const Duration(milliseconds: 120));

      // Release segment 1; remaining buffered segment must respect the 4 KiB cap.
      sink.gated = false;
      sink.gate!.complete(HandsFreeSpeechOutcome.completed);
      expect(
        await stream.done.timeout(const Duration(seconds: 3)),
        HandsFreeSpeechOutcome.completed,
      );
      expect(sink.played.length, 2);
      expect(sink.played[1].bytes.length, lessThanOrEqualTo(44 + 4096));
    });

    test(
      'setTtsLease sends exact wire shape and caches 404 on older gateways',
      () async {
        dashboard = server.createDashboard(gatewayProfile: 'work');
        transport = GatewayAudioTransport(
          connectionId: 'tts-lease',
          dashboard: dashboard,
          profile: 'work',
          useSubprotocolTicket: true,
        );
        await transport.setTtsLease(lease: 'ares:read-aloud', active: true);
        await transport.setTtsLease(lease: 'ares:read-aloud', active: false);
        expect(server.leaseRequests.map((r) => r['body']).toList(), [
          {'lease': 'ares:read-aloud', 'active': true},
          {'lease': 'ares:read-aloud', 'active': false},
        ]);
        expect(server.leaseRequests.first['query'], {'profile': 'work'});

        // Older gateway 404 caches unsupported.
        server.ttsLeaseStatus = 404;
        await transport.setTtsLease(lease: 'ares:read-aloud', active: true);
        expect(transport.capabilities.ttsLeaseSupported, isFalse);
        final countAfter404 = server.leaseRequests.length;
        await transport.setTtsLease(lease: 'ares:read-aloud', active: false);
        expect(server.leaseRequests.length, countAfter404);
      },
    );
  });

  group('NgChatView streaming TTS widget, barge-in and lifecycle tests', () {
    const ttsChannel = MethodChannel('flutter_tts');

    setUp(() {
      autoSpeakRepliesEnabled.value = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ttsChannel, (call) async {
            return switch (call.method) {
              'getMaxSpeechInputLength' => 4000,
              _ => 1,
            };
          });
    });

    tearDown(() {
      autoSpeakRepliesEnabled.value = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ttsChannel, null);
    });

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
        _FakeHermesTtsServer server,
        _FakeSegmentSink sink,
        NgChatController chat,
        NextGenGateway gateway,
        Future<void> Function() cleanup,
      })
    >
    pumpChat(
      WidgetTester tester, {
      Size size = const Size(320, 640),
      double textScale = 2.0,
      List<Map<String, dynamic>> history = const [],
      bool holdServer = false,
      bool gateSink = false,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final server = (await tester.runAsync(_FakeHermesTtsServer.start))!;
      server.holdAfterFirstPcm = holdServer;
      final dashboard = server.createDashboard();
      final conn = SavedConnection(
        id: 'ng-tts-widget',
        label: 'Test',
        host: '127.0.0.1',
        port: server.port,
        apiKey: 'test-key',
      );
      final gateway = _StubGateway(conn, dashboard: dashboard);
      final chat = NgChatController(gateway, sessionId: 's1')..runtimeId = 's1';
      if (history.isNotEmpty) {
        chat.debugApplyHistory(history);
      }
      final sink = _FakeSegmentSink()..gated = gateSink;
      final voice = FakeVoiceComposerAdapter();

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
                voiceComposerAdapter: voice,
                streamingAudioSink: sink,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      return (
        server: server,
        sink: sink,
        chat: chat,
        gateway: gateway,
        cleanup: cleanup,
      );
    }

    testWidgets(
      'Read aloud streams PCM and tapping Stop barges in at 320px @ 2.0x text',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          history: const [
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Streaming reply text.'},
          ],
          holdServer: true,
          gateSink: true,
        );

        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);
        expect(find.byTooltip('Stop'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Stop'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);
        expect(ctx.sink.stopCount, greaterThanOrEqualTo(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(ctx.cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );

    testWidgets(
      'starting dictation barges in on active streaming TTS and sends {"stop": true}',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(1024, 720),
          textScale: 1.0,
          history: const [
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Speak until user talks.'},
          ],
          holdServer: true,
          gateSink: true,
        );

        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);

        // User taps Dictate -> immediate barge-in cancels streaming TTS.
        await tester.tap(find.byTooltip('Dictate'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);
        expect(ctx.sink.stopCount, greaterThanOrEqualTo(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(ctx.cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );

    testWidgets(
      'auto-speak streams deltas live while reply is open and Stop speaking barges in at 320px @ 2.0x text',
      (tester) async {
        autoSpeakRepliesEnabled.value = true;
        final ctx = await pumpChat(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          holdServer: true,
          gateSink: true,
        );

        // Emit message start and first assistant text delta while reply is still open.
        ctx.gateway.debugEmit(
          StreamEvent(type: 'message.start', data: const {}, sessionId: 's1'),
        );
        ctx.gateway.debugEmit(
          StreamEvent(
            type: 'message.delta',
            data: const {'text': 'Hello while streaming.'},
            sessionId: 's1',
          ),
        );
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);

        // Live Stop speaking control renders while the reply is still open.
        expect(
          find.byKey(const ValueKey('ng-streaming-tts-stop')),
          findsOneWidget,
        );
        expect(find.text('Speaking live'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Tap Stop speaking -> immediate barge-in cancels server-side stream.
        await tester.tap(find.byKey(const ValueKey('ng-streaming-tts-stop')));
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);
        expect(ctx.sink.stopCount, greaterThanOrEqualTo(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(ctx.cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );

    testWidgets(
      'releases streaming TTS socket and player on app background, route cover and dispose',
      (tester) async {
        final ctx = await pumpChat(
          tester,
          size: const Size(1024, 720),
          textScale: 1.0,
          history: const [
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Lifecycle playback check.'},
          ],
          holdServer: true,
          gateSink: true,
        );

        // 1) App background stops playback and sends {"stop": true}.
        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);

        // Resume and test 2) route cover.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        ctx.sink.firstPlayStarted = Completer<void>();
        ctx.server.stopFrameReceived = Completer<void>();
        ctx.server.receivedStop = false;

        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);

        final nav = Navigator.of(tester.element(find.byType(NgChatView)));
        unawaited(
          nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);

        // Pop back and test 3) dispose.
        nav.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        ctx.sink.firstPlayStarted = Completer<void>();
        ctx.server.stopFrameReceived = Completer<void>();
        ctx.server.receivedStop = false;

        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => ctx.sink.firstPlayStarted.isCompleted);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpUntil(tester, () => ctx.server.stopFrameReceived.isCompleted);
        expect(ctx.server.receivedStop, isTrue);

        await tester.runAsync(ctx.cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );
  });

  test('streaming TTS l10n keys are translated in every locale', () {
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
      expect(l10n.ng_h1vs_streaming_tts_speaking, isNotEmpty);
      expect(
        l10n.ng_h1vs_streaming_tts_speaking,
        isNot(en.ng_h1vs_streaming_tts_speaking),
        reason: 'Untranslated speaking label for $locale',
      );
      expect(l10n.ng_h1vs_stop_speaking, isNotEmpty);
      expect(
        l10n.ng_h1vs_stop_speaking,
        isNot(en.ng_h1vs_stop_speaking),
        reason: 'Untranslated stop label for $locale',
      );
    }
  });
}
