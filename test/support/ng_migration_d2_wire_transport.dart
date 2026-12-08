// Pure loopback HTTP/JSON-RPC fixture, extracted from the pre-migration
// alias-handoff suite. All chat state, rendering and dispatch are production.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/utils/android_prompt_context.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'fake_voice_composer_adapter.dart';
import 'ng_migration_d2_chat.dart';

Finder wireComposer() => find.byKey(const ValueKey('ng-composer-field'));

Future<void> wirePump(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
}

List<String> wireTexts(NgChatController chat) => [
  for (final item in chat.items)
    if (item is NgUserItem)
      item.text
    else if (item is NgAssistantItem && item.text.isNotEmpty)
      item.text,
];

class WireChat {
  WireChat(this.tester, this.server, {String? sessionId = 'stored'}) {
    gateway = NextGenGateway(server.connection);
    chat = NgChatController(
      gateway,
      sessionId: sessionId,
      title: 'Wire review',
    );
  }
  final WidgetTester tester;
  final BindingServer server;
  late final NextGenGateway gateway;
  late final NgChatController chat;
  bool _closed = false;

  Future<void> mount() async {
    await tester.runAsync(chat.open);
    await tester.pumpWidget(
      await ngMigrationD2App(
        gateway,
        NgChatView(
          chat: chat,
          voiceComposerAdapter: FakeVoiceComposerAdapter(),
        ),
      ),
    );
    await wirePump(tester);
    if (chat.storedId != null) expect(chat.runtimeId, 'runtime');
  }

  Future<void> send(String prompt, int count) async {
    await tester.enterText(wireComposer(), prompt);
    await tester.pump();
    await tester.tap(find.byTooltip('Send').hitTestable());
    await widgetUntil(tester, () => server.prompts.length == count);
    // Native composer output: inspect raw params, never decode the capture.
    expect(server.prompts.last['text'], AndroidPromptContext.forModel(prompt));
    expect(server.prompts.last['session_id'], 'runtime');
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await tester.pumpWidget(const SizedBox.shrink());
    chat.dispose();
    gateway.dispose();
    await wirePump(tester);
  }
}

Future<void> widgetUntil(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 300; i++) {
    await tester.pump();
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  fail('Widget/wire fixture condition did not arrive');
}

class BindingServer {
  final HttpServer server;
  void Function(WebSocket socket, Map frame)? observeClientFrame;
  final sockets = <WebSocket>[];
  final requests = <HttpRequest>[];
  final frames = <Map<String, dynamic>>[];
  Map<String, dynamic> readyPayload = {};
  Future<Map<String, dynamic>?> Function(Map<String, dynamic>)? rpc;
  String idleStatus = 'completed';
  final createEntered = Completer<void>();
  late void Function() releaseCreate;
  final prompts = <Map<String, dynamic>>[];
  final rows = <Map<String, dynamic>>[];
  int creates = 0;
  int resumes = 0;
  bool historyUnavailable = false;
  bool running = false;
  bool _closed = false;
  BindingServer(this.server);
  SavedConnection get connection => SavedConnection(
    id: 'quality-binding-wire',
    label: 'Fixture',
    host: '127.0.0.1',
    port: server.port,
    apiKey: 'fixture',
    dashboardPortOverride: server.port,
    dashboardProxied: true,
  );
  static Future<BindingServer> start() async {
    final owner = BindingServer(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    owner.server.listen(owner.handle);
    return owner;
  }

  Future<void> handle(HttpRequest request) async {
    requests.add(request);
    if (request.uri.path == '/api/auth/ws-ticket') {
      request.response.headers.contentType = ContentType.json;
      request.response.write('{"ticket":"fixture"}');
      await request.response.close();
      return;
    }
    if (request.uri.path.endsWith('/messages')) {
      request.response.headers.contentType = ContentType.json;
      if (historyUnavailable) request.response.statusCode = 404;
      request.response.write(jsonEncode({'data': rows}));
      await request.response.close();
      return;
    }
    if (request.uri.path != '/api/ws') {
      request.response.statusCode = 404;
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(request);
    sockets.add(socket);
    socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'method': 'event',
        'params': {'type': 'gateway.ready', 'payload': readyPayload},
      }),
    );
    socket.listen((raw) async {
      if (_closed) return;
      final frame = jsonDecode(raw as String) as Map;
      observeClientFrame?.call(socket, frame);
      frames.add(Map<String, dynamic>.from(frame));
      final custom = await rpc?.call(Map<String, dynamic>.from(frame));
      if (custom != null) {
        if (socket.readyState == WebSocket.open) {
          socket.add(
            jsonEncode({'jsonrpc': '2.0', 'id': frame['id'], ...custom}),
          );
        }
        return;
      }
      final method = frame['method'];
      if (method == null) return;
      final result = <String, dynamic>{'jsonrpc': '2.0', 'id': frame['id']};
      if (method == 'config.get' && frame['params']['key'] == 'full') {
        result['result'] = {'config': <String, dynamic>{}};
      } else if (method == 'session.resume') {
        resumes++;
        if (creates == 0) {
          result['error'] = {'code': 4007, 'message': 'session not found'};
        } else {
          result['result'] = {
            'session_id': 'runtime',
            'stored_session_id': 'stored',
            'running': running,
            'status': running
                ? 'running'
                : rows.isEmpty
                ? 'idle'
                : idleStatus,
          };
        }
      } else if (method == 'session.create') {
        creates++;
        result['result'] = {
          'session_id': 'runtime',
          'stored_session_id': 'stored',
          'message_count': 0,
          'messages': [],
        };
        final encoded = jsonEncode(result);
        releaseCreate = () => socket.add(encoded);
        createEntered.complete();
        return;
      } else {
        if (method == 'prompt.submit') {
          prompts.add(Map<String, dynamic>.from(frame['params'] as Map));
          running = true;
        }
        result['result'] = {'ok': true};
      }
      if (socket.readyState == WebSocket.open) socket.add(jsonEncode(result));
    });
  }

  void event(String type, Map<String, dynamic> payload, {String? turnId}) =>
      sockets.last.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': {
            'type': type,
            'session_id': 'runtime',
            'turn_id': ?turnId,
            'payload': payload,
          },
        }),
      );
  void finish(String answer) {
    running = false;
    rows.addAll([
      {'id': rows.length + 1, 'role': 'user', 'content': prompts.last['text']},
      {'id': rows.length + 2, 'role': 'assistant', 'content': answer},
    ]);
    final id = 'wire-${prompts.length}';
    event('message.start', {}, turnId: id);
    event('message.complete', {'text': answer}, turnId: id);
    event('turn.end', {}, turnId: id);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final socket in sockets) {
      await socket.close();
    }
    await server.close(force: true);
  }
}
