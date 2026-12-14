// Streaming TTS reply speaker over Hermes 1.0's `/api/audio/speak-stream`
// WebSocket (`hermes_cli/web_routers/audio.py:610-791`).
//
// Features:
// - Starts playback on the first ~350 ms of received s16le PCM (wrapped in a
//   finite in-memory RIFF/WAVE clip), well before the whole reply finishes
//   synthesising.
// - Supports incremental text deltas while an assistant reply streams in
//   (auto-speak) as well as one-shot full-text Read Aloud.
// - Immediate barge-in: stops audio playback at once, drops queued PCM, sends
//   `{"stop": true}` over the socket and closes it so server-side synthesis
//   aborts immediately.
// - Strictly bounded buffers (caps queued PCM bytes and drops excess instead
//   of growing unboundedly). Never writes audio to logs or disk.
// - Capability-gated per gateway: older gateways (404/405/refused upgrade) or
//   `{"type": "fallback"}` before audio starts silently delegate to [fallback].
import 'dart:async';
import 'dart:typed_data';

import '../controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import '../parked_automotive.dart';
import 'gateway_audio_stream.dart';
import 'hands_free_speech.dart';
import 'in_memory_audio_player.dart';

/// Handle for an incremental streaming TTS reply (auto-speak during generation).
abstract interface class LiveSpeechStreamHandle {
  /// Appends a raw text delta as it streams from the agent.
  void append(String delta);

  /// Signals that the reply has finished generating (`{"done": true}`).
  void finish();

  /// True once at least one audio segment has started playing.
  bool get hasStartedAudio;

  /// Resolves when playback finishes, is cancelled by barge-in, or returns
  /// [HandsFreeSpeechOutcome.unavailable] when the stream could not produce
  /// audio and the caller should fall back to whole-text speech.
  Future<HandsFreeSpeechOutcome> get done;

  /// Barge-in: cuts playback immediately and cancels server-side synthesis.
  Future<void> stop();
}

/// Reply speaker that also supports incremental live streaming.
abstract interface class StreamingReplySpeaker implements VoiceReplySpeaker {
  /// Opens a live streaming session if supported by the current gateway;
  /// returns `null` when streaming is unavailable so callers fall back
  /// silently without error noise.
  Future<LiveSpeechStreamHandle?> openLiveStream({
    required bool Function() isCurrent,
  });

  /// Releases any owned player, loopback server and open stream socket.
  Future<void> dispose();
}

class _GatewayLiveSpeechHandle implements LiveSpeechStreamHandle {
  _GatewayLiveSpeechHandle({
    required this._session,
    required this._sink,
    required this._isCurrent,
    required this._onAudioStarted,
    required this._firstFlushMs,
    required this._maxBufferedPcmBytes,
  }) {
    _idleStartTimer = Timer(_startTimeout, _onStartTimeout);
  }

  /// Maximum wait for the first audio/end/fallback frame after `finish()`.
  static const _startTimeout = Duration(seconds: 25);

  final GatewaySpeakStreamSession _session;
  final InMemoryAudioSegmentSink _sink;
  final bool Function() _isCurrent;
  final void Function() _onAudioStarted;
  final int _firstFlushMs;
  final int _maxBufferedPcmBytes;

  final Completer<HandsFreeSpeechOutcome> _done =
      Completer<HandsFreeSpeechOutcome>();
  final BytesBuilder _pendingPcm = BytesBuilder(copy: false);

  int _sampleRate = 24000;
  int _channels = 1;
  int? _oddCarry;
  bool _hasStartedAudio = false;
  bool _serverEnded = false;
  bool _pumping = false;
  bool _stopped = false;
  bool _finishedText = false;
  Timer? _idleStartTimer;

  @override
  bool get hasStartedAudio => _hasStartedAudio;

  @override
  Future<HandsFreeSpeechOutcome> get done => _done.future;

  int get _frameAlign => _channels * 2;

  int get _firstFlushThresholdBytes {
    final raw = (_sampleRate * _frameAlign * _firstFlushMs) ~/ 1000;
    final aligned = raw - (raw % _frameAlign);
    return aligned < _frameAlign ? _frameAlign : aligned;
  }

