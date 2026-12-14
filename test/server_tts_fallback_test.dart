// Wire-shape, capability-gating, barge-in and widget tests for non-streaming
// server TTS fallback (`POST /api/audio/speak`) and ElevenLabs voice listing
// (`GET /api/audio/elevenlabs/voices`).
//
// Contract authority (Hermes Agent v1.0.0):
// - hermes-agent/hermes_cli/web_routers/audio.py:223-296 (GET /api/audio/elevenlabs/voices)
// - hermes-agent/hermes_cli/web_routers/audio.py:298-353 (POST /api/audio/speak)
// - hermes-agent/hermes_cli/web_models.py:275-276 (TTSSpeakRequest)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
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
  Future<void> dispose() => stop();
}

class _FakeDeviceSpeaker implements VoiceReplySpeaker {
  final List<String> spoken = [];
  int stopCount = 0;

  @override
  Future<bool> prepare() async => true;

  @override
  Future<HandsFreeSpeechOutcome> speak(
    String text, {
    required bool Function() isCurrent,
  }) async {
    spoken.add(text);
    return HandsFreeSpeechOutcome.completed;
  }

  @override
  Future<void> stop() async => stopCount++;
}

class _FakeServerTtsHost {
  _FakeServerTtsHost._(this._server);

  final HttpServer _server;
  int speakStreamStatus = 404;
  bool sendStreamFallbackFrame = false;
  int speakRouteStatus = 200;
  int elevenLabsStatus = 200;
  String speakMimeType = 'audio/mpeg';
  String speakProvider = 'edge';
  Uint8List speakAudioBytes = Uint8List.fromList([
    0x49,
    0x44,
    0x33,
    0x03,
    0x00,
  ]);
  Completer<void>? holdSpeakResponse;
  Map<String, dynamic> elevenLabsBody = {
    'available': true,
    'voices': [
      {'voice_id': 'voice_1', 'name': 'Rachel', 'label': 'Rachel (premade)'},
    ],
  };

  final List<Map<String, dynamic>> speakRequests = [];
  final List<Map<String, String>> elevenLabsQueries = [];
  int speakStreamAttempts = 0;

  int get port => _server.port;

  DashboardClient createDashboard({String? gatewayProfile}) => DashboardClient(
    host: '127.0.0.1',
    port: _server.port,
    proxied: true,
    gatewayProfile: gatewayProfile,
  );

