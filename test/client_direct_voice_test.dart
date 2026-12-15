// Client-direct voice: provider wire formats, relay fallback and key hygiene.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/client_direct_voice.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _configJson = {
  'ok': true,
  'stt': {
    'mode': 'direct',
    'wire': 'openai-multipart',
    'provider': 'openai',
    'base_url': 'https://stt.invalid/v1/',
    'api_key': 'fixture-stt-key',
    'model': 'whisper-1',
    'language': 'en',
    'timeout_s': 12,
    'hallucination_filter': {
      'phrases': ['thank you', 'thanks'],
      'repeat_regex': r'^(?:thank you|thanks|ok)[.,!\s]+$',
    },
  },
  'tts': {
    'mode': 'direct',
    'wire': 'openai-speech',
    'provider': 'openai',
    'base_url': 'https://tts.invalid/v1',
    'api_key': 'fixture-tts-key',
    'model': 'gpt-4o-mini-tts',
    'voice': 'alloy',
    'speed': 1.25,
    'extra_body': {'lang_code': 'en'},
  },
};

final _elevenLabsJson = {
  ..._configJson,
  'tts': {
    'mode': 'direct',
    'wire': 'elevenlabs-tts',
    'provider': 'elevenlabs',
    'base_url': 'https://tts-eleven.invalid/v1',
    'api_key': 'fixture-tts-key',
    'model': 'eleven_multilingual_v2',
    'voice': 'Jenny',
  },
};

