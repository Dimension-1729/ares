// #531: a pending clarify must stay visible and answerable until it is
// answered, cancelled or the server says it expired. Each test is one way it
// used to vanish or never show. No live gateway: a fake socket at most.
import 'dart:convert';
import 'dart:io';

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

/// A gateway whose socket is [live] (a loopback one) and whose RPCs are
/// recorded in [rpcs], the way [NextGenGateway.callGuarded] dispatches them
/// when no own socket is wired (test subclasses).
class _SocketGateway extends NextGenGateway {
  _SocketGateway(this.live) : super(_connection());
  final WsClient? live;
  final rpcs = <({String method, Map<String, dynamic> params})>[];
  @override
  WsClient? get socket => live;
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    rpcs.add((method: method, params: Map<String, dynamic>.from(params)));
    return <String, dynamic>{};
  }
}

/// A loopback gateway socket that greets, records every frame the client
/// sends and answers each RPC with an empty result.
Future<({HttpServer server, WsClient socket, List<Map<String, dynamic>> sent})>
_recordingSocket() async {
  final sent = <Map<String, dynamic>>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final ws = await WebSocketTransformer.upgrade(request);
    ws.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'method': 'event',
        'params': {'type': 'gateway.ready', 'payload': <String, dynamic>{}},
      }),
    );
    ws.listen((raw) {
      final frame = jsonDecode(raw as String) as Map<String, dynamic>;
      sent.add(frame);
      if (frame['id'] != null) {
        ws.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': frame['id'],
            'result': <String, dynamic>{},
          }),
        );
      }
    });
  });
  final socket = WsClient('http://127.0.0.1:${server.port}');
  await socket.connect().timeout(const Duration(seconds: 5));
  await socket.waitForGatewayReady().timeout(const Duration(seconds: 5));
  return (server: server, socket: socket, sent: sent);
}

StreamEvent _clarifyEvent(String id, {String session = 'rt-1'}) => StreamEvent(
  type: 'clarify.request',
  data: {
    'prompt_id': id,
    'question': 'Which one?',
    'choices': ['a', 'b'],
    'session_id': session,
  },
  sessionId: session,
);

