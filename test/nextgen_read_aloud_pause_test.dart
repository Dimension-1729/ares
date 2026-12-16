// Pause, resume and the highlighted segment for provider-direct read aloud
// (#550), and the "Highlight the sentence being read" switch.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/controllers/hands_free_conversation_controller.dart'
    show HandsFreeSpeechOutcome;
import 'package:hermes_android/core/services/client_direct_voice.dart';
import 'package:hermes_android/core/services/client_direct_voice_speaker.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hands_free_speech.dart';
import 'package:hermes_android/core/services/read_aloud_preference.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/read_aloud.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/read_aloud_segment_caption.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PausableSink
    implements DirectVoiceAudioSink, PausableDirectVoiceAudioSink {
  int plays = 0;
  int pauses = 0;
  int resumes = 0;
  Completer<HandsFreeSpeechOutcome>? active;

  @override
  Future<HandsFreeSpeechOutcome> play(Uint8List bytes) {
    plays++;
    return (active = Completer()).future;
  }

  void finish() => active!.complete(HandsFreeSpeechOutcome.completed);

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> resume() async => resumes++;

  @override
  Future<void> stop() async {
    final playing = active;
    if (playing != null && !playing.isCompleted) {
      playing.complete(HandsFreeSpeechOutcome.canceled);
    }
  }
}

/// A non-direct speaker: the relay or the device engine.
class _PlainSpeaker implements VoiceReplySpeaker {
  Completer<HandsFreeSpeechOutcome>? gate;
  @override
  Future<bool> prepare() async => true;
  @override
  Future<HandsFreeSpeechOutcome> speak(
    String text, {
    required bool Function() isCurrent,
  }) => (gate = Completer()).future;
  @override
  Future<void> stop() async {
    final g = gate;
    if (g != null && !g.isCompleted) {
      g.complete(HandsFreeSpeechOutcome.canceled);
    }
  }
}

VoiceClientConfigStore _directStore() => VoiceClientConfigStore(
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
  httpClient: MockClient((_) async => http.Response('mp3', 200)),
);

