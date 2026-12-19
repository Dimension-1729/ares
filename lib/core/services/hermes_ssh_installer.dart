// Installs Hermes Agent on a Mac or Linux computer over SSH during first-run
// setup, the way the quota booster and Server maintenance reach a host: the
// runner compiled into this app is checked against its pinned SHA-256, the
// connection pins the host key, and only a fixed operation name and a v4
// action UUID travel on the command line. The runner travels on stdin and one
// JSON receipt comes back.
//
// Steps, each its own SSH exec on one connection:
//   inspect  -> is Hermes already there?
//   install  -> the official installer (https://hermesagent.com/install.sh),
//               unattended, with the background service
//   password -> `hermes webapp password --username ares --password-stdin`;
//               the password Ares generated travels on stdin, never argv
//   expose   -> `hermes webapp --host 0.0.0.0` so this phone can reach it,
//               then waits for /api/status on the computer itself. A Hermes
//               with no webapp (legacy, unauthenticated dashboard only) is
//               refused with `webapp_unavailable` rather than exposed.
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import 'managed_server_installer.dart';

/// The sign-in name the installer gives the new Hermes. Shown to the user.
const hermesSshInstallUsername = 'ares';

enum HermesInstallOperation { inspect, install, expose }

enum HermesInstallState { done, refused, failed }

class HermesInstallReceipt {
  const HermesInstallReceipt({
    required this.operation,
    required this.state,
    required this.reason,
    required this.port,
    required this.version,
  });

  final HermesInstallOperation operation;
  final HermesInstallState state;

  /// A short snake_case code from the runner, never free text from the host.
  final String? reason;

  /// The port the computer serves Hermes on (expose), else null.
  final int? port;

  /// `hermes --version`'s first line, filtered to safe characters.
  final String? version;

  bool get ok => state == HermesInstallState.done;

  /// Strict: the receipt must answer exactly this action and operation.
  static HermesInstallReceipt parse(
    String text,
    String action,
    HermesInstallOperation operation,
  ) {
    // The runner prints exactly one JSON line last; anything a login shell
    // printed before it (a motd, a profile echo) is ignored.
    final line = const LineSplitter()
        .convert(text)
        .lastWhere((l) => l.trim().startsWith('{'), orElse: () => '');
    final Object? value;
    try {
      value = jsonDecode(line);
    } on FormatException {
      throw const FormatException('receipt_unreadable');
    }
    if (value is! Map ||
        value['schema'] != 1 ||
        value['action'] != action ||
        value['operation'] != operation.name) {
      throw const FormatException('receipt_mismatch');
    }
    final state = switch (value['state']) {
      'done' => HermesInstallState.done,
      'refused' => HermesInstallState.refused,
      'failed' => HermesInstallState.failed,
      _ => throw const FormatException('receipt_mismatch'),
    };
    final reason = value['reason'];
    final port = value['port'];
    final version = value['version'];
    return HermesInstallReceipt(
      operation: operation,
      state: state,
      reason: reason is String && RegExp(r'^[a-z_]{1,48}$').hasMatch(reason)
          ? reason
          : null,
      port: port is int && port > 0 && port < 65536 ? port : null,
      version:
          version is String &&
              version.isNotEmpty &&
              RegExp(r'^[A-Za-z0-9 ._-]{1,40}$').hasMatch(version)
          ? version
          : null,
    );
  }
}

/// A sign-in password for the new Hermes: 24 characters from a CSPRNG,
/// letters and digits only so no shell or YAML quoting can bite.
String generateHermesInstallPassword([Random? random]) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  final r = random ?? Random.secure();
  return List.generate(24, (_) => alphabet[r.nextInt(alphabet.length)]).join();
}

abstract interface class HermesInstallChannel {
  /// Runs the pinned runner for [operation]; returns its stdout.
  Future<String> run(
    HermesInstallOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  );

  /// Sets the Webapp sign-in. Returns the command's exit code.
  Future<int?> setPassword(String password, void Function() check);
  void close();
}

typedef HermesInstallConnect =
    Future<HermesInstallChannel> Function(
      ManagedServerHost host,
      String password,
      void Function() check,
    );

final _actionPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const _path =
    r'PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"';

