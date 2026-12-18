// Installing Hermes on a computer over SSH (first-run setup): the pinned
// runner, the strict receipt, and the installer's step order.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/hermes_ssh_installer.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';

const _pin = 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const _host = ManagedServerHost('192.168.1.20', 22, 'sam', _pin);

/// Scripted SSH channel: answers each operation with a receipt for the
/// action it was given.
class _FakeChannel implements HermesInstallChannel {
  _FakeChannel(this.answers, {this.passwordExit = 0});

  /// operation -> (state, reason, port, version)
  final Map<HermesInstallOperation, (String, String, int, String)> answers;
  final int? passwordExit;
  final ran = <HermesInstallOperation>[];
  final passwords = <String>[];
  bool closed = false;
  List<int>? runner;

  @override
  Future<String> run(
    HermesInstallOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    ran.add(operation);
    this.runner = runner;
    final (state, reason, port, version) = answers[operation]!;
    // A login shell may print before the receipt; it must be ignored.
    return 'Welcome to Ubuntu\n${jsonEncode({'schema': 1, 'action': action, 'operation': operation.name, 'state': state, 'reason': reason, 'port': port, 'version': version})}';
  }

  @override
  Future<int?> setPassword(String password, void Function() check) async {
    passwords.add(password);
    return passwordExit;
  }

  @override
  void close() => closed = true;
}

HermesSshInstaller _installer(_FakeChannel channel, {bool current = true}) =>
    HermesSshInstaller(
      isCurrent: () => current,
      connect: (host, password, check) async {
        expect(password, 'ssh-secret');
        return channel;
      },
      newPassword: () => 'generated-password-123',
    );