  void handleStart(int sampleRate, int channels) {
    if (_stopped || _done.isCompleted) return;
    _sampleRate = sampleRate.clamp(8000, 96000);
    _channels = channels.clamp(1, 2);
  }

  void handlePcm(Uint8List raw) {
    if (_stopped || _done.isCompleted || raw.isEmpty) return;
    if (!_isCurrent()) {
      unawaited(stop());
      return;
    }
    _idleStartTimer?.cancel();
    _idleStartTimer = null;

    // Carry any odd trailing byte across frame boundaries so int16 samples
    // stay aligned (`apps/desktop/src/lib/voice-playback.ts:479-494`).
    Uint8List bytes;
    final carry = _oddCarry;
    if (carry != null) {
      _oddCarry = null;
      bytes = Uint8List(raw.length + 1);
      bytes[0] = carry;
      bytes.setRange(1, bytes.length, raw);
    } else {
      bytes = raw;
    }

    final align = _frameAlign;
    final usable = bytes.length - (bytes.length % align);
    if (usable < bytes.length) {
      // Only a single trailing byte occurs for mono s16le; keep if odd.
      if (bytes.length - usable == 1) {
        _oddCarry = bytes[usable];
      }
    }
    if (usable <= 0) return;

    // Enforce bounded PCM buffer: drop excess rather than growing unboundedly.
    final room = _maxBufferedPcmBytes - _pendingPcm.length;
    if (room >= align) {
      final take = usable <= room ? usable : room - (room % align);
      if (take > 0) {
        _pendingPcm.add(
          take == bytes.length ? bytes : Uint8List.sublistView(bytes, 0, take),
        );
      }
    }

    if (!_pumping &&
        (_hasStartedAudio || _pendingPcm.length >= _firstFlushThresholdBytes)) {
      unawaited(_pumpPlayback());
    }
  }

  void handleEnd() {
    if (_stopped || _done.isCompleted) return;
    _idleStartTimer?.cancel();
    _idleStartTimer = null;
    _serverEnded = true;
    if (!_pumping) {
      if (_pendingPcm.isNotEmpty) {
        unawaited(_pumpPlayback());
      } else {
        _complete(
          _hasStartedAudio
              ? HandsFreeSpeechOutcome.completed
              : HandsFreeSpeechOutcome.unavailable,
        );
      }
    }
  }

  void handleFallback() {
    if (_stopped || _done.isCompleted) return;
    _idleStartTimer?.cancel();
    _idleStartTimer = null;
    _serverEnded = true;
    if (!_hasStartedAudio) {
      _pendingPcm.clear();
      _complete(HandsFreeSpeechOutcome.unavailable);
    } else if (!_pumping) {
      if (_pendingPcm.isNotEmpty) {
        unawaited(_pumpPlayback());
      } else {
        _complete(HandsFreeSpeechOutcome.completed);
      }
    }
  }

  void handleDisconnect() {
    if (_stopped || _done.isCompleted) return;
    _idleStartTimer?.cancel();
    _idleStartTimer = null;
    _serverEnded = true;
    // Match Desktop (`voice-playback.ts:562-566`): a drop before any audio
    // triggers silent fallback; after audio started, drain what already
    // arrived instead of replaying from the beginning.
    if (!_hasStartedAudio) {
      _pendingPcm.clear();
      _complete(HandsFreeSpeechOutcome.unavailable);
    } else if (!_pumping) {
      if (_pendingPcm.isNotEmpty) {
        unawaited(_pumpPlayback());
      } else {
        _complete(HandsFreeSpeechOutcome.completed);
      }
    }
  }

  void _onStartTimeout() {
    if (_stopped || _done.isCompleted || _hasStartedAudio) return;
    unawaited(
      _session.stop().catchError((Object _) {}).whenComplete(() {
        _complete(HandsFreeSpeechOutcome.unavailable);
      }),
    );
  }

