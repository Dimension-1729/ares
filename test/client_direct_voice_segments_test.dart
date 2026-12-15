// Segmented client-direct read aloud (#548): order, one-ahead prefetch,
// cancellation while a segment is being fetched, mid-reply provider
// failures, and the "Start speaking sooner" toggle.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/hands_free_conversation_controller.dart';
import 'package:hermes_android/core/services/client_direct_voice.dart';
import 'package:hermes_android/core/services/client_direct_voice_speaker.dart';
import 'package:hermes_android/core/services/hands_free_speech.dart';
import 'package:hermes_android/core/services/read_aloud_preference.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Records what it plays; each play waits until the test finishes it.
class _Sink implements DirectVoiceAudioSink {
  final played = <String>[];
  Completer<HandsFreeSpeechOutcome>? active;

  @override
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes) {
    played.add(utf8.decode(bytes));
    final completer = active = Completer();
    return completer.future;
  }

  void finish() => active!.complete(HandsFreeSpeechOutcome.completed);

  @override
  Future<void> stop() async {
    final playing = active;
    if (playing != null && !playing.isCompleted) {
      playing.complete(HandsFreeSpeechOutcome.canceled);
    }
  }
}

class _Fallback implements VoiceReplySpeaker {
  final spoken = <String>[];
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
  Future<void> stop() async {}
}

/// A provider whose answers the test releases one by one. Each request's
/// body text comes back as the "MP3" bytes so plays can be told apart.
class _Provider {
  final requests = <String>[];
  final _answers = <Completer<http.Response>>[];

  late final client = MockClient((request) {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    requests.add(body['input'] as String);
    final answer = Completer<http.Response>();
    _answers.add(answer);
    return answer.future;
  });

  void answer(int index, {int status = 200}) => _answers[index].complete(
    http.Response.bytes(
      status == 200 ? utf8.encode(requests[index]) : const <int>[],
      status,
    ),
  );
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const _reply =
    'First paragraph is here.\n\nSecond paragraph is here.\n\n'
    'Third paragraph is here.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Provider provider;
  late VoiceClientConfigStore store;
  late _Sink sink;
  late _Fallback fallback;

  ClientDirectVoiceReplySpeaker speaker({bool segmented = true}) =>
      ClientDirectVoiceReplySpeaker(
        store: store,
        scopeKey: 'test',
        fallback: fallback,
        sink: sink,
        segmented: () => segmented,
      );

  setUp(() {
    provider = _Provider();
    store = VoiceClientConfigStore(
      fetchConfig: () async => {
        'ok': true,
        'stt': {'mode': 'relay'},
        'tts': {
          'mode': 'direct',
          'wire': 'openai-speech',
          'provider': 'openai',
          'base_url': 'https://tts.invalid/v1',
          'api_key': 'fixture-tts-key',
          'model': 'gpt-4o-mini-tts',
          'voice': 'alloy',
        },
      },
      httpClient: provider.client,
    );
    sink = _Sink();
    fallback = _Fallback();
  });

  tearDown(() => store.dispose());

  // Three paragraphs of about 260 characters: each fits the speaker's
  // default 300-character segment, two together do not.
  final longReply = [
    for (var i = 1; i <= 3; i++) 'Paragraph $i ${'word ' * 50}'.trim(),
  ].join('\n\n');

  test('plays segments in order, fetching only one ahead', () async {
    final segments = splitForDirectTts(longReply);
    expect(segments, hasLength(3));
    final done = speaker().speak(longReply, isCurrent: () => true);
    await _settle();
    expect(provider.requests, [segments[0]]);
    provider.answer(0);
    await _settle();
    // Segment 1 plays while segment 2 is fetched; nothing further yet.
    expect(sink.played, [segments[0]]);
    expect(provider.requests, [segments[0], segments[1]]);
    provider.answer(1);
    await _settle();
    expect(provider.requests, hasLength(2));
    sink.finish();
    await _settle();
    expect(sink.played, [segments[0], segments[1]]);
    expect(provider.requests, segments);
    provider.answer(2);
    sink.finish();
    await _settle();
    sink.finish();
    expect(await done, HandsFreeSpeechOutcome.completed);
    expect(sink.played, segments);
    expect(fallback.spoken, isEmpty);
  });

