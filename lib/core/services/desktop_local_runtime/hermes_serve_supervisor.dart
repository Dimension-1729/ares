// Supervises the Ares-managed `hermes serve` child process.
//
// Start picks a free loopback port and mints a fresh 32-byte session token,
// spawns `hermes serve` with HERMES_HOME + HERMES_DASHBOARD_SESSION_TOKEN in
// its environment, then waits for an authenticated health check. Stop sends a
// graceful terminate and kills (the whole tree on Windows) after a timeout.
//
// The token exists only in memory here and in the child's environment: it is
// never put on the command line (visible in process listings), in logs (child
// output is redacted defensively), in URLs, or in preferences.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'hermes_install_paths.dart';
import 'posix_process_tree.dart';

typedef HermesProcessStarter =
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      Map<String, String>? environment,
      String? workingDirectory,
    });

typedef HermesProcessRunner =
    Future<ProcessResult> Function(
      String executable,
      List<String> arguments, {
      Map<String, String>? environment,
      String? workingDirectory,
    });

typedef HermesHealthCheck = Future<bool> Function(int port, String token);
typedef HermesPortPicker = Future<int> Function();
typedef HermesTokenMinter = String Function();

Future<Process> defaultHermesProcessStarter(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
  String? workingDirectory,
}) => Process.start(
  executable,
  arguments,
  environment: environment,
  workingDirectory: workingDirectory,
);

Future<ProcessResult> defaultHermesProcessRunner(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
  String? workingDirectory,
}) => Process.run(
  executable,
  arguments,
  environment: environment,
  workingDirectory: workingDirectory,
  stdoutEncoding: utf8,
  stderrEncoding: utf8,
);

/// A free TCP port on 127.0.0.1 (the OS picks; the probe socket is closed).
Future<int> pickFreeLoopbackPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

