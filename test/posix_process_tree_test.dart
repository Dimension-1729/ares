// macOS/Linux regression: stopping a launcher must also end the child it
// spawned. Uses a real `sh` with a real `sleep` child. Windows keeps its own
// taskkill /T path and is not covered by this test.
@TestOn('mac-os || linux')
library;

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
  final process = await Process.start('sh', ['-c', script]);
  final line = await process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first
      .timeout(const Duration(seconds: 5));
  return (process, int.parse(line.trim()));
}

bool _running(int pid) {
  final result = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
  final stat = '${result.stdout}'.trim();
  // Gone, or a zombie waiting for its new parent to reap it.
  return stat.isNotEmpty && !stat.startsWith('Z');
}

void main() {
  test('the sleep child is listed as a descendant of the launcher', () async {
    final (launcher, child) = await _launcherWithSleepChild();
    addTearDown(() => Process.killPid(child, ProcessSignal.sigkill));
    expect(
      await posixDescendants(launcher.pid, defaultHermesProcessRunner),
      contains(child),
    );
    launcher.kill(ProcessSignal.sigkill);
  });

  test('terminatePosixTree ends the launcher and its child', () async {
    final (launcher, child) = await _launcherWithSleepChild();
    addTearDown(() => Process.killPid(child, ProcessSignal.sigkill));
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
    addTearDown(() => Process.killPid(child, ProcessSignal.sigkill));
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
