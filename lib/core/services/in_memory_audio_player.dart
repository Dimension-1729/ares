// In-memory audio playback for streaming PCM WAV segments and server TTS bytes.
//
// Audio bytes are never written to disk or logged on any platform:
// - Android & Windows use `audioplayers`'s in-memory `BytesSource`.
// - iOS, macOS & Linux (where `audioplayers` `BytesSource` would write a temp
//   file under `getTemporaryDirectory()`) play via an ephemeral loopback HTTP
//   server serving strictly from RAM with a random 128-bit token path and
//   full HTTP byte-range (`206 Partial Content`) support for AVPlayer/GStreamer.
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import '../parked_automotive.dart';

/// Builds a finite-length little-endian RIFF/WAVE buffer wrapping signed
/// 16-bit PCM [pcmS16Le] in memory.
Uint8List buildPcmWavBytes(
  Uint8List pcmS16Le, {
  required int sampleRate,
  int channels = 1,
}) {
  final safeRate = sampleRate.clamp(8000, 96000);
  final safeChannels = channels.clamp(1, 2);
  final frameAlign = safeChannels * 2;
  final usableBytes = pcmS16Le.length - (pcmS16Le.length % frameAlign);
  final byteRate = safeRate * frameAlign;
  final totalSize = 44 + usableBytes;

  final out = Uint8List(totalSize);
  final view = ByteData.sublistView(out);

  // "RIFF"
  out[0] = 0x52;
  out[1] = 0x49;
  out[2] = 0x46;
  out[3] = 0x46;
  view.setUint32(4, 36 + usableBytes, Endian.little);
  // "WAVE"
  out[8] = 0x57;
  out[9] = 0x41;
  out[10] = 0x56;
  out[11] = 0x45;
  // "fmt "
  out[12] = 0x66;
  out[13] = 0x6D;
  out[14] = 0x74;
  out[15] = 0x20;
  view.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  view.setUint16(20, 1, Endian.little); // PCM format = 1
  view.setUint16(22, safeChannels, Endian.little);
  view.setUint32(24, safeRate, Endian.little);
  view.setUint32(28, byteRate, Endian.little);
  view.setUint16(32, frameAlign, Endian.little);
  view.setUint16(34, 16, Endian.little); // bits per sample
  // "data"
  out[36] = 0x64;
  out[37] = 0x61;
  out[38] = 0x74;
  out[39] = 0x61;
  view.setUint32(40, usableBytes, Endian.little);
  if (usableBytes > 0) {
    out.setRange(44, 44 + usableBytes, pcmS16Le, 0);
  }
  return out;
}

class _StagedAudioClip {
  _StagedAudioClip({
    required this.path,
    required this.bytes,
    required this.mimeType,
  });

  final String path;
  final Uint8List bytes;
  final String mimeType;
}

/// Ephemeral loopback HTTP server that serves a single in-memory audio clip
/// over `http://127.0.0.1:<port>/a/<nonce>.<ext>` so platforms whose audio
/// plugin lacks an in-memory byte source never write audio to disk.
class InMemoryLoopbackAudioServer {
  InMemoryLoopbackAudioServer({
    @visibleForTesting Future<HttpServer> Function()? bind,
  }) : _bind = bind ?? _defaultBind;

  static Future<HttpServer> _defaultBind() =>
      HttpServer.bind(InternetAddress.loopbackIPv4, 0);

  static final RegExp _safeMimePattern = RegExp(r'^[a-z0-9.+-]+/[a-z0-9.+-]+$');

  final Future<HttpServer> Function() _bind;
  HttpServer? _server;
  Future<HttpServer>? _binding;
  Future<void>? _disposeFuture;
  _StagedAudioClip? _clip;
  bool _disposed = false;
  final Random _random = Random.secure();

  @visibleForTesting
  bool get isRunning => _server != null;

  @visibleForTesting
  bool get hasBufferedBytes => _clip != null;

  String _randomNonce() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static String _sanitizeMimeType(String mimeType) {
    final normalized = mimeType.split(';').first.trim().toLowerCase();
    return _safeMimePattern.hasMatch(normalized) ? normalized : 'audio/wav';
  }

