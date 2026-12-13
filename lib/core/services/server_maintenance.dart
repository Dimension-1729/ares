import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'managed_server_installer.dart';
import 'server_maintenance_release.dart';

enum MaintenanceOperation {
  stage,
  apply,
  activate,
  rollback,
  activateRollback,
  renew,
  receipt,
}

enum MaintenanceState {
  staged,
  appliedAwaitingActivation,
  activatedAwaitingFeature,
  ready,
  rolledBackStopped,
  rolledBackRunning,
  terminalVerified,
  newActionReady,
  refused,
  unknown,
}

class MaintenanceReceipt {
  const MaintenanceReceipt(
    this.action,
    this.state, {
    this.reason,
    this.pid,
    this.revision,
  });
  final String action;
  final MaintenanceState state;
  final String? reason;
  final int? pid;
  final String? revision;

  static MaintenanceReceipt parse(
    String text,
    String action, {
    String expectedSource = maintenanceSource,
    String expectedPayload = maintenancePayloadSha256,
    String expectedBase = maintenanceBase,
  }) {
    final data = jsonDecode(text) as Map<String, dynamic>;
    if (data['schema'] != 1 ||
        data['action'] != action ||
        data['source'] != expectedSource ||
        data['payload'] != expectedPayload) {
      throw const FormatException('receipt_mismatch');
    }
    final state = switch (data['state']) {
      'staged' => MaintenanceState.staged,
      'applied_awaiting_activation' =>
        MaintenanceState.appliedAwaitingActivation,
      'activated_awaiting_feature' => MaintenanceState.activatedAwaitingFeature,
      'rolled_back_stopped' => MaintenanceState.rolledBackStopped,
      'rolled_back_running' when data['active_source'] == expectedBase =>
        MaintenanceState.rolledBackRunning,
      'terminal_verified'
          when data['revision'] == 'old' || data['revision'] == 'new' =>
        MaintenanceState.terminalVerified,
      'refused' => MaintenanceState.refused,
      _ => MaintenanceState.unknown,
    };
    final reason = data['reason'];
    return MaintenanceReceipt(
      action,
      state,
      revision: data['revision'] is String ? data['revision'] as String : null,
      pid: data['pid'] is int && (data['pid'] as int) > 1
          ? data['pid'] as int
          : null,
      reason: reason is String && RegExp(r'^[a-z_]{1,64}$').hasMatch(reason)
          ? reason
          : null,
    );
  }
}

abstract interface class MaintenanceChannel {
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  );
  void close();
}

typedef MaintenanceConnect =
    Future<MaintenanceChannel> Function(
      ManagedServerHost host,
      String password,
      void Function() check,
    );

/// Reuses the real, pinned dartssh2 connection and credential lifetime. The
/// fresh-install channel's allowlist and side-by-side contract remain unchanged.
class MaintenanceSsh implements MaintenanceChannel {
  MaintenanceSsh._(this.connection);
  final ManagedServerSsh connection;

  static Future<MaintenanceChannel> connect(
    ManagedServerHost host,
    String password,
    void Function() check,
  ) async => MaintenanceSsh._(
    await ManagedServerSsh.connect(host, password, check) as ManagedServerSsh,
  );

  @override
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    ).hasMatch(action)) {
      throw const FormatException('invalid_action');
    }
    check();
    final session = await connection.client.execute(
      'PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin python3 - ${operation.name} $action',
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
      check();
      session.write(Uint8List.fromList(runner));
      session.stdin.close();
      final bytes = await output.timeout(const Duration(minutes: 8));
      check();
      return utf8.decode(bytes).trim();
    } finally {
      session.close();
    }
  }

  @override
  void close() => connection.close();
}

/// Durable, one-action maintenance admission. A disconnected mutating step is
/// never automatically retried. A receipt read is observational, not recovery.
class ServerMaintenanceController {
  ServerMaintenanceController({
    required this.scope,
    required this.isCurrent,
    required this.verifyRuntime,
    required this.gatewayHost,
    MaintenanceConnect? connect,
  }) : _connect = connect ?? MaintenanceSsh.connect,
       _bytes = _asset,
       _digest = maintenanceRunnerSha256;

