// Real task-owned SSHD + real dartssh2 4.1.0 callback/exec proof. The runner
// refusal on macOS is real; this is NOT a native old-gateway stop/apply proof.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';

void main() {
  test(
    'real pinned dartssh2 exec, wrong-key refusal, production runner refusal',
    () async {
      final process = await Process.start('uv', [
        'run',
        '--isolated',
        '--with',
        'paramiko==4.0.0',
        'python',
        'server/maintenance/ssh_fixture.py',
      ]);
      final errors = StringBuffer();
      final stderr = process.stderr
          .transform(utf8.decoder)
          .listen(errors.write);
      try {
        final line = await process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first
            .timeout(const Duration(seconds: 90));
        final info = jsonDecode(line) as Map<String, dynamic>;
        final host = ManagedServerHost(
          '127.0.0.1',
          info['port'] as int,
          'fixture',
          info['pin'] as String,
        );
        final wrong = ManagedServerHost(
          host.host,
          host.port,
          host.user,
          'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        );
        await expectLater(
          MaintenanceSsh.connect(wrong, 'ares-synthetic-test-only', () {}),
          throwsA(anything),
        );
        final channel = await MaintenanceSsh.connect(
          host,
          'ares-synthetic-test-only',
          () {},
        );
        try {
          final result = await channel.execute(
            MaintenanceOperation.stage,
            'af162d62-046a-411c-b55f-a96cc969a5ef',
            File('assets/ares-maintenance.py').readAsBytesSync(),
            () {},
          );
          final receipt = jsonDecode(result) as Map<String, dynamic>;
          stdout.writeln(
            'Real pinned SSH production-runner receipt (not native lifecycle proof): ${jsonEncode(receipt)}',
          );
          expect(receipt['state'], 'refused');
          expect(
            receipt['reason'],
            Platform.isLinux ? isA<String>() : 'unsupported_supervisor',
          );
        } finally {
          channel.close();
        }
        // A stale caller cannot open an authenticated channel, even to the valid pin.
        await expectLater(
          MaintenanceSsh.connect(
            host,
            'ares-synthetic-test-only',
            () => throw StateError('stale_admission'),
          ),
          throwsStateError,
        );
      } catch (error) {
        fail('Real loopback SSH fixture failed: $error; ${errors.toString()}');
      } finally {
        process.stdin.writeln('stop');
        await process.stdin.close();
        final exit = await process.exitCode.timeout(
          const Duration(seconds: 45),
          onTimeout: () {
            process.kill();
            return -1;
          },
        );
        await stderr.cancel();
        expect(exit, 0, reason: errors.toString());
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: Platform.environment['ARES_RUN_REAL_SSH'] != '1',
  );
}
