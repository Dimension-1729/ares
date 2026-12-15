// A session-authority gateway publishes one canonical `clarify.request`
// event per question (prompt_id, execution_generation, question, choices,
// multi_select) instead of a JSON-RPC `clarify` server request when the
// submitter never declared `clarify_batch`. The chat must render that
// question, answer it, and clear the card on cancellation.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  // #531: with no socket nothing can be sent, so the card must stay for a
  // retry; answering over a live socket is covered by
  // nextgen_clarify_lifecycle_test.dart.
  testWidgets('answering a canonical clarify with no socket keeps the card', (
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
    expect(chat.request, isNotNull);

    expect(
      chat.answerClarify(const [
        ['a'],
      ]),
      isFalse,
    );
    await tester.pump();
    expect(chat.request?.request.id, 'p1');
    expect(gateway.awaitsAnswer('p1'), isTrue);
  });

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
}