/// 32 bytes from a CSPRNG, base64url without padding (43 characters).
String mintHermesSessionToken({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

enum HermesServeState { stopped, starting, running, stopping, error }

@immutable
class HermesServeStatus {
  const HermesServeStatus({
    required this.state,
    this.port = 0,
    this.pid,
    this.errorCode,
    this.errorMessage,
    this.exitCode,
    this.generation = 0,
  });

  static const stopped = HermesServeStatus(state: HermesServeState.stopped);

  final HermesServeState state;
  final int port;
  final int? pid;

  /// `spawn_failed` | `exited` | `health_timeout` | `crashed`.
  final String? errorCode;
  final String? errorMessage;
  final int? exitCode;
  final int generation;

  bool get running => state == HermesServeState.running;

  @override
  String toString() =>
      'HermesServeStatus(${state.name}, port: $port, error: $errorCode)';
}

/// Live endpoint returned by a successful start. [token] is secret.
@immutable
class HermesServeEndpoint {
  const HermesServeEndpoint({
    required this.port,
    required this.token,
    required this.generation,
  });

  final int port;
  final String token;
  final int generation;

  @override
  String toString() => 'HermesServeEndpoint(port: $port, token: <redacted>)';
}

class HermesServeStartException implements Exception {
  HermesServeStartException(this.code, this.message, {this.exitCode});

  final String code;
  final String message;
  final int? exitCode;

  @override
  String toString() => message;
}

class HermesServeSupervisor extends ChangeNotifier {
  HermesServeSupervisor({
    required this.os,
    required HermesHealthCheck healthCheck,
    HermesProcessStarter? startProcess,
    HermesProcessRunner? runProcess,
    HermesPortPicker? pickPort,
    HermesTokenMinter? mintToken,
    this.startTimeout = const Duration(seconds: 120),
    this.stopTimeout = const Duration(seconds: 10),
    this.healthInterval = const Duration(milliseconds: 500),
    this.maxLogLines = 400,
  }) : _health = healthCheck,
       _start = startProcess ?? defaultHermesProcessStarter,
       _run = runProcess ?? defaultHermesProcessRunner,
       _pickPort = pickPort ?? pickFreeLoopbackPort,
       _mintToken = mintToken ?? mintHermesSessionToken;

  final HermesHostOs os;
  final HermesHealthCheck _health;
  final HermesProcessStarter _start;
  final HermesProcessRunner _run;
  final HermesPortPicker _pickPort;
  final HermesTokenMinter _mintToken;
  final Duration startTimeout;
  final Duration stopTimeout;
  final Duration healthInterval;
  final int maxLogLines;

  HermesServeStatus _status = HermesServeStatus.stopped;
  Process? _process;
  String? _token;
  int _generation = 0;
  Future<HermesServeEndpoint>? _starting;
  Future<void>? _stopping;
  final List<String> _log = <String>[];

  HermesServeStatus get status => _status;

  /// Recent child output, token-redacted. Never contains the session token.
  List<String> get logLines => List.unmodifiable(_log);

  /// The live endpoint, only while running. Kept in memory only.
  HermesServeEndpoint? get endpoint {
    final token = _token;
    if (!_status.running || token == null) return null;
    return HermesServeEndpoint(
      port: _status.port,
      token: token,
      generation: _status.generation,
    );
  }

  int? get pid => _process?.pid;

  void _set(HermesServeStatus next) {
    _status = next;
    notifyListeners();
  }

  void _appendLog(String line) {
    final token = _token;
    var safe = line;
    if (token != null && token.isNotEmpty) {
      safe = safe.replaceAll(token, '<redacted>');
    }
    _log.add(safe);
    if (_log.length > maxLogLines) {
      _log.removeRange(0, _log.length - maxLogLines);
    }
  }

  /// Starts `hermes serve` (single-flight). [arguments] builds the argv for
  /// the chosen port; [environment] must carry the private HERMES_HOME. The
  /// session token is added here and never leaves memory otherwise.
  Future<HermesServeEndpoint> start({
    required String executable,
    required List<String> Function(int port) arguments,
    required Map<String, String> environment,
    String? workingDirectory,
  }) {
    final live = endpoint;
    if (live != null) return Future.value(live);
    final inFlight = _starting;
    if (inFlight != null) return inFlight;
    final future = () async {
      final pendingStop = _stopping;
      if (pendingStop != null) await pendingStop;
      return _performStart(
        executable: executable,
        arguments: arguments,
        environment: environment,
        workingDirectory: workingDirectory,
      );
    }();
    _starting = future;
    return future.whenComplete(() {
      if (identical(_starting, future)) _starting = null;
    });
  }

  Future<HermesServeEndpoint> _performStart({
    required String executable,
    required List<String> Function(int port) arguments,
    required Map<String, String> environment,
    String? workingDirectory,
  }) async {
    final generation = ++_generation;
    final port = await _pickPort();
    final token = _mintToken();
    _token = token;
    _log.clear();
    _set(
      HermesServeStatus(
        state: HermesServeState.starting,
        port: port,
        generation: generation,
      ),
    );
    final Process process;
    try {
      process = await _start(
        executable,
        arguments(port),
        environment: {...environment, 'HERMES_DASHBOARD_SESSION_TOKEN': token},
        workingDirectory: workingDirectory,
      );
    } catch (e) {
      _token = null;
      _set(
        HermesServeStatus(
          state: HermesServeState.error,
          errorCode: 'spawn_failed',
          errorMessage: '$e',
          generation: generation,
        ),
      );
      throw HermesServeStartException('spawn_failed', '$e');
    }
    if (generation != _generation) {
      await _terminate(process);
      _token = null;
      throw HermesServeStartException('cancelled', 'Start was cancelled.');
    }
    _process = process;
    for (final stream in [process.stdout, process.stderr]) {
      stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(_appendLog, onError: (_) {});
    }
    int? exitCode;
    var exited = false;
    unawaited(
      process.exitCode.then((code) {
        exitCode = code;
        exited = true;
        _onExit(process, generation, code);
      }),
    );

    final deadline = DateTime.now().add(startTimeout);
    while (true) {
      if (generation != _generation) {
        throw HermesServeStartException('cancelled', 'Start was cancelled.');
      }
      if (exited) {
        final tail = _tail(8);
        _token = null;
        _process = null;
        final message =
            'Hermes exited during startup (exit code $exitCode).'
            '${tail.isEmpty ? '' : '\n$tail'}';
        _set(
          HermesServeStatus(
            state: HermesServeState.error,
            errorCode: 'exited',
            errorMessage: message,
            exitCode: exitCode,
            generation: generation,
          ),
        );
        throw HermesServeStartException('exited', message, exitCode: exitCode);
      }
      bool healthy = false;
      try {
        healthy = await _health(port, token);
      } catch (_) {
        healthy = false;
      }
      if (generation != _generation) {
        throw HermesServeStartException('cancelled', 'Start was cancelled.');
      }
      if (healthy && !exited) {
        _set(
          HermesServeStatus(
            state: HermesServeState.running,
            port: port,
            pid: process.pid,
            generation: generation,
          ),
        );
        return HermesServeEndpoint(
          port: port,
          token: token,
          generation: generation,
        );
      }
      if (DateTime.now().isAfter(deadline)) {
        await _terminate(process);
        _token = null;
        _process = null;
        final message =
            'Hermes did not become ready within ${startTimeout.inSeconds}s.';
        _set(
          HermesServeStatus(
            state: HermesServeState.error,
            errorCode: 'health_timeout',
            errorMessage: message,
            generation: generation,
          ),
        );
        throw HermesServeStartException('health_timeout', message);
      }
      await Future<void>.delayed(healthInterval);
    }
  }

  void _onExit(Process process, int generation, int code) {
    if (!identical(_process, process)) return;
    _process = null;
    if (generation != _generation) return;
    if (_status.state == HermesServeState.running) {
      _token = null;
      _set(
        HermesServeStatus(
          state: HermesServeState.error,
          errorCode: 'crashed',
          errorMessage: 'Hermes stopped unexpectedly (exit code $code).',
          exitCode: code,
          generation: generation,
        ),
      );
    }
  }

  String _tail(int lines) {
    final from = _log.length > lines ? _log.length - lines : 0;
    return _log.sublist(from).join('\n');
  }

  /// Graceful terminate, then kill after [stopTimeout]. Idempotent.
  Future<void> stop() {
    final pending = _stopping;
    if (pending != null) return pending;
    final future = _performStop();
    _stopping = future;
    return future.whenComplete(() {
      if (identical(_stopping, future)) _stopping = null;
    });
  }

  Future<void> _performStop() async {
    final generation = ++_generation;
    final process = _process;
    _token = null;
    if (process == null) {
      _set(
        HermesServeStatus(
          state: HermesServeState.stopped,
          generation: generation,
        ),
      );
      return;
    }
    _set(
      HermesServeStatus(
        state: HermesServeState.stopping,
        port: _status.port,
        generation: generation,
      ),
    );
    await _terminate(process);
    if (identical(_process, process)) _process = null;
    _set(
      HermesServeStatus(
        state: HermesServeState.stopped,
        generation: generation,
      ),
    );
  }

  Future<void> _terminate(Process process) async {
    if (os == HermesHostOs.windows) {
      // No SIGTERM on Windows: ask the tree to close, then force it. The
      // launcher may front a Python child, so always target the tree.
      await _taskkill(process.pid, force: false);
      final graceful = await _waitExit(process, stopTimeout);
      if (!graceful) {
        await _taskkill(process.pid, force: true);
        await _waitExit(process, const Duration(seconds: 5));
      }
      return;
    }
    // macOS/Linux: the launcher fronts Python children; end the whole tree.
    await terminatePosixTree(process, _run, grace: stopTimeout);
  }

  Future<void> _taskkill(int pid, {required bool force}) async {
    try {
      await _run('taskkill', ['/PID', '$pid', '/T', if (force) '/F']);
    } catch (_) {
      // Fall through to the forced pass / process exit wait.
    }
  }

  static Future<bool> _waitExit(Process process, Duration timeout) async {
    try {
      await process.exitCode.timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  /// Synchronous best-effort kill for app shutdown paths that cannot await.
  void killNow() {
    final process = _process;
    _token = null;
    if (process == null) return;
    if (os == HermesHostOs.windows) {
      try {
        Process.runSync('taskkill', ['/PID', '${process.pid}', '/T', '/F']);
      } catch (_) {}
    } else {
      killPosixTreeNow(process);
    }
  }
}