void main() {
  test('the runner compiled into the app matches its pinned digest', () {
    expect(
      sha256.convert(utf8.encode(hermesInstallRunner)).toString(),
      hermesInstallRunnerSha256,
    );
  });

  test('the password travels on stdin, never on the command line', () {
    expect(hermesInstallPasswordCommand, contains('--password-stdin'));
    expect(hermesInstallPasswordCommand, isNot(contains('generated')));
    expect(hermesInstallPasswordCommand, isNot(contains("'")));
  });

  test('generated sign-in passwords are 24 safe characters', () {
    final a = generateHermesInstallPassword();
    final b = generateHermesInstallPassword();
    expect(a, hasLength(24));
    expect(a, matches(RegExp(r'^[A-Za-z0-9]+$')));
    expect(a, isNot(b));
  });

  group('receipt', () {
    String receipt(Map<String, Object?> v) => jsonEncode({
      'schema': 1,
      'action': 'a1',
      'operation': 'expose',
      'state': 'done',
      'reason': 'listening',
      'port': 9120,
      'version': 'Hermes Agent v1.2.0',
      ...v,
    });

    test('reads the last JSON line for this action and operation', () {
      final r = HermesInstallReceipt.parse(
        'motd\n${receipt({})}',
        'a1',
        HermesInstallOperation.expose,
      );
      expect(r.ok, isTrue);
      expect(r.port, 9120);
      expect(r.reason, 'listening');
      expect(r.version, 'Hermes Agent v1.2.0');
    });

    test('another action, operation or schema is refused', () {
      for (final bad in [
        receipt({'action': 'other'}),
        receipt({'operation': 'install'}),
        receipt({'schema': 2}),
        receipt({'state': 'maybe'}),
        'not json',
      ]) {
        expect(
          () => HermesInstallReceipt.parse(
            bad,
            'a1',
            HermesInstallOperation.expose,
          ),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('host text never reaches the UI as a reason or version', () {
      final r = HermesInstallReceipt.parse(
        receipt({
          'reason': 'rm -rf /; echo',
          'version': '<script>',
          'port': 99999,
        }),
        'a1',
        HermesInstallOperation.expose,
      );
      expect(r.reason, isNull);
      expect(r.version, isNull);
      expect(r.port, isNull);
    });
  });

  group('installer', () {
    test('fresh computer: inspect, install, password, expose', () async {
      final channel = _FakeChannel({
        HermesInstallOperation.inspect: ('done', 'absent', 0, ''),
        HermesInstallOperation.install: ('done', 'installed', 0, 'v1.2.0'),
        HermesInstallOperation.expose: ('done', 'listening', 9120, 'v1.2.0'),
      });
      final steps = <HermesInstallStep>[];
      final result = await _installer(
        channel,
      ).run(_host, 'ssh-secret', onStep: steps.add);
      expect(channel.ran, [
        HermesInstallOperation.inspect,
        HermesInstallOperation.install,
        HermesInstallOperation.expose,
      ]);
      expect(channel.passwords, ['generated-password-123']);
      expect(utf8.decode(channel.runner!), hermesInstallRunner);
      expect(steps, HermesInstallStep.values);
      expect(result.port, 9120);
      expect(result.username, hermesSshInstallUsername);
      expect(result.password, 'generated-password-123');
      expect(result.alreadyInstalled, isFalse);
      expect(channel.closed, isTrue);
    });

    test('an existing Hermes is left untouched: no install, sign-in or '
        'restart', () async {
      final channel = _FakeChannel({
        HermesInstallOperation.inspect: ('done', 'present', 9119, 'v1.0.2'),
      });
      final result = await _installer(channel).run(_host, 'ssh-secret');
      expect(channel.ran, [HermesInstallOperation.inspect]);
      expect(channel.passwords, isEmpty);
      expect(result.alreadyInstalled, isTrue);
      expect(result.port, 9119);
      expect(result.username, isNull);
      expect(result.password, isNull);
    });

    test('an existing Hermes the network cannot reach is reported, not '
        'changed', () async {
      final channel = _FakeChannel({
        HermesInstallOperation.inspect: ('done', 'present', 0, 'v1.0.2'),
      });
      await expectLater(
        _installer(channel).run(_host, 'ssh-secret'),
        throwsA(
          isA<HermesInstallException>().having(
            (e) => e.reason,
            'reason',
            'existing_not_reachable',
          ),
        ),
      );
      expect(channel.ran, [HermesInstallOperation.inspect]);
      expect(channel.passwords, isEmpty);
    });

    test('a Hermes that refuses the new password keeps its sign-in', () async {
      final channel = _FakeChannel({
        HermesInstallOperation.inspect: ('done', 'absent', 0, ''),
        HermesInstallOperation.install: ('done', 'installed', 0, 'v1.0.2'),
        HermesInstallOperation.expose: ('done', 'listening', 9119, 'v1.0.2'),
      }, passwordExit: 2);
      final result = await _installer(channel).run(_host, 'ssh-secret');
      expect(result.username, isNull);
      expect(result.password, isNull);
    });

    test('a refused step stops with its reason and closes SSH', () async {
      final channel = _FakeChannel({
        HermesInstallOperation.inspect: ('done', 'absent', 0, ''),
        HermesInstallOperation.install: ('failed', 'no_git', 0, ''),
      });
      await expectLater(
        _installer(channel).run(_host, 'ssh-secret'),
        throwsA(
          isA<HermesInstallException>().having(
            (e) => e.reason,
            'reason',
            'no_git',
          ),
        ),
      );
      expect(channel.ran, isNot(contains(HermesInstallOperation.expose)));
      expect(channel.passwords, isEmpty);
      expect(channel.closed, isTrue);
    });

    test('a tampered runner is never sent', () async {
      final channel = _FakeChannel({});
      final installer = HermesSshInstaller(
        isCurrent: () => true,
        connect: (_, _, _) async => channel,
        runner: '${hermesInstallRunner}rm -rf ~\n',
      );
      await expectLater(
        installer.run(_host, 'ssh-secret'),
        throwsFormatException,
      );
      expect(channel.ran, isEmpty);
    });

    test('a closed screen stops before connecting', () async {
      final channel = _FakeChannel({});
      await expectLater(
        _installer(channel, current: false).run(_host, 'ssh-secret'),
        throwsStateError,
      );
      expect(channel.ran, isEmpty);
    });
  });

  group(
    'runner script (real /bin/sh)',
    () {
      Future<Map<String, dynamic>> runScript(String op, String action) async {
        final process = await Process.start('/bin/sh', ['-s', op, action]);
        process.stdin.write(hermesInstallRunner);
        await process.stdin.close();
        final out = await process.stdout.transform(utf8.decoder).join();
        await process.exitCode;
        return jsonDecode(out.trim().split('\n').last) as Map<String, dynamic>;
      }

      const action = '11111111-2222-4333-8444-555555555555';

      test('inspect answers with one receipt', () async {
        final r = await runScript('inspect', action);
        expect(r['schema'], 1);
        expect(r['action'], action);
        expect(r['state'], 'done');
        expect(['present', 'absent'], contains(r['reason']));
      });

      test('unknown operations and unsafe actions are refused', () async {
        expect((await runScript('rm', action))['reason'], 'bad_operation');
        final quoted = await runScript('inspect', 'x"y');
        expect(quoted['reason'], 'bad_action');
        expect(quoted['action'], '');
      });
    },
    skip: Platform.isWindows ? 'POSIX shell only' : null,
  );
}
