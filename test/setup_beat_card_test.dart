// The setup_beat card in NextGen: drawn only in the chat whose request it is,
// answered through that chat's server-request reply, closed with {} like the
// Desktop, and never answered once withdrawn or stale.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_chat_updates.dart';

const _question = 'Pick a first build';
const _notSent = 'Your answer was not sent. Try again.';

Map<String, dynamic> _buildCard(String runtime) => {
  'session_id': runtime,
  'beat': 'build',
  'question': _question,
  'tool_call_id': 'call-1',
  'card': {
    'options': [
      {'id': 'site', 'label': 'A website'},
      {'id': 'own', 'label': 'Something else'},
    ],
  },
};

SavedConnection _ngConnection(String id) => SavedConnection(
  id: id,
  label: 'Home $id',
  host: '198.51.100.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://198.51.100.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

Future<void> _pumpNg(
  WidgetTester tester,
  NextGenGateway gateway,
  NgChatController chat,
) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: Scaffold(
          body: NgChatView(
            key: ObjectKey(chat),
            chat: chat,
            onOpenSidebar: () {},
            onNewChat: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

NgChatController _ngChat(NextGenGateway gateway, String id) {
  final chat = NgChatController(gateway, sessionId: id)..runtimeId = 'rt-$id';
  chat.debugApplyHistory([
    {'role': 'user', 'content': 'set me up'},
  ]);
  addTearDown(chat.dispose);
  return chat;
}

/// Raises a setup_beat request on [gateway]; its answers land in [answers].
void _raise(
  NextGenGateway gateway,
  String id,
  Map<String, dynamic> params,
  List<Map<String, dynamic>> answers,
) {
  gateway.debugRequest(
    GatewayServerRequest.forTesting(
      id: id,
      method: 'setup_beat',
      params: params,
      respond: (result) {
        answers.add(result);
        return true;
      },
    ),
  );
}

/// A NextGen gateway that records calls and accepts every prompt.
class _CallsGateway extends NextGenGateway {
  _CallsGateway(String id) : super(_ngConnection(id));

  final calls = <(String, Map<String, dynamic>)>[];

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method, params));
    return {'status': 'queued'};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockChatImageRecovery);
  setUp(() {
    SharedPreferences.setMockInitialValues({'verbose_mode': false});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });

  group('NextGen', () {
    testWidgets('a pick answers the request of the chat that shows it', (
      tester,
    ) async {
      final gateway = NextGenGateway(_ngConnection('c1'));
      addTearDown(gateway.dispose);
      final a = _ngChat(gateway, 'chat-a');
      final b = _ngChat(gateway, 'chat-b');
      final answers = <Map<String, dynamic>>[];
      await _pumpNg(tester, gateway, b);
      _raise(gateway, 'sb-1', _buildCard('rt-chat-a'), answers);
      await tester.pump();
      // Chat B sees nothing and cannot answer chat A's card.
      expect(find.text(_question), findsNothing);
      expect(b.answerSetupBeat('sb-1', const {}), isFalse);

      await _pumpNg(tester, gateway, a);
      expect(find.text(_question), findsOneWidget);
      await tester.tap(find.byKey(const Key('setup-beat-option-site')));
      await tester.pump();
      expect(answers, [
        {
          'answer': {'build': 'site', 'label': 'A website'},
        },
      ]);
      expect(find.text(_question), findsNothing);
      expect(a.answerSetupBeat('sb-1', const {}), isFalse);
      expect(answers, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('another connection with the same chat ids sees no card', (
      tester,
    ) async {
      final first = NextGenGateway(_ngConnection('c1'));
      final second = NextGenGateway(_ngConnection('c2'));
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final onFirst = _ngChat(first, 'chat-a');
      final onSecond = _ngChat(second, 'chat-a');
      final answers = <Map<String, dynamic>>[];
      _raise(first, 'sb-1', _buildCard('rt-chat-a'), answers);
      await _pumpNg(tester, second, onSecond);
      expect(find.text(_question), findsNothing);
      expect(onSecond.answerSetupBeat('sb-1', const {}), isFalse);
      await _pumpNg(tester, first, onFirst);
      expect(find.text(_question), findsOneWidget);
      expect(answers, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a withdrawn card disappears and is never answered', (
      tester,
    ) async {
      final gateway = NextGenGateway(_ngConnection('c1'));
      addTearDown(gateway.dispose);
      final chat = _ngChat(gateway, 'chat-a');
      final answers = <Map<String, dynamic>>[];
      await _pumpNg(tester, gateway, chat);
      _raise(gateway, 'sb-2', _buildCard('rt-chat-a'), answers);
      await tester.pump();
      expect(find.text(_question), findsOneWidget);
      gateway.debugEmit(
        StreamEvent(
          type: 'request.cancel',
          data: const {'id': 'sb-2', 'reason': 'timeout'},
          sessionId: 'rt-chat-a',
        ),
      );
      await tester.pump();
      expect(find.text(_question), findsNothing);
      expect(chat.answerSetupBeat('sb-2', const {}), isFalse);
      expect(answers, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('name, close and computer-only beats answer as the Desktop', (
      tester,
    ) async {
      final gateway = NextGenGateway(_ngConnection('c1'));
      addTearDown(gateway.dispose);
      final chat = _ngChat(gateway, 'chat-a');
      final answers = <Map<String, dynamic>>[];
      await _pumpNg(tester, gateway, chat);
      _raise(gateway, 'name-1', {
        'session_id': 'rt-chat-a',
        'beat': 'name',
        'question': 'What should I call you?',
        'card': {'suggested': 'Ada Lovelace'},
      }, answers);
      await tester.pump();
      await tester.tap(find.byKey(const Key('setup-beat-suggested-name')));
      await tester.pump();
      _raise(gateway, 'name-2', {
        'session_id': 'rt-chat-a',
        'beat': 'name',
        'question': 'What should I call you?',
        'card': <String, dynamic>{},
      }, answers);
      await tester.pump();
      await tester.enterText(find.byKey(const Key('setup-beat-name')), ' Sam ');
      await tester.pump();
      await tester.tap(find.byKey(const Key('setup-beat-name-continue')));
      await tester.pump();
      _raise(gateway, 'tour-1', {
        'session_id': 'rt-chat-a',
        'beat': 'tour',
        'question': 'Want a tour?',
        'card': {
          'options': [
            {'id': 'quick', 'label': 'Quick tour'},
          ],
        },
      }, answers);
      await tester.pump();
      await tester.tap(find.byKey(const Key('setup-beat-close')));
      await tester.pump();
      _raise(gateway, 'theme-1', {
        'session_id': 'rt-chat-a',
        'beat': 'theme',
        'question': 'Pick an accent',
        'card': {'picker': 'accent'},
      }, answers);
      await tester.pump();
      expect(
        find.text(
          'This step is done in Hermes on the computer it runs on. '
          'Continue keeps what is set up there.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('setup-beat-close')));
      await tester.pump();
      expect(answers, [
        {
          'answer': {'name': 'Ada Lovelace'},
        },
        {
          'answer': {'name': 'Sam'},
        },
        <String, dynamic>{},
        <String, dynamic>{},
      ]);
      await tester.pumpWidget(const SizedBox());
    });

    // Desktop's setup-beat store clears a card only once its answer is sent,
    // so a failed send leaves it on screen to answer again.
    testWidgets('a failed send keeps the card to answer again', (tester) async {
      final gateway = NextGenGateway(_ngConnection('c1'));
      addTearDown(gateway.dispose);
      final chat = _ngChat(gateway, 'chat-a');
      final answers = <Map<String, dynamic>>[];
      var online = false;
      await _pumpNg(tester, gateway, chat);
      gateway.debugRequest(
        GatewayServerRequest.forTesting(
          id: 'sb-f',
          method: 'setup_beat',
          params: _buildCard('rt-chat-a'),
          respond: (result) {
            if (!online) return false;
            answers.add(result);
            return true;
          },
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('setup-beat-option-site')));
      await tester.pump();
      expect(answers, isEmpty);
      expect(find.text(_question), findsOneWidget);
      expect(find.text(_notSent), findsOneWidget);

      online = true;
      await tester.tap(find.byKey(const Key('setup-beat-option-site')));
      await tester.pump();
      expect(answers, [
        {
          'answer': {'build': 'site', 'label': 'A website'},
        },
      ]);
      expect(find.text(_question), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    // Desktop's yieldSetupBeatToMessage: a message sent while the card waits
    // closes it with {wrote_instead: true}; the backend ends the card's turn
    // and the message runs as the next turn, never a steer.
    testWidgets('a message sent while the card waits closes it', (
      tester,
    ) async {
      final gateway = _CallsGateway('c1');
      addTearDown(gateway.dispose);
      final chat = _ngChat(gateway, 'chat-a');
      final answers = <Map<String, dynamic>>[];
      await _pumpNg(tester, gateway, chat);
      gateway.debugEmit(
        StreamEvent(
          type: 'message.start',
          data: const {},
          sessionId: 'rt-chat-a',
        ),
      );
      _raise(gateway, 'sb-w', _buildCard('rt-chat-a'), answers);
      await tester.pump();
      expect(find.text(_question), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('ng-composer-field')),
        'Actually, help me with my CV',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      await tester.pump();
      expect(answers, [
        {'wrote_instead': true},
      ]);
      expect(find.text(_question), findsNothing);
      expect(gateway.calls.map((call) => call.$1), isNot(contains('steer')));
      expect(chat.queued.single.text, 'Actually, help me with my CV');

      gateway.debugEmit(
        StreamEvent(
          type: 'message.complete',
          data: const {},
          sessionId: 'rt-chat-a',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        gateway.calls
            .where((call) => call.$1 == 'prompt.submit')
            .single
            .$2['text'],
        'Actually, help me with my CV',
      );
      await tester.pumpWidget(const SizedBox());
    });
  });
}