  static String _extensionForMime(String mimeType) {
    final normalized = _sanitizeMimeType(mimeType);
    return switch (normalized) {
      'audio/wav' || 'audio/wave' || 'audio/x-wav' => 'wav',
      'audio/mpeg' || 'audio/mp3' => 'mp3',
      'audio/ogg' => 'ogg',
      'audio/flac' => 'flac',
      'audio/mp4' || 'audio/m4a' || 'audio/x-m4a' => 'm4a',
      _ => 'wav',
    };
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static void _eraseClip(_StagedAudioClip? clip) {
    if (clip == null) return;
    clip.bytes.fillRange(0, clip.bytes.length, 0);
  }

  Future<HttpServer> _ensureServer() {
    if (_disposed) {
      return Future<HttpServer>.error(
        StateError('InMemoryLoopbackAudioServer is disposed'),
      );
    }
    final existing = _server;
    if (existing != null) return Future<HttpServer>.value(existing);
    final inFlight = _binding;
    if (inFlight != null) return inFlight;

    final future = () async {
      HttpServer? bound;
      try {
        bound = await _bind();
        if (_disposed) {
          try {
            await bound.close(force: true);
          } catch (_) {}
          throw StateError('InMemoryLoopbackAudioServer is disposed');
        }
        _server = bound;
        unawaited(_serve(bound));
        return bound;
      } catch (_) {
        if (bound != null && !identical(_server, bound)) {
          try {
            await bound.close(force: true);
          } catch (_) {}
        }
        rethrow;
      } finally {
        _binding = null;
      }
    }();
    _binding = future;
    return future;
  }

  /// Stores [bytes] in memory and returns its one-clip loopback URL.
  Future<Uri> stage(Uint8List bytes, {required String mimeType}) async {
    if (_disposed) {
      throw StateError('InMemoryLoopbackAudioServer is disposed');
    }
    final server = await _ensureServer();
    if (_disposed) {
      throw StateError('InMemoryLoopbackAudioServer is disposed');
    }
    final safeMime = _sanitizeMimeType(mimeType);
    final ext = _extensionForMime(safeMime);
    final path = '/a/${_randomNonce()}.$ext';
    // Copy into an owned buffer so caller mutations cannot affect playback and
    // clear()/dispose() can zero-fill staged RAM without mutating caller memory.
    final copy = Uint8List.fromList(bytes);
    final previous = _clip;
    _clip = _StagedAudioClip(path: path, bytes: copy, mimeType: safeMime);
    _eraseClip(previous);
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: server.port,
      path: path,
    );
  }

