// A session-authority gateway publishes one canonical `clarify.request`
// event per question (prompt_id, execution_generation, question, choices,
// multi_select) instead of a JSON-RPC `clarify` server request when the
// submitter never declared `clarify_batch`. The chat must render that
// question, answer it, and clear the card on cancellation.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/canonical_replay_fixture.dart';

/// The captured ready frame with session authority off, so the fixture's
/// `call` answers straight from its handler map.
Map<String, dynamic> _legacyReadyFrame() {
  final frame = fixtureMap(['ready_frame']);
  ((frame['params'] as Map)['payload'] as Map)['session_authority'] = false;
  return frame;
}

SavedConnection _connection() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
);

StreamEvent _clarifyEvent({
  required String promptId,
  required String question,
  required List<String> choices,
  bool multiSelect = false,
}) => StreamEvent(
  type: 'clarify.request',
  data: {
    'prompt_id': promptId,
    'execution_generation': 7,
    'question': question,
    'choices': choices,
    'multi_select': multiSelect,
    'timeout_s': 60,
    'session_id': 'rt-1',
  },
  sessionId: 'rt-1',
);

void main() {
  // The refused/settled/delivered cases drive a real loopback WebSocket;
  // flutter_test's global HTTP mock would intercept the upgrade (same
  // pattern as nextgen_catch_up_test.dart).
  HttpOverrides? savedHttpOverrides;
  setUp(() {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });
  tearDown(() => HttpOverrides.global = savedHttpOverrides);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a canonical clarify.request event surfaces a request', (
    tester,
  ) async {
    final gateway = NextGenGateway(_connection());
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1';
    await tester.pumpWidget(const SizedBox());
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });

    gateway.debugEmit(
      _clarifyEvent(
        promptId: 'p1',
        question: 'Which do you want?',
        choices: ['a', 'b'],
      ),
    );
    await tester.pump();

    expect(chat.request?.request.id, 'p1');
    expect(chat.request?.kind, NgRequestKind.clarify);
    expect(chat.request?.questions.single.question, 'Which do you want?');
    expect(chat.request?.questions.single.choices, ['a', 'b']);
    // Nothing else may be running behind the question.
    expect(chat.error, isNull);
  });

  testWidgets(
    'answering a canonical clarify without a connection keeps the card',
    (tester) async {
      final gateway = NextGenGateway(_connection());
      final chat = NgChatController(gateway, sessionId: 'stored-1')
        ..runtimeId = 'rt-1';
      await tester.pumpWidget(const SizedBox());
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      gateway.debugEmit(
        _clarifyEvent(
          promptId: 'p1',
          question: 'Which do you want?',
          choices: ['a', 'b'],
        ),
      );
      await tester.pump();
      expect(chat.request, isNotNull);

      // With no socket the answer cannot be sent: the card must stay so the
      // user can retry, instead of the answer being silently dropped.
      expect(
        chat.answerClarify(const [
          ['a'],
        ]),
        isFalse,
      );
      await tester.pump();
      expect(chat.request?.request.id, 'p1');
      expect(gateway.awaitsAnswer('p1'), isTrue);
    },
  );

  testWidgets('a canonical request.cancel clears the card', (tester) async {
    final gateway = NextGenGateway(_connection());
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1';
    await tester.pumpWidget(const SizedBox());
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });

    gateway.debugEmit(
      _clarifyEvent(
        promptId: 'p1',
        question: 'Which do you want?',
        choices: ['a', 'b'],
      ),
    );
    await tester.pump();
    expect(chat.request, isNotNull);

    gateway.debugEmit(
      StreamEvent(
        type: 'request.cancel',
        data: {'prompt_id': 'p1', 'session_id': 'rt-1'},
        sessionId: 'rt-1',
      ),
    );
    await tester.pump();
    expect(chat.request, isNull);
  });

  test('a refused clarify RPC re-surfaces the question', () async {
    final ready = _legacyReadyFrame();
    final live = await greetingSocket(ready);
    addTearDown(() async {
      live.socket.close();
      await live.server.close(force: true);
    });
    final refused = Completer<Map<String, dynamic>>();
    final gateway = FixtureGateway(
      readyFrame: ready,
      liveSocket: live.socket,
      handlers: {'clarify.respond': (_) => refused.future},
    );
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1';
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });

    gateway.debugEmit(
      _clarifyEvent(
        promptId: 'p1',
        question: 'Which do you want?',
        choices: ['a', 'b'],
      ),
    );
    await Future.delayed(Duration.zero);
    expect(chat.request?.request.id, 'p1');

    // The answer is dispatched and the card goes down optimistically.
    expect(
      chat.answerClarify(const [
        ['a'],
      ]),
      isTrue,
    );
    await Future.delayed(Duration.zero);
    expect(chat.request, isNull);

    // The refused RPC must not silently lose the answer: the question comes
    // back so the user can retry instead of the agent waiting out its
    // deadline on an answer that never arrived.
    refused.completeError(StateError('prompt window closed'));
    await Future.delayed(const Duration(milliseconds: 25));
    expect(chat.request?.request.id, 'p1');
    expect(chat.request?.questions.single.question, 'Which do you want?');
    expect(gateway.callsTo('clarify.respond'), hasLength(1));
  });

  test(
    'a settled clarify stays settled when its answer RPC fails late',
    () async {
      final ready = _legacyReadyFrame();
      final live = await greetingSocket(ready);
      addTearDown(() async {
        live.socket.close();
        await live.server.close(force: true);
      });
      final refused = Completer<Map<String, dynamic>>();
      final gateway = FixtureGateway(
        readyFrame: ready,
        liveSocket: live.socket,
        handlers: {'clarify.respond': (_) => refused.future},
      );
      final chat = NgChatController(gateway, sessionId: 'stored-1')
        ..runtimeId = 'rt-1';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      gateway.debugEmit(
        _clarifyEvent(
          promptId: 'p1',
          question: 'Which do you want?',
          choices: ['a', 'b'],
        ),
      );
      await Future.delayed(Duration.zero);
      expect(chat.request?.request.id, 'p1');

      expect(
        chat.answerClarify(const [
          ['a'],
        ]),
        isTrue,
      );
      await Future.delayed(Duration.zero);
      expect(chat.request, isNull);

      // The agent's deadline expires first: the server settles the prompt,
      // then the in-flight answer RPC fails. The late failure must not
      // re-present a question the server already closed.
      gateway.debugEmit(
        StreamEvent(
          type: 'request.cancel',
          data: {'prompt_id': 'p1', 'session_id': 'rt-1'},
          sessionId: 'rt-1',
        ),
      );
      await Future.delayed(Duration.zero);
      refused.completeError(StateError('prompt window closed'));
      await Future.delayed(const Duration(milliseconds: 25));
      expect(chat.request, isNull);
    },
  );

  test('a delivered clarify RPC keeps the question down', () async {
    final ready = _legacyReadyFrame();
    final live = await greetingSocket(ready);
    addTearDown(() async {
      live.socket.close();
      await live.server.close(force: true);
    });
    final gateway = FixtureGateway(readyFrame: ready, liveSocket: live.socket);
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1';
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });

    gateway.debugEmit(
      _clarifyEvent(
        promptId: 'p1',
        question: 'Which do you want?',
        choices: ['a', 'b'],
      ),
    );
    await Future.delayed(Duration.zero);
    expect(chat.request?.request.id, 'p1');

    expect(
      chat.answerClarify(const [
        ['a'],
      ]),
      isTrue,
    );
    await Future.delayed(const Duration(milliseconds: 25));
    expect(chat.request, isNull);
    expect(gateway.callsTo('clarify.respond').single.params, {
      'request_id': 'p1',
      'answer': 'a',
    });
  });
}
