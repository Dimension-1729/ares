import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:uuid/uuid.dart';

import 'client_direct_voice.dart';
import '../controllers/hands_free_conversation_controller.dart';
import 'hands_free_speech.dart';
import 'streaming_tts_speaker.dart';

/// Playback boundary for provider-synthesised MP3 bytes. Kept injectable so a
/// test can prove start/stop/cancel without a platform audio device.
abstract interface class DirectVoiceAudioSink {
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes);
  Future<void> stop();
}

/// Plays through one audioplayers player, opened on the first playback and
/// never before: a chat that is only shown (or a test platform without the
/// plugin) has no player at all. Each sink's player has an id of its own, so
/// two chats never drive the same native player.
class FlutterDirectVoiceAudioSink implements DirectVoiceAudioSink {
  FlutterDirectVoiceAudioSink({AudioPlayer Function(String playerId)? create})
    : _create = create ?? ((id) => AudioPlayer(playerId: id));

  final AudioPlayer Function(String playerId) _create;
  AudioPlayer? _player;
  bool _disposed = false;
  Completer<HandsFreeSpeechOutcome>? _active;
  StreamSubscription<void>? _subscription;

  AudioPlayer _ensurePlayer() =>
      _player ??= _create('ares-direct-voice-${const Uuid().v4()}');

  @override
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes) async {
    await stop();
    if (_disposed) return HandsFreeSpeechOutcome.canceled;
    final player = _ensurePlayer();
    final completer = Completer<HandsFreeSpeechOutcome>();
    _active = completer;
    _subscription = player.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) {
        completer.complete(HandsFreeSpeechOutcome.completed);
      }
    });
    await player.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
    return completer.future;
  }

  @override
  Future<void> stop() async {
    final active = _active;
    _active = null;
    await _subscription?.cancel();
    _subscription = null;
    // Nothing played yet: there is no player to stop, and none is opened.
    await _player?.stop();
    if (active != null && !active.isCompleted) {
      active.complete(HandsFreeSpeechOutcome.canceled);
    }
  }

  /// Ends playback and releases the native player, if one was opened.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final player = _player;
    _player = null;
    final active = _active;
    _active = null;
    await _subscription?.cancel();
    _subscription = null;
    if (active != null && !active.isCompleted) {
      active.complete(HandsFreeSpeechOutcome.canceled);
    }
    if (player != null) await player.dispose();
  }
}

/// Uses the profile's client-direct TTS wire when the gateway reports one,
/// otherwise delegates to the existing flutter_tts relay speaker. Provider
/// rejections throw to the caller; they are never silently replayed through
/// the gateway with a different provider.
class ClientDirectVoiceReplySpeaker implements StreamingReplySpeaker {
  ClientDirectVoiceReplySpeaker({
    required this.store,
    required this.scopeKey,
    required this.fallback,
    DirectVoiceAudioSink? sink,
    this.ownsFallback = false,
  }) : _ownedSink = sink == null ? FlutterDirectVoiceAudioSink() : null,
       _injectedSink = sink;

  final VoiceClientConfigStore store;
  final String scopeKey;
  final VoiceReplySpeaker fallback;
  final bool ownsFallback;

  /// The sink this speaker made, and so disposes. An injected sink belongs
  /// to whoever injected it.
  final FlutterDirectVoiceAudioSink? _ownedSink;
  final DirectVoiceAudioSink? _injectedSink;

  DirectVoiceAudioSink get _sink => _injectedSink ?? _ownedSink!;

  /// Resolves this scope's voice config ahead of the reply, so speaking it
  /// does not wait on a gateway round trip once it lands. Call when a spoken
  /// reply becomes expected; a failed read is retried when the reply comes.
  void warm() => unawaited(store.configFor(scopeKey));

  @override
  Future<bool> prepare() {
    warm();
    return fallback.prepare();
  }

  @override
  Future<HandsFreeSpeechOutcome> speak(
    String text, {
    required bool Function() isCurrent,
  }) async {
    final voice = (await store.configFor(scopeKey))?.tts;
    if (voice == null) {
      return fallback.speak(text, isCurrent: isCurrent);
    }
    final segments = splitForDirectTts(text);
    if (segments.isEmpty) return HandsFreeSpeechOutcome.canceled;
    Future<Uint8List?> fetch(int index) => store.synthesize(segments[index]);

    var bytes = await fetch(0);
    if (bytes == null || bytes.isEmpty) {
      return fallback.speak(text, isCurrent: isCurrent);
    }
    if (!isCurrent()) {
      return HandsFreeSpeechOutcome.canceled;
    }

    Future<Uint8List?>? pending = segments.length > 1 ? fetch(1) : null;
    for (var index = 0; index < segments.length; index++) {
      if (!isCurrent()) return HandsFreeSpeechOutcome.canceled;
      try {
        final outcome = await _sink.play(bytes!);
        if (outcome != HandsFreeSpeechOutcome.completed) return outcome;
      } catch (_) {
        return HandsFreeSpeechOutcome.failed;
      }
      if (!isCurrent()) return HandsFreeSpeechOutcome.canceled;
      if (index + 1 >= segments.length) break;
      bytes = await (pending ?? fetch(index + 1));
      if (bytes == null || bytes.isEmpty) {
        return HandsFreeSpeechOutcome.failed;
      }
      pending = index + 2 < segments.length ? fetch(index + 2) : null;
    }
    return HandsFreeSpeechOutcome.completed;
  }

  @override
  Future<LiveSpeechStreamHandle?> openLiveStream({
    required bool Function() isCurrent,
  }) async {
    final streaming = fallback;
    if (streaming is! StreamingReplySpeaker) return null;
    final voice = (await store.configFor(scopeKey))?.tts;
    // When client-direct TTS is active, keep client-direct synthesis rather
    // than opening a gateway PCM relay socket.
    if (voice != null || !isCurrent()) return null;
    return streaming.openLiveStream(isCurrent: isCurrent);
  }

  @override
  Future<void> stop() async {
    await _sink.stop();
    await fallback.stop();
  }

  /// Ends playback and releases the player this speaker opened. When
  /// [ownsFallback] is true and [fallback] is a [StreamingReplySpeaker], it is
  /// disposed too. The underlying flutter_tts engine outlives this speaker.
  @override
  Future<void> dispose() async {
    try {
      await _ownedSink?.dispose();
    } catch (_) {
      // Releasing a player that never finished opening is best effort.
    }
    if (ownsFallback && fallback is StreamingReplySpeaker) {
      try {
        await (fallback as StreamingReplySpeaker).dispose();
      } catch (_) {}
    }
  }
}

/// Splits a reply into context-sized segments so playback can start after the
/// first segment instead of waiting for the whole reply to synthesize.
List<String> splitForDirectTts(String text, {int limit = 300}) {
  final words = text.trim().split(RegExp(r'\s+'));
  final segments = <String>[];
  var current = '';
  for (final word in words) {
    if (word.isEmpty) continue;
    final candidate = current.isEmpty ? word : '$current $word';
    if (candidate.length > limit && current.isNotEmpty) {
      segments.add(current);
      current = word;
    } else {
      current = candidate;
    }
  }
  if (current.isNotEmpty) segments.add(current);
  return segments;
}