  /// Drops any staged audio bytes from memory immediately.
  ///
  /// When [ifUri] is provided, only clears if the staged clip matches [ifUri]'s
  /// path so stale cleanup cannot erase a newer clip.
  void clear({Uri? ifUri}) {
    final clip = _clip;
    if (clip == null) return;
    if (ifUri != null && clip.path != ifUri.path) return;
    _clip = null;
    _eraseClip(clip);
  }

  Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      unawaited(_handleRequest(request));
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final path = request.uri.path;
      final clip = _clip;
      if (clip == null ||
          !_constantTimeEquals(path, clip.path) ||
          (request.method != 'GET' && request.method != 'HEAD')) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentLength = 0;
        await request.response.close();
        return;
      }
      final bytes = clip.bytes;
      final total = bytes.length;
      final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      request.response.headers
        ..set(HttpHeaders.contentTypeHeader, clip.mimeType)
        ..set(HttpHeaders.acceptRangesHeader, 'bytes')
        ..set(HttpHeaders.cacheControlHeader, 'no-store');

      if (rangeHeader != null &&
          rangeHeader.length >= 6 &&
          rangeHeader.substring(0, 6).toLowerCase() == 'bytes=') {
        final spec = rangeHeader.substring(6).trim();
        // Multi-range responses (multipart/byteranges) are not supported;
        // ignore multi-range headers and serve full 200 per RFC 9110 §14.2.
        if (!spec.contains(',')) {
          final parsed = _parseByteRange(spec, total);
          if (parsed == null) {
            request.response
              ..statusCode = HttpStatus.requestedRangeNotSatisfiable
              ..headers.set(HttpHeaders.contentRangeHeader, 'bytes */$total')
              ..headers.contentLength = 0;
            await request.response.close();
            return;
          }
          final (start, end) = parsed;
          final sliceLength = end - start + 1;
          request.response
            ..statusCode = HttpStatus.partialContent
            ..headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-$end/$total',
            )
            ..headers.contentLength = sliceLength;
          if (request.method == 'GET') {
            request.response.add(Uint8List.sublistView(bytes, start, end + 1));
          }
          await request.response.close();
          return;
        }
      }

      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentLength = total;
      if (request.method == 'GET') {
        request.response.add(bytes);
      }
      await request.response.close();
    } catch (_) {
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  static (int, int)? _parseByteRange(String spec, int total) {
    if (total <= 0) return null;
    final first = spec.trim();
    final dash = first.indexOf('-');
    if (dash < 0) return null;
    final left = first.substring(0, dash).trim();
    final right = first.substring(dash + 1).trim();
    int start;
    int end;
    if (left.isEmpty) {
      final suffix = int.tryParse(right);
      if (suffix == null || suffix <= 0) return null;
      start = (total - suffix).clamp(0, total - 1);
      end = total - 1;
    } else {
      final parsedStart = int.tryParse(left);
      if (parsedStart == null || parsedStart < 0 || parsedStart >= total) {
        return null;
      }
      start = parsedStart;
      if (right.isEmpty) {
        end = total - 1;
      } else {
        final parsedEnd = int.tryParse(right);
        if (parsedEnd == null || parsedEnd < start) return null;
        end = parsedEnd.clamp(start, total - 1);
      }
    }
    return (start, end);
  }

  /// Clears staged bytes and closes the loopback server.
  Future<void> dispose() {
    return _disposeFuture ??= _disposeInternal();
  }

  Future<void> _disposeInternal() async {
    _disposed = true;
    clear();
    final binding = _binding;
    if (binding != null) {
      try {
        await binding;
      } catch (_) {}
    }
    final server = _server;
    _server = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {}
    }
  }
}

/// Injectable playback seam for in-memory encoded audio clips (WAV, MP3, OGG,
/// FLAC). Tests replace this to verify chunk ordering and instant barge-in
/// without touching a native audio device.
abstract interface class InMemoryAudioSegmentSink {
  /// Plays one encoded audio clip and resolves when it completes, is cancelled
  /// by [stop], or fails.
  Future<HandsFreeSpeechOutcome> playSegment(
    Uint8List bytes, {
    required String mimeType,
  });

  /// Stops active playback immediately and clears any staged bytes.
  Future<void> stop();

  /// Releases the player and any loopback resources.
  Future<void> dispose();
}

class _ActivePlay {
  _ActivePlay(this.generation);

  final int generation;
  final Completer<HandsFreeSpeechOutcome> outcome =
      Completer<HandsFreeSpeechOutcome>();
  StreamSubscription<void>? completeSub;
  StreamSubscription<PlayerState>? stateSub;
  Timer? stallTimer;
  Uri? stagedUri;
  Future<void>? _releaseFuture;

  void complete(HandsFreeSpeechOutcome result) {
    stallTimer?.cancel();
    stallTimer = null;
    if (!outcome.isCompleted) {
      outcome.complete(result);
    }
  }

  void cancelTimerAndClearStaged(InMemoryLoopbackAudioServer? loopback) {
    stallTimer?.cancel();
    stallTimer = null;
    final uri = stagedUri;
    stagedUri = null;
    if (uri != null) {
      loopback?.clear(ifUri: uri);
    }
  }

  Future<void> releaseResources(InMemoryLoopbackAudioServer? loopback) {
    return _releaseFuture ??= _releaseInternal(loopback);
  }