  test('stop while the next segment is fetched plays and fetches nothing '
      'more', () async {
    var current = true;
    final segments = splitForDirectTts(longReply);
    final done = speaker().speak(longReply, isCurrent: () => current);
    await _settle();
    provider.answer(0);
    await _settle();
    sink.finish(); // Segment 1 ends; segment 2 is still being fetched.
    await _settle();
    current = false; // The person pressed Stop.
    provider.answer(1);
    expect(await done, HandsFreeSpeechOutcome.canceled);
    await _settle();
    expect(sink.played, [segments[0]]);
    expect(provider.requests, [segments[0], segments[1]]);
  });

  test('a prefetch that fails after Stop is never an uncaught error', () async {
    final speaking = speaker();
    final done = speaking.speak(longReply, isCurrent: () => true);
    await _settle();
    provider.answer(0);
    await _settle();
    await speaking.stop(); // Cancels segment 1 while segment 2 is in flight.
    expect(await done, HandsFreeSpeechOutcome.canceled);
    provider.answer(1, status: 429);
    // An unhandled prefetch error would fail this test as uncaught.
    await _settle();
  });

  test(
    'a provider rate limit mid-reply surfaces after the played part',
    () async {
      final segments = splitForDirectTts(longReply);
      final done = speaker().speak(longReply, isCurrent: () => true);
      final outcome = expectLater(
        done,
        throwsA(
          isA<ClientDirectVoiceException>().having(
            (error) => error.category,
            'category',
            DirectVoiceFailure.rateLimited,
          ),
        ),
      );
      await _settle();
      provider.answer(0);
      await _settle();
      provider.answer(1, status: 429);
      await _settle();
      expect(sink.played, [segments[0]]);
      sink.finish();
      await outcome;
      expect(sink.played, [segments[0]]);
    },
  );

  test('off synthesises the whole reply in one request', () async {
    final done = speaker(segmented: false).speak(_reply, isCurrent: () => true);
    await _settle();
    expect(provider.requests, [_reply]);
    provider.answer(0);
    await _settle();
    sink.finish();
    expect(await done, HandsFreeSpeechOutcome.completed);
    expect(sink.played, [_reply]);
  });

  test('the default follows the persisted toggle at each reply', () async {
    addTearDown(() => readAloudSegmentsEnabled.value = true);
    final speaking = ClientDirectVoiceReplySpeaker(
      store: store,
      scopeKey: 'test',
      fallback: fallback,
      sink: sink,
    );
    readAloudSegmentsEnabled.value = false;
    final whole = speaking.speak(longReply, isCurrent: () => true);
    await _settle();
    expect(provider.requests, [longReply]);
    provider.answer(0);
    await _settle();
    sink.finish();
    await whole;

    readAloudSegmentsEnabled.value = true;
    var current = true;
    final split = speaking.speak(longReply, isCurrent: () => current);
    await _settle();
    expect(provider.requests.last, splitForDirectTts(longReply).first);
    current = false;
    provider.answer(1);
    expect(await split, HandsFreeSpeechOutcome.canceled);
  });

  group('splitForDirectTts without spaces', () {
    test('full-width sentence ends split CJK text', () {
      expect(splitForDirectTts('第一句。第二句！第三句？', limit: 4), [
        '第一句。',
        '第二句！',
        '第三句？',
      ]);
    });

    test('a run with no spaces is cut to the limit', () {
      final segments = splitForDirectTts('a' * 25, limit: 10);
      expect(segments, ['a' * 10, 'a' * 10, 'a' * 5]);
    });

    test('a full-width comma keeps its clause', () {
      final segments = splitForDirectTts('前半部分很长，后半部分也很长', limit: 8);
      expect(segments, ['前半部分很长，', '后半部分也很长']);
    });
  });
}
