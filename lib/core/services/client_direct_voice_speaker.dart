import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:uuid/uuid.dart';

import 'client_direct_voice.dart';
import '../controllers/hands_free_conversation_controller.dart';
import 'hands_free_speech.dart';
import 'read_aloud_preference.dart';
import 'streaming_tts_speaker.dart';

/// Playback boundary for provider-synthesised MP3 bytes. Kept injectable so a
/// test can prove start/stop/cancel without a platform audio device.
abstract interface class DirectVoiceAudioSink {
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes);
  Future<void> stop();
}

/// Optional capability for a sink backed by a player that can pause and resume
/// without losing its position.
abstract interface class PausableDirectVoiceAudioSink {
  Future<void> pause();
  Future<void> resume();
}

/// Plays through one audioplayers player, opened on the first playback and
/// never before: a chat that is only shown (or a test platform without the
/// plugin) has no player at all. Each sink's player has an id of its own, so
/// two chats never drive the same native player.
class FlutterDirectVoiceAudioSink
    implements DirectVoiceAudioSink, PausableDirectVoiceAudioSink {
  FlutterDirectVoiceAudioSink({AudioPlayer Function(String playerId)? create})
    : _create = create ?? ((id) => AudioPlayer(playerId: id));

  final AudioPlayer Function(String playerId) _create;
  AudioPlayer? _player;
  bool _disposed = false;
  bool _paused = false;
  Completer<HandsFreeSpeechOutcome>? _active;
  StreamSubscription<void>? _subscription;

  AudioPlayer _ensurePlayer() =>
      _player ??= _create('ares-direct-voice-${const Uuid().v4()}');

  @override
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes) async {
    await stop();
    if (_disposed) return HandsFreeSpeechOutcome.canceled;
    _paused = false;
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
  Future<void> pause() async {
    if (_disposed || _active == null || _paused) return;
    _paused = true;
    await _player?.pause();
  }

  @override
  Future<void> resume() async {
    if (_disposed || _active == null || !_paused) return;
    _paused = false;
    await _player?.resume();
  }

  @override
  Future<void> stop() async {
    _paused = false;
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
    bool Function()? segmented,
  }) : segmented = segmented ?? (() => readAloudSegmentsEnabled.value),
       _ownedSink = sink == null ? FlutterDirectVoiceAudioSink() : null,
       _injectedSink = sink;

  final VoiceClientConfigStore store;
  final String scopeKey;
  final VoiceReplySpeaker fallback;
  final bool ownsFallback;

  /// Whether a reply is synthesised in segments (start speaking sooner) or
  /// in one request. Read at the start of every reply.
  final bool Function() segmented;

  bool _paused = false;
  Completer<void>? _resumeGate;

  bool get supportsPause => _sink is PausableDirectVoiceAudioSink;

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
    void Function(String segment, int index, int total)? onSegment,
  }) async {
    final voice = (await store.configFor(scopeKey))?.tts;
    if (voice == null) {
      return fallback.speak(text, isCurrent: isCurrent);
    }
    // Off: one request for the whole reply, as before segmenting existed.
    final segments = segmented()
        ? splitForDirectTts(text)
        : [if (text.trim().isNotEmpty) text.trim()];
    if (segments.isEmpty) return HandsFreeSpeechOutcome.canceled;
    // A prefetch can fail, or be abandoned by a stop, before anyone awaits
    // it: mark its error handled so it is never an uncaught zone error. A
    // later await still receives the error.
    Future<Uint8List?> fetch(int index) {
      final flight = store.synthesize(segments[index]);
      unawaited(flight.then<void>((_) {}, onError: (Object _) {}));
      return flight;
    }

    var bytes = await fetch(0);
    if (bytes == null || bytes.isEmpty) {
      return fallback.speak(text, isCurrent: isCurrent);
    }
    if (!isCurrent()) {
      return HandsFreeSpeechOutcome.canceled;
    }

    // At most the playing segment and the next one are held in memory.
    Future<Uint8List?>? pending = segments.length > 1 ? fetch(1) : null;
    for (var index = 0; index < segments.length; index++) {
      if (!isCurrent()) return HandsFreeSpeechOutcome.canceled;
      onSegment?.call(segments[index], index, segments.length);
      await _waitIfPaused();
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
      pending = null;
      // Stopped while the next segment was being fetched: start no more.
      if (!isCurrent()) return HandsFreeSpeechOutcome.canceled;
      if (bytes == null || bytes.isEmpty) {
        return HandsFreeSpeechOutcome.failed;
      }
      pending = index + 2 < segments.length ? fetch(index + 2) : null;
    }
    return HandsFreeSpeechOutcome.completed;
  }

  Future<void> _waitIfPaused() async {
    while (_paused) {
      _resumeGate ??= Completer<void>();
      await _resumeGate!.future;
    }
  }

  Future<void> pause() async {
    if (_paused) return;
    _paused = true;
    final sink = _sink;
    if (sink is PausableDirectVoiceAudioSink) {
      await (sink as PausableDirectVoiceAudioSink).pause();
    }
  }

  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    final gate = _resumeGate;
    _resumeGate = null;
    gate?.complete();
    final sink = _sink;
    if (sink is PausableDirectVoiceAudioSink) {
      await (sink as PausableDirectVoiceAudioSink).resume();
    }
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
    _paused = false;
    final gate = _resumeGate;
    _resumeGate = null;
    gate?.complete();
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

