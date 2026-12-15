// Read-aloud playback for the NextGen transcript (#288).
//
// Classic offers Read aloud on every assistant reply; NextGen had no TTS at
// all. This controller owns one engine per chat view: starting a reply stops
// whichever reply was being read, and the reading reply's action row shows
// Stop. Voice selection mirrors Classic (`voice_name`/`voice_locale` prefs,
// rate 0.48). Android playback uses the same completion-correlated speaker
// as Classic hands-free, so long replies are chunked to the engine's input
// limit and Stop is a real playback barrier; other platforms use the
// engine's completion/cancel side channels, guarded by generation so a
// stop's late cancel cannot clear the reply that replaced it.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/parked_automotive.dart';
import '../../core/controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import '../../core/services/barge_in_monitor.dart';
import '../../core/services/barge_in_preference.dart';
import '../../core/services/client_direct_voice_speaker.dart';
import '../../core/services/hands_free_speech.dart';
import '../../core/services/streaming_tts_speaker.dart';
import '../../core/services/voice_error_detail.dart';

class NgReadAloud extends ChangeNotifier {
  NgReadAloud({
    FlutterTts? tts,
    VoiceReplySpeaker? speaker,
    Future<SharedPreferences> Function()? prefs,
    bool? android,
    BargeInMonitor Function()? bargeInMonitor,
    VoiceReplySpeaker? Function(VoiceReplySpeaker fallback)?
    directSpeakerFactory,
  }) : _bargeInMonitor = bargeInMonitor ?? SpeechToTextBargeInMonitor.new,
       _prefs = prefs ?? SharedPreferences.getInstance,
       _android =
           android ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (isParkedAutomotive) {
      _speaker = null;
      return;
    }
    _tts = tts ?? FlutterTts();
    final relaySpeaker = FlutterVoiceReplySpeaker(_tts);
    final direct = speaker == null && directSpeakerFactory != null
        ? directSpeakerFactory(relaySpeaker)
        : null;
    // A client-direct or streaming speaker made here is this controller's to release.
    if (direct is ClientDirectVoiceReplySpeaker) {
      _ownedDirect = direct;
    } else if (direct is StreamingReplySpeaker) {
      _ownedStreaming = direct;
    }
    _speaker =
        speaker ??
        (directSpeakerFactory != null
            ? direct
            : _android
            ? relaySpeaker
            : null);
    if (_speaker == null || identical(_speaker, relaySpeaker)) {
      _tts.setCompletionHandler(
        () => _terminal(HandsFreeSpeechOutcome.completed),
      );
      _tts.setCancelHandler(() => _terminal(HandsFreeSpeechOutcome.canceled));
      _tts.setErrorHandler((_) => _terminal(HandsFreeSpeechOutcome.failed));
    }
  }

  late final FlutterTts _tts;
  final BargeInMonitor Function() _bargeInMonitor;
  final Future<SharedPreferences> Function() _prefs;
  final bool _android;
  late final VoiceReplySpeaker? _speaker;
  ClientDirectVoiceReplySpeaker? _ownedDirect;
  StreamingReplySpeaker? _ownedStreaming;
  LiveSpeechStreamHandle? _liveStream;
  String? _liveStreamKey;
  bool _liveStreamOpening = false;
  final List<String> _pendingStreamDeltas = <String>[];
  int _pendingStreamChars = 0;
  String? _streamFallbackText;
  bool _streamFinishRequested = false;
  BargeInMonitor? _streamMonitor;
  bool _prepared = false;
  bool _disposed = false;
  int _generation = 0;
  int _speakingGeneration = -1;
  String? _readingKey;
  String? _segmentText;
  int _segmentIndex = 0;
  int _segmentCount = 0;
  bool _paused = false;
  Future<void>? _claiming;

  /// The side channels cannot name utterances: a stop's cancel can arrive
  /// after the replacement already speaks. Swallow exactly one such late
  /// cancel; a genuine cancel of the new utterance only comes from a later
  /// stop(), whose generation bump the terminal guard already catches.
  bool _swallowNextCancel = false;

  /// Set by the view to surface playback failures as a toast.
  void Function()? onUnavailable;

  /// Set by the view to surface a provider-direct synthesis failure (the
  /// already key-free, localised message) as a toast. When null such a
  /// failure still clears the reading state; it is simply not named.
  void Function(String message)? onDirectVoiceError;

  /// The key of the reply currently being read, if any.
  String? get readingKey => _readingKey;
  String? get segmentText => _segmentText;
  int get segmentIndex => _segmentIndex;
  int get segmentCount => _segmentCount;
  bool get paused => _paused;

  /// Pause is offered only while the provider-direct speaker is playing
  /// this read segment by segment: the relay, the device engine and a live
  /// stream cannot hold their position, so they keep Stop alone.
  bool get canPause {
    final speaker = _speaker;
    return _readingKey != null &&
        _segmentCount > 0 &&
        speaker is ClientDirectVoiceReplySpeaker &&
        speaker.supportsPause;
  }

  /// The barge-in monitor whose microphone is open for the current read.
  BargeInMonitor? _liveMonitor;

  /// True while an incremental streaming speech session is active.
  bool get isStreaming => _liveStream != null || _liveStreamOpening;

  /// True while barge-in listens over a read: the microphone is on, and the
  /// view shows that it is.
  bool get bargeInListening => _liveMonitor != null;

  /// Upper bound on text buffered while `/api/audio/speak-stream` is opening.
  static const _maxPendingStreamChars = 64 * 1024;

  /// Opens an incremental streaming speech session for [key] so playback can
  /// overlap reply generation. Returns `false` silently when the speaker or
  /// gateway does not support streaming TTS.
  Future<bool> beginStream(String key, {String? initialText}) async {
    if (isParkedAutomotive || _disposed) return false;
    final speaker = _speaker;
    if (speaker is! StreamingReplySpeaker) return false;
    final intent = await _claim(key);
    if (intent == null || _disposed) return false;

    _liveStreamKey = key;
    _liveStreamOpening = true;
    _pendingStreamDeltas.clear();
    _pendingStreamChars = 0;
    _streamFallbackText = null;
    _streamFinishRequested = false;
    if (initialText != null && initialText.isNotEmpty) {
      appendStream(key, initialText);
    }

    final handle = await speaker.openLiveStream(
      isCurrent: () => !_disposed && intent == _generation,
    );
    if (_disposed || intent != _generation) {
      await handle?.stop();
      return false;
    }
    _liveStreamOpening = false;
    if (handle == null) {
      _clearLiveStreamState();
      _readingKey = null;
      notifyListeners();
      return false;
    }

    _liveStream = handle;
    if (bargeInEnabled.value) {
      final listening = _streamMonitor = _bargeInMonitor();
      unawaited(
        listening
            .start(
              onInterrupt: () => unawaited(stop()),
              isCurrent: () => !_disposed && intent == _generation,
            )
            .then((opened) {
              if (opened &&
                  !_disposed &&
                  intent == _generation &&
                  identical(_streamMonitor, listening)) {
                _setBargeInMonitor(listening);
              }
            }, onError: (Object _) {}),
      );
    }

    for (final delta in _pendingStreamDeltas) {
      handle.append(delta);
    }
    _pendingStreamDeltas.clear();
    _pendingStreamChars = 0;
    if (_streamFinishRequested) {
      handle.finish();
    }
    notifyListeners();

    unawaited(_observeLiveStream(handle, key, intent));
    return true;
  }

  /// Appends a reply text delta to an active streaming speech session for [key].
  void appendStream(String key, String delta) {
    if (_disposed || delta.isEmpty || _liveStreamKey != key) return;
    final handle = _liveStream;
    if (handle != null) {
      handle.append(delta);
      return;
    }
    if (_liveStreamOpening && _pendingStreamChars < _maxPendingStreamChars) {
      final room = _maxPendingStreamChars - _pendingStreamChars;
      final clipped = delta.length <= room ? delta : delta.substring(0, room);
      _pendingStreamDeltas.add(clipped);
      _pendingStreamChars += clipped.length;
    }
  }

  /// Signals that generation finished for [key]. If the stream produces no
  /// audio and falls back, [fallbackText] is read through the fallback path.
  void finishStream(String key, {String? fallbackText}) {
    if (_disposed || _liveStreamKey != key) return;
    _streamFinishRequested = true;
    final trimmed = fallbackText?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      _streamFallbackText = trimmed;
    }
    _liveStream?.finish();
  }

  Future<void> _observeLiveStream(
    LiveSpeechStreamHandle handle,
    String key,
    int intent,
  ) async {
    HandsFreeSpeechOutcome outcome;
    try {
      outcome = await handle.done;
    } catch (_) {
      outcome = HandsFreeSpeechOutcome.failed;
    }
    final monitor = _streamMonitor;
    _streamMonitor = null;
    await monitor?.stop();
    if (monitor != null && identical(_liveMonitor, monitor)) {
      _setBargeInMonitor(null);
    }
    if (_disposed || intent != _generation) return;
    final fallbackText = _streamFallbackText;
    _clearLiveStreamState();
    _readingKey = null;
    notifyListeners();
    if (outcome == HandsFreeSpeechOutcome.unavailable &&
        fallbackText != null &&
        fallbackText.isNotEmpty) {
      unawaited(read(key, fallbackText));
    }
  }

  void _clearLiveStreamState() {
    _liveStream = null;
    _liveStreamKey = null;
    _liveStreamOpening = false;
    _pendingStreamDeltas.clear();
    _pendingStreamChars = 0;
    _streamFallbackText = null;
    _streamFinishRequested = false;
  }

  void _setBargeInMonitor(BargeInMonitor? monitor) {
    if (identical(_liveMonitor, monitor)) return;
    _liveMonitor = monitor;
    if (!_disposed) notifyListeners();
  }

  bool isReading(String key) => _readingKey == key;

  /// Reads [text] for the reply identified by [key], stopping any other
  /// reply first. Empty text is a no-op.
  Future<void> read(String key, String text) async {
    final spoken = text.trim();
    if (isParkedAutomotive || spoken.isEmpty || _disposed) return;
    final intent = await _claim(key);
    if (intent == null || _disposed) return;
    BargeInMonitor? monitor;
    HandsFreeSpeechOutcome? outcome;
    var interrupted = false;
    var ended = false;
    String? directMessage;
    try {
      await _configureVoice();
      if (_disposed || intent != _generation) return;
      if (bargeInEnabled.value) {
        final listening = monitor = _bargeInMonitor();
        unawaited(
          listening
              .start(
                onInterrupt: () {
                  interrupted = true;
                  unawaited(stop());
                },
                echoText: spoken,
                isCurrent: () => !_disposed && intent == _generation,
              )
              .then((opened) {
                // The mic is live only once the monitor really opened it,
                // and only while this read is still the one playing.
                if (opened &&
                    !ended &&
                    !interrupted &&
                    !_disposed &&
                    intent == _generation) {
                  _setBargeInMonitor(listening);
                }
              }, onError: (Object _) {}),
        );
      }
      outcome = await _speak(spoken, intent);
    } on SurfacedVoiceException catch (error) {
      // A provider-direct synthesis failure: name it, key-free.
      debugPrint(
        '[nextgen-read-aloud] failed: ${sanitizeVoiceErrorDetail(error)}',
      );
      outcome = HandsFreeSpeechOutcome.failed;
      // A blank (whitespace-only) message names nothing: parity with the
      // Classic snackbar, which falls back to the generic unavailable toast.
      final surfaced = error.surfacedMessage;
      if (surfaced.trim().isNotEmpty) directMessage = surfaced;
    } catch (error) {
      debugPrint(
        '[nextgen-read-aloud] failed: ${sanitizeVoiceErrorDetail(error)}',
      );
      outcome = HandsFreeSpeechOutcome.failed;
    } finally {
      ended = true;
      await monitor?.stop();
      if (monitor != null && identical(_liveMonitor, monitor)) {
        _setBargeInMonitor(null);
      }
    }
    // A user interrupt is not a failure: stop() already cleaned the state.
    if (interrupted) return;
    // A null outcome means the side-channel handlers own the terminal state.
    if (outcome == null || _disposed || intent != _generation) return;
    _readingKey = null;
    _clearProgress();
    notifyListeners();
    if (directMessage != null) {
      final named = onDirectVoiceError;
      if (named != null) {
        named(directMessage);
        return;
      }
      // No view hooked up to name it: the generic notice still fires.
    }
    if (outcome != HandsFreeSpeechOutcome.completed &&
        outcome != HandsFreeSpeechOutcome.canceled) {
      onUnavailable?.call();
    }
  }

  /// Stops playback and clears the reading state.
  Future<void> stop() async {
    if (isParkedAutomotive) return;
    _generation++;
    final had = _readingKey;
    _readingKey = null;
    final liveStream = _liveStream;
    final streamMonitor = _streamMonitor;
    _streamMonitor = null;
    _clearLiveStreamState();
    if (streamMonitor != null && identical(_liveMonitor, streamMonitor)) {
      _liveMonitor = null;
    }
    _clearProgress();
    if ((had != null || liveStream != null) && !_disposed) notifyListeners();
    try {
      if (streamMonitor != null) {
        await streamMonitor.stop();
      }
      if (liveStream != null) {
        await liveStream.stop();
      }
      final speaker = _speaker;
      if (speaker != null) {
        await speaker.stop();
      } else {
        if (had != null) _swallowNextCancel = true;
        await _tts.stop();
      }
    } catch (_) {
      // A failed stop must not block the next read.
    }
  }

  /// Pauses the current playback without losing the position.
  Future<void> pause() async {
    if (!canPause || _paused) return;
    _paused = true;
    if (!_disposed) notifyListeners();
    try {
      final speaker = _speaker;
      if (speaker is ClientDirectVoiceReplySpeaker) await speaker.pause();
    } catch (_) {}
  }

  /// Resumes the paused playback.
  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    if (!_disposed) notifyListeners();
    try {
      final speaker = _speaker;
      if (speaker is ClientDirectVoiceReplySpeaker) await speaker.resume();
    } catch (_) {}
  }

  void _clearProgress() {
    _paused = false;
    _segmentText = null;
    _segmentIndex = 0;
    _segmentCount = 0;
  }

  /// Serializes the stop/claim section: two quick taps on different replies
  /// cannot interleave, so the second tap always stops what the first
  /// started before claiming its own reply.
  Future<int?> _claim(String key) async {
    final previous = _claiming;
    final done = Completer<void>();
    _claiming = done.future;
    try {
      if (previous != null) await previous;
      await stop();
      if (_disposed) return null;
      final intent = ++_generation;
      _readingKey = key;
      notifyListeners();
      return intent;
    } finally {
      done.complete();
      if (identical(_claiming, done.future)) _claiming = null;
    }
  }

  Future<HandsFreeSpeechOutcome?> _speak(String text, int intent) async {
    final speaker = _speaker;
    if (speaker != null) {
      if (!_prepared) {
        _prepared = await speaker.prepare();
        if (!_prepared) return HandsFreeSpeechOutcome.unavailable;
      }
      if (speaker is ClientDirectVoiceReplySpeaker) {
        return speaker.speak(
          text,
          isCurrent: () => !_disposed && intent == _generation,
          onSegment: (segment, index, total) {
            if (_disposed || intent != _generation) return;
            _segmentText = segment;
            _segmentIndex = index;
            _segmentCount = total;
            notifyListeners();
          },
        );
      }
      return speaker.speak(
        text,
        isCurrent: () => !_disposed && intent == _generation,
      );
    }
    await _tts.stop();
    if (_disposed || intent != _generation) {
      return HandsFreeSpeechOutcome.canceled;
    }
    _speakingGeneration = intent;
    final result = await _tts.speak(text);
    if (result != 1) return HandsFreeSpeechOutcome.failed;
    return null;
  }

  void _terminal(HandsFreeSpeechOutcome outcome) {
    if (_disposed || _readingKey == null) return;
    if (_speakingGeneration != _generation) return;
    if (outcome == HandsFreeSpeechOutcome.canceled && _swallowNextCancel) {
      _swallowNextCancel = false;
      return;
    }
    _swallowNextCancel = false;
    _generation++;
    _readingKey = null;
    _clearProgress();
    notifyListeners();
    if (outcome == HandsFreeSpeechOutcome.failed) onUnavailable?.call();
  }

  /// Applies Classic's selected reply voice; best effort, so a missing voice
  /// degrades to the engine default instead of blocking read aloud.
  Future<void> _configureVoice() async {
    try {
      final prefs = await _prefs();
      final voiceName = prefs.getString('voice_name');
      final voiceLocale = prefs.getString('voice_locale');
      if (voiceName != null && voiceName.isNotEmpty) {
        if (voiceName == voiceLocale) {
          await _tts.setLanguage(voiceName);
        } else {
          await _tts.setVoice({'name': voiceName, 'locale': voiceLocale ?? ''});
        }
      }
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (_) {
      // Keep the engine default voice.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _readingKey = null;
    final streamMonitor = _streamMonitor;
    _streamMonitor = null;
    _clearProgress();
    _liveMonitor = null;
    final liveStream = _liveStream;
    _clearLiveStreamState();
    final speaker = _speaker;
    final owned = _ownedDirect;
    _ownedDirect = null;
    final ownedStreaming = _ownedStreaming;
    _ownedStreaming = null;
    final stopping = isParkedAutomotive
        ? Future<void>.value()
        : Future.wait<void>([
            if (streamMonitor != null)
              streamMonitor.stop().catchError((Object _) {}),
            if (liveStream != null) liveStream.stop().catchError((Object _) {}),
            if (speaker != null)
              speaker.stop().catchError((Object _) {})
            else
              _tts.stop().then<void>((_) {}, onError: (Object _) {}),
          ]).then((_) {});
    unawaited(
      stopping.catchError((Object _) {}).whenComplete(() async {
        await owned?.dispose();
        await ownedStreaming?.dispose();
      }),
    );
    super.dispose();
  }
}
