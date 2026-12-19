// macOS/Linux regression: stopping a launcher must also end the child it
// spawned. Uses a real `sh` with a real `sleep` child. Windows keeps its own
// taskkill /T path and is not covered by this test.
@TestOn('mac-os || linux')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/desktop_local_runtime/hermes_serve_supervisor.dart';
import 'package:hermes_android/core/services/desktop_local_runtime/posix_process_tree.dart';

Future<(Process, int)> _launcherWithSleepChild({
  bool ignoreTerm = false,
}) async {
  final script = [
    if (ignoreTerm) "trap '' TERM",
    'sleep 300 &',
    r'echo $!',
    'wait',
  ].join('\n');
  return _startLauncher(script);
}

Future<(Process, int)> _startLauncher(String script) async {
  final process = await Process.start('sh', ['-c', script]);
  var ready = false;
  var exited = false;
  unawaited(process.exitCode.then((_) => exited = true));
  addTearDown(() async {
    if (!ready && !exited) {
      await terminatePosixTree(
        process,
        defaultHermesProcessRunner,
        grace: const Duration(milliseconds: 50),
        killWait: const Duration(seconds: 1),
      );
    }
  });
  final line = await process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first
      .timeout(const Duration(seconds: 5));
  final child = int.parse(line.trim());
  _registerCleanup(process, child);
  ready = true;
  return (process, child);
}

bool _running(int pid) {
  final result = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
  final stat = '${result.stdout}'.trim();
  // Gone, or a zombie waiting for its new parent to reap it.
  return stat.isNotEmpty && !stat.startsWith('Z');
}

String _birth(int id) =>
    '${Process.runSync('ps', ['-o', 'lstart=', '-p', '$id']).stdout}'.trim();

void _registerCleanup(Process launcher, int child) {
  final launcherBirth = _birth(launcher.pid);
  final childBirth = _birth(child);
  addTearDown(() async {
    // Never signal a recycled PID, even when an assertion failed.
    if (childBirth.isNotEmpty &&
        _birth(child) == childBirth &&
        _running(child)) {
      Process.killPid(child, ProcessSignal.sigkill);
    }
    if (launcherBirth.isNotEmpty && _birth(launcher.pid) == launcherBirth) {
      launcher.kill(ProcessSignal.sigkill);
    }
    await launcher.exitCode.timeout(const Duration(seconds: 5));
    for (var attempt = 0; attempt < 20 && _running(child); attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(_running(child), isFalse, reason: 'fixture child cleanup');
  });
}

void main() {
  test(
    'root exits on TERM but its TERM-ignoring child is still forced',
    () async {
      final (launcher, child) = await _startLauncher(
        '''sh -c 'trap "" TERM; echo \$\$; exec sleep 300' &
wait''',
      );
      final watch = Stopwatch()..start();
      await terminatePosixTree(
        launcher,
        defaultHermesProcessRunner,
        grace: const Duration(milliseconds: 400),
        killWait: const Duration(seconds: 1),
      );
      await launcher.exitCode.timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(_running(child), isFalse);
      expect(
        watch.elapsed,
        greaterThanOrEqualTo(const Duration(milliseconds: 400)),
      );
    },
  );

  test(
    'a cached descendant with a changed birth identity is not killed',
    () async {
      final (launcher, child) = await _launcherWithSleepChild(ignoreTerm: true);
      var snapshots = 0;
      Future<ProcessResult> run(
        String executable,
        List<String> arguments, {
        Map<String, String>? environment,
        String? workingDirectory,
      }) async {
        if (executable == 'ps' && arguments.contains('-axo')) {
          snapshots++;
          final birth = snapshots == 1
              ? 'Mon Jan  1 00:00:00 2024'
              : 'Tue Jan  2 00:00:00 2024';
          return ProcessResult(
            0,
            0,
            '${launcher.pid} $pid Mon Jan  1 00:00:00 2024\n$child ${launcher.pid} $birth\n',
            '',
          );
        }
        return defaultHermesProcessRunner(executable, arguments);
      }

      await terminatePosixTree(
        launcher,
        run,
        grace: const Duration(milliseconds: 200),
        killWait: const Duration(seconds: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(
        _running(child),
        isTrue,
        reason:
            'A cached PID with a different start identity must not be signalled',
      );
    },
  );
  test('stuck identity probes and an unexited launcher are bounded', () async {
    final (launcher, child) = await _launcherWithSleepChild(ignoreTerm: true);
    Future<ProcessResult> stuck(
      String executable,
      List<String> arguments, {
      Map<String, String>? environment,
      String? workingDirectory,
    }) => Completer<ProcessResult>().future;
    await terminatePosixTree(
      launcher,
      stuck,
      grace: const Duration(milliseconds: 10),
      killWait: const Duration(milliseconds: 20),
    ).timeout(const Duration(seconds: 4));
    expect(_running(child), isTrue);
    expect(_running(launcher.pid), isFalse);
  });

  test('the sleep child is listed as a descendant of the launcher', () async {
    final (launcher, child) = await _launcherWithSleepChild();
    expect(
      await posixDescendants(launcher.pid, defaultHermesProcessRunner),
      contains(child),
    );
    launcher.kill(ProcessSignal.sigkill);
  });

  test('terminatePosixTree ends the launcher and its child', () async {
    final (launcher, child) = await _launcherWithSleepChild();
    await terminatePosixTree(
      launcher,
      defaultHermesProcessRunner,
      grace: const Duration(seconds: 2),
    );
    await launcher.exitCode.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(_running(child), isFalse);
  });

  test('a launcher that ignores SIGTERM is forced, child included', () async {
    final (launcher, child) = await _launcherWithSleepChild(ignoreTerm: true);
    await terminatePosixTree(
      launcher,
      defaultHermesProcessRunner,
      grace: const Duration(milliseconds: 300),
    );
    expect(
      await launcher.exitCode.timeout(const Duration(seconds: 5)),
      isNot(0),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(_running(child), isFalse);
  });

  test('a pid that is not this app\'s child is never walked', () async {
    // pid 1 is never our child.
    expect(await posixDescendants(1, defaultHermesProcessRunner), isEmpty);
  });
}
