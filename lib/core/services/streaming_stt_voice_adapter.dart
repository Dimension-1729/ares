// Streaming STT dictation adapter built on the existing `package:record`
// plugin and Hermes 1.0's `/api/audio/transcribe-stream` WebSocket.
//
// When the connected gateway supports streaming STT (`stt.streaming: true` in
// `GET /api/audio/voice-config` and `/api/audio/transcribe-stream` opens) and
// the current platform's `AudioRecorder` supports `AudioEncoder.pcm16bits`,
// microphone PCM is streamed live to the gateway so partial transcripts appear
// while speaking and the final transcript replaces them on stop.
//
// Whenever streaming is unavailable (older gateway, HTTP 404/405, refused
// upgrade, `no live STT`, or platform without PCM stream capture), this adapter
// silently delegates to the existing fallback [VoiceComposerAdapter] with no
// error banner and unchanged microphone permission behaviour.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../parked_automotive.dart';
import 'gateway_audio_stream.dart';
import 'voice_composer_adapter.dart';

/// Active raw 16-bit PCM microphone stream.
abstract interface class PcmMicSession {
  Stream<Uint8List> get pcmInt16Le;
  Future<void> stop();
}

/// Platform microphone PCM capture seam (defaults to `package:record`).
abstract interface class PcmMicSource {
  Future<bool> isPcmStreamSupported();
  Future<bool> hasPermission({bool request = false});
  Future<PcmMicSession> startStream({required int sampleRate});
}

class _RecordPcmMicSession implements PcmMicSession {
  _RecordPcmMicSession(this._recorder, this.pcmInt16Le);

  final AudioRecorder _recorder;
  @override
  final Stream<Uint8List> pcmInt16Le;
  bool _stopped = false;

  @override
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    try {
      await _recorder.stop();
    } catch (_) {}
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}

/// Default `package:record` PCM capture source used by streaming dictation.
///
/// Reuses the same `record` plugin already installed for `LocalVoiceRecorder`
/// and `RecordWakeClientPcmSource` — no new dependencies, and no audio is ever
/// written to disk or logs.
class RecordPcmMicSource implements PcmMicSource {
  const RecordPcmMicSource();