/// A TTS config with a tiny timeout, for the timeout test.
Map<String, dynamic> _configJsonWithTts(Map<String, dynamic> tts) => {
  ..._configJson,
  'tts': tts,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory fixtureDir;

  setUp(() {
    fixtureDir = Directory('build/client-direct-voice-test')
      ..createSync(recursive: true);
    File(
      '${fixtureDir.path}/recording.m4a',
    ).writeAsBytesSync([0x00, 0x01, 0x02, 0x03]);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    if (fixtureDir.existsSync()) fixtureDir.deleteSync(recursive: true);
  });

  test('relay (unknown provider, old backend) keeps both directions null', () {
    expect(parseVoiceClientConfig(null), isNull);
    expect(parseVoiceClientConfig({'ok': false}), isNull);
    final relay = parseVoiceClientConfig({
      'ok': true,
      'stt': {'mode': 'relay', 'reason': 'local provider'},
      'tts': {'mode': 'relay', 'reason': 'no credentials'},
    });
    expect(relay?.sttIsDirect, isFalse);
    expect(relay?.ttsIsDirect, isFalse);
    final unknown = parseVoiceClientConfig({
      'ok': true,
      'stt': {
        'mode': 'direct',
        'wire': 'mystery',
        'base_url': 'https://x.invalid',
        'api_key': 'k',
      },
      'tts': {'mode': 'relay'},
    });
    expect(unknown?.sttIsDirect, isFalse);
  });

  test(
    'STT uses the profile wire, normalises JSON bodies and filters silence',
    () async {
      final seen = <http.Request>[];
      final client = MockClient((request) async {
        seen.add(request);
        return http.Response('{"text":"  hello there  "}', 200);
      });
      final store = VoiceClientConfigStore(
        fetchConfig: () async => _configJson,
        httpClient: client,
      );
      addTearDown(store.dispose);
      final config = await store.configFor('conn::profile');

      final transcript = await store.transcribe(
        '${fixtureDir.path}/recording.m4a',
        fileName: 'recording.m4a',
        mimeType: 'audio/mp4',
        config: config,
      );
      expect(transcript, 'hello there');
      expect(seen.single.method, 'POST');
      expect(
        seen.single.url.toString(),
        'https://stt.invalid/v1/audio/transcriptions',
      );
      expect(seen.single.headers['Authorization'], 'Bearer fixture-stt-key');
      expect(
        seen.single.headers['Content-Type'],
        contains('multipart/form-data'),
      );
      final body = seen.single.body;
      expect(body, contains('whisper-1'));
      expect(body, contains('response_format'));
    },
  );

  test('known hallucinations become silence; real repeats are kept', () async {
    final store = VoiceClientConfigStore(
      fetchConfig: () async => _configJson,
      httpClient: MockClient((_) async => http.Response('Thank you.', 200)),
    );
    addTearDown(store.dispose);
    final config = await store.configFor('conn::profile');
    expect(
      await store.transcribe(
        '${fixtureDir.path}/recording.m4a',
        fileName: 'recording.m4a',
        mimeType: 'audio/mp4',
        config: config,
      ),
      isEmpty,
    );
    expect(isSilenceHallucination('Thank. you.', config!.stt!), isFalse);
  });

  test('TTS posts the profile model/voice and returns audio bytes', () async {
    http.Request? seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('mp3-bytes', 200);
    });
    final store = VoiceClientConfigStore(
      fetchConfig: () async => _configJson,
      httpClient: client,
    );
    addTearDown(store.dispose);
    final config = await store.configFor('conn::profile');

    final audio = await store.synthesize('A reply.', config: config);
    expect(utf8.decode(audio!), 'mp3-bytes');
    expect(seen!.url.toString(), 'https://tts.invalid/v1/audio/speech');
    expect(seen!.headers['Authorization'], 'Bearer fixture-tts-key');
    final body = jsonDecode(seen!.body) as Map<String, dynamic>;
    expect(body['voice'], 'alloy');
    expect(body['speed'], 1.25);
    expect(body['lang_code'], 'en');
    expect(body['response_format'], 'mp3');
  });

  test('ElevenLabs TTS posts a text field with the model id', () async {
    http.Request? seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('mp3-bytes', 200);
    });
    final store = VoiceClientConfigStore(
      fetchConfig: () async => _elevenLabsJson,
      httpClient: client,
    );
    addTearDown(store.dispose);
    final config = await store.configFor('conn::profile');

    final audio = await store.synthesize('  A reply.  ', config: config);
    expect(utf8.decode(audio!), 'mp3-bytes');
    expect(
      seen!.url.toString(),
      'https://tts-eleven.invalid/v1/text-to-speech/Jenny',
    );
    expect(seen!.headers['xi-api-key'], 'fixture-tts-key');
    final body = jsonDecode(seen!.body) as Map<String, dynamic>;
    expect(body['text'], 'A reply.');
    expect(body.containsKey('input'), isFalse);
    expect(body['model_id'], 'eleven_multilingual_v2');
  });

  test('OpenAI speech TTS still posts the input field', () async {
    http.Request? seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('mp3-bytes', 200);
    });
    final store = VoiceClientConfigStore(
      fetchConfig: () async => _configJson,
      httpClient: client,
    );
    addTearDown(store.dispose);
    final config = await store.configFor('conn::profile');

    final audio = await store.synthesize('  A reply.  ', config: config);
    expect(utf8.decode(audio!), 'mp3-bytes');
    expect(seen!.url.toString(), 'https://tts.invalid/v1/audio/speech');
    final body = jsonDecode(seen!.body) as Map<String, dynamic>;
    expect(body['input'], 'A reply.');
    expect(body.containsKey('text'), isFalse);
  });

  test('provider rejection throws and is never silently relayed', () async {
    final store = VoiceClientConfigStore(
      fetchConfig: () async => _configJson,
      httpClient: MockClient((_) async => http.Response('bad key', 401)),
    );
    addTearDown(store.dispose);
    final config = await store.configFor('conn::profile');
    expect(
      () => store.transcribe(
        '${fixtureDir.path}/recording.m4a',
        fileName: 'recording.m4a',
        mimeType: 'audio/mp4',
        config: config,
      ),
      throwsA(
        isA<ClientDirectVoiceException>().having(
          (error) => error.message,
          'message',
          contains('HTTP 401'),
        ),
      ),
    );
  });

  test(
    'credentials stay in memory: no prefs write and cache drops on clear',
    () async {
      var fetches = 0;
      final store = VoiceClientConfigStore(
        fetchConfig: () async {
          fetches++;
          return _configJson;
        },
        httpClient: MockClient((_) async => http.Response('ok', 200)),
      );
      addTearDown(store.dispose);
      await store.configFor('conn::profile');
      await store.configFor('conn::profile');
      expect(fetches, 1);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);

      store.clear();
      await store.configFor('conn::profile');
      expect(fetches, 2);
      final source = File(
        'lib/core/services/client_direct_voice.dart',
      ).readAsStringSync();
      expect(source, isNot(contains('SharedPreferences')));
      expect(source, isNot(contains('FlutterSecureStorage')));
      expect(source, isNot(contains('print(')));
    },
  );

  test(
    'backgrounding drops the cache, even on a resumed-to-paused jump',
    () async {
      var fetches = 0;
      final store = VoiceClientConfigStore(
        fetchConfig: () async {
          fetches++;
          return _configJson;
        },
        httpClient: MockClient((_) async => http.Response('ok', 200)),
      );
      addTearDown(store.dispose);
      final binding = TestWidgetsFlutterBinding.instance;
      addTearDown(
        () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
      );
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await store.configFor('conn::profile');
      expect(fetches, 1);

      // No inactive/hidden in between: the store must neither assert on the
      // order nor keep credentials across it.
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await store.configFor('conn::profile');
      expect(fetches, 2);
    },
  );

  test(
    'a relay answer is kept for the TTL; a failed fetch is retried',
    () async {
      var fetches = 0;
      var fail = false;
      final store = VoiceClientConfigStore(
        fetchConfig: () async {
          fetches++;
          if (fail) throw const SocketException('unreachable');
          return null; // An older backend: 404, so relay.
        },
        httpClient: MockClient((_) async => http.Response('ok', 200)),
      );
      addTearDown(store.dispose);
      expect(await store.configFor('conn::profile'), isNull);
      expect(await store.configFor('conn::profile'), isNull);
      expect(fetches, 1);

      store.clear();
      fail = true;
      expect(await store.configFor('conn::profile'), isNull);
      expect(await store.configFor('conn::profile'), isNull);
      expect(fetches, 3);
    },
  );

  test('scope switch never reuses another profile\'s credentials', () async {
    var key = 'first';
    final store = VoiceClientConfigStore(
      fetchConfig: () async => {
        ..._configJson,
        'stt': {..._configJson['stt'] as Map, 'api_key': key},
      },
      httpClient: MockClient((_) async => http.Response('ok', 200)),
    );
    addTearDown(store.dispose);
    expect((await store.configFor('conn::first'))?.stt?.apiKey, 'first');
    key = 'second';
    expect((await store.configFor('conn::second'))?.stt?.apiKey, 'second');
  });

  test('toString never leaks the key', () {
    final config = parseVoiceClientConfig(_configJson)!;
    expect(config.stt!.toString(), isNot(contains('fixture')));
    expect(config.tts!.toString(), isNot(contains('fixture')));
  });

  group('TTS failure surfaces and logs', () {
    final logs = <String>[];

    setUp(() {
      logs.clear();
      debugPrint = (message, {int? wrapWidth}) =>
          logs.add(message is String ? message : message.toString());
    });

    tearDown(() {
      debugPrint = debugPrintThrottled;
    });

    test('timeout_s defaults to 30 and parses when given', () {
      final config = parseVoiceClientConfig(_configJson)!;
      expect(config.tts!.timeoutSeconds, 30);
      final parsed = parseVoiceClientConfig(
        _configJsonWithTts({
          ..._configJson['tts'] as Map<String, dynamic>,
          'timeout_s': 8,
        }),
      )!;
      expect(parsed.tts!.timeoutSeconds, 8);
      final nonPositive = parseVoiceClientConfig(
        _configJsonWithTts({
          ..._configJson['tts'] as Map<String, dynamic>,
          'timeout_s': 0,
        }),
      )!;
      expect(nonPositive.tts!.timeoutSeconds, 30);
    });

    test('a slow TTS provider times out and reports the provider', () async {
      final store = VoiceClientConfigStore(
        fetchConfig: () async => _configJsonWithTts({
          ..._configJson['tts'] as Map<String, dynamic>,
          'timeout_s': 0.05,
        }),
        httpClient: MockClient((_) async {
          await Future<void>.delayed(const Duration(seconds: 5));
          return http.Response('late', 200);
        }),
      );
      addTearDown(store.dispose);
      final config = await store.configFor('conn::profile');
      await expectLater(
        store.synthesize('Too slow.', config: config),
        throwsA(
          isA<ClientDirectVoiceException>().having(
            (error) => error.message,
            'message',
            contains('openai'),
          ),
        ),
      );
      expect(logs, isNotEmpty);
      expect(logs.join('\n'), isNot(contains('fixture-tts-key')));
      expect(logs.join('\n'), isNot(contains('tts.invalid')));
    });

    test('a non-2xx TTS answer throws the provider status', () async {
      final store = VoiceClientConfigStore(
        fetchConfig: () async => _configJson,
        httpClient: MockClient((_) async => http.Response('quota', 429)),
      );
      addTearDown(store.dispose);
      final config = await store.configFor('conn::profile');
      await expectLater(
        store.synthesize('A reply.', config: config),
        throwsA(
          isA<ClientDirectVoiceException>().having(
            (error) => error.message,
            'message',
            contains('HTTP 429'),
          ),
        ),
      );
    });

    test('a thrown TTS transport still reports, and relays nothing', () async {
      // The OSError message carries real secret shapes: the call's API key,
      // a bare sk_ key, the base URL and a credentialed URI. Assembled from
      // adjacent literals so no single line of source carries a complete
      // key-shaped token. None of them may reach the sanitized log line.
      final store = VoiceClientConfigStore(
        fetchConfig: () async => _configJson,
        httpClient: MockClient(
          (_) async => throw SocketException(
            'failed',
            osError: OSError(
              'refused fixture-tts-key sk_'
              'Zx9yKa1b2c3d4E5f '
              'https://tts.invalid/v1 '
              'https://user:'
              'secretpass'
              '@tts.invalid/v1?api_key=leak',
              111,
            ),
          ),
        ),
      );
      addTearDown(store.dispose);
      final config = await store.configFor('conn::profile');
      await expectLater(
        store.synthesize('A reply.', config: config),
        throwsA(
          isA<ClientDirectVoiceException>().having(
            (error) => error.message,
            'message',
            contains('openai'),
          ),
        ),
      );
      // The sanitized log line carries neither the key, an sk_ secret, the
      // host, the URI password, nor the leaked query value.
      final log = logs.join('\n');
      expect(log, isNot(contains('fixture-tts-key')));
      expect(log, isNot(contains('sk_')));
      expect(log, isNot(contains('tts.invalid')));
      expect(log, isNot(contains('secretpass')));
      expect(log, isNot(contains('leak')));
    });

    Future<ClientDirectVoiceException> failure(
      http.Client client, {
      Map<String, dynamic>? json,
    }) async {
      final store = VoiceClientConfigStore(
        fetchConfig: () async => json ?? _configJson,
        httpClient: client,
      );
      addTearDown(store.dispose);
      final config = await store.configFor('conn::profile');
      try {
        await store.synthesize('A reply.', config: config);
      } on ClientDirectVoiceException catch (error) {
        return error;
      }
      fail('synthesize did not throw');
    }

    test('401 and 403 name a rejected key, never the response body', () async {
      for (final status in [401, 403]) {
        final error = await failure(
          MockClient(
            (_) async => http.Response(
              '{"error":"bad key fixture-tts-key at https://tts.invalid"}',
              status,
            ),
          ),
        );
        expect(error.category, DirectVoiceFailure.keyRejected);
        expect(error.message, contains('HTTP $status'));
        expect(error.message, contains('openai'));
        expect(error.message, isNot(contains('fixture-tts-key')));
        expect(error.message, isNot(contains('tts.invalid')));
      }
    });

    test('429 is reported as rate limiting', () async {
      final error = await failure(
        MockClient((_) async => http.Response('slow down', 429)),
      );
      expect(error.category, DirectVoiceFailure.rateLimited);
      expect(error.message, contains('limiting'));
      expect(error.message, isNot(contains('slow down')));
    });

    test('another status keeps the generic HTTP status message', () async {
      final error = await failure(
        MockClient((_) async => http.Response('boom', 502)),
      );
      expect(error.category, DirectVoiceFailure.httpStatus);
      expect(error.message, 'openai TTS error (HTTP 502)');
    });

    test('a timeout names the provider and its whole seconds', () async {
      final error = await failure(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(seconds: 5));
          return http.Response('late', 200);
        }),
        json: _configJsonWithTts({
          ..._configJson['tts'] as Map<String, dynamic>,
          'timeout_s': 0.05,
        }),
      );
      expect(error.category, DirectVoiceFailure.timeout);
      expect(error.message, contains('openai'));
      expect(error.message, contains('0.1s'));
    });

    test('a refused connection is unreachable, without its address', () async {
      final error = await failure(
        MockClient(
          (_) async => throw http.ClientException(
            'Connection refused',
            Uri.parse('https://tts.invalid/v1/audio/speech'),
          ),
        ),
      );
      expect(error.category, DirectVoiceFailure.unreachable);
      expect(error.message, contains('Could not reach openai'));
      expect(error.message, isNot(contains('tts.invalid')));
    });

    test('a non-transport throw stays the generic request failure', () async {
      final error = await failure(
        MockClient((_) async => throw StateError('fixture-tts-key')),
      );
      expect(error.category, DirectVoiceFailure.failed);
      expect(error.message, 'openai TTS request failed');
    });

    test('a URL- or key-shaped provider name is never shown', () async {
      final error = await failure(
        MockClient((_) async => http.Response('', 500)),
        json: _configJsonWithTts({
          ..._configJson['tts'] as Map<String, dynamic>,
          'provider': 'https://user:pw@tts.invalid',
        }),
      );
      expect(error.message, 'TTS TTS error (HTTP 500)');
    });
  });
}
