// Installs or updates the Ares-managed Hermes by running the official
// installer from GitHub with explicit, Ares-owned directories.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'hermes_install_paths.dart';
import 'hermes_serve_supervisor.dart';
import 'posix_process_tree.dart';

/// Non-secret record of the Ares-managed install.
class HermesInstallRecord {
  const HermesInstallRecord({
    required this.binary,
    this.version,
    this.installedAt,
    this.supportsIsolated = true,
  });

  final String binary;
  final String? version;
  final DateTime? installedAt;

  /// Whether `hermes serve` accepts `--isolated` (probed after install).
  final bool supportsIsolated;

  Map<String, Object?> toJson() => {
    'binary': binary,
    'version': version,
    'installedAt': installedAt?.toUtc().toIso8601String(),
    'supportsIsolated': supportsIsolated,
  };

  static HermesInstallRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final binary = raw['binary'];
    if (binary is! String || binary.isEmpty) return null;
    final at = raw['installedAt'];
    return HermesInstallRecord(
      binary: binary,
      version: raw['version'] as String?,
      installedAt: at is String ? DateTime.tryParse(at) : null,
      supportsIsolated: raw['supportsIsolated'] != false,
    );
  }
}

class HermesInstallResult {
  const HermesInstallResult({
    required this.ok,
    this.cancelled = false,
    this.exitCode,
    this.record,
    this.errorMessage,
    this.tail = const [],
  });

  final bool ok;
  final bool cancelled;
  final int? exitCode;
  final HermesInstallRecord? record;
  final String? errorMessage;

  /// Last installer lines, for the failure card.
  final List<String> tail;
}

typedef HermesInstallerDownload = Future<void> Function(Uri url, File target);

class HermesInstaller {
  HermesInstaller({
    required this.paths,
    HermesProcessStarter? startProcess,
    HermesProcessRunner? runProcess,
    this._download,
    http.Client? httpClient,
    this._parentEnvironment,
  }) : _start = startProcess ?? defaultHermesProcessStarter,
       _run = runProcess ?? defaultHermesProcessRunner,
       _http = httpClient;

  final DesktopHermesPaths paths;
  final HermesProcessStarter _start;
  final HermesProcessRunner _run;
  final HermesInstallerDownload? _download;
  final http.Client? _http;
  final Map<String, String>? _parentEnvironment;

  Process? _process;
  bool _cancelled = false;

  bool get running => _process != null;

  /// Environment for installer/runtime children: the parent's, with the
  /// private HERMES_HOME (and plain output) forced on top and any stray
  /// session token stripped.
  Map<String, String> childEnvironment() {
    final env = <String, String>{
      ...(_parentEnvironment ?? Platform.environment),
    };
    env.remove('HERMES_DASHBOARD_SESSION_TOKEN');
    env.addAll(paths.baseEnvironment());
    return env;
  }