/// Splits a reply into context-sized segments the way the Obsidian plugin does:
/// whole short paragraphs are grouped up to [limit], an oversized paragraph is
/// spoken as sentence-sized pieces, and a heading starts a new segment.
List<String> splitForDirectTts(String text, {int limit = 300}) {
  final normalized = text.trim().replaceAll(RegExp(r'[ \t]+'), ' ');
  if (normalized.isEmpty) return const [];

  final units = <_TtsUnit>[];
  for (final block in normalized.split(RegExp(r'\n\s*\n'))) {
    final raw = block.trim();
    if (raw.isEmpty) continue;
    final heading = RegExp(r'^\s{0,3}#{1,6}\s').hasMatch(raw);
    final prose = raw.replaceAll(RegExp(r'\s*\n\s*'), ' ').trim();
    if (prose.length <= limit) {
      units.add(_TtsUnit(prose, heading: heading));
      continue;
    }
    for (final sentence in _sentences(prose)) {
      if (sentence.length <= limit) {
        units.add(_TtsUnit(sentence));
      } else {
        for (final part in _splitLongSentence(sentence, limit)) {
          units.add(_TtsUnit(part));
        }
      }
    }
  }

  final segments = <String>[];
  String? current;
  for (final unit in units) {
    if (unit.heading && current != null) {
      segments.add(current);
      current = null;
    }
    if (current == null) {
      current = unit.text;
      continue;
    }
    final candidate = '$current\n\n${unit.text}';
    if (candidate.length <= limit) {
      current = candidate;
    } else {
      segments.add(current);
      current = unit.text;
    }
  }
  if (current != null) segments.add(current);
  return segments;
}

class _TtsUnit {
  const _TtsUnit(this.text, {this.heading = false});

  final String text;
  final bool heading;
}

List<String> _sentences(String text) {
  final sentences = <String>[];
  var start = 0;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    // Full-width terminators end a sentence without a following space.
    final fullWidth = char == '。' || char == '！' || char == '？';
    if (!fullWidth && char != '.' && char != '!' && char != '?') continue;
    var end = i + 1;
    while (end < text.length && '"\')]」』）'.contains(text[end])) {
      end++;
    }
    if (!fullWidth && end < text.length && text[end] != ' ') continue;
    final sentence = text.substring(start, end).trim();
    if (sentence.isNotEmpty) sentences.add(sentence);
    start = end;
    while (start < text.length && text[start] == ' ') {
      start++;
    }
    i = start - 1;
  }
  final tail = text.substring(start).trim();
  if (tail.isNotEmpty) sentences.add(tail);
  return sentences;
}

List<String> _splitLongSentence(String sentence, int limit) {
  final pieces = sentence.split(RegExp(r'(?<=[，、])|,\s*'));
  final chunks = <String>[];
  var current = '';
  for (var i = 0; i < pieces.length; i++) {
    final raw = pieces[i];
    // A full-width comma stays on its clause; an ASCII one was consumed.
    final piece = i == pieces.length - 1 || RegExp(r'[，、]$').hasMatch(raw)
        ? raw
        : '$raw,';
    if (piece.length > limit) {
      if (current.isNotEmpty) {
        chunks.add(current);
        current = '';
      }
      var wordLine = '';
      for (final word in _hardCut(piece.split(RegExp(r'\s+')), limit)) {
        final candidate = wordLine.isEmpty ? word : '$wordLine $word';
        if (candidate.length > limit && wordLine.isNotEmpty) {
          chunks.add(wordLine);
          wordLine = word;
        } else {
          wordLine = candidate;
        }
      }
      if (wordLine.isNotEmpty) chunks.add(wordLine);
      continue;
    }
    final candidate = current.isEmpty ? piece : '$current $piece';
    if (candidate.length > limit && current.isNotEmpty) {
      chunks.add(current);
      current = piece;
    } else {
      current = candidate;
    }
  }
  if (current.isNotEmpty) chunks.add(current);
  return chunks;
}

/// Text with no spaces (CJK, a long URL) still has to fit the limit: a word
/// longer than [limit] is cut into [limit]-sized pieces.
Iterable<String> _hardCut(Iterable<String> words, int limit) sync* {
  for (final word in words) {
    if (word.length <= limit) {
      yield word;
      continue;
    }
    for (var start = 0; start < word.length; start += limit) {
      final end = start + limit < word.length ? start + limit : word.length;
      yield word.substring(start, end);
    }
  }
}