  Future<void> _pumpPlayback() async {
    if (_pumping || _stopped || _done.isCompleted) return;
    _pumping = true;
    try {
      while (!_stopped && !_done.isCompleted && _pendingPcm.isNotEmpty) {
        if (!_isCurrent()) {
          await stop();
          return;
        }
        final pcm = _pendingPcm.takeBytes();
        if (pcm.isEmpty) break;
        final wav = buildPcmWavBytes(
          pcm,
          sampleRate: _sampleRate,
          channels: _channels,
        );
        if (!_hasStartedAudio) {
          _hasStartedAudio = true;
          _onAudioStarted();
        }
        final outcome = await _sink.playSegment(wav, mimeType: 'audio/wav');
        if (_stopped || _done.isCompleted) return;
        if (outcome == HandsFreeSpeechOutcome.canceled) {
          _complete(HandsFreeSpeechOutcome.canceled);
          return;
        }
        if (outcome != HandsFreeSpeechOutcome.completed) {
          // Playback failed mid-stream: abort server synthesis cleanly.
          unawaited(_session.stop());
          _complete(
            _hasStartedAudio
                ? HandsFreeSpeechOutcome.failed
                : HandsFreeSpeechOutcome.unavailable,
          );
          return;
        }
      }
      if (!_stopped && !_done.isCompleted && _serverEnded) {
        _complete(
          _hasStartedAudio
              ? HandsFreeSpeechOutcome.completed
              : HandsFreeSpeechOutcome.unavailable,
        );
      }
    } finally {
      _pumping = false;
      if (!_stopped && !_done.isCompleted) {
        if (_pendingPcm.isNotEmpty) {
          unawaited(_pumpPlayback());
        } else if (_serverEnded) {
          _complete(
            _hasStartedAudio
                ? HandsFreeSpeechOutcome.completed
                : HandsFreeSpeechOutcome.unavailable,
          );
        }
      }
    }
  }

  void _complete(HandsFreeSpeechOutcome outcome) {
    _idleStartTimer?.cancel();
    _idleStartTimer = null;
    if (!_done.isCompleted) {
      _done.complete(outcome);
    }
  }

  @override
  void append(String delta) {
    if (_stopped || _finishedText || _done.isCompleted || delta.isEmpty) return;
    _session.appendText(delta);
  }

  @override
  void finish() {
    if (_stopped || _finishedText || _done.isCompleted) return;
    _finishedText = true;
    _session.finish();
  }

  @override
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _idleStartTimer?.cancel();
    _idleStartTimer = null;
    _pendingPcm.clear();
    _oddCarry = null;
    // Stop local audio immediately AND notify the server (`{"stop": true}`)
    // in parallel so synthesis cancels without waiting for audio teardown.
    await Future.wait<void>([
      _sink.stop().catchError((Object _) {}),
      _session.stop().catchError((Object _) {}),
    ]);
    _complete(HandsFreeSpeechOutcome.canceled);
  }
}

/// Speaks replies via Hermes 1.0's `/api/audio/speak-stream` WebSocket and
/// silently delegates to [fallback] when streaming is unavailable.
class GatewayStreamingTtsSpeaker implements StreamingReplySpeaker {
  GatewayStreamingTtsSpeaker({
    required this._transportProvider,
    required this.fallback,
    InMemoryAudioSegmentSink? sink,
    this.firstFlushMs = 350,
    this.maxBufferedPcmBytes = defaultMaxBufferedPcmBytes,
  }) : _ownedSink = sink == null ? AudioplayersInMemorySink() : null,
       _injectedSink = sink;

  /// Cap on queued raw PCM in RAM (~87 s at 24 kHz mono s16le).
  static const defaultMaxBufferedPcmBytes = 4 * 1024 * 1024;

  final GatewayAudioTransport? Function() _transportProvider;
  final VoiceReplySpeaker fallback;
  final InMemoryAudioSegmentSink? _ownedSink;
  final InMemoryAudioSegmentSink? _injectedSink;
  final int firstFlushMs;
  final int maxBufferedPcmBytes;

  InMemoryAudioSegmentSink get _sink => _injectedSink ?? _ownedSink!;

  _GatewayLiveSpeechHandle? _activeHandle;
  bool _fallbackPrepared = false;
  bool _disposed = false;

  @override
  Future<bool> prepare() async {
    if (isParkedAutomotive || _disposed) return false;
    try {
      _fallbackPrepared = await fallback.prepare();
    } catch (_) {
      _fallbackPrepared = false;
    }
    final transport = _transportProvider();
    final canTryGateway =
        transport != null &&
        (transport.capabilities.ttsStreamSupported != false ||
            transport.capabilities.serverSpeakSupported != false);
    return canTryGateway || _fallbackPrepared;
  }

