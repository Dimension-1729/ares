// A canonical gateway publishes a question or approval as a
// `clarify.request` / `approval.request` event and leaves it out of
// `session.events.since`'s `open_requests`. A chat that missed the live frame
// (the phone slept, the app was in the background, or the owner retired its
// subscription) gets it back only as a replayed frame. Before 5.2.4 the
// catch-up applied those frames to the transcript and dropped the prompt, so
// the agent waited on a question the chat never showed. The frame shapes are
// the ones a live Hermes gateway sent on 10 Dec 2026.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/canonical_replay_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? savedHttpOverrides;
  setUp(() {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => HttpOverrides.global = savedHttpOverrides);

  final sid = fixtureSessionId;
  final snapshot = fixtureMap(['turn', 'snapshot_running']);
  final epoch = snapshot['replay_epoch'] as String;

  Map<String, dynamic> frame(int seq, String type, Map<String, dynamic> body) =>
      {
        'admission_id': 'adm-a',
        'authority_epoch': 7,
        'execution_generation': 3,
        'payload': body,
        'replay_epoch': epoch,
        'seq': seq,
        'session_id': sid,
        'type': type,
      };

  Map<String, dynamic> clarify(String id) => {
    'kind': 'clarify',
    'prompt_id': id,
    'execution_generation': 3,
    'question': 'Which sites should the check cover?',
    'choices': ['Only the app pages', 'Every Sam Russell Tech site'],
    'multi_select': false,
    'timeout_s': 600,
  };

  Map<String, dynamic> since(List<Map<String, dynamic>> events) => {
    'count': events.length,
    'epoch': epoch,
    'events': events,
    'last_sequence': events.last['seq'],
    'latest_seq': events.last['seq'],
    'open_requests': <Object>[],
    'replay_epoch': epoch,
    'snapshot_required': false,
    'truncated': false,
  };

  Future<({FixtureGateway gateway, NgChatController chat})> openChat(
    Map<String, dynamic> Function() replay,
  ) async {
    final live = await greetingSocket(fixtureMap(['ready_frame']));
    addTearDown(() async {
      live.socket.close();
      await live.server.close(force: true);
    });
    final gateway = FixtureGateway(
      readyFrame: fixtureMap(['ready_frame']),
      liveSocket: live.socket,
      handlers: {
        'session.resume': (_) => fixtureMap(['turn', 'snapshot_running']),
        'session.events.since': (_) => replay(),
      },
    );
    // As NextGenGateway wires its own socket.
    live.socket
      ..onServerRequest = gateway.acceptServerRequest
      ..onStreamEvent = gateway.debugEmit;
    final chat = NgChatController(gateway, sessionId: sid);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await chat.open();
    expect(chat.runtimeId, sid);
    expect(chat.request, isNull);
    return (gateway: gateway, chat: chat);
  }

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test(
    'a question asked while the chat was away shows after the catch-up',
    () async {
      final o = await openChat(
        () => since([
          frame(3, 'clarify.request', clarify('q-away')),
          frame(4, 'message.delta', {'text': 'still working'}),
        ]),
      );
      o.chat.resync();
      await settle();
      final request = o.chat.request;
      expect(request, isNotNull);
      expect(request!.kind, NgRequestKind.clarify);
      expect(request.request.id, 'q-away');
      expect(
        request.questions.single.question,
        'Which sites should the check cover?',
      );
      expect(request.questions.single.choices, hasLength(2));
    },
  );

  test(
    'an approval asked while the chat was away shows after the catch-up',
    () async {
      final o = await openChat(
        () => since([
          frame(3, 'approval.request', {
            'kind': 'approval',
            'prompt_id': 'a-away',
            'execution_generation': 3,
            'command': 'rm -rf build',
            'description': 'Delete the build folder',
            'choices': ['once', 'deny', 'session', 'always'],
          }),
        ]),
      );
      o.chat.resync();
      await settle();
      expect(o.chat.request?.kind, NgRequestKind.approval);
      expect(o.chat.request?.request.id, 'a-away');
    },
  );

  test('a question asked and settled while away does not show', () async {
    final o = await openChat(
      () => since([
        frame(3, 'clarify.request', clarify('q-gone')),
        frame(4, 'clarify.settled', {
          'prompt_id': 'q-gone',
          'execution_generation': 3,
        }),
      ]),
    );
    o.chat.resync();
    await settle();
    expect(o.chat.request, isNull);
    expect(o.gateway.openRequests, isEmpty);
  });

  test('a question already on screen survives the catch-up its own gap '
      'starts, and is not reset', () async {
    final o = await openChat(
      () => since([frame(3, 'clarify.request', clarify('q-live'))]),
    );
    // Delivered live first, as the socket hands it over.
    final first = o.gateway.socket!.replayPromptEvent(
      fixtureEvent({
        'jsonrpc': '2.0',
        'method': 'event',
        'params': frame(3, 'clarify.request', clarify('q-live')),
      }),
    );
    expect(first, isTrue);
    await settle();
    final shown = o.chat.request;
    expect(shown?.request.id, 'q-live');
    o.chat.resync();
    await settle();
    expect(identical(o.chat.request, shown), isTrue);
  });

  test(
    'an earlier turn completion cannot hide a live question during replay',
    () async {
      final o = await openChat(
        () => since([
          frame(3, 'message.complete', {'text': 'Earlier reply'}),
          frame(4, 'clarify.request', clarify('q-live')),
        ]),
      );
      expect(
        o.gateway.socket!.replayPromptEvent(
          fixtureEvent({
            'jsonrpc': '2.0',
            'method': 'event',
            'params': frame(4, 'clarify.request', clarify('q-live')),
          }),
        ),
        isTrue,
      );
      await settle();
      final shown = o.chat.request;
      expect(shown?.request.id, 'q-live');

      o.chat.resync();
      await settle();

      expect(identical(o.chat.request, shown), isTrue);
      expect(o.gateway.awaitsAnswer('q-live'), isTrue);

      o.gateway.debugEmit(
        fixtureEvent({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': frame(5, 'request.cancel', {'prompt_id': 'q-live'}),
        }),
      );
      await settle();
      expect(o.chat.request, isNull);
    },
  );
}