  @visibleForTesting
  ServerMaintenanceController.testing({
    required String scope,
    required bool Function() isCurrent,
    required Future<bool> Function(int pid, bool requireFeature) verifyRuntime,
    required String gatewayHost,
    required MaintenanceConnect connect,
    required Future<List<int>> Function() bytes,
    required String digest,
  }) : this._(
         scope,
         isCurrent,
         verifyRuntime,
         gatewayHost,
         connect,
         bytes,
         digest,
       );

  ServerMaintenanceController._(
    this.scope,
    this.isCurrent,
    this.verifyRuntime,
    this.gatewayHost,
    this._connect,
    this._bytes,
    this._digest,
  );

  final String scope;
  final bool Function() isCurrent;
  final String gatewayHost;
  final Future<bool> Function(int pid, bool requireFeature) verifyRuntime;
  final MaintenanceConnect _connect;
  final Future<List<int>> Function() _bytes;
  final String _digest;
  MaintenanceChannel? _channel;
  bool _closed = false;
  static final Set<String> _active = {};
  String get _key =>
      'ares_maintenance_v1:${sha256.convert(utf8.encode(scope))}';

  static Future<List<int>> _asset() async => (await rootBundle.load(
    'assets/ares-maintenance.py',
  )).buffer.asUint8List();

  void check() {
    if (_closed || !isCurrent()) throw StateError('stale_admission');
  }

  void close() {
    _closed = true;
    _channel?.close();
  }