  Future<void> _releaseInternal(InMemoryLoopbackAudioServer? loopback) async {
    cancelTimerAndClearStaged(loopback);
    final complete = completeSub;
    completeSub = null;
    final state = stateSub;
    stateSub = null;
    if (complete != null) {
      try {
        await complete.cancel();
      } catch (_) {}
    }
    if (state != null) {
      try {
        await state.cancel();
      } catch (_) {}
    }
  }
}

/// Default [InMemoryAudioSegmentSink] backed by `package:audioplayers`.
///
/// Uses `BytesSource` on Android and Windows (natively in-memory) and
/// [InMemoryLoopbackAudioServer] + `UrlSource` on iOS, macOS and Linux so no
/// audio bytes ever hit disk.
class AudioplayersInMemorySink implements InMemoryAudioSegmentSink {
  AudioplayersInMemorySink({
    AudioPlayer Function(String playerId)? createPlayer,
    bool? useLoopbackServer,
    this.stallTimeout = const Duration(seconds: 20),
    @visibleForTesting
    InMemoryLoopbackAudioServer Function()? createLoopbackServer,
  }) : _createPlayer = createPlayer ?? ((id) => AudioPlayer(playerId: id)),
       _createLoopbackServer =
           createLoopbackServer ?? InMemoryLoopbackAudioServer.new,
       _useLoopbackServer =
           useLoopbackServer ??
           (!kIsWeb &&
               (defaultTargetPlatform == TargetPlatform.iOS ||
                   defaultTargetPlatform == TargetPlatform.macOS ||
                   defaultTargetPlatform == TargetPlatform.linux));

  final AudioPlayer Function(String playerId) _createPlayer;
  final InMemoryLoopbackAudioServer Function() _createLoopbackServer;
  final bool _useLoopbackServer;
  final Duration stallTimeout;

  AudioPlayer? _player;
  InMemoryLoopbackAudioServer? _loopback;
  _ActivePlay? _activePlay;
  int _generation = 0;
  Future<void> _teardownTail = Future<void>.value();
  Future<void>? _disposeFuture;
  bool _disposed = false;

  AudioPlayer _ensurePlayer() =>
      _player ??= _createPlayer('ares-stream-tts-${const Uuid().v4()}');

  Future<void> _runSerializedTeardown(Future<void> Function() action) {
    final prev = _teardownTail;
    final next = prev.then((_) => action(), onError: (_) => action());
    _teardownTail = next.catchError((Object _) {});
    return next;
  }

  Future<void> _stopPlayerSafe() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  Future<void> _haltAfterAbort(_ActivePlay play, int gen) async {
    if (_disposed || _generation != gen) return;
    ++_generation;
    if (identical(_activePlay, play)) {
      _activePlay = null;
    }
    await play.releaseResources(_loopback);
    await _runSerializedTeardown(() async {
      if (!_disposed && _activePlay == null) {
        await _stopPlayerSafe();
      }
    });
  }

