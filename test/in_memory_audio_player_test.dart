// Deterministic concurrency, lifecycle, timeout, and loopback HTTP security
// regression tests for InMemoryLoopbackAudioServer and
// AudioplayersInMemorySink.
//
// NOTE: These tests use a fake AudioPlayer (`_FakeAudioPlayer`) to inject
// deterministic async interleavings and Completer gates; they verify Dart-side
// lifecycle, serialization, cleanup, and real loopback HTTP behavior, NOT
// native OS audio decoding/hardware output.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import 'package:hermes_android/core/services/in_memory_audio_player.dart';

class _RealLoopbackHttpOverrides extends HttpOverrides {}

class _GatedCancelSubscription<T> implements StreamSubscription<T> {
  _GatedCancelSubscription(this._inner, this._cancelGateProvider);

  final StreamSubscription<T> _inner;
  final Completer<void>? Function() _cancelGateProvider;
  Future<void>? _cancelFuture;

  @override
  Future<void> cancel() {
    return _cancelFuture ??= () async {
      final gate = _cancelGateProvider();
      if (gate != null) {
        await gate.future;
      }
      await _inner.cancel();
    }();
  }

  @override
  Future<E> asFuture<E>([E? futureValue]) => _inner.asFuture<E>(futureValue);

  @override
  bool get isPaused => _inner.isPaused;

  @override
  void onData(void Function(T data)? handleData) => _inner.onData(handleData);

  @override
  void onDone(void Function()? handleDone) => _inner.onDone(handleDone);

  @override
  void onError(Function? handleError) => _inner.onError(handleError);

  @override
  void pause([Future<void>? resumeSignal]) => _inner.pause(resumeSignal);

  @override
  void resume() => _inner.resume();
}

class _GatedCancelStream<T> extends Stream<T> {
  _GatedCancelStream(this._source, this._cancelGateProvider);

  final Stream<T> _source;
  final Completer<void>? Function() _cancelGateProvider;

  @override
  bool get isBroadcast => _source.isBroadcast;

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final inner = _source.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
    return _GatedCancelSubscription<T>(inner, _cancelGateProvider);
  }
}

/// Fake native [AudioPlayer] with per-call Completer gates and event recording
/// so async races between `play`, `stop`, `dispose`, and stream cancellation
/// can be reproduced deterministically.
class _FakeAudioPlayer extends Fake implements AudioPlayer {
  _FakeAudioPlayer();

  final StreamController<void> completeController =
      StreamController<void>.broadcast();
  final StreamController<PlayerState> stateController =
      StreamController<PlayerState>.broadcast();

  final List<String> events = [];
  final List<Source> playedSources = [];
  final List<Completer<void>?> playGates = [];
  final List<Completer<void>?> stopGates = [];

  Completer<void>? completeCancelGate;
  Completer<void>? stateCancelGate;
  Completer<void>? disposeGate;

  int playCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  Completer<void>? _nextPlayStarted;

  Future<void> waitForNextPlay() {
    final c = _nextPlayStarted = Completer<void>();
    return c.future;
  }

  void emitComplete() => completeController.add(null);

  void emitState(PlayerState state) => stateController.add(state);

  @override
  Stream<void> get onPlayerComplete =>
      _GatedCancelStream<void>(completeController.stream, () {
        final gate = completeCancelGate;
        completeCancelGate = null;
        return gate;
      });

  @override
  Stream<PlayerState> get onPlayerStateChanged =>
      _GatedCancelStream<PlayerState>(stateController.stream, () {
        final gate = stateCancelGate;
        stateCancelGate = null;
        return gate;
      });

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    final callIndex = ++playCalls;
    playedSources.add(source);
    events.add('play:$callIndex');
    final waiter = _nextPlayStarted;
    if (waiter != null && !waiter.isCompleted) {
      _nextPlayStarted = null;
      waiter.complete();
    }
    final gate = playGates.isNotEmpty ? playGates.removeAt(0) : null;
    if (gate != null) {
      await gate.future;
    }
    events.add('play_resolved:$callIndex');
  }

  @override
  Future<void> stop() async {
    final callIndex = ++stopCalls;
    events.add('stop:$callIndex');
    final gate = stopGates.isNotEmpty ? stopGates.removeAt(0) : null;
    if (gate != null) {
      await gate.future;
    }
    events.add('stop_resolved:$callIndex');
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    events.add('dispose:$disposeCalls');
    final gate = disposeGate;
    disposeGate = null;
    if (gate != null) {
      await gate.future;
    }
    await completeController.close();
    await stateController.close();
  }
}

