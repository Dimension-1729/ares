import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';

import 'support/host_terminal_fixture.dart';

Matcher fails(WorkspaceFailure why) =>
    throwsA(isA<WorkspaceException>().having((e) => e.reason, 'reason', why));

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 300; i++) {
    if (done()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Timed out waiting for the host-terminal fixture');
}

void main() {
  late HostTerminalFixture server;
  late NextGenGateway gateway;
  late WorkspacePane pane;
  GatewayTerminal? term;
  var disposed = false;

  setUp(() async {
    server = await HostTerminalFixture.start();
    gateway = NextGenGateway(server.connection);
    pane = gateway.workspace.pane();
    term = null;
    disposed = false;
  });
  tearDown(() async {
    term?.dispose();
    pane.close();
    if (!disposed) gateway.dispose();
    await server.close();
  });

  Future<GatewayTerminal> open(
    WorkspaceRoute route, {
    bool hostDefault = false,
  }) async {
    final target = await pane.bind(route);
    return term = target.terminal(checkPane: () {}, hostDefault: hostDefault);
  }

  Future<void> connect(GatewayTerminal t) =>
      t.connect(output: (_) {}, reset: (_) {}, disconnected: (_) {});

  group('chat terminals keep the verified working directory', () {
    test(
      'a stored chat with no saved cwd refuses, never the host default',
      () async {
        server.row['cwd'] = null;
        final t = await open(
          gateway.workspace.route(storedSessionId: 'stored'),
        );
        await expectLater(connect(t), fails(WorkspaceFailure.unbound));
        expect(server.terminalUris, isEmpty);
        expect(t.retained, isFalse);
      },
    );

    test(
      'a stored chat cannot borrow the session-less host-default path',
      () async {
        final t = await open(
          gateway.workspace.route(storedSessionId: 'stored'),
          hostDefault: true,
        );
        await expectLater(connect(t), fails(WorkspaceFailure.mismatch));
        expect(server.terminalUris, isEmpty);
      },
    );

    test('a server-reported cwd mismatch fails closed', () async {
      server.reportCwd = '/somewhere/else';
      final t = await open(gateway.workspace.route(storedSessionId: 'stored'));
      await expectLater(connect(t), fails(WorkspaceFailure.mismatch));
      expect(server.opens.single.queryParameters, {
        'profile': 'work',
        'cwd': '/srv/repo',
      });
      expect(t.retained, isFalse);
    });

    test('the matching chat cwd still opens', () async {
      final t = await open(gateway.workspace.route(storedSessionId: 'stored'));
      await connect(t);
      expect(t.retained, isTrue);
      expect(server.opens.single.queryParameters['cwd'], '/srv/repo');
    });
  });

  group('the session-less Hermes CLI terminal', () {
    test('only opens with the explicit host-default opt-in', () async {
      final t = await open(gateway.workspace.route());
      await expectLater(connect(t), fails(WorkspaceFailure.unbound));
      expect(server.terminalUris, isEmpty);
    });

    test('session checks still refuse a route without a stored chat', () async {
      final target = await pane.bind(gateway.workspace.route());
      await expectLater(
        target.verifySession(),
        fails(WorkspaceFailure.unbound),
      );
    });

    test(
      'uses the selected profile, takes input and closes on request',
      () async {
        final t = await open(gateway.workspace.route(), hostDefault: true);
        await connect(t);
        expect(server.opens.single.queryParameters, {'profile': 'work'});
        t.write('hermes\r');
        await until(() => server.terminalInput.isNotEmpty);
        expect(server.terminalInput, ['hermes\r']);
        await t.closeShell();
        expect(t.retained, isFalse);
        expect(server.closes.single.queryParameters, {
          'profile': 'work',
          'attach': HostTerminalFixture.terminalId,
          'action': 'close',
        });
      },
    );

    test('a non-local terminal backend refuses before any shell', () async {
      server.backend = 'ssh';
      final t = await open(gateway.workspace.route(), hostDefault: true);
      await expectLater(connect(t), fails(WorkspaceFailure.unbound));
      expect(server.terminalUris, isEmpty);
    });
  });

  group('owner teardown', () {
    test('closing the gateway closes a retained shell first', () async {
      final t = await open(gateway.workspace.route(), hostDefault: true);
      await connect(t);
      expect(t.retained, isTrue);
      // Gateway switch / sign-out: the owner closes before any page does.
      disposed = true;
      gateway.dispose();
      await until(() => server.closes.isNotEmpty);
      expect(
        server.closes.single.queryParameters['attach'],
        HostTerminalFixture.terminalId,
      );
      await until(() => !t.retained);
      // The page's own late close is now a stale no-op, not a second close.
      await expectLater(t.closeShell(requirePane: false), completes);
      expect(server.closes, hasLength(1));
    });

    test('a closed shell is not closed again at teardown', () async {
      final t = await open(gateway.workspace.route(), hostDefault: true);
      await connect(t);
      await t.closeShell();
      disposed = true;
      gateway.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.closes, hasLength(1));
    });

    test('teardown with no retained shell closes the dashboard at once', () {
      expect(gateway.workspace.close(), isNull);
    });
  });

  test('origin rule matches the terminal transport', () {
    expect(secureHostTerminalOrigin('https://hermes.example:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://127.0.0.1:9119/prefix'), isTrue);
    expect(secureHostTerminalOrigin('http://localhost:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://192.168.1.20:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://10.0.0.5:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://172.16.0.9:8080'), isTrue);
    expect(secureHostTerminalOrigin('http://172.32.0.9:8080'), isFalse);
    expect(secureHostTerminalOrigin('http://100.64.0.9:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://100.128.0.9:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://8.8.8.8:9119'), isFalse);
    // Leading-zero and out-of-range shapes read as private textually but
    // resolve publicly (or fail to resolve), so the gate must reject them.
    expect(secureHostTerminalOrigin('http://010.8.8.8:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://0192.168.1.1:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://100.064.1.1:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://10.0.0.256:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://10.0.0.999:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://10.0.0.5.:9119'), isFalse);
    expect(secureHostTerminalOrigin('http://172.31.9.9:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://100.127.9.9:9119'), isTrue);
    expect(secureHostTerminalOrigin('http://hermes.local:9119'), isFalse);
    expect(secureHostTerminalOrigin('https://u:p@hermes.example'), isFalse);
    expect(secureHostTerminalOrigin('https://hermes.example/?x=1'), isFalse);
    expect(gateway.workspace.canOpenHostTerminal, isTrue);
  });
}