  /// Loads the record, or null when nothing usable is installed.
  Future<HermesInstallRecord?> readRecord() async {
    try {
      final file = File(paths.recordFile);
      if (!await file.exists()) return null;
      final record = HermesInstallRecord.fromJson(
        jsonDecode(await file.readAsString()),
      );
      if (record == null || !await File(record.binary).exists()) return null;
      return record;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeRecord(HermesInstallRecord record) async {
    final file = File(paths.recordFile);
    await file.parent.create(recursive: true);
    final staging = File('${file.path}.tmp');
    await staging.writeAsString(jsonEncode(record.toJson()), flush: true);
    await staging.rename(file.path);
  }

  /// First existing `hermes` command under the install dir, or null.
  Future<String?> findBinary() async {
    for (final candidate in paths.binaryCandidates) {
      if (await File(candidate).exists()) return candidate;
    }
    return null;
  }

  /// `hermes --version` against the private HERMES_HOME.
  Future<String?> probeVersion(String binary) async {
    try {
      final cmd = paths.binaryCommand(binary, const ['--version']);
      final res = await _run(
        cmd.executable,
        cmd.arguments,
        environment: childEnvironment(),
      ).timeout(const Duration(seconds: 60));
      if (res.exitCode != 0) return null;
      return parseHermesVersion('${res.stdout}\n${res.stderr}');
    } catch (_) {
      return null;
    }
  }

  /// Whether `hermes serve --help` lists `--isolated`.
  Future<bool> probeSupportsIsolated(String binary) async {
    try {
      final cmd = paths.binaryCommand(binary, const ['serve', '--help']);
      final res = await _run(
        cmd.executable,
        cmd.arguments,
        environment: childEnvironment(),
      ).timeout(const Duration(seconds: 60));
      return '${res.stdout}'.contains('--isolated');
    } catch (_) {
      return false;
    }
  }

  /// Writes the seed config only when the private home has none yet.
  Future<void> seedHome() async {
    await Directory(paths.homeDir).create(recursive: true);
    final config = File(paths.homeConfigFile);
    if (!await config.exists()) {
      await config.writeAsString(hermesSeedConfigYaml, flush: true);
    }
  }

  Future<void> _fetchScript(File target) async {
    final url = Uri.parse(paths.installerUrl);
    final download = _download;
    if (download != null) {
      await download(url, target);
      return;
    }
    final client = _http ?? http.Client();
    try {
      final res = await client.get(url).timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) {
        throw HttpException('installer download failed (${res.statusCode})');
      }
      await target.writeAsBytes(res.bodyBytes, flush: true);
    } finally {
      if (_http == null) client.close();
    }
  }

  /// Downloads and runs the official installer, streaming each output line to
  /// [onLine]. Install and update are the same run: the installer repairs or
  /// upgrades an existing checkout in place.
  Future<HermesInstallResult> install({
    required void Function(String line) onLine,
  }) async {
    if (_process != null) {
      return const HermesInstallResult(
        ok: false,
        errorMessage: 'An install is already running.',
      );
    }
    _cancelled = false;
    final lines = <String>[];
    void emit(String line) {
      lines.add(line);
      if (lines.length > 400) lines.removeRange(0, lines.length - 400);
      onLine(line);
    }

    Directory? temp;
    IOSink? logSink;
    try {
      await Directory(paths.root).create(recursive: true);
      await seedHome();
      final logFile = File(paths.installLogFile);
      await logFile.parent.create(recursive: true);
      logSink = logFile.openWrite();
      void log(String line) {
        emit(line);
        logSink?.writeln(line);
      }

      temp = await Directory.systemTemp.createTemp('ares-hermes-install-');
      final script = File(
        '${temp.path}${Platform.pathSeparator}${paths.installerFileName}',
      );
      log('Downloading ${paths.installerUrl}');
      await _fetchScript(script);
      if (_cancelled) {
        return HermesInstallResult(
          ok: false,
          cancelled: true,
          tail: _tailOf(lines),
        );
      }
      final command = paths.installCommand(script.path);
      log('Running the official Hermes installer');
      final exitCode = await _runLogged(command, log);
      if (_cancelled) {
        return HermesInstallResult(
          ok: false,
          cancelled: true,
          exitCode: exitCode,
          tail: _tailOf(lines),
        );
      }
      if (exitCode != 0) {
        return HermesInstallResult(
          ok: false,
          exitCode: exitCode,
          errorMessage: describeInstallFailure(exitCode, lines),
          tail: _tailOf(lines),
        );
      }
      if (paths.os == HermesHostOs.windows) {
        await _removeWindowsUserPathEntry(log);
      }
      final binary = await findBinary();
      if (binary == null) {
        return HermesInstallResult(
          ok: false,
          exitCode: exitCode,
          errorMessage:
              'The installer finished but the hermes command was not found.',
          tail: _tailOf(lines),
        );
      }
      final version = await probeVersion(binary);
      final isolated = await probeSupportsIsolated(binary);
      final record = HermesInstallRecord(
        binary: binary,
        version: version,
        installedAt: DateTime.now(),
        supportsIsolated: isolated,
      );
      await writeRecord(record);
      log('Hermes ${version ?? ''} installed');
      return HermesInstallResult(ok: true, exitCode: 0, record: record);
    } catch (e) {
      return HermesInstallResult(
        ok: false,
        cancelled: _cancelled,
        errorMessage: '$e',
        tail: _tailOf(lines),
      );
    } finally {
      _process = null;
      await logSink?.flush().catchError((_) {});
      await logSink?.close().catchError((_) {});
      if (temp != null) {
        await temp.delete(recursive: true).catchError((_) => temp!);
      }
    }
  }

  /// Runs [command] in the install root, streaming every output line to
  /// [log]; returns its exit code.
  Future<int> _runLogged(
    HermesCommand command,
    void Function(String) log,
  ) async {
    final process = await _start(
      command.executable,
      command.arguments,
      environment: childEnvironment(),
      workingDirectory: paths.root,
    );
    _process = process;
    // A cancel that arrived while the process was starting found no process
    // to stop; stop this one now instead of letting it run to completion.
    if (_cancelled) unawaited(cancel());
    final done = <Future<void>>[];
    for (final stream in [process.stdout, process.stderr]) {
      done.add(
        stream
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())
            .forEach(log)
            .catchError((_) {}),
      );
    }
    final exitCode = await process.exitCode;
    await Future.wait(
      done,
    ).timeout(const Duration(seconds: 5), onTimeout: () => const []);
    _process = null;
    return exitCode;
  }