  @override
  Future<bool> isPcmStreamSupported() async {
    if (isParkedAutomotive) return false;
    final recorder = AudioRecorder();
    try {
      return await recorder.isEncoderSupported(AudioEncoder.pcm16bits);
    } catch (_) {
      return false;
    } finally {
      try {
        await recorder.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<bool> hasPermission({bool request = false}) async {
    if (isParkedAutomotive) return false;
    final recorder = AudioRecorder();
    try {
      return await recorder.hasPermission(request: request);
    } catch (_) {
      return false;
    } finally {
      try {
        await recorder.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<PcmMicSession> startStream({required int sampleRate}) async {
    final recorder = AudioRecorder();
    try {
      final supported = await recorder.isEncoderSupported(
        AudioEncoder.pcm16bits,
      );
      if (!supported) {
        await recorder.dispose();
        throw StateError('16-bit PCM stream capture is unsupported.');
      }
      final stream = await recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: 1,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );
      return _RecordPcmMicSession(recorder, stream);
    } catch (_) {
      try {
        await recorder.dispose();
      } catch (_) {}
      rethrow;
    }
  }
}

/// [VoiceComposerAdapter] that streams live PCM dictation to Hermes 1.0 when
/// supported and transparently falls back to [fallback] otherwise.
class StreamingSttVoiceComposerAdapter implements VoiceComposerAdapter {
  StreamingSttVoiceComposerAdapter({
    required this.fallback,
    required this._transportProvider,
    this._pcmSource = const RecordPcmMicSource(),
    this.sampleRate = defaultSampleRate,
    this.finalizeTimeout = const Duration(seconds: 10),
    this.onStreamingChanged,
    String? leaseId,
  }) : _leaseId = leaseId ?? 'ares:voice-input:${const Uuid().v4()}';

  /// 16 kHz mono s16le matches `speech/transcription/streaming.py:INPUT_RATE`.
  static const defaultSampleRate = 16000;

  /// Bounded pre-open buffer caps (~16 s of 16 kHz mono s16le).
  static const maxPreOpenChunks = 64;
  static const maxPreOpenBytes = 512 * 1024;

  final VoiceComposerAdapter fallback;
  final GatewayAudioTransport? Function() _transportProvider;
  final PcmMicSource _pcmSource;
  final int sampleRate;
  final Duration finalizeTimeout;
  final void Function(bool active)? onStreamingChanged;
  final String _leaseId;

  VoiceStatusCallback? _onStatus;
  VoiceErrorCallback? _onError;
  VoiceResultCallback? _onResult;

  bool _disposed = false;
  bool _useStreaming = false;
  bool _activeStreaming = false;
  bool _activeFallback = false;
  bool _streamingNotified = false;
  bool _receivedAnyPartial = false;
  String _lastPartial = '';
  int _generation = 0;

  GatewayAudioTransport? _leaseTransport;
  PcmMicSession? _micSession;
  StreamSubscription<Uint8List>? _micSub;
  GatewayTranscribeStreamSession? _wsSession;
  Future<GatewayTranscribeStreamSession?>? _wsOpening;
  final Queue<Uint8List> _preOpenBuffer = Queue<Uint8List>();
  int _preOpenBufferedBytes = 0;
  Future<void>? _pendingStop;

  /// Whether a live streaming STT session is currently open.
  bool get isStreamingActive => _activeStreaming;

  void _setStreamingActive(bool active) {
    if (_streamingNotified == active) return;
    _streamingNotified = active;
    if (!_disposed) {
      onStreamingChanged?.call(active);
    }
  }

  @override
  Future<bool> get hasPermission async {
    if (isParkedAutomotive || _disposed) return false;
    final transport = _transportProvider();
    if (transport != null &&
        transport.capabilities.sttStreamSupported != false &&
        await _pcmSource.isPcmStreamSupported()) {
      return _pcmSource.hasPermission(request: false);
    }
    return fallback.hasPermission;
  }

  @override
  Future<bool> initialize({
    required VoiceStatusCallback onStatus,
    required VoiceErrorCallback onError,
  }) async {
    if (isParkedAutomotive || _disposed) return false;
    _onStatus = onStatus;
    _onError = onError;

    final transport = _transportProvider();
    final canStream =
        transport != null &&
        await transport.isStreamingSttAvailable() &&
        await _pcmSource.isPcmStreamSupported();
    if (_disposed) return false;

    if (canStream) {
      final permitted = await _pcmSource.hasPermission(request: true);
      if (_disposed) return false;
      if (!permitted) return false;
      _useStreaming = true;
      return true;
    }

    _useStreaming = false;
    return fallback.initialize(onStatus: onStatus, onError: onError);
  }

  @override
  Future<void> listen({
    required VoiceResultCallback onResult,
    String? localeId,
  }) async {
    if (isParkedAutomotive) throw UnsupportedError('Voice capture disabled');
    if (_disposed) return;

    final generation = ++_generation;
    await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
    if (_disposed || generation != _generation) return;

    _onResult = onResult;
    _receivedAnyPartial = false;
    _lastPartial = '';

    final transport = _transportProvider();
    final wantStreaming =
        _useStreaming &&
        transport != null &&
        transport.capabilities.sttStreamSupported != false;

    if (!wantStreaming) {
      await _startFallbackListen(
        generation: generation,
        onResult: onResult,
        localeId: localeId,
      );
      return;
    }

    // Acquire the best-effort STT warm-up lease while opening capture.
    _leaseTransport = transport;
    unawaited(transport.setSttLease(lease: _leaseId, active: true));

    PcmMicSession mic;
    try {
      mic = await _pcmSource.startStream(sampleRate: sampleRate);
    } catch (_) {
      // Recorder could not open a PCM stream on this device: silently fall
      // back to the existing dictation adapter.
      _releaseLease();
      if (_disposed || generation != _generation) return;
      _useStreaming = false;
      await _startFallbackListen(
        generation: generation,
        onResult: onResult,
        localeId: localeId,
      );
      return;
    }

    if (_disposed || generation != _generation) {
      await mic.stop();
      _releaseLease();
      return;
    }

    _activeStreaming = true;
    _activeFallback = false;
    _micSession = mic;
    _preOpenBuffer.clear();
    _preOpenBufferedBytes = 0;

    _micSub = mic.pcmInt16Le.listen(
      (chunk) => _onPcmChunk(generation, chunk),
      onError: (_) {
        if (generation == _generation && _activeStreaming) {
          unawaited(_handleMidStreamFailure(generation));
        }
      },
      onDone: () {
        // Mic stream ended naturally (e.g. stopped by stop()).
      },
    );

    _setStreamingActive(true);
    _onStatus?.call('listening');

    final openFuture = transport.openTranscribeStream(
      sampleRate: sampleRate,
      onPartial: (text) => _onPartial(generation, text),
      onServerError: (_) => _onStreamServerError(generation, localeId),
      onUnexpectedClose: () {
        if (generation == _generation && _activeStreaming) {
          unawaited(_handleMidStreamFailure(generation));
        }
      },
    );
    _wsOpening = openFuture;

    final session = await openFuture;
    if (identical(_wsOpening, openFuture)) _wsOpening = null;

    if (_disposed || generation != _generation || !_activeStreaming) {
      await session?.cancel();
      return;
    }

    if (session == null) {
      // Older gateway, refused upgrade, or unreachable socket: fall back
      // silently to today's dictation path with no error banner.
      _useStreaming = false;
      await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
      if (_disposed || generation != _generation) return;
      await _startFallbackListen(
        generation: generation,
        onResult: onResult,
        localeId: localeId,
      );
      return;
    }

    _wsSession = session;
    // Flush bounded pre-open PCM frames so the opening syllables are kept.
    while (_preOpenBuffer.isNotEmpty) {
      final chunk = _preOpenBuffer.removeFirst();
      _preOpenBufferedBytes -= chunk.length;
      session.pushAudio(chunk);
    }
    _preOpenBufferedBytes = 0;
  }

  Future<void> _startFallbackListen({
    required int generation,
    required VoiceResultCallback onResult,
    String? localeId,
  }) async {
    _setStreamingActive(false);
    final ok = await fallback.initialize(
      onStatus: (status) {
        if (generation == _generation && _activeFallback) {
          _onStatus?.call(status);
        }
      },
      onError: (message) {
        if (generation == _generation && _activeFallback) {
          _activeFallback = false;
          _onError?.call(message);
        }
      },
    );
    if (_disposed || generation != _generation) return;
    if (!ok) {
      _onError?.call('Speech recognition is unavailable');
      return;
    }
    _activeFallback = true;
    await fallback.listen(
      onResult: ({required transcript, required isFinal}) {
        if (generation == _generation && _activeFallback) {
          onResult(transcript: transcript, isFinal: isFinal);
        }
      },
      localeId: localeId,
    );
  }

  void _onPcmChunk(int generation, Uint8List chunk) {
    if (_disposed || generation != _generation || !_activeStreaming) return;
    if (chunk.isEmpty) return;
    final session = _wsSession;
    if (session != null) {
      session.pushAudio(chunk);
      return;
    }
    // Bound pre-open buffered audio strictly; drop oldest chunks rather than
    // allowing memory to grow unboundedly while connecting.
    while (_preOpenBuffer.isNotEmpty &&
        (_preOpenBuffer.length >= maxPreOpenChunks ||
            _preOpenBufferedBytes + chunk.length > maxPreOpenBytes)) {
      final dropped = _preOpenBuffer.removeFirst();
      _preOpenBufferedBytes -= dropped.length;
    }
    if (chunk.length <= maxPreOpenBytes) {
      _preOpenBuffer.addLast(chunk);
      _preOpenBufferedBytes += chunk.length;
    }
  }

  void _onPartial(int generation, String text) {
    if (_disposed || generation != _generation || !_activeStreaming) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _receivedAnyPartial = true;
    _lastPartial = trimmed;
    _onResult?.call(transcript: trimmed, isFinal: false);
  }

  void _onStreamServerError(int generation, String? localeId) {
    if (_disposed || generation != _generation || !_activeStreaming) return;
    // If the server refused immediately before any partial text arrived (for
    // example "no live STT for the configured provider"), fall back silently
    // to today's dictation adapter so the user sees no error noise.
    if (!_receivedAnyPartial) {
      final callback = _onResult;
      _useStreaming = false;
      unawaited(() async {
        await _releaseStreamingResources(
          cancelSocket: true,
          releaseLease: true,
        );
        if (_disposed || generation != _generation || callback == null) return;
        await _startFallbackListen(
          generation: generation,
          onResult: callback,
          localeId: localeId,
        );
      }());
      return;
    }
    unawaited(_handleMidStreamFailure(generation));
  }

  Future<void> _handleMidStreamFailure(int generation) async {
    if (_disposed || generation != _generation || !_activeStreaming) return;
    final partial = _lastPartial;
    final callback = _onResult;
    await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
    if (_disposed || generation != _generation) return;
    // Preserve any partial text already delivered to the composer, and stop
    // cleanly without leaving the mic or socket open.
    if (partial.isNotEmpty && callback != null) {
      callback(transcript: partial, isFinal: true);
    } else {
      _onStatus?.call('stopped');
    }
  }

  @override
  Future<void> stop() {
    if (isParkedAutomotive || _disposed) return Future<void>.value();
    if (_activeFallback) {
      _activeFallback = false;
      return fallback.stop();
    }
    if (!_activeStreaming) return Future<void>.value();
    final existing = _pendingStop;
    if (existing != null) return existing;
    final generation = _generation;
    final flight = _stopStreaming(generation);
    _pendingStop = flight;
    return flight.whenComplete(() {
      if (identical(_pendingStop, flight)) _pendingStop = null;
    });
  }

  Future<void> _stopStreaming(int generation) async {
    // Release the microphone immediately so capture stops the moment the user
    // taps Stop.
    await _stopMicOnly();
    final opening = _wsOpening;
    if (opening != null) {
      try {
        final opened = await opening;
        if (opened != null && _wsSession == null) {
          _wsSession = opened;
        }
      } catch (_) {}
    }
    if (_disposed || generation != _generation) {
      await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
      return;
    }
    final session = _wsSession;
    String? finalText;
    if (session != null) {
      // Flush any buffered PCM chunks before sending `{"eos": true}`.
      while (_preOpenBuffer.isNotEmpty) {
        final chunk = _preOpenBuffer.removeFirst();
        _preOpenBufferedBytes -= chunk.length;
        session.pushAudio(chunk);
      }
      _preOpenBufferedBytes = 0;
      finalText = await session.stop(timeout: finalizeTimeout);
    }
    if (_disposed || generation != _generation) {
      await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
      return;
    }
    final callback = _onResult;
    final fallbackPartial = _lastPartial;
    await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
    if (_disposed || generation != _generation) return;

    final resolved = finalText ?? fallbackPartial;
    callback?.call(transcript: resolved, isFinal: true);
  }

  @override
  Future<void> cancel() async {
    if (isParkedAutomotive) return;
    ++_generation;
    _onResult = null;
    final wasFallback = _activeFallback;
    _activeFallback = false;
    await _releaseStreamingResources(cancelSocket: true, releaseLease: true);
    if (wasFallback) {
      await fallback.cancel();
    }
  }

  Future<void> _stopMicOnly() async {
    final sub = _micSub;
    _micSub = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    final mic = _micSession;
    _micSession = null;
    try {
      await mic?.stop();
    } catch (_) {}
  }

  void _releaseLease() {
    final transport = _leaseTransport;
    _leaseTransport = null;
    if (transport != null) {
      // Fire-and-forget: releasing a warm-up lease must never delay mic
      // release or block a quick restart on stop/cancel.
      unawaited(transport.setSttLease(lease: _leaseId, active: false));
    }
  }

  Future<void> _releaseStreamingResources({
    required bool cancelSocket,
    required bool releaseLease,
  }) async {
    _activeStreaming = false;
    _setStreamingActive(false);
    _preOpenBuffer.clear();
    _preOpenBufferedBytes = 0;
    await _stopMicOnly();
    final session = _wsSession;
    _wsSession = null;
    if (cancelSocket && session != null) {
      await session.cancel();
    }
    if (releaseLease) {
      _releaseLease();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ++_generation;
    _onResult = null;
    _onStatus = null;
    _onError = null;
    _activeFallback = false;
    unawaited(
      _releaseStreamingResources(cancelSocket: true, releaseLease: true),
    );
    fallback.dispose();
  }
}
