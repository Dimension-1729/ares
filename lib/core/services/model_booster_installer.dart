// Installs and controls the gateway host's quota booster plugin over SSH, the
// same way Server maintenance updates the group-chat Core: the runner compiled
// into the app is checked against its pinned SHA-256, the connection pins the
// host key, and only a fixed operation name and a v4 action UUID travel on the
// command line. The runner itself travels on stdin; one JSON receipt returns.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import 'managed_server_installer.dart';
import 'model_booster_runner.dart';

enum BoosterOperation { inspect, install, observe, activate, uninstall }

/// The host's booster as the runner reported it. Unknown values stay null.
class BoosterHostStatus {
  const BoosterHostStatus({
    required this.hermesFound,
    required this.installed,
    required this.installedVersion,
    required this.current,
    required this.managed,
    required this.enabled,
    required this.scheduler,
    required this.mode,
    required this.paused,
    required this.rules,
    required this.mainModel,
    required this.boosting,
    required this.lastDecision,
    required this.lastError,
  });

  final bool hermesFound;
  final bool installed;
  final String? installedVersion;

  /// The installed copy is exactly the one this app carries.
  final bool current;

  /// Installed by Ares (false: a copy someone put there by hand).
  final bool? managed;
  final bool? enabled;

  /// loaded, stopped, missing or unsupported.
  final String scheduler;

  /// observe or active; null when there are no settings yet.
  final String? mode;
  final bool paused;
  final int rules;
  final String? mainModel;
  final String? boosting;
  final String? lastDecision;
  final bool lastError;

  static String? _s(Object? v, [int max = 200]) =>
      v is String && v.isNotEmpty && v.length <= max ? v : null;

  static BoosterHostStatus? parse(Object? json) {
    if (json is! Map) return null;
    final installed = json['installed'] == true;
    final rules = json['rules'];
    return BoosterHostStatus(
      hermesFound: json['hermes_found'] == true,
      installed: installed,
      installedVersion: _s(json['installed_version'], 32),
      current:
          installed && json['installed_sha256'] == modelBoosterBundleSha256,
      managed: json['managed'] is bool ? json['managed'] as bool : null,
      enabled: json['enabled'] is bool ? json['enabled'] as bool : null,
      scheduler: switch (json['scheduler']) {
        final String s
            when const {
              'loaded',
              'stopped',
              'missing',
              'unsupported',
            }.contains(s) =>
          s,
        _ => 'missing',
      },
      mode: switch (json['mode']) {
        'observe' => 'observe',
        'active' => 'active',
        _ => null,
      },
      paused: json['paused'] == true,
      rules: rules is int && rules >= 0 ? rules : 0,
      mainModel: _s(json['main_model']),
      boosting: _s(json['boosting']),
      lastDecision: _s(json['last_decision'], 32),
      lastError: json['last_error'] == true,
    );
  }
}

enum BoosterReceiptState { inspected, done, refused, failed }

class BoosterReceipt {
  const BoosterReceipt({
    required this.state,
    required this.reason,
    required this.status,
    this.scheduled,
  });

  final BoosterReceiptState state;

  /// A short snake_case code from the runner (never free text from the host).
  final String? reason;
  final BoosterHostStatus? status;
  final String? scheduled;

  /// Strict: the receipt must answer exactly this action and operation, from
  /// exactly the runner this app carries.
  static BoosterReceipt parse(
    String text,
    String action,
    BoosterOperation operation,
  ) {
    final Object? value;
    try {
      value = jsonDecode(text);
    } on FormatException {
      throw const FormatException('receipt_unreadable');
    }
    if (value is! Map ||
        value['schema'] != 1 ||
        value['action'] != action ||
        value['operation'] != operation.name ||
        value['bundle_sha256'] != modelBoosterBundleSha256 ||
        value['version'] != modelBoosterPluginVersion) {
      throw const FormatException('receipt_mismatch');
    }
    final state = switch (value['state']) {
      'inspected' when operation == BoosterOperation.inspect =>
        BoosterReceiptState.inspected,
      'done' when operation != BoosterOperation.inspect =>
        BoosterReceiptState.done,
      'refused' => BoosterReceiptState.refused,
      'failed' => BoosterReceiptState.failed,
      _ => throw const FormatException('receipt_mismatch'),
    };
    final reason = value['reason'];
    final scheduled = value['scheduled'];
    return BoosterReceipt(
      state: state,
      reason: reason is String && RegExp(r'^[a-z_]{1,48}$').hasMatch(reason)
          ? reason
          : null,
      status: BoosterHostStatus.parse(value['status']),
      scheduled: scheduled is String ? scheduled : null,
    );
  }
}

abstract interface class BoosterChannel {
  Future<String> execute(
    BoosterOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  );
  void close();
}

typedef BoosterConnect =
    Future<BoosterChannel> Function(
      ManagedServerHost host,
      String password,
      void Function() check,
    );

final _actionPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// The pinned dartssh2 connection Server maintenance uses, with the booster's
/// own fixed command.
class BoosterSsh implements BoosterChannel {
  BoosterSsh._(this._connection);
  final ManagedServerSsh _connection;

  static Future<BoosterChannel> connect(
    ManagedServerHost host,
    String password,
    void Function() check,
  ) async => BoosterSsh._(
    await ManagedServerSsh.connect(host, password, check) as ManagedServerSsh,
  );

  @override
  Future<String> execute(
    BoosterOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    if (!_actionPattern.hasMatch(action)) {
      throw const FormatException('invalid_action');
    }
    check();
    final session = await _connection.client.execute(
      'PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin '
      'python3 - ${operation.name} $action',
    );
    try {
      check();
      final output = session.stdout.fold<List<int>>(<int>[], (bytes, next) {
        if (bytes.length + next.length > 65536) {
          throw const FormatException('oversized_receipt');
        }
        return bytes..addAll(next);
      });
      unawaited(session.stderr.drain<void>());
      session.write(Uint8List.fromList(runner));
      session.stdin.close();
      final bytes = await output.timeout(const Duration(minutes: 5));
      check();
      return utf8.decode(bytes).trim();
    } finally {
      session.close();
    }
  }

  @override
  void close() => _connection.close();
}

/// One operation at a time per installer; nothing is retried automatically.
class ModelBoosterInstaller {
  ModelBoosterInstaller({
    required this.isCurrent,
    BoosterConnect? connect,
    String? runner,
    String? digest,
  }) : _connect = connect ?? BoosterSsh.connect,
       _runner = runner ?? modelBoosterRunnerPython,
       _digest = digest ?? modelBoosterRunnerSha256;

  final bool Function() isCurrent;
  final BoosterConnect _connect;
  final String _runner;
  final String _digest;
  bool _running = false;
  bool _closed = false;
  BoosterChannel? _channel;

  void _check() {
    if (_closed || !isCurrent()) throw StateError('stale_admission');
  }

  Future<BoosterReceipt> run(
    BoosterOperation operation,
    ManagedServerHost host,
    String password,
  ) async {
    if (_running) throw StateError('busy');
    _running = true;
    try {
      _check();
      host.validate();
      final bytes = utf8.encode(_runner);
      if (sha256.convert(bytes).toString() != _digest) {
        throw const FormatException('digest_mismatch');
      }
      final action = const Uuid().v4();
      final channel = await _connect(host, password, _check);
      _channel = channel;
      try {
        final text = await channel.execute(operation, action, bytes, _check);
        _check();
        return BoosterReceipt.parse(text, action, operation);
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
