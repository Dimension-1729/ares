// POSIX (macOS and Linux) process-tree shutdown for children Ares owns.
//
// The installer and `hermes serve` are launchers: the process Ares started
// spawns Python, uv, git and the like. Signalling only the launcher leaves
// those running. Ares never kills a process group (the launcher shares the
// app's group), only the exact descendants of the pid it started, listed with
// `pgrep -P` before any signal is sent. Windows keeps `taskkill /T`.
import 'dart:async';
import 'dart:io';

import 'hermes_serve_supervisor.dart' show HermesProcessRunner;

/// Bounds for a damaged or very busy process table.
const _maxDepth = 8;
const _maxProcesses = 256;

List<int> _parsePids(Object? stdout) => [
  for (final line in '${stdout ?? ''}'.split('\n'))
    if (int.tryParse(line.trim()) case final child? when child > 1) child,
];

bool _isOurChild(Object? psStdout) =>
    int.tryParse('${psStdout ?? ''}'.trim()) == pid;

/// Every descendant of [root], children before grandchildren. Empty when
/// `pgrep` is missing or fails: the caller still signals [root] itself.
/// The walk only starts when [root] is still this app's own child, so a pid
/// that was already reaped and reused by someone else is never followed.
Future<List<int>> posixDescendants(int root, HermesProcessRunner run) async {
  try {
    final parent = await run('ps', ['-o', 'ppid=', '-p', '$root']);
    if (!_isOurChild(parent.stdout)) return const [];
  } catch (_) {
    return const [];
  }
  final found = <int>[];
  var frontier = [root];
  for (var depth = 0; depth < _maxDepth && frontier.isNotEmpty; depth++) {
    final next = <int>[];
    for (final pid in frontier) {
      try {
        final result = await run('pgrep', ['-P', '$pid']);
        for (final child in _parsePids(result.stdout)) {
          if (child == root || found.contains(child)) continue;
          found.add(child);
          next.add(child);
          if (found.length >= _maxProcesses) return found;
        }
      } catch (_) {
        // No pgrep: fall back to the launcher alone.
      }
    }
    frontier = next;
  }
  return found;
}

/// Synchronous version for shutdown paths that cannot await.
List<int> posixDescendantsSync(int root) {
  try {
    final parent = Process.runSync('ps', ['-o', 'ppid=', '-p', '$root']);
    if (!_isOurChild(parent.stdout)) return const [];
  } catch (_) {
    return const [];
  }
  final found = <int>[];
  var frontier = [root];
  for (var depth = 0; depth < _maxDepth && frontier.isNotEmpty; depth++) {
    final next = <int>[];
    for (final pid in frontier) {
      try {
        final result = Process.runSync('pgrep', ['-P', '$pid']);
        for (final child in _parsePids(result.stdout)) {
          if (child == root || found.contains(child)) continue;
          found.add(child);
          next.add(child);
          if (found.length >= _maxProcesses) return found;
        }
      } catch (_) {}
    }
    frontier = next;
  }
  return found;
}

void _signalAll(Iterable<int> pids, ProcessSignal signal) {
  for (final pid in pids) {
    try {
      Process.killPid(pid, signal);
    } catch (_) {
      // Already gone.
    }
  }
}

Future<bool> _waitExit(Process process, Duration timeout) async {
  try {
    await process.exitCode.timeout(timeout);
    return true;
  } on TimeoutException {
    return false;
  }
}

/// SIGTERM to [process] and every descendant, then SIGKILL to whatever is
/// left after [grace]. The descendant list is taken before the first signal,
/// so children that the launcher's exit re-parents are still reached.
Future<void> terminatePosixTree(
  Process process,
  HermesProcessRunner run, {
  Duration grace = const Duration(seconds: 10),
  Duration killWait = const Duration(seconds: 5),
}) async {
  final descendants = await posixDescendants(process.pid, run);
  process.kill(ProcessSignal.sigterm);
  _signalAll(descendants, ProcessSignal.sigterm);
  final graceful = await _waitExit(process, grace);
  if (graceful) return;
  // Still running after the grace period: the tree is still ours, so collect
  // it again (new children included) and force it. After a clean exit Ares
  // sends nothing more, because a stale pid could by then name someone else.
  final late = await posixDescendants(process.pid, run);
  process.kill(ProcessSignal.sigkill);
  _signalAll({...descendants, ...late}, ProcessSignal.sigkill);
  await _waitExit(process, killWait);
}

/// Best effort for paths that cannot await (app shutdown): SIGTERM to the
/// launcher and its descendants now. A SIGKILL follow-up is left out on
/// purpose: the app may be gone before it fires, and a pid signalled later
/// could by then belong to an unrelated process.
void killPosixTreeNow(Process process) {
  final descendants = posixDescendantsSync(process.pid);
  process.kill(ProcessSignal.sigterm);
  _signalAll(descendants, ProcessSignal.sigterm);
}