  Future<MaintenanceReceipt> run({
    required MaintenanceOperation operation,
    required ManagedServerHost host,
    required String password,
    required bool consent,
  }) async {
    check();
    host.validate();
    if (host.host != gatewayHost) throw StateError('gateway_host_mismatch');
    if (!consent || !_active.add(_key)) throw StateError('not_admitted');
    String? action;
    bool admitted = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      check();
      final saved = prefs.getString(_key);
      final prior = saved == null
          ? null
          : jsonDecode(saved) as Map<String, dynamic>;
      if (prior != null && prior['identity'] != host.identity) {
        throw StateError('target_changed');
      }
      if (operation == MaintenanceOperation.stage) {
        if (prior != null) throw StateError('read_receipt_no_retry');
        action = const Uuid().v4();
      } else {
        if (prior == null) throw StateError('missing_action');
        action = prior['action'] as String;
        if (operation == MaintenanceOperation.renew) {
          if (prior['uncertain'] == true ||
              ![
                MaintenanceState.ready.name,
                MaintenanceState.rolledBackRunning.name,
              ].contains(prior['state'])) {
            throw StateError('not_verified_terminal');
          }
        } else if (operation != MaintenanceOperation.receipt) {
          if (prior['source'] != maintenanceSource ||
              prior['payload'] != maintenancePayloadSha256) {
            throw StateError('different_release_read_receipt_only');
          }
          final expected = switch (operation) {
            MaintenanceOperation.apply => MaintenanceState.staged.name,
            MaintenanceOperation.activate || MaintenanceOperation.rollback =>
              MaintenanceState.appliedAwaitingActivation.name,
            MaintenanceOperation.activateRollback =>
              MaintenanceState.rolledBackStopped.name,
            _ => '',
          };
          if (prior['state'] != expected || prior['uncertain'] == true) {
            throw StateError('read_receipt_no_retry');
          }
        }
      }
      final bytes = await _bytes();
      check();
      if (sha256.convert(bytes).toString() != _digest) {
        throw const FormatException('digest_mismatch');
      }
      final mutating =
          operation != MaintenanceOperation.receipt &&
          operation != MaintenanceOperation.renew;
      final ledger = <String, dynamic>{
        'identity': host.identity,
        'action': action,
        'source': mutating ? maintenanceSource : prior!['source'],
        'payload': mutating ? maintenancePayloadSha256 : prior!['payload'],
        'base': mutating
            ? maintenanceBase
            : (prior!['base'] ?? maintenanceBase),
        'state': mutating ? MaintenanceState.unknown.name : prior!['state'],
        'uncertain': mutating || prior?['uncertain'] == true,
        'operation': mutating ? operation.name : prior!['operation'],
      };
      if (mutating) {
        check();
        if (!await prefs.setString(_key, jsonEncode(ledger))) {
          throw StateError('ledger_failed');
        }
        check();
        await prefs.reload();
        check();
        if (prefs.getString(_key) != jsonEncode(ledger)) {
          throw StateError('ledger_mismatch');
        }
      }
      final channel = await _connect(host, password, check);
      _channel = channel;
      try {
        check();
        admitted = mutating;
        final text = await channel.execute(operation, action, bytes, check);
        check();
        final readingPrior =
            operation == MaintenanceOperation.receipt ||
            operation == MaintenanceOperation.renew;
        var receipt = MaintenanceReceipt.parse(
          text,
          action,
          expectedSource: readingPrior
              ? prior!['source'] as String
              : maintenanceSource,
          expectedPayload: readingPrior
              ? prior!['payload'] as String
              : maintenancePayloadSha256,
          expectedBase: readingPrior
              ? (prior!['base'] as String? ?? maintenanceBase)
              : maintenanceBase,
        );
        if (operation == MaintenanceOperation.renew) {
          final revision =
              prior!['state'] == MaintenanceState.rolledBackRunning.name
              ? 'old'
              : 'new';
          final pid = receipt.pid;
          if (receipt.state != MaintenanceState.terminalVerified ||
              receipt.revision != revision ||
              pid == null ||
              !await verifyRuntime(
                pid,
                revision == 'new' && prior['source'] == maintenanceSource,
              )) {
            throw StateError('terminal_readback_failed');
          }
          check();
          await prefs.reload();
          check();
          if (prefs.getString(_key) != saved) {
            throw StateError('ledger_mismatch');
          }
          if (!await prefs.remove(_key)) throw StateError('ledger_failed');
          check();
          await prefs.reload();
          check();
          if (prefs.containsKey(_key)) throw StateError('ledger_failed');
          return MaintenanceReceipt(action, MaintenanceState.newActionReady);
        }
        if (receipt.state == MaintenanceState.terminalVerified) {
          throw const FormatException('unexpected_terminal_receipt');
        }
        if (receipt.state == MaintenanceState.rolledBackRunning) {
          final pid = receipt.pid;
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('rollback_process_unverified');
          }
          check();
        }
        if (receipt.state == MaintenanceState.staged) {
          final pid = receipt.pid;
          check();
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('gateway_process_mismatch');
          }
          check();
        }
        // A successful reconnect/read never admits an uncertain mutation again.
        // It may prove a completed step and allow its DISTINCT next operation.
        final completed = switch (ledger['operation']) {
          'stage' => receipt.state == MaintenanceState.staged,
          'apply' =>
            receipt.state == MaintenanceState.appliedAwaitingActivation,
          'activate' =>
            receipt.state == MaintenanceState.activatedAwaitingFeature,
          'rollback' => receipt.state == MaintenanceState.rolledBackStopped,
          'activateRollback' =>
            receipt.state == MaintenanceState.rolledBackRunning,
          _ => false,
        };
        if (completed) ledger['uncertain'] = false;
        if (ledger['uncertain'] == true &&
            receipt.state != MaintenanceState.refused) {
          receipt = MaintenanceReceipt(
            action,
            MaintenanceState.unknown,
            reason: 'read_receipt_no_retry',
          );
        }
        if (receipt.state == MaintenanceState.activatedAwaitingFeature) {
          // Authenticated, selected-account gateway readback, not SSH stdout or
          // a plugin listing. Failure remains unverified and never restarts.
          var feature = false;
          try {
            check();
            final pid = receipt.pid;
            feature = pid != null && await verifyRuntime(pid, true);
            check();
          } catch (_) {
            check();
          }
          if (feature) {
            receipt = MaintenanceReceipt(action, MaintenanceState.ready);
          }
        }
        check();
        ledger['state'] = receipt.state.name;
        if (!await prefs.setString(_key, jsonEncode(ledger))) {
          throw StateError('ledger_failed');
        }
        check();
        return receipt;
      } finally {
        channel.close();
        _channel = null;
      }
    } catch (_) {
      if (!admitted || action == null) rethrow;
      return MaintenanceReceipt(action, MaintenanceState.unknown);
    } finally {
      _active.remove(_key);
    }
  }
}
