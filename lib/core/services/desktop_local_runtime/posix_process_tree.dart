// POSIX (macOS and Linux) process-tree shutdown for children Ares owns.
//
// The installer and `hermes serve` are launchers: the process Ares started
// spawns Python, uv, git and the like. Signalling only the launcher leaves
// those running. Ares never kills a process group (the launcher shares the
// app's group). Awaited shutdown snapshots PID/parent/birth identities with
// `ps` before signalling, then revalidates them after the grace interval.
// Immediate app-exit cleanup uses `pgrep -P` without delayed signals.
// Windows keeps `taskkill /T`.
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

// ps lstart is the platform-provided birth identity on both macOS and Linux.
// Never use ppid as the identity: owned descendants can be reparented on TERM.
typedef _ProcessIdentity = ({int parent, String birth});
const _probeTimeout = Duration(seconds: 1);

Future<Map<int, _ProcessIdentity>> _processTable(
  HermesProcessRunner run,
) async {
  try {
    final result = await run(
      'ps',
      ['-axo', 'pid=,ppid=,lstart='],
      environment: {'LC_ALL': 'C'},
    ).timeout(_probeTimeout);
    if (result.exitCode != 0) return {};
    final table = <int, _ProcessIdentity>{};
    final row = RegExp(r'^\s*(\d+)\s+(\d+)\s+(.+?)\s*$');
    for (final line in '${result.stdout}'.split('\n')) {
      final match = row.firstMatch(line);
      if (match == null) continue;
      table[int.parse(match[1]!)] = (
        parent: int.parse(match[2]!),
        birth: match[3]!.replaceAll(RegExp(r'\s+'), ' '),
      );
    }
    return table;
  } catch (_) {
    // Missing, failed or stuck ps: no identity evidence, no delayed signals.
    return {};
  }
}

Map<int, _ProcessIdentity> _ownedTree(
  int root,
  Map<int, _ProcessIdentity> table,
) {
  final identity = table[root];
  if (identity == null || identity.parent != pid) return {};
  final owned = {root: identity};
  var frontier = {root};
  for (var depth = 0; depth < _maxDepth && frontier.isNotEmpty; depth++) {
    final next = <int>{};
    for (final entry in table.entries) {
      if (entry.key <= 1 || owned.containsKey(entry.key)) continue;
      if (!frontier.contains(entry.value.parent)) continue;
      owned[entry.key] = entry.value;
      next.add(entry.key);
      if (owned.length >= _maxProcesses) return owned;
    }
    frontier = next;
  }
  return owned;
}

/// TERM, a full grace period, then identity-checked KILL. Launcher exit alone
/// is not tree exit: retain birth identities across reparenting, but never
/// signal a cached PID whose current identity is absent or different.
/// All asynchronous probes and launcher waits are bounded. A ps failure
/// deliberately sacrifices cleanup rather than risking an unrelated process.
Future<void> terminatePosixTree(
  Process process,
  HermesProcessRunner run, {
  Duration grace = const Duration(seconds: 10),
  Duration killWait = const Duration(seconds: 5),
}) async {
  var rootExited = false;
  unawaited(process.exitCode.then((_) => rootExited = true));
  final owned = _ownedTree(process.pid, await _processTable(run));
  if (!rootExited) process.kill(ProcessSignal.sigterm);
  _signalAll(
    owned.keys.where((id) => id != process.pid),
    ProcessSignal.sigterm,
  );
  // Do not short-circuit the grace interval when the launcher exits first.
  await Future<void>.delayed(grace);
  final current = await _processTable(run);
  final root = owned[process.pid];
  if (root != null && current[process.pid]?.birth == root.birth) {
    // Admit newly spawned descendants only while the original owned root
    // still exists. Cached children remain tracked even if it has exited.
    for (final entry in _ownedTree(process.pid, current).entries) {
      owned.putIfAbsent(entry.key, () => entry.value);
    }
  }
  // The direct Process handle is still live; never signal its PID after
  // exit/reaping. Descendants require independent birth-identity evidence.
  if (!rootExited) process.kill(ProcessSignal.sigkill);
  _signalAll([
    for (final entry in owned.entries)
      if (entry.key != process.pid &&
          current[entry.key]?.birth == entry.value.birth)
        entry.key,
  ], ProcessSignal.sigkill);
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