  @override
  Future<HandsFreeSpeechOutcome> playSegment(
    Uint8List bytes, {
    required String mimeType,
  }) async {
    if (isParkedAutomotive || _disposed || bytes.isEmpty) {
      return HandsFreeSpeechOutcome.canceled;
    }

    final gen = ++_generation;
    final previous = _activePlay;
    if (previous != null) {
      _activePlay = null;
      previous.cancelTimerAndClearStaged(_loopback);
    }

    await _runSerializedTeardown(() async {
      if (previous != null) {
        await previous.releaseResources(_loopback);
      }
      if (_player != null &&
          !_disposed &&
          (previous != null || _generation == gen)) {
        await _stopPlayerSafe();
      }
      previous?.complete(HandsFreeSpeechOutcome.canceled);
    });

    if (_disposed || _generation != gen) {
      return HandsFreeSpeechOutcome.canceled;
    }

    final player = _ensurePlayer();
    final play = _ActivePlay(gen);
    _activePlay = play;

    play.completeSub = player.onPlayerComplete.listen(
      (_) => play.complete(HandsFreeSpeechOutcome.completed),
      onError: (_) => play.complete(HandsFreeSpeechOutcome.failed),
    );
    play.stateSub = player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.stopped) {
        play.complete(HandsFreeSpeechOutcome.canceled);
      }
    });
    play.stallTimer = Timer(stallTimeout, () {
      play.complete(HandsFreeSpeechOutcome.deadline);
    });

    try {
      final Source source;
      if (_useLoopbackServer) {
        final server = _loopback ??= _createLoopbackServer();
        final stageFuture = server.stage(bytes, mimeType: mimeType);
        unawaited(
          stageFuture.then((uri) {
            if (_disposed || _generation != gen || play.outcome.isCompleted) {
              server.clear(ifUri: uri);
            }
          }, onError: (Object _, StackTrace _) {}),
        );
        final raced = await Future.any<Object?>([
          stageFuture,
          play.outcome.future,
        ]);
        if (raced is! Uri) {
          final outcome = raced is HandsFreeSpeechOutcome
              ? raced
              : HandsFreeSpeechOutcome.canceled;
          if (outcome == HandsFreeSpeechOutcome.deadline ||
              outcome == HandsFreeSpeechOutcome.failed) {
            await _haltAfterAbort(play, gen);
          }
          return outcome;
        }
        if (_disposed || _generation != gen) {
          server.clear(ifUri: raced);
          return HandsFreeSpeechOutcome.canceled;
        }
        play.stagedUri = raced;
        source = UrlSource(raced.toString(), mimeType: mimeType);
      } else {
        source = BytesSource(bytes, mimeType: mimeType);
      }

      if (_disposed || _generation != gen) {
        return HandsFreeSpeechOutcome.canceled;
      }

      final playFuture = player.play(source);
      unawaited(
        playFuture.then(
          (_) {
            // If native play() finishes after this play was stopped, timed out,
            // or superseded and no newer play owns the player, stop native
            // playback so late start cannot leak audio.
            if (!_disposed && _generation != gen && _activePlay == null) {
              unawaited(
                _runSerializedTeardown(() async {
                  if (!_disposed && _activePlay == null) {
                    await _stopPlayerSafe();
                  }
                }),
              );
            }
          },
          onError: (Object _, StackTrace _) {
            play.complete(HandsFreeSpeechOutcome.failed);
          },
        ),
      );

      final outcome = await play.outcome.future;
      if (outcome == HandsFreeSpeechOutcome.deadline ||
          outcome == HandsFreeSpeechOutcome.failed) {
        await _haltAfterAbort(play, gen);
      }
      return outcome;
    } catch (_) {
      if (_disposed || _generation != gen) {
        play.complete(HandsFreeSpeechOutcome.canceled);
        return HandsFreeSpeechOutcome.canceled;
      }
      play.complete(HandsFreeSpeechOutcome.failed);
      await _haltAfterAbort(play, gen);
      return HandsFreeSpeechOutcome.failed;
    } finally {
      await play.releaseResources(_loopback);
      if (identical(_activePlay, play)) {
        _activePlay = null;
      }
    }
  }

  @override
  Future<void> stop() async {
    ++_generation;
    final active = _activePlay;
    _activePlay = null;
    active?.cancelTimerAndClearStaged(_loopback);
    await _runSerializedTeardown(() async {
      if (active != null) {
        await active.releaseResources(_loopback);
      }
      if (!_disposed) {
        await _stopPlayerSafe();
      }
      active?.complete(HandsFreeSpeechOutcome.canceled);
    });
  }

  @override
  Future<void> dispose() {
    return _disposeFuture ??= _disposeInternal();
  }

  Future<void> _disposeInternal() async {
    _disposed = true;
    ++_generation;
    final active = _activePlay;
    _activePlay = null;
    active?.cancelTimerAndClearStaged(_loopback);
    await _runSerializedTeardown(() async {
      if (active != null) {
        await active.releaseResources(_loopback);
      }
      final player = _player;
      _player = null;
      final loopback = _loopback;
      _loopback = null;
      if (player != null) {
        try {
          await player.stop();
        } catch (_) {}
        try {
          await player.dispose();
        } catch (_) {}
      }
      active?.complete(HandsFreeSpeechOutcome.canceled);
      if (loopback != null) {
        await loopback.dispose();
      }
    });
  }
}
