import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/core/services/desktop_gateway_client.dart';
import 'package:hermes_android/core/services/ws_client.dart';

SavedConnection _connection({required int port}) => SavedConnection(
  id: 'desk-clarify-img',
  label: 'Loopback Desktop',
  host: '127.0.0.1',
  port: port,
  apiKey: 'fixture-key',
  useHttps: false,
  dashboardProxied: true,
  desktopGatewayUrl: 'http://127.0.0.1:$port',
  dashboardPortOverride: port,
  dashboardUsername: 'user',
  dashboardPassword: 'pass',
);

void main() {
  test(
    'DesktopGatewayClient ClarifyAttachmentOwner attaches only on owning socket/session and rejects once answered or canceled',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final sockets = <WebSocket>[];
      final attachCalls = <Map<String, dynamic>>[];
      final attachGate = Completer<void>();
      var holdAttach = false;

      server.listen((request) async {
        if (request.method == 'POST' &&
            request.uri.path == '/auth/password-login') {
          await request.drain<void>();
          request.response
            ..statusCode = 200
            ..headers.set('set-cookie', 'hermes_session_at=fixture; Path=/')
            ..write('{"ok":true}');
          await request.response.close();
          return;
        }
        if (request.method == 'POST' &&
            request.uri.path == '/api/auth/ws-ticket') {
          await request.drain<void>();
          request.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write('{"ticket":"fixture-ticket"}');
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
            'params': {'type': 'gateway.ready', 'payload': {}},
          }),
        );
        socket.listen((raw) async {
          final frame = Map<String, dynamic>.from(
            jsonDecode(raw as String) as Map,
          );
          final id = frame['id'];
          final method = frame['method'];
          if (method == null) return;
          void respond(Map<String, dynamic> result) {
            socket.add(
              jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}),
            );
          }

          if (method == 'client.capabilities') {
            respond({
              'server_requests': ['clarify', 'approval', 'sudo', 'secret'],
            });
          } else if (method == 'session.resume') {
            respond({'session_id': 'runtime-desk-1'});
          } else if (method == 'file.attach') {
            final params = Map<String, dynamic>.from(frame['params'] as Map);
            attachCalls.add(params);
            if (holdAttach) await attachGate.future;
            respond({
              'attached': true,
              'name': params['name'],
              'path': '/workspace/${params['name']}',
              'ref_text': '@file:/workspace/${params['name']}',
              'uploaded': true,
            });
          } else if (method == 'clarify.lock') {
            respond({'status': 'ok', 'remaining': []});
          } else {
            respond({'status': 'ok'});
          }
        });
      });

      final client = DesktopGatewayClient.fromConnection(
        _connection(port: server.port),
      );
      addTearDown(() async {
        client.close();
        for (final s in sockets) {
          await s.close();
        }
        await server.close();
      });

      final events = <StreamEvent>[];
      client.setAsyncEventListener((_, e) => events.add(e));
      await client.ensureSession('stored-desk-1');

      sockets.single.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': 'wire-clarify-1',
          'method': 'clarify',
          'params': {
            'session_id': 'runtime-desk-1',
            'questions': [
              {'qid': 'q1', 'question': 'Inspect'},
            ],
          },
        }),
      );

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!events.any((e) => e.type == 'clarify.request')) {
        if (DateTime.now().isAfter(deadline)) {
          throw StateError('Timed out waiting for clarify.request');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      final clarifyEvent = events.firstWhere((e) => e.type == 'clarify.request');
      final reqId = clarifyEvent.data['request_id'].toString();

      expect(
        client.canAttachToClarify(requestId: reqId, questionId: 'q1'),
        isTrue,
      );
      expect(
        client.canAttachToClarify(requestId: reqId, questionId: 'other-q'),
        isFalse,
      );

      final uploaded = await client.attachToClarify(
        requestId: reqId,
        questionId: 'q1',
        name: 'desk.png',
        dataUrl: 'data:image/png;base64,iVBOR',
      );
      expect(uploaded.path, '/workspace/desk.png');
      expect(attachCalls.single['session_id'], 'runtime-desk-1');
      expect(sockets, hasLength(1));

      // If the request is answered while a second upload is in flight, it rejects.
      holdAttach = true;
      final secondUpload = client.attachToClarify(
        requestId: reqId,
        questionId: 'q1',
        name: 'desk2.png',
        dataUrl: 'data:image/png;base64,iVBOR',
      );
      await client.respondToClarify(
        requestId: reqId,
        questionId: 'q1',
        answer: 'Done',
      );
      attachGate.complete();
      await expectLater(secondUpload, throwsStateError);
      expect(
        client.canAttachToClarify(requestId: reqId, questionId: 'q1'),
        isFalse,
      );
    },
  );
}