/// The fixed password command. The password itself arrives on stdin.
const hermesInstallPasswordCommand =
    '$_path; export PATH; '
    'hermes webapp password --username $hermesSshInstallUsername '
    '--password-stdin';

/// The pinned dartssh2 connection, with the installer's own fixed commands.
class HermesInstallSsh implements HermesInstallChannel {
  HermesInstallSsh._(this._connection);
  final ManagedServerSsh _connection;

  static Future<HermesInstallChannel> connect(
    ManagedServerHost host,
    String password,
    void Function() check,
  ) async => HermesInstallSsh._(
    await ManagedServerSsh.connect(host, password, check) as ManagedServerSsh,
  );

  Future<List<int>> _collect(Stream<List<int>> stdout, Duration limit) => stdout
      .fold<List<int>>(<int>[], (bytes, next) {
        if (bytes.length + next.length > 65536) {
          throw const FormatException('oversized_receipt');
        }
        return bytes..addAll(next);
      })
      .timeout(limit);

  @override
  Future<String> run(
    HermesInstallOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    if (!_actionPattern.hasMatch(action)) {
      throw const FormatException('invalid_action');
    }
    check();
    final session = await _connection.client.execute(
      '/bin/sh -s ${operation.name} $action',
    );
    try {
      check();
      final output = _collect(
        session.stdout,
        operation == HermesInstallOperation.install
            ? const Duration(minutes: 30)
            : const Duration(minutes: 3),
      );
      unawaited(session.stderr.drain<void>());
      session.write(Uint8List.fromList(runner));
      session.stdin.close();
      final bytes = await output;
      check();
      return utf8.decode(bytes, allowMalformed: true).trim();
    } finally {
      session.close();
    }
  }

  @override
  Future<int?> setPassword(String password, void Function() check) async {
    check();
    final session = await _connection.client.execute(
      "/bin/sh -c '$hermesInstallPasswordCommand'",
    );
    try {
      check();
      unawaited(session.stdout.drain<void>());
      unawaited(session.stderr.drain<void>());
      session.write(Uint8List.fromList(utf8.encode(password)));
      session.stdin.close();
      await session.done.timeout(const Duration(minutes: 2));
      check();
      return session.exitCode;
    } finally {
      session.close();
    }
  }

  @override
  void close() => _connection.close();
}

/// Progress the UI can show while the installer works.
enum HermesInstallStep { connecting, checking, installing, signIn, opening }

class HermesInstallResult {
  const HermesInstallResult({
    required this.port,
    required this.username,
    required this.password,
    required this.version,
    required this.alreadyInstalled,
  });
  final int port;
  final String? username;
  final String? password;
  final String? version;
  final bool alreadyInstalled;
}

class HermesInstallException implements Exception {
  const HermesInstallException(this.reason);

  /// A snake_case code the UI maps to a message.
  final String reason;
  @override
  String toString() => 'HermesInstallException($reason)';
}

/// One run at a time; nothing is retried automatically.
class HermesSshInstaller {
  HermesSshInstaller({
    required this.isCurrent,
    HermesInstallConnect? connect,
    String? runner,
    String? digest,
    String Function()? newPassword,
  }) : _connect = connect ?? HermesInstallSsh.connect,
       _runner = runner ?? hermesInstallRunner,
       _digest = digest ?? hermesInstallRunnerSha256,
       _newPassword = newPassword ?? generateHermesInstallPassword;

  final bool Function() isCurrent;
  final HermesInstallConnect _connect;
  final String _runner;
  final String _digest;
  final String Function() _newPassword;
  bool _running = false;
  bool _closed = false;
  HermesInstallChannel? _channel;

  void _check() {
    if (_closed || !isCurrent()) throw StateError('stale_admission');
  }

  Future<HermesInstallReceipt> _step(
    HermesInstallChannel channel,
    HermesInstallOperation operation,
    List<int> bytes,
  ) async {
    final action = const Uuid().v4();
    final text = await channel.run(operation, action, bytes, _check);
    _check();
    final receipt = HermesInstallReceipt.parse(text, action, operation);
    if (!receipt.ok) {
      throw HermesInstallException(receipt.reason ?? 'unknown');
    }
    return receipt;
  }