/// Three paragraphs that each fill most of a 300-character segment.
final _longReply = [
  for (var i = 1; i <= 3; i++) 'Paragraph $i ${'word ' * 50}'.trim(),
].join('\n\n');

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ttsChannel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    readAloudSegmentsEnabled.value = true;
    readAloudHighlightEnabled.value = true;
    messenger.setMockMethodCallHandler(ttsChannel, (call) async => 1);
  });
  tearDown(() => messenger.setMockMethodCallHandler(ttsChannel, null));

  group('NgReadAloud pause', () {
    late VoiceClientConfigStore store;
    late _PausableSink sink;
    late NgReadAloud controller;

    setUp(() {
      store = _directStore();
      sink = _PausableSink();
      controller = NgReadAloud(
        speaker: ClientDirectVoiceReplySpeaker(
          store: store,
          scopeKey: 'test',
          fallback: _PlainSpeaker(),
          sink: sink,
        ),
      );
    });
    tearDown(() {
      controller.dispose();
      store.dispose();
    });

    test('reports segments and holds the next one while paused', () async {
      final reading = controller.read('a', _longReply);
      await _settle();
      expect(controller.segmentIndex, 0);
      expect(controller.segmentCount, 3);
      expect(controller.canPause, isTrue);

      await controller.pause();
      expect(controller.paused, isTrue);
      expect(sink.pauses, 1);
      // The segment ends (e.g. it was nearly over): nothing more starts.
      sink.finish();
      await _settle();
      expect(sink.plays, 1);
      expect(controller.readingKey, 'a');

      await controller.resume();
      expect(controller.paused, isFalse);
      expect(sink.resumes, 1);
      await _settle();
      expect(sink.plays, 2);
      expect(controller.segmentIndex, 1);

      await controller.stop();
      await reading;
      expect(controller.segmentCount, 0);
    });

    test('Stop while paused ends the read and clears pause', () async {
      final reading = controller.read('a', _longReply);
      await _settle();
      await controller.pause();
      await controller.stop();
      await reading;
      expect(controller.readingKey, isNull);
      expect(controller.paused, isFalse);
      expect(controller.canPause, isFalse);
    });

    test('leaving the chat while paused does not hang the read', () async {
      final reading = controller.read('a', _longReply);
      await _settle();
      await controller.pause();
      sink.finish();
      await _settle();
      final disposing = NgReadAloud(speaker: _PlainSpeaker());
      disposing.dispose();
      controller.dispose();
      await reading.timeout(const Duration(seconds: 1));
      controller = NgReadAloud(speaker: _PlainSpeaker());
    });
  });

  test('a non-direct read offers no pause and ignores one', () async {
    final speaker = _PlainSpeaker();
    final controller = NgReadAloud(speaker: speaker);
    addTearDown(controller.dispose);
    final reading = controller.read('a', 'Hello.');
    await _settle();
    expect(controller.readingKey, 'a');
    expect(controller.canPause, isFalse);
    await controller.pause();
    expect(controller.paused, isFalse);
    await controller.stop();
    await reading;
  });

  test('plainSegmentText drops markdown markers', () {
    expect(
      plainSegmentText('# Title Body **bold** `code`'),
      'Title Body bold code',
    );
    expect(plainSegmentText('- one\n2. two'), 'one\ntwo');
  });

  group('transcript controls', () {
    Future<(NgChatController, NextGenGateway, NgReadAloud)> pumpChat(
      WidgetTester tester, {
      required NgReadAloud controller,
      Size? size,
      double textScale = 1,
    }) async {
      final prefs = await SharedPreferences.getInstance();
      final conn = SavedConnection(
        id: 'c1',
        label: 'Home',
        host: '10.0.0.5',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://10.0.0.5:9119',
        singleLogin: true,
        signInMethod: 'none',
      );
      final gateway = NextGenGateway(conn);
      final chat = NgChatController(gateway, sessionId: 'stored')
        ..runtimeId = 'stored';
      chat.debugApplyHistory([
        {'role': 'user', 'content': 'Q1'},
        {'role': 'assistant', 'content': _longReply},
      ]);
      if (size != null) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
      }
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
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
                readAloudFactory: () => controller,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      return (chat, gateway, controller);
    }

    Future<void> teardownChat(
      WidgetTester tester,
      NgChatController chat,
      NextGenGateway gateway,
    ) async {
      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
    }

    Future<void> tapTip(WidgetTester tester, String tooltip) async {
      final target = find.byTooltip(tooltip);
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
    }

    Future<void> startReading(WidgetTester tester) async {
      await tapTip(tester, 'Read aloud');
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
    }

    testWidgets('direct read shows Pause/Resume, Stop and the highlighted '
        'part; the switch hides and restores the highlight', (tester) async {
      final store = _directStore();
      final sink = _PausableSink();
      final controller = NgReadAloud(
        speaker: ClientDirectVoiceReplySpeaker(
          store: store,
          scopeKey: 'test',
          fallback: _PlainSpeaker(),
          sink: sink,
        ),
      );
      final (chat, gateway, _) = await pumpChat(tester, controller: controller);
      await startReading(tester);

      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.byTooltip('Stop'), findsOneWidget);
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsOneWidget);
      expect(find.textContaining('Part 1 of 3'), findsOneWidget);

      await tapTip(tester, 'Pause');
      expect(find.byTooltip('Resume'), findsOneWidget);
      expect(sink.pauses, 1);
      await tapTip(tester, 'Resume');
      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(sink.resumes, 1);

      await ReadAloudPreferenceStore.setHighlightEnabled(false);
      await tester.pump();
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsNothing);
      expect(find.byTooltip('Pause'), findsOneWidget);
      await ReadAloudPreferenceStore.setHighlightEnabled(true);
      await tester.pump();
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsOneWidget);

      await tapTip(tester, 'Stop');
      await tester.pump();
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsNothing);
      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.byTooltip('Read aloud'), findsOneWidget);
      await teardownChat(tester, chat, gateway);
      store.dispose();
    });

    testWidgets('a relay read keeps Stop alone, with no highlight', (
      tester,
    ) async {
      final controller = NgReadAloud(speaker: _PlainSpeaker());
      final (chat, gateway, _) = await pumpChat(tester, controller: controller);
      await startReading(tester);
      expect(find.byTooltip('Stop'), findsOneWidget);
      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsNothing);
      await teardownChat(tester, chat, gateway);
    });

    testWidgets('320 px wide at 2x text: no overflow while reading', (
      tester,
    ) async {
      final store = _directStore();
      final controller = NgReadAloud(
        speaker: ClientDirectVoiceReplySpeaker(
          store: store,
          scopeKey: 'test',
          fallback: _PlainSpeaker(),
          sink: _PausableSink(),
        ),
      );
      final (chat, gateway, _) = await pumpChat(
        tester,
        controller: controller,
        size: const Size(320, 640),
        textScale: 2,
      );
      final readAloud = find.byTooltip('Read aloud');
      await tester.ensureVisible(readAloud);
      await tester.pump();
      await startReading(tester);
      final pause = find.byTooltip('Pause');
      await tester.ensureVisible(pause);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final box = tester.getSize(
        find.ancestor(of: pause, matching: find.byType(IconButton)).first,
      );
      expect(box.width, greaterThanOrEqualTo(48));
      expect(box.height, greaterThanOrEqualTo(48));
      expect(find.byKey(NgReadAloudSegmentCaption.captionKey), findsOneWidget);
      await teardownChat(tester, chat, gateway);
      store.dispose();
    });
  });
}