Future<({int statusCode, HttpHeaders headers, List<int> body})> _httpRequest(
  HttpClient client,
  String method,
  Uri uri, {
  Map<String, String> headers = const {},
}) async {
  final req = await client.openUrl(method, uri);
  headers.forEach(req.headers.set);
  final res = await req.close();
  final body = await res.fold<List<int>>(
    [],
    (acc, chunk) => acc..addAll(chunk),
  );
  return (statusCode: res.statusCode, headers: res.headers, body: body);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? savedHttpOverrides;

  setUp(() {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = _RealLoopbackHttpOverrides();
  });

  tearDown(() {
    HttpOverrides.global = savedHttpOverrides;
  });

  group('InMemoryLoopbackAudioServer concurrency and HTTP security', () {
    test(
      'concurrent stage() calls perform single-flight bind and do not leak an HttpServer listener',
      () async {
        final server = InMemoryLoopbackAudioServer();
        addTearDown(server.dispose);

        final bytes1 = Uint8List.fromList([1, 2, 3, 4]);
        final bytes2 = Uint8List.fromList([5, 6, 7, 8]);

        final uris = await Future.wait([
          server.stage(bytes1, mimeType: 'audio/wav'),
          server.stage(bytes2, mimeType: 'audio/wav'),
        ]);

        expect(uris[0].host, '127.0.0.1');
        expect(uris[1].host, '127.0.0.1');
        expect(
          uris[0].port,
          uris[1].port,
          reason: 'Concurrent stage() must reuse one single-flight HttpServer',
        );
        expect(uris[0].path, isNot(uris[1].path));

        await server.dispose();
        expect(server.isRunning, isFalse);
        expect(server.hasBufferedBytes, isFalse);

        for (final port in {uris[0].port, uris[1].port}) {
          await expectLater(
            Socket.connect(
              InternetAddress.loopbackIPv4,
              port,
              timeout: const Duration(milliseconds: 500),
            ),
            throwsA(isA<SocketException>()),
            reason:
                'Port $port must be closed after dispose() (no leaked listener)',
          );
        }
      },
    );

    test(
      'loopback HTTP enforces 127.0.0.1, 128-bit nonce, GET/HEAD/range semantics, buffer isolation, and erase on dispose',
      () async {
        final server = InMemoryLoopbackAudioServer();
        addTearDown(server.dispose);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        final payload = Uint8List.fromList(List.generate(64, (i) => i));
        final uri1 = await server.stage(payload, mimeType: 'audio/wav');
        expect(uri1.scheme, 'http');
        expect(uri1.host, '127.0.0.1');
        expect(uri1.path, matches(RegExp(r'^/a/[0-9a-f]{32}\.wav$')));

        // Mutating caller's buffer after stage() must not corrupt staged audio.
        payload[0] = 0xFF;

        // HEAD without Range -> 200, no body, no-store, Accept-Ranges: bytes.
        final headFull = await _httpRequest(client, 'HEAD', uri1);
        expect(headFull.statusCode, HttpStatus.ok);
        expect(headFull.body, isEmpty);
        expect(
          headFull.headers.value(HttpHeaders.contentTypeHeader),
          'audio/wav',
        );
        expect(headFull.headers.value(HttpHeaders.acceptRangesHeader), 'bytes');
        expect(
          headFull.headers.value(HttpHeaders.cacheControlHeader),
          'no-store',
        );
        expect(headFull.headers.contentLength, 64);

        // HEAD with Range -> 206, empty body, exact Content-Range & length.
        final headRange = await _httpRequest(
          client,
          'HEAD',
          uri1,
          headers: {HttpHeaders.rangeHeader: 'bytes=0-9'},
        );
        expect(headRange.statusCode, HttpStatus.partialContent);
        expect(headRange.body, isEmpty);
        expect(
          headRange.headers.value(HttpHeaders.contentRangeHeader),
          'bytes 0-9/64',
        );
        expect(headRange.headers.contentLength, 10);

        // Full GET still sees original byte 0 (0, not 0xFF).
        final getFull = await _httpRequest(client, 'GET', uri1);
        expect(getFull.statusCode, HttpStatus.ok);
        expect(getFull.body.length, 64);
        expect(getFull.body.first, 0);

        // Suffix range bytes=-4 -> last 4 bytes.
        final getSuffix = await _httpRequest(
          client,
          'GET',
          uri1,
          headers: {HttpHeaders.rangeHeader: 'bytes=-4'},
        );
        expect(getSuffix.statusCode, HttpStatus.partialContent);
        expect(
          getSuffix.headers.value(HttpHeaders.contentRangeHeader),
          'bytes 60-63/64',
        );
        expect(getSuffix.body, [60, 61, 62, 63]);

        // Open-ended range bytes=60- -> last 4 bytes.
        final getOpen = await _httpRequest(
          client,
          'GET',
          uri1,
          headers: {HttpHeaders.rangeHeader: 'bytes=60-'},
        );
        expect(getOpen.statusCode, HttpStatus.partialContent);
        expect(
          getOpen.headers.value(HttpHeaders.contentRangeHeader),
          'bytes 60-63/64',
        );
        expect(getOpen.body, [60, 61, 62, 63]);

        // Clamped end range bytes=60-999 -> bytes 60-63/64.
        final getClamped = await _httpRequest(
          client,
          'GET',
          uri1,
          headers: {HttpHeaders.rangeHeader: 'bytes=60-999'},
        );
        expect(getClamped.statusCode, HttpStatus.partialContent);
        expect(
          getClamped.headers.value(HttpHeaders.contentRangeHeader),
          'bytes 60-63/64',
        );
        expect(getClamped.body, [60, 61, 62, 63]);

        // Unsatisfiable & inverted ranges -> 416 with Content-Range: bytes */64.
        for (final badRange in ['bytes=100-120', 'bytes=10-5', 'bytes=-0']) {
          final bad = await _httpRequest(
            client,
            'GET',
            uri1,
            headers: {HttpHeaders.rangeHeader: badRange},
          );
          expect(
            bad.statusCode,
            HttpStatus.requestedRangeNotSatisfiable,
            reason: 'Expected 416 for $badRange',
          );
          expect(
            bad.headers.value(HttpHeaders.contentRangeHeader),
            'bytes */64',
          );
        }

        // Multi-range is unsupported -> ignore Range and return 200 full body
        // (RFC 9110 §14.2), never silently truncate to the first range.
        final multiRange = await _httpRequest(
          client,
          'GET',
          uri1,
          headers: {HttpHeaders.rangeHeader: 'bytes=0-1, 4-5'},
        );
        expect(multiRange.statusCode, HttpStatus.ok);
        expect(multiRange.body.length, 64);

        // Non-GET/HEAD methods are rejected with 404.
        for (final method in ['POST', 'PUT', 'DELETE']) {
          final res = await _httpRequest(client, method, uri1);
          expect(res.statusCode, HttpStatus.notFound);
        }

        // Staging a second clip invalidates the first nonce immediately.
        final uri2 = await server.stage(
          Uint8List.fromList([9, 8, 7]),
          mimeType: 'audio/mpeg',
        );
        expect(uri2.path, matches(RegExp(r'^/a/[0-9a-f]{32}\.mp3$')));
        expect(uri2.path, isNot(uri1.path));
        final staleRes = await _httpRequest(client, 'GET', uri1);
        expect(staleRes.statusCode, HttpStatus.notFound);

        // Dispose closes the listener and rejects subsequent stage().
        await server.dispose();
        expect(server.isRunning, isFalse);
        expect(server.hasBufferedBytes, isFalse);
        await expectLater(
          server.stage(Uint8List.fromList([1]), mimeType: 'audio/wav'),
          throwsStateError,
        );
      },
    );

    test(
      'Completer-gated bind executes exactly once across concurrent stage() calls and dispose() during bind closes socket cleanly',
      () async {
        // Part 1: 3 concurrent stage() calls invoke bind exactly once.
        final bindGate = Completer<void>();
        var bindCalls = 0;
        final server = InMemoryLoopbackAudioServer(
          bind: () async {
            bindCalls++;
            await bindGate.future;
            return HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          },
        );
        addTearDown(server.dispose);

        final pending = Future.wait([
          server.stage(Uint8List.fromList([1]), mimeType: 'audio/wav'),
          server.stage(Uint8List.fromList([2]), mimeType: 'audio/wav'),
          server.stage(Uint8List.fromList([3]), mimeType: 'audio/wav'),
        ]);
        await pumpEventQueue();
        expect(bindCalls, 1);

        bindGate.complete();
        final uris = await pending;
        expect(bindCalls, 1);
        expect(uris.map((u) => u.port).toSet(), hasLength(1));
        await server.dispose();

        // Part 2: dispose() while bind is in flight awaits bind and closes socket.
        final bindGate2 = Completer<void>();
        int? boundPort;
        final server2 = InMemoryLoopbackAudioServer(
          bind: () async {
            await bindGate2.future;
            final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
            boundPort = s.port;
            return s;
          },
        );
        final stageFuture = server2.stage(
          Uint8List.fromList([4, 5]),
          mimeType: 'audio/wav',
        );
        final stageError = expectLater(stageFuture, throwsStateError);
        await pumpEventQueue();

        var disposeDone = false;
        final disposeFuture = server2.dispose().whenComplete(() {
          disposeDone = true;
        });
        await pumpEventQueue();
        expect(disposeDone, isFalse);

        bindGate2.complete();
        await Future.wait([disposeFuture, stageError]);
        expect(server2.isRunning, isFalse);
        expect(server2.hasBufferedBytes, isFalse);
        expect(boundPort, isNotNull);
        await expectLater(
          Socket.connect(
            InternetAddress.loopbackIPv4,
            boundPort!,
            timeout: const Duration(milliseconds: 500),
          ),
          throwsA(isA<SocketException>()),
        );
      },
    );

    test(
      'loopback HTTP sanitizes unsafe mimeType values containing CRLF',
      () async {
        final server = InMemoryLoopbackAudioServer();
        addTearDown(server.dispose);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        final uri = await server.stage(
          Uint8List.fromList([1, 2, 3]),
          mimeType: 'audio/wav\r\nX-Injected: evil',
        );
        final res = await _httpRequest(client, 'GET', uri);
        expect(res.statusCode, HttpStatus.ok);
        expect(res.headers.value(HttpHeaders.contentTypeHeader), 'audio/wav');
        expect(res.headers.value('x-injected'), isNull);
      },
    );
  });

  group('AudioplayersInMemorySink concurrency and lifecycle races', () {
    test(
      'stale playSegment finally does not cancel newer play subscriptions or clear newer loopback audio',
      () async {
        final player = _FakeAudioPlayer();
        final playGate1 = Completer<void>();
        player.playGates.add(playGate1);

        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );
        addTearDown(sink.dispose);

        final seg1 = Uint8List.fromList([1, 2, 3, 4]);
        final seg2 = Uint8List.fromList([10, 20, 30, 40, 50]);

        final play1Started = player.waitForNextPlay();
        final f1 = sink.playSegment(seg1, mimeType: 'audio/wav');
        await play1Started;

        // Start play2 while play1 is still awaiting player.play().
        final play2Started = player.waitForNextPlay();
        final f2 = sink.playSegment(seg2, mimeType: 'audio/wav');
        await play2Started;

        final source2 = player.playedSources[1] as UrlSource;
        final uri2 = Uri.parse(source2.url);

        // Now let play1's player.play() resolve so play1 runs its finally block.
        playGate1.complete();
        expect(await f1, HandsFreeSpeechOutcome.canceled);
        await pumpEventQueue();

        // play2's staged audio must still be served by the loopback server.
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final res2 = await _httpRequest(client, 'GET', uri2);
        expect(
          res2.statusCode,
          HttpStatus.ok,
          reason: 'Stale play1 finally must not wipe play2 staged audio',
        );
        expect(res2.body, seg2);

        // play2's completion subscription must still be attached and complete f2.
        expect(
          player.completeController.hasListener,
          isTrue,
          reason: 'Stale play1 finally must not cancel play2 _completeSub',
        );
        player.emitComplete();
        expect(
          await f2.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.completed,
        );
      },
    );

    test(
      'overlapping stop() awaiting subscription cancel does not wipe or stop a replacement play',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );
        addTearDown(sink.dispose);

        final seg1 = Uint8List.fromList([1, 1, 1, 1]);
        final seg2 = Uint8List.fromList([2, 2, 2, 2, 2]);

        // Start play1 and let player.play() settle.
        final play1Started = player.waitForNextPlay();
        final f1 = sink.playSegment(seg1, mimeType: 'audio/wav');
        await play1Started;
        await pumpEventQueue();

        // Gate stop()'s subscription cancel AND player.stop().
        final cancelGate = Completer<void>();
        final stopGate = Completer<void>();
        player.completeCancelGate = cancelGate;
        player.stopGates.add(stopGate);

        final stopFuture = sink.stop();
        await pumpEventQueue();

        // Start play2 while stop() is still awaiting sub cancellation.
        final f2 = sink.playSegment(seg2, mimeType: 'audio/wav');
        await pumpEventQueue();

        // Release stop()'s gates.
        cancelGate.complete();
        stopGate.complete();
        await stopFuture;
        expect(await f1, HandsFreeSpeechOutcome.canceled);

        // Wait until play2 has invoked player.play().
        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (player.playCalls < 2) {
          if (DateTime.now().isAfter(deadline)) {
            fail('play2 never started');
          }
          await pumpEventQueue();
        }

        // Every stop from the earlier stop() must happen BEFORE play2 starts.
        final play2Index = player.events.indexOf('play:2');
        expect(play2Index, greaterThan(0));
        expect(
          player.events
              .sublist(play2Index + 1)
              .where((e) => e.startsWith('stop:')),
          isEmpty,
          reason:
              'Earlier stop() must not invoke player.stop() after play2 starts',
        );

        // play2's staged audio and completion listener must remain intact.
        final uri2 = Uri.parse((player.playedSources[1] as UrlSource).url);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final res2 = await _httpRequest(client, 'GET', uri2);
        expect(res2.statusCode, HttpStatus.ok);
        expect(res2.body, seg2);
        expect(player.completeController.hasListener, isTrue);

        player.emitComplete();
        expect(
          await f2.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.completed,
        );
      },
    );

    test(
      'stop() called while playSegment is awaiting initial teardown prevents stale playback from starting',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );
        addTearDown(sink.dispose);

        // Warm up so _player is initialized.
        final warmPlay = player.waitForNextPlay();
        final warmFuture = sink.playSegment(
          Uint8List.fromList([7, 7]),
          mimeType: 'audio/wav',
        );
        await warmPlay;
        player.emitComplete();
        expect(await warmFuture, HandsFreeSpeechOutcome.completed);

        // Gate the next player.stop() (used during playSegment's setup).
        final setupStopGate = Completer<void>();
        player.stopGates.add(setupStopGate);

        final playFuture = sink.playSegment(
          Uint8List.fromList([9, 9, 9]),
          mimeType: 'audio/wav',
        );
        await pumpEventQueue();

        // External barge-in stop() arrives while playFuture is still setting up.
        final bargeInStop = sink.stop();
        await pumpEventQueue();

        setupStopGate.complete();
        await bargeInStop;
        expect(await playFuture, HandsFreeSpeechOutcome.canceled);

        expect(
          player.playCalls,
          1,
          reason:
              'Stale playSegment must not invoke player.play() after stop()',
        );
      },
    );

    test(
      'stop() called while player.play() is in flight stops native playback after late play() resolution',
      () async {
        final player = _FakeAudioPlayer();
        final playGate = Completer<void>();
        player.playGates.add(playGate);

        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );
        addTearDown(sink.dispose);

        final playStarted = player.waitForNextPlay();
        final playFuture = sink.playSegment(
          Uint8List.fromList([3, 4, 5, 6]),
          mimeType: 'audio/wav',
        );
        await playStarted;

        final uri = Uri.parse((player.playedSources.single as UrlSource).url);

        // Barge-in stop() arrives before player.play() finishes.
        await sink.stop();

        // Staged bytes must already be released.
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final afterStopRes = await _httpRequest(client, 'GET', uri);
        expect(afterStopRes.statusCode, HttpStatus.notFound);

        // Native play() resolves late (after stop() already ran).
        playGate.complete();
        expect(
          await playFuture.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.canceled,
        );
        await pumpEventQueue();

        final resolvedIdx = player.events.indexOf('play_resolved:1');
        expect(resolvedIdx, greaterThanOrEqualTo(0));
        expect(
          player.events
              .sublist(resolvedIdx + 1)
              .where((e) => e.startsWith('stop:')),
          isNotEmpty,
          reason:
              'Late player.play() resolution after stop() must issue a follow-up player.stop()',
        );
      },
    );

    test(
      'concurrent synchronous playSegment calls supersede earlier call without starting stale playback',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );
        addTearDown(sink.dispose);

        // Warm up so _player exists and stop() hits the async player.stop() path.
        final warmPlay = player.waitForNextPlay();
        final warmFuture = sink.playSegment(
          Uint8List.fromList([1, 2]),
          mimeType: 'audio/wav',
        );
        await warmPlay;
        player.emitComplete();
        expect(await warmFuture, HandsFreeSpeechOutcome.completed);

        final setupStopGate = Completer<void>();
        player.stopGates.add(setupStopGate);

        final seg1 = Uint8List.fromList([11, 12, 13]);
        final seg2 = Uint8List.fromList([21, 22, 23, 24]);

        final f1 = sink.playSegment(seg1, mimeType: 'audio/wav');
        final f2 = sink.playSegment(seg2, mimeType: 'audio/wav');
        await pumpEventQueue();

        setupStopGate.complete();
        expect(
          await f1.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.canceled,
        );

        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (player.playCalls < 2) {
          if (DateTime.now().isAfter(deadline)) {
            fail('seg2 never started');
          }
          await pumpEventQueue();
        }

        // Only seg2 should have invoked player.play() (total 2 including warm-up).
        expect(player.playCalls, 2);
        final uri2 = Uri.parse((player.playedSources.last as UrlSource).url);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final res2 = await _httpRequest(client, 'GET', uri2);
        expect(res2.statusCode, HttpStatus.ok);
        expect(res2.body, seg2);

        player.emitComplete();
        expect(
          await f2.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.completed,
        );
      },
    );

    test(
      'stall timeout after play() stops native playback and releases staged audio',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(milliseconds: 40),
        );
        addTearDown(sink.dispose);

        final outcome = await sink.playSegment(
          Uint8List.fromList([4, 5, 6, 7]),
          mimeType: 'audio/wav',
        );
        expect(outcome, HandsFreeSpeechOutcome.deadline);

        final playIdx = player.events.indexOf('play:1');
        expect(playIdx, greaterThanOrEqualTo(0));
        expect(
          player.events
              .sublist(playIdx + 1)
              .where((e) => e.startsWith('stop:')),
          isNotEmpty,
          reason: 'Deadline must actually call player.stop(), not just resolve',
        );

        final uri = Uri.parse((player.playedSources.single as UrlSource).url);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final res = await _httpRequest(client, 'GET', uri);
        expect(res.statusCode, HttpStatus.notFound);
        expect(player.completeController.hasListener, isFalse);
        expect(player.stateController.hasListener, isFalse);
      },
    );

    test(
      'stall timeout while player.play() is hung resolves deadline, stops native playback, and releases staged audio',
      () async {
        final player = _FakeAudioPlayer();
        final hungPlay = Completer<void>();
        player.playGates.add(hungPlay);

        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(milliseconds: 40),
        );
        addTearDown(sink.dispose);

        final outcome = await sink
            .playSegment(
              Uint8List.fromList([8, 9, 10, 11]),
              mimeType: 'audio/wav',
            )
            .timeout(const Duration(seconds: 2));
        expect(outcome, HandsFreeSpeechOutcome.deadline);

        final playIdx = player.events.indexOf('play:1');
        expect(playIdx, greaterThanOrEqualTo(0));
        expect(
          player.events
              .sublist(playIdx + 1)
              .where((e) => e.startsWith('stop:')),
          isNotEmpty,
          reason: 'Deadline during hung play() must stop native playback',
        );

        final uri = Uri.parse((player.playedSources.single as UrlSource).url);
        final client = HttpClient();
        addTearDown(() => client.close(force: true));
        final res = await _httpRequest(client, 'GET', uri);
        expect(res.statusCode, HttpStatus.notFound);

        // If the hung native play() resolves later, ensure another stop() runs.
        final stopsBeforeLateResolve = player.stopCalls;
        hungPlay.complete();
        await pumpEventQueue();
        expect(player.stopCalls, greaterThan(stopsBeforeLateResolve));
      },
    );

    test(
      'concurrent dispose() during playback cancels active play, closes loopback, and disposes player once',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
        );

        final playStarted = player.waitForNextPlay();
        final playFuture = sink.playSegment(
          Uint8List.fromList([1, 2, 3, 4]),
          mimeType: 'audio/wav',
        );
        await playStarted;

        final uri = Uri.parse((player.playedSources.single as UrlSource).url);
        final disposeGate = Completer<void>();
        player.disposeGate = disposeGate;

        final d1 = sink.dispose();
        var d2Done = false;
        final d2 = sink.dispose().whenComplete(() => d2Done = true);
        await pumpEventQueue();
        expect(
          d2Done,
          isFalse,
          reason: 'Concurrent dispose() must wait for actual teardown',
        );
        disposeGate.complete();
        await Future.wait([d1, d2]);

        expect(await playFuture, HandsFreeSpeechOutcome.canceled);
        expect(player.disposeCalls, 1);

        await expectLater(
          Socket.connect(
            InternetAddress.loopbackIPv4,
            uri.port,
            timeout: const Duration(milliseconds: 500),
          ),
          throwsA(isA<SocketException>()),
        );

        // Post-dispose playSegment is a canceled no-op.
        expect(
          await sink.playSegment(
            Uint8List.fromList([5, 6]),
            mimeType: 'audio/wav',
          ),
          HandsFreeSpeechOutcome.canceled,
        );
        expect(player.playCalls, 1);
      },
    );

    test(
      'stop() while server.stage() is awaiting bind cancels immediately, never calls player.play(), and clears late staged bytes',
      () async {
        final player = _FakeAudioPlayer();
        final bindGate = Completer<void>();
        late InMemoryLoopbackAudioServer createdLoopback;
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: true,
          stallTimeout: const Duration(seconds: 5),
          createLoopbackServer: () {
            createdLoopback = InMemoryLoopbackAudioServer(
              bind: () async {
                await bindGate.future;
                return HttpServer.bind(InternetAddress.loopbackIPv4, 0);
              },
            );
            return createdLoopback;
          },
        );
        addTearDown(sink.dispose);

        final playFuture = sink.playSegment(
          Uint8List.fromList([9, 8, 7, 6]),
          mimeType: 'audio/wav',
        );
        await pumpEventQueue();

        // stop() arrives before bind finishes.
        await sink.stop();
        expect(
          await playFuture.timeout(const Duration(seconds: 2)),
          HandsFreeSpeechOutcome.canceled,
        );
        expect(player.playCalls, 0);

        // Once bind eventually finishes, late staged bytes must be cleared and
        // player.play() must still never be called.
        bindGate.complete();
        await pumpEventQueue();
        expect(player.playCalls, 0);
        expect(createdLoopback.hasBufferedBytes, isFalse);
      },
    );

    test(
      'BytesSource path (useLoopbackServer: false) completes cleanly and stops player on deadline',
      () async {
        final player = _FakeAudioPlayer();
        final sink = AudioplayersInMemorySink(
          createPlayer: (_) => player,
          useLoopbackServer: false,
          stallTimeout: const Duration(milliseconds: 40),
        );
        addTearDown(sink.dispose);

        // Normal completion with BytesSource.
        final p1 = player.waitForNextPlay();
        final f1 = sink.playSegment(
          Uint8List.fromList([1, 2, 3]),
          mimeType: 'audio/mpeg',
        );
        await p1;
        expect(player.playedSources.single, isA<BytesSource>());
        player.emitComplete();
        expect(await f1, HandsFreeSpeechOutcome.completed);

        // Stall timeout stops player on BytesSource path too.
        final f2 = sink.playSegment(
          Uint8List.fromList([4, 5, 6]),
          mimeType: 'audio/mpeg',
        );
        expect(await f2, HandsFreeSpeechOutcome.deadline);
        final play2Idx = player.events.indexOf('play:2');
        expect(play2Idx, greaterThanOrEqualTo(0));
        expect(
          player.events
              .sublist(play2Idx + 1)
              .where((e) => e.startsWith('stop:')),
          isNotEmpty,
        );
      },
    );
  });
}