  /// Installs Hermes where it is missing, sets a fresh sign-in and opens it
  /// to the network. An existing Hermes is left exactly as it is: the result
  /// only names the port it already serves on. [onStep] reports progress.
  Future<HermesInstallResult> run(
    ManagedServerHost host,
    String sshPassword, {
    void Function(HermesInstallStep step)? onStep,
  }) async {
    if (_running) throw StateError('busy');
    _running = true;
    try {
      _check();
      host.validate();
      final bytes = utf8.encode(_runner);
      if (sha256.convert(bytes).toString() != _digest) {
        throw const FormatException('digest_mismatch');
      }
      onStep?.call(HermesInstallStep.connecting);
      final channel = await _connect(host, sshPassword, _check);
      _channel = channel;
      try {
        onStep?.call(HermesInstallStep.checking);
        final inspected = await _step(
          channel,
          HermesInstallOperation.inspect,
          bytes,
        );
        // An existing Hermes is never changed: no new sign-in, no restart.
        // Ares connects to whichever port it already answers on; if it is
        // not reachable from the network, the user decides what to change.
        if (inspected.reason == 'present') {
          final port = inspected.port;
          if (port == null) {
            throw const HermesInstallException('existing_not_reachable');
          }
          return HermesInstallResult(
            port: port,
            username: null,
            password: null,
            version: inspected.version,
            alreadyInstalled: true,
          );
        }
        var version = inspected.version;
        onStep?.call(HermesInstallStep.installing);
        version =
            (await _step(
              channel,
              HermesInstallOperation.install,
              bytes,
            )).version ??
            version;
        onStep?.call(HermesInstallStep.signIn);
        final password = _newPassword();
        final code = await channel.setPassword(password, _check);
        _check();
        // An older Hermes without `webapp password` keeps its own sign-in:
        // the user signs in with whatever that computer already uses.
        final passwordSet = code == 0;
        onStep?.call(HermesInstallStep.opening);
        final exposed = await _step(
          channel,
          HermesInstallOperation.expose,
          bytes,
        );
        return HermesInstallResult(
          port: exposed.port ?? 9120,
          username: passwordSet ? hermesSshInstallUsername : null,
          password: passwordSet ? password : null,
          version: exposed.version ?? version,
          alreadyInstalled: false,
        );
      } finally {
        channel.close();
        _channel = null;
      }
    } finally {
      _running = false;
    }
  }

  void close() {
    _closed = true;
    _channel?.close();
    _channel = null;
  }
}

/// SHA-256 of [hermesInstallRunner]'s UTF-8 bytes. Pinned by
/// test/hermes_ssh_installer_test.dart; update both together.
const hermesInstallRunnerSha256 =
    'ba9012e66c17568aff60b949d83aaa63b5a32b9a2b0945a557aa3a92b71d181b';