  static Future<_FakeServerTtsHost> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final host = _FakeServerTtsHost._(server);
    unawaited(host._serve());
    return host;
  }

  Future<void> _serve() async {
    await for (final req in _server) {
      final path = req.uri.path;
      if (path == '/api/auth/ws-ticket' && req.method == 'POST') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ticket': 'srv-ticket-1', 'ttl_seconds': 30}));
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
      if (path == '/api/audio/speak-stream') {
        speakStreamAttempts++;
        if (speakStreamStatus != 101) {
          req.response
            ..statusCode = speakStreamStatus
            ..write('Not Found');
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
        unawaited(() async {
          await for (final msg in ws) {
            if (msg is String && sendStreamFallbackFrame) {
              ws.add(jsonEncode({'type': 'fallback'}));
              await ws.close();
              return;
            }
          }
        }());
        continue;
      }
      if (path == '/api/audio/speak' && req.method == 'POST') {
        try {
          final raw = await utf8.decoder.bind(req).join();
          speakRequests.add({
            'query': req.uri.queryParameters,
            'body': raw.isEmpty ? null : jsonDecode(raw),
          });
          final hold = holdSpeakResponse;
          if (hold != null && !hold.isCompleted) {
            await hold.future;
          }
          req.response.statusCode = speakRouteStatus;
          req.response.headers.contentType = ContentType.json;
          if (speakRouteStatus == 200) {
            final b64 = base64Encode(speakAudioBytes);
            req.response.write(
              jsonEncode({
                'ok': true,
                'data_url': 'data:$speakMimeType;base64,$b64',
                'mime_type': speakMimeType,
                'provider': speakProvider,
              }),
            );
          } else {
            req.response.write(jsonEncode({'detail': 'Not Found'}));
          }
          await req.response.close();
        } catch (_) {}
        continue;
      }
      if (path == '/api/audio/elevenlabs/voices' && req.method == 'GET') {
        elevenLabsQueries.add(
          Map<String, String>.from(req.uri.queryParameters),
        );
        req.response.statusCode = elevenLabsStatus;
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode(
            elevenLabsStatus == 200 ? elevenLabsBody : {'detail': 'Not Found'},
          ),
        );
        await req.response.close();
        continue;
      }
      req.response.statusCode = 404;
      await req.response.close();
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

  group('parseAudioDataUrl bounds and validation', () {
    test('decodes valid audio data URLs and enforces size cap', () {
      final raw = Uint8List.fromList([1, 2, 3, 4]);
      final url = 'data:audio/ogg;base64,${base64Encode(raw)}';
      final parsed = GatewayAudioTransport.parseAudioDataUrl(url);
      expect(parsed, isNotNull);
      expect(parsed!.mimeType, 'audio/ogg');
      expect(parsed.bytes, raw);

      // Rejects payloads exceeding maxBytes.
      expect(GatewayAudioTransport.parseAudioDataUrl(url, maxBytes: 2), isNull);
      // Rejects malformed or non-base64 data URLs.
      expect(GatewayAudioTransport.parseAudioDataUrl('https://bad'), isNull);
      expect(
        GatewayAudioTransport.parseAudioDataUrl('data:audio/mpeg,plain'),
        isNull,
      );
      expect(
        GatewayAudioTransport.parseAudioDataUrl('data:audio/mpeg;base64,!!!'),
        isNull,
      );
    });
  });

  group('POST /api/audio/speak fallback and ElevenLabs voices wire tests', () {
    late _FakeServerTtsHost host;
    late DashboardClient dashboard;
    late GatewayAudioTransport transport;

    setUp(() async {
      host = await _FakeServerTtsHost.start();
    });

    tearDown(() async {
      transport.dispose();
      dashboard.close();
      await host.close();
    });

    test(
      'falls back to POST /api/audio/speak when /api/audio/speak-stream is 404',
      () async {
        host.speakStreamStatus = 404;
        host.speakRouteStatus = 200;
        dashboard = host.createDashboard(gatewayProfile: 'work');
        transport = GatewayAudioTransport(
          connectionId: 'srv-tts-1',
          dashboard: dashboard,
          profile: 'work',
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final deviceFallback = _FakeDeviceSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: deviceFallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final outcome = await speaker.speak(
          '  Speak via server route.  ',
          isCurrent: () => true,
        );
        expect(outcome, HandsFreeSpeechOutcome.completed);
        expect(transport.capabilities.ttsStreamSupported, isFalse);
        expect(transport.capabilities.serverSpeakSupported, isTrue);
        expect(host.speakRequests, hasLength(1));
        expect(host.speakRequests.single['query'], {'profile': 'work'});
        expect(host.speakRequests.single['body'], {
          'text': 'Speak via server route.',
        });
        expect(sink.played, hasLength(1));
        expect(sink.played.single.mimeType, 'audio/mpeg');
        expect(sink.played.single.bytes, host.speakAudioBytes);
        expect(deviceFallback.spoken, isEmpty);
      },
    );

    test(
      'falls back to POST /api/audio/speak when stream returns {"type": "fallback"}',
      () async {
        host.speakStreamStatus = 101;
        host.sendStreamFallbackFrame = true;
        host.speakMimeType = 'audio/ogg';
        dashboard = host.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'srv-tts-fallback-frame',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final deviceFallback = _FakeDeviceSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: deviceFallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        final outcome = await speaker.speak(
          'Fallback to POST speak.',
          isCurrent: () => true,
        );
        expect(outcome, HandsFreeSpeechOutcome.completed);
        expect(host.speakRequests, hasLength(1));
        expect(sink.played.single.mimeType, 'audio/ogg');
        expect(deviceFallback.spoken, isEmpty);
      },
    );

    test(
      'older gateway (404 on both stream and /api/audio/speak) caches both and uses device TTS without re-probing',
      () async {
        host.speakStreamStatus = 404;
        host.speakRouteStatus = 404;
        dashboard = host.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'srv-tts-old',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final deviceFallback = _FakeDeviceSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: deviceFallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        expect(
          await speaker.speak('First older turn.', isCurrent: () => true),
          HandsFreeSpeechOutcome.completed,
        );
        expect(transport.capabilities.ttsStreamSupported, isFalse);
        expect(transport.capabilities.serverSpeakSupported, isFalse);
        expect(deviceFallback.spoken, ['First older turn.']);
        expect(sink.played, isEmpty);

        // Second turn skips both missing routes cleanly.
        expect(
          await speaker.speak('Second older turn.', isCurrent: () => true),
          HandsFreeSpeechOutcome.completed,
        );
        expect(host.speakStreamAttempts, 1);
        expect(host.speakRequests, hasLength(1));
        expect(deviceFallback.spoken, [
          'First older turn.',
          'Second older turn.',
        ]);
      },
    );

    test(
      'barge-in while POST /api/audio/speak is in flight suppresses stale playback',
      () async {
        host.speakStreamStatus = 404;
        final hold = host.holdSpeakResponse = Completer<void>();
        dashboard = host.createDashboard();
        transport = GatewayAudioTransport(
          connectionId: 'srv-tts-barge',
          dashboard: dashboard,
          useSubprotocolTicket: true,
        );
        final sink = _FakeSegmentSink();
        final deviceFallback = _FakeDeviceSpeaker();
        final speaker = GatewayStreamingTtsSpeaker(
          transportProvider: () => transport,
          fallback: deviceFallback,
          sink: sink,
        );
        addTearDown(speaker.dispose);

        var current = true;
        final speakFuture = speaker.speak(
          'Cancel before HTTP returns.',
          isCurrent: () => current,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // User barges in before the synthesis POST finishes.
        current = false;
        await speaker.stop();
        hold.complete();

        expect(await speakFuture, HandsFreeSpeechOutcome.canceled);
        expect(sink.played, isEmpty);
        expect(deviceFallback.spoken, isEmpty);
      },
    );

    test(
      'GET /api/audio/elevenlabs/voices parses voices, unauthorized state and 404 caching',
      () async {
        dashboard = host.createDashboard(gatewayProfile: 'studio');
        transport = GatewayAudioTransport(
          connectionId: 'el-1',
          dashboard: dashboard,
          profile: 'studio',
          useSubprotocolTicket: true,
        );

        final ok = await transport.fetchElevenLabsVoices();
        expect(ok, isNotNull);
        expect(ok!.available, isTrue);
        expect(ok.voices, hasLength(1));
        expect(ok.voices.single.voiceId, 'voice_1');
        expect(ok.voices.single.name, 'Rachel');
        expect(ok.voices.single.label, 'Rachel (premade)');
        expect(host.elevenLabsQueries.single, {'profile': 'studio'});

        // Unauthorized shape from audio.py:270
        host.elevenLabsBody = {
          'available': false,
          'voices': <Object>[],
          'error': 'unauthorized',
        };
        final unauth = await transport.fetchElevenLabsVoices();
        expect(unauth, isNotNull);
        expect(unauth!.available, isFalse);
        expect(unauth.voices, isEmpty);
        expect(unauth.error, 'unauthorized');

        // Older gateway 404 caches unsupported.
        host.elevenLabsStatus = 404;
        expect(await transport.fetchElevenLabsVoices(), isNull);
        expect(transport.capabilities.elevenLabsVoicesSupported, isFalse);
        final count = host.elevenLabsQueries.length;
        expect(await transport.fetchElevenLabsVoices(), isNull);
        expect(host.elevenLabsQueries.length, count);
      },
    );
  });

  group('NgChatView server TTS fallback widget test', () {
    const ttsChannel = MethodChannel('flutter_tts');

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ttsChannel, (call) async {
            return switch (call.method) {
              'getMaxSpeechInputLength' => 4000,
              _ => 1,
            };
          });
    });

    tearDown(() {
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

    testWidgets(
      'Read aloud uses POST /api/audio/speak when streaming WS is 404 and Stop cancels playback',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final host = (await tester.runAsync(_FakeServerTtsHost.start))!;
        host.speakStreamStatus = 404;
        host.speakRouteStatus = 200;
        final dashboard = host.createDashboard();
        final conn = SavedConnection(
          id: 'ng-srv-tts',
          label: 'Test',
          host: '127.0.0.1',
          port: host.port,
          apiKey: 'test-key',
        );
        final gateway = _StubGateway(conn, dashboard: dashboard);
        final chat = NgChatController(gateway, sessionId: 's1')
          ..debugApplyHistory(const [
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Server fallback reply.'},
          ]);
        final sink = _FakeSegmentSink()..gated = true;
        final voice = FakeVoiceComposerAdapter();

        var cleaned = false;
        Future<void> cleanup() async {
          if (cleaned) return;
          cleaned = true;
          chat.dispose();
          gateway.dispose();
          await host.close();
        }

        addTearDown(cleanup);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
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

        await tester.tap(find.byTooltip('Read aloud'));
        await tester.pump();
        await pumpUntil(tester, () => sink.firstPlayStarted.isCompleted);

        expect(host.speakRequests, hasLength(1));
        expect(sink.played.single.mimeType, 'audio/mpeg');
        expect(sink.played.single.bytes, host.speakAudioBytes);
        expect(find.byTooltip('Stop'), findsOneWidget);

        await tester.tap(find.byTooltip('Stop'));
        await tester.pump();
        expect(sink.stopCount, greaterThanOrEqualTo(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(cleanup);
        await tester.pump(const Duration(seconds: 16));
      },
    );
  });
}