  @override
  Future<LiveSpeechStreamHandle?> openLiveStream({
    required bool Function() isCurrent,
  }) async {
    if (isParkedAutomotive || _disposed || !isCurrent()) return null;
    final transport = _transportProvider();
    if (transport == null ||
        transport.capabilities.ttsStreamSupported == false) {
      return null;
    }

    await _stopActiveHandle();
    if (_disposed || !isCurrent()) return null;

    _GatewayLiveSpeechHandle? handle;
    final session = await transport.openSpeakStream(
      onStart: (rate, channels) => handle?.handleStart(rate, channels),
      onPcm: (pcm) => handle?.handlePcm(pcm),
      onEnd: () => handle?.handleEnd(),
      onFallback: () => handle?.handleFallback(),
      onDisconnect: () => handle?.handleDisconnect(),
    );
    if (session == null) return null;
    if (_disposed || !isCurrent()) {
      await session.stop();
      return null;
    }

    handle = _GatewayLiveSpeechHandle(
      session: session,
      sink: _sink,
      isCurrent: () => !_disposed && isCurrent(),
      onAudioStarted: () {},
      firstFlushMs: firstFlushMs,
      maxBufferedPcmBytes: maxBufferedPcmBytes,
    );
    _activeHandle = handle;
    unawaited(
      handle.done.whenComplete(() {
        if (identical(_activeHandle, handle)) {
          _activeHandle = null;
        }
      }),
    );
    return handle;
  }

  @override
  Future<HandsFreeSpeechOutcome> speak(
    String text, {
    required bool Function() isCurrent,
  }) async {
    if (isParkedAutomotive || _disposed || !isCurrent()) {
      return HandsFreeSpeechOutcome.canceled;
    }
    final spoken = text.trim();
    if (spoken.isEmpty) return HandsFreeSpeechOutcome.unavailable;

    final stream = await openLiveStream(isCurrent: isCurrent);
    if (stream != null) {
      stream.append(spoken);
      stream.finish();
      final outcome = await stream.done;
      if (outcome != HandsFreeSpeechOutcome.unavailable) {
        return outcome;
      }
      if (_disposed || !isCurrent()) return HandsFreeSpeechOutcome.canceled;
    }

    // Rung 2: non-streaming server TTS fallback (`POST /api/audio/speak`)
    // when `/api/audio/speak-stream` was unavailable or answered `fallback`.
    final transport = _transportProvider();
    if (transport != null &&
        transport.capabilities.serverSpeakSupported != false) {
      final audio = await transport.speakText(spoken);
      if (_disposed || !isCurrent()) return HandsFreeSpeechOutcome.canceled;
      if (audio != null && audio.bytes.isNotEmpty) {
        final outcome = await _sink.playSegment(
          audio.bytes,
          mimeType: audio.mimeType,
        );
        if (outcome == HandsFreeSpeechOutcome.completed ||
            outcome == HandsFreeSpeechOutcome.canceled) {
          return outcome;
        }
        if (_disposed || !isCurrent()) return HandsFreeSpeechOutcome.canceled;
      }
    }

    // Rung 3: older gateway (404/405 on both server TTS routes) or server TTS
    // failure: silently keep today's local device TTS fallback.
    if (!_fallbackPrepared) {
      try {
        _fallbackPrepared = await fallback.prepare();
      } catch (_) {
        _fallbackPrepared = false;
      }
      if (!_fallbackPrepared) return HandsFreeSpeechOutcome.unavailable;
    }
    if (_disposed || !isCurrent()) return HandsFreeSpeechOutcome.canceled;
    return fallback.speak(spoken, isCurrent: isCurrent);
  }

  Future<void> _stopActiveHandle() async {
    final active = _activeHandle;
    _activeHandle = null;
    if (active != null) {
      await active.stop();
    }
  }

  @override
  Future<void> stop() async {
    await _stopActiveHandle();
    await _sink.stop();
    await fallback.stop();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _stopActiveHandle();
    final owned = _ownedSink;
    if (owned != null) {
      try {
        await owned.dispose();
      } catch (_) {}
    }
  }
}