/// POSIX sh, run as `/bin/sh -s <operation> <action>`. Prints one JSON line.
const hermesInstallRunner = r'''
op="$1"; action="$2"
PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
export PATH
umask 077
log_dir="$HOME/.hermes/logs"
if mkdir -p "$log_dir" 2>/dev/null; then
  log="$log_dir/ares-install.log"
  touch "$log" 2>/dev/null || log=$(mktemp "${TMPDIR:-/tmp}/ares-install.XXXXXX")
else
  log=$(mktemp "${TMPDIR:-/tmp}/ares-install.XXXXXX")
fi
version=""
receipt() {
  printf '{"schema":1,"action":"%s","operation":"%s","state":"%s","reason":"%s","port":%s,"version":"%s"}\n' \
    "$action" "$op" "$1" "$2" "${3:-0}" "$version"
  exit 0
}
case "$action" in
  ""|*[!0-9a-f-]*) action=""; receipt failed bad_action ;;
esac
case "$op" in
  inspect|install|expose) ;;
  *) op=""; receipt failed bad_operation ;;
esac
case "$(uname -s)" in
  Linux|Darwin) ;;
  *) receipt refused unsupported_os ;;
esac
find_hermes() {
  if command -v hermes >/dev/null 2>&1; then command -v hermes
  elif [ -x "$HOME/.local/bin/hermes" ]; then echo "$HOME/.local/bin/hermes"
  fi
}
read_version() {
  version=$("$1" --version 2>/dev/null | head -n 1 | LC_ALL=C tr -cd 'A-Za-z0-9 ._-' | cut -c 1-40)
}
# Hermes answers on this port on the computer itself.
up() {
  command -v curl >/dev/null 2>&1 || return 1
  curl -fsS -m 3 "http://127.0.0.1:$1/api/status" >/dev/null 2>&1
}
# Something listens on this port beyond loopback (when the OS can tell).
wide() {
  if command -v ss >/dev/null 2>&1; then
    ss -ltn 2>/dev/null | awk 'NR > 1 {print $4}' | grep -E ":$1\$" \
      | grep -vE '^(127\.|\[::1\]|::1)' | grep -q .
  elif command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null | awk 'NR > 1 {print $9}' \
      | grep -vE '^(127\.|\[::1\]|localhost)' | grep -q .
  else
    return 0
  fi
}
h=$(find_hermes)
case "$op" in
  inspect)
    if [ -n "$h" ]; then
      read_version "$h"
      for port in 9120 9119; do
        if up "$port" && wide "$port"; then receipt done present "$port"; fi
      done
      receipt done present 0
    fi
    receipt done absent
    ;;
  install)
    if [ -n "$h" ]; then read_version "$h"; receipt refused present; fi
    command -v curl >/dev/null 2>&1 || receipt failed no_curl
    command -v bash >/dev/null 2>&1 || receipt failed no_bash
    # macOS ships a /usr/bin/git stub until the Command Line Tools are
    # installed; running it (not just finding it) tells the two apart.
    git --version >/dev/null 2>&1 || receipt failed no_git
    script=$(mktemp "${TMPDIR:-/tmp}/hermes-install.XXXXXX") || receipt failed no_temp
    trap 'rm -f "$script"' EXIT HUP INT TERM
    start=$(wc -l < "$log" | tr -d ' ')
    echo "== $(date) Ares: downloading install.sh" >>"$log"
    curl -fsSL --connect-timeout 15 -m 300 https://hermesagent.com/install.sh -o "$script" >>"$log" 2>&1 \
      || receipt failed download_failed
    echo "== $(date) Ares: running install.sh" >>"$log"
    if ! bash "$script" --non-interactive --install-gateway-service --skip-browser </dev/null >>"$log" 2>&1; then
      # The installer names a missing system package (e.g. libatomic1) when
      # a bundled tool cannot load; report that, from this run's fatal lines.
      if tail -n "+$((start + 1))" "$log" | grep "✗" | grep -q "error while loading shared libraries"; then
        receipt failed missing_system_library
      fi
      receipt failed install_failed
    fi
    h=$(find_hermes)
    [ -n "$h" ] || receipt failed not_found_after_install
    read_version "$h"
    receipt done installed
    ;;
  expose)
    [ -n "$h" ] || receipt failed not_installed
    command -v curl >/dev/null 2>&1 || receipt failed no_curl
    read_version "$h"
    if "$h" webapp --help >/dev/null 2>&1; then
      port=9120
      echo "== $(date) Ares: hermes webapp --host 0.0.0.0" >>"$log"
      "$h" webapp --host 0.0.0.0 --no-open </dev/null >>"$log" 2>&1 || receipt failed webapp_failed
      "$h" gateway restart --detach </dev/null >>"$log" 2>&1 \
        || echo "== Ares: gateway restart did not confirm" >>"$log"
    else
      # A Hermes without the webapp only has the legacy dashboard, which has
      # no sign-in; opening it on 0.0.0.0 would hand the computer to anyone
      # on the network. Refuse and let the owner update Hermes instead.
      echo "== $(date) Ares: no hermes webapp; refusing to expose the legacy dashboard" >>"$log"
      receipt refused webapp_unavailable
    fi
    tries=0
    while [ "$tries" -lt 60 ]; do
      if up "$port" && wide "$port"; then receipt done listening "$port"; fi
      tries=$((tries + 1)); sleep 2
    done
    receipt failed not_listening "$port"
    ;;
esac
''';
