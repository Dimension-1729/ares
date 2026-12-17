// Contract fixtures only: loopback authenticated SOCKS + synthetic gateway.
// These exercise production transport/auth code, not live Tailnet registration.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';

class SetupCredentials implements CredentialStore {
  final values = <String, String>{};
  Future<void> Function(String, String)? onWrite;
  Future<void> Function(String)? onRead;
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async {
    await onRead?.call(key);
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    await onWrite?.call(key, value);
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class SetupBackend implements TailnetNodeBackend {
  int starts = 0;
  int closes = 0;
  int logouts = 0;
  int port = 1042;
  String? directory;
  Completer<void>? held;
  Completer<void>? heldClose;
  bool fail = false;
  bool available = true;
  // Like tsnet: a successful registration leaves Dir/tailscaled.state. The
  // file holds [identity] so a test can tell which registration it came from.
  bool writesState = false;
  String identity = 'node-identity-1';
  String? lastAuthKey;
  String nodeState = 'running';
  final events = <String>[];
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  }) async {
    starts++;
    directory = stateDirectory;
    lastAuthKey = authKey;
    events.add('enroll');
    await held?.future;
    if (fail) throw const TailnetNativeException('registration_failed');
    if (writesState) {
      final state = File('$stateDirectory/tailscaled.state');
      if (!state.existsSync()) {
        state.parent.createSync(recursive: true);
        state.writeAsStringSync(identity);
      }
    }
    nodeState = 'running';
    events.add('native-ready');
    return TailnetNativeStartResult(
      status: const TailnetNodeStatus(state: 'running'),
      proxyHost: '127.0.0.1',
      proxyPort: port,
      proxyUsername: 'fixture-user',
      proxyPassword: 'fixture-proxy-secret',
    );
  }

  @override
  Future<TailnetNodeStatus> status() async =>
      TailnetNodeStatus(state: nodeState);
  @override
  Future<void> close() async {
    closes++;
    events.add('close');
    await heldClose?.future;
  }

  @override
  Future<void> logout() async {
    logouts++;
  }
}

class SetupRealHttp extends HttpOverrides {}

class SetupReply {
  const SetupReply(this.status, this.body);
  final int status;
  final Object body;
}

class SetupSocksGateway {
  late ServerSocket server;
  final sockets = <Socket>[];
  final requests = <String>[];
  final destinations = <String>[];
  Future<SetupReply> Function(String path, String body)? respond;
  void Function(String)? onRequest;
  bool authRequired = false;
  bool browserOnly = false;
  bool rejectProxyAuth = false;
  bool passwordAccepted = true;

  Future<void> start() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((socket) {
      sockets.add(socket);
      unawaited(_serve(socket));
    });
  }

  Future<void> _serve(Socket socket) async {
    final reader = _Reader(socket);
    try {
      final hello = await reader.read(2);
      await reader.read(hello[1]);
      socket.add([5, 2]);
      await socket.flush();
      await reader.read(1);
      final user = utf8.decode(await reader.payload());
      final password = utf8.decode(await reader.payload());
      final accepted =
          !rejectProxyAuth &&
          user == 'fixture-user' &&
          password == 'fixture-proxy-secret';
      socket.add([1, accepted ? 0 : 1]);
      await socket.flush();
      if (!accepted) return;
      final connect = await reader.read(4);
      if (connect[3] != 3) throw StateError('Expected remote DNS');
      final host = utf8.decode(await reader.payload());
      final bytes = await reader.read(2);
      destinations.add('$host:${bytes[0] * 256 + bytes[1]}');
      socket.add([5, 0, 0, 1, 127, 0, 0, 1, 0, 1]);
      await socket.flush();
      final header = <int>[];
      while (!ascii.decode(header, allowInvalid: true).endsWith('\r\n\r\n')) {
        header.addAll(await reader.read(1));
        if (header.length > 65536) {
          throw StateError('Oversized fixture request');
        }
      }
      final text = ascii.decode(header);
      final path = text.split(' ')[1];
      final match = RegExp(
        r'content-length: (\d+)',
        caseSensitive: false,
      ).firstMatch(text);
      final body = utf8.decode(
        await reader.read(int.parse(match?.group(1) ?? '0')),
      );
      requests.add(path);
      onRequest?.call(path);
      final reply =
          await (respond?.call(path, body) ?? Future.value(_reply(path)));
      final encoded = utf8.encode(jsonEncode(reply.body));
      socket.add(
        ascii.encode(
          'HTTP/1.1 ${reply.status} Fixture\r\n'
          'Content-Type: application/json\r\nContent-Length: ${encoded.length}\r\n'
          'Connection: close\r\n\r\n',
        ),
      );
      socket.add(encoded);
      await socket.flush();
    } catch (_) {
      // Cancellation destroys held fixture sockets. Do not print request data.
    } finally {
      socket.destroy();
    }
  }

  SetupReply _reply(String path) => switch (path) {
    '/api/status' => SetupReply(200, {
      'version': 'fixture',
      'auth_required': authRequired,
      'auth_providers': authRequired && !browserOnly ? ['basic'] : [],
      'auth_flows': browserOnly ? ['native_pkce'] : [],
      'profiles': [],
    }),
    '/auth/password-login' => SetupReply(passwordAccepted ? 200 : 401, {
      'ok': passwordAccepted,
    }),
    '/api/auth/me' => const SetupReply(200, {'username': 'fixture'}),
    '/api/profiles' => const SetupReply(200, {'profiles': []}),
    _ => const SetupReply(404, {}),
  };
  Future<void> close() async {
    for (final socket in sockets) {
      socket.destroy();
    }
    await server.close();
  }
}

class _Reader {
  _Reader(Socket socket) : iterator = StreamIterator(socket);
  final StreamIterator<List<int>> iterator;
  final buffer = <int>[];
  Future<List<int>> read(int count) async {
    while (buffer.length < count) {
      if (!await iterator.moveNext()) throw StateError('Fixture socket closed');
      buffer.addAll(iterator.current);
    }
    final result = buffer.sublist(0, count);
    buffer.removeRange(0, count);
    return result;
  }

  Future<List<int>> payload() async => read((await read(1)).single);
}