GatewayServerRequest _request(
  String id,
  String method, {
  String session = 'rt-1',
  bool Function(Map<String, dynamic>)? respond,
}) => GatewayServerRequest.forTesting(
  id: id,
  method: method,
  params: {
    'session_id': session,
    if (method == 'clarify') 'question': 'Which one?',
    if (method == 'clarify') 'choices': ['a', 'b'],
    if (method == 'approval') 'command': 'rm -rf build',
  },
  respond: respond,
);

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? saved;
  setUp(() {
    saved = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => HttpOverrides.global = saved);

  NgChatController chatOn(NextGenGateway gateway) {
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1';
    addTearDown(chat.dispose);
    return chat;
  }

  test(
    'an answer that could not be sent keeps the question on screen',
    () async {
      final gateway = NextGenGateway(_connection());
      addTearDown(gateway.dispose);
      final chat = chatOn(gateway);
      var accept = false;
      final sent = <Map<String, dynamic>>[];
      gateway.debugRequest(
        _request(
          'q1',
          'clarify',
          respond: (result) {
            if (!accept) return false;
            sent.add(result);
            return true;
          },
        ),
      );
      await _settle();
      expect(chat.request?.request.id, 'q1');

      // The link is down: nothing went out, so the card must stay to retry.
      expect(
        chat.answerClarify(const [
          ['a'],
        ]),
        isFalse,
      );
      await _settle();
      expect(chat.request?.request.id, 'q1');
      expect(gateway.awaitsAnswer('q1'), isTrue);

      accept = true;
      expect(
        chat.answerClarify(const [
          ['a'],
        ]),
        isTrue,
      );
      await _settle();
      expect(sent, [
        {'answer': 'a'},
      ]);
      expect(chat.request, isNull);
      expect(gateway.awaitsAnswer('q1'), isFalse);
    },
  );

  test(
    'a question that arrived under an approval comes back after it',
    () async {
      final gateway = NextGenGateway(_connection());
      addTearDown(gateway.dispose);
      final chat = chatOn(gateway);
      gateway.debugRequest(_request('q1', 'clarify'));
      await _settle();
      expect(chat.request?.kind, NgRequestKind.clarify);

      gateway.debugRequest(_request('a1', 'approval'));
      await _settle();
      expect(chat.request?.request.id, 'a1');

      expect(chat.answerApproval('once'), isTrue);
      await _settle();
      expect(chat.request?.request.id, 'q1');
      expect(chat.request?.kind, NgRequestKind.clarify);
    },
  );

  test('an approval answered elsewhere or cancelled hands back to the '
      'waiting question', () async {
    final gateway = NextGenGateway(_connection());
    addTearDown(gateway.dispose);
    final chat = chatOn(gateway);
    gateway.debugRequest(_request('q1', 'clarify'));
    gateway.debugRequest(_request('a1', 'approval'));
    await _settle();
    expect(chat.request?.request.id, 'a1');

    gateway.debugEmit(
      StreamEvent(
        type: 'request.cancel',
        data: {'request_id': 'a1', 'session_id': 'rt-1'},
        sessionId: 'rt-1',
      ),
    );
    await _settle();
    expect(chat.request?.request.id, 'q1');

    // The server expiring the question itself does take it down.
    gateway.debugEmit(
      StreamEvent(
        type: 'request.cancel',
        data: {'request_id': 'q1', 'session_id': 'rt-1'},
        sessionId: 'rt-1',
      ),
    );
    await _settle();
    expect(chat.request, isNull);
  });

  test('a question redelivered after the socket dropped is open again, so a '
      'chat opened afterwards shows it', () async {
    final gateway = NextGenGateway(_connection());
    addTearDown(gateway.dispose);
    final first = chatOn(gateway);
    gateway.debugEmit(_clarifyEvent('p1'));
    await _settle();
    expect(first.request?.request.id, 'p1');

    gateway.debugDropSocket();
    expect(gateway.openRequests, isEmpty);
    expect(gateway.awaitsAnswer('p1'), isTrue);
    // The new socket's replay/republication brings it back.
    gateway.debugEmit(_clarifyEvent('p1'));
    await _settle();
    expect(gateway.openRequests.keys, contains('p1'));
    expect(gateway.needsYou, contains('rt-1'));

    // What a chat opened afterwards (navigating back) scans on attach.
    expect(gateway.openRequests['p1']?.sessionId, 'rt-1');
    expect(first.request?.request.id, 'p1');
  });

  test(
    'a question under the continuation id after compression shows',
    () async {
      final gateway = NextGenGateway(_connection());
      addTearDown(gateway.dispose);
      final chat = chatOn(gateway);

      // Arrives before the chat heard about the move: not shown yet.
      gateway.debugRequest(_request('q2', 'clarify', session: 'stored-2'));
      await _settle();
      expect(chat.request, isNull);

      gateway.debugEmit(
        StreamEvent(
          type: 'session.info',
          data: {'stored_session_id': 'stored-2'},
          sessionId: 'rt-1',
        ),
      );
      await _settle();
      expect(chat.request?.request.id, 'q2');

      // And one arriving later under that id too.
      expect(
        chat.answerClarify(const [
          ['b'],
        ]),
        isTrue,
      );
      gateway.debugRequest(_request('q3', 'clarify', session: 'stored-2'));
      await _settle();
      expect(chat.request?.request.id, 'q3');

      // Another chat's session is still not this chat's.
      expect(
        chat.answerClarify(const [
          ['b'],
        ]),
        isTrue,
      );
      gateway.debugRequest(_request('q4', 'clarify', session: 'other'));
      await _settle();
      expect(chat.request, isNull);
    },
  );

  test('a stock batch questions[] event is answered per question', () async {
    final live = await _recordingSocket();
    addTearDown(() async {
      live.socket.close();
      await live.server.close(force: true);
    });
    final gateway = _SocketGateway(live.socket);
    addTearDown(gateway.dispose);
    final chat = chatOn(gateway);
    gateway.debugEmit(
      StreamEvent(
        type: 'clarify.request',
        data: {
          'request_id': 'batch-1',
          'session_id': 'rt-1',
          'questions': [
            {
              'qid': 'q-a',
              'question': 'First?',
              'choices': ['x', 'y'],
            },
            {'qid': 'q-b', 'question': 'Second?'},
          ],
        },
        sessionId: 'rt-1',
      ),
    );
    await _settle();
    expect(chat.request?.questions.map((q) => q.qid), ['q-a', 'q-b']);
    expect(
      chat.answerClarify(const [
        ['y'],
        ['free text'],
      ]),
      isTrue,
    );
    await _settle();
    final replies = [
      for (final rpc in gateway.rpcs)
        if (rpc.method == 'clarify.respond') rpc.params,
    ];
    expect(replies, [
      {'request_id': 'batch-1', 'answer': 'y', 'question_id': 'q-a'},
      {'request_id': 'batch-1', 'answer': 'free text', 'question_id': 'q-b'},
    ]);
    expect(chat.request, isNull);
  });
}