  /// Updates the existing install with its own `hermes update`
  /// ([DesktopHermesPaths.updateArguments]). The running server keeps
  /// serving the old code until Ares restarts it; a failed run leaves the
  /// install as it was, and the caller falls back to [install].
  Future<HermesInstallResult> update({
    required String binary,
    required void Function(String line) onLine,
  }) async {
    if (_process != null) {
      return const HermesInstallResult(
        ok: false,
        errorMessage: 'An install is already running.',
      );
    }
    _cancelled = false;
    final lines = <String>[];
    IOSink? logSink;
    try {
      final logFile = File(paths.installLogFile);
      await logFile.parent.create(recursive: true);
      logSink = logFile.openWrite();
      void log(String line) {
        lines.add(line);
        if (lines.length > 400) lines.removeRange(0, lines.length - 400);
        onLine(line);
        logSink?.writeln(line);
      }

      log('Updating Hermes in place (hermes update)');
      final exitCode = await _runLogged(
        paths.binaryCommand(binary, paths.updateArguments),
        log,
      );
      if (_cancelled) {
        return HermesInstallResult(
          ok: false,
          cancelled: true,
          exitCode: exitCode,
          tail: _tailOf(lines),
        );
      }
      if (exitCode != 0) {
        return HermesInstallResult(
          ok: false,
          exitCode: exitCode,
          errorMessage: 'hermes update failed (exit code $exitCode).',
          tail: _tailOf(lines),
        );
      }
      final found = await findBinary() ?? binary;
      final version = await probeVersion(found);
      final isolated = await probeSupportsIsolated(found);
      final record = HermesInstallRecord(
        binary: found,
        version: version,
        installedAt: DateTime.now(),
        supportsIsolated: isolated,
      );
      await writeRecord(record);
      log('Hermes ${version ?? ''} ready');
      return HermesInstallResult(ok: true, exitCode: 0, record: record);
    } catch (e) {
      return HermesInstallResult(
        ok: false,
        cancelled: _cancelled,
        errorMessage: '$e',
        tail: _tailOf(lines),
      );
    } finally {
      _process = null;
      await logSink?.flush().catchError((_) {});
      await logSink?.close().catchError((_) {});
    }
  }

  /// The Windows installer adds `<HermesHome>\bin` to the User PATH. That
  /// directory belongs to Ares's private install and must not shadow a user's
  /// own `hermes`, so remove exactly that entry again. The directory is
  /// passed through the environment, never interpolated into the script.
  ///
  /// Reads and writes `HKCU\Environment\Path` raw, keeping its registry kind
  /// (REG_EXPAND_SZ by default) and unexpanded `%VAR%` entries:
  /// `[Environment]::SetEnvironmentVariable` would rewrite it as an expanded
  /// REG_SZ. Only exactly the Ares-owned entry is dropped; empty entries and
  /// a trailing separator are left as they were.
  Future<void> _removeWindowsUserPathEntry(void Function(String) log) async {
    const script =
        r"$d = $env:ARES_HERMES_BIN.TrimEnd('\'); "
        r"$k = Get-Item -LiteralPath 'HKCU:\Environment'; "
        r"if ($k.GetValueNames() -contains 'Path') { "
        r"$p = $k.GetValue('Path', $null, 'DoNotExpandEnvironmentNames'); "
        r"$kind = $k.GetValueKind('Path'); "
        r"$parts = @($p -split ';'); "
        r"$keep = @($parts | Where-Object { -not ($_ -and ($_.TrimEnd('\') -ieq $d)) }); "
        r"if ($keep.Count -ne $parts.Count) { "
        r"Set-ItemProperty -LiteralPath 'HKCU:\Environment' -Name 'Path' -Value ($keep -join ';') -Type $kind } }";
    try {
      await _run(
        'powershell.exe',
        const [
          '-NoProfile',
          '-NonInteractive',
          '-WindowStyle',
          'Hidden',
          '-Command',
          script,
        ],
        environment: {
          ...childEnvironment(),
          'ARES_HERMES_BIN': paths.join(paths.homeDir, 'bin'),
        },
      );
    } catch (e) {
      log('Could not tidy the user PATH: $e');
    }
  }

  /// The message for a failed installer run. Names the one fix the user can
  /// make themselves when the output shows it: on a minimal Linux system the
  /// Node.js that Hermes downloads needs the distro's libatomic package, and
  /// that line scrolls out of the visible tail.
  static String describeInstallFailure(int exitCode, List<String> lines) {
    final base = 'The Hermes installer failed (exit code $exitCode).';
    if (lines.any((line) => line.contains('libatomic.so.1'))) {
      return '$base Hermes needs the libatomic system library. Install it '
          '(Debian/Ubuntu: sudo apt install libatomic1; Fedora: sudo dnf '
          'install libatomic), then try again.';
    }
    // Windows refuses folder links made by an ordinary user to a process
    // carrying RedirectionGuard, which Ares inherits when a setup program
    // starts it. A copy started normally does not have it.
    if (lines.any(
      (line) =>
          line.contains('os error 448') ||
          line.contains('untrusted mount point'),
    )) {
      return '$base Windows blocked a folder link the installer needs. This '
          'happens when Ares was opened by its setup program: close Ares, '
          'open it again from the Start menu, then try again.';
    }
    return base;
  }

  static List<String> _tailOf(List<String> lines) =>
      lines.length > 20 ? lines.sublist(lines.length - 20) : List.of(lines);

  /// Stops a running installer (terminate, then kill the tree).
  Future<void> cancel() async {
    _cancelled = true;
    final process = _process;
    if (process == null) return;
    if (paths.os == HermesHostOs.windows) {
      try {
        await _run('taskkill', ['/PID', '${process.pid}', '/T', '/F']);
      } catch (_) {}
      return;
    }
    await terminatePosixTree(process, _run);
  }
}
