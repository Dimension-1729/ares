import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'managed_server_installer.dart';
import 'server_maintenance_release.dart';
import 'server_maintenance_payload.dart';

enum MaintenanceOperation {
  inspect,
  stage,
  stageWithVoice,
  apply,
  activate,
  rollback,
  activateRollback,
  restoreVoice,
  reconcileVoice,
  renew,
  receipt,
}

enum MaintenanceState {
  inspected,
  staged,
  voiceStoppedStaging,
  appliedAwaitingActivation,
  activatedAwaitingFeature,
  coreVerifiedAwaitingVoiceRestore,
  ready,
  rolledBackStopped,
  rolledBackRunning,
  cancelledVoiceRestored,
  terminalVerified,
  newActionReady,
  refused,
  unknown,
}

enum MaintenanceVoiceCooperation { notNeeded, available, busy, unsupported }

enum MaintenanceVoiceState {
  none,
  stopping,
  stopped,
  paused,
  restoring,
  restored,
  uncertain,
}

class MaintenanceReceipt {
  const MaintenanceReceipt(
    this.action,
    this.state, {
    this.reason,
    this.pid,
    this.revision,
    this.voiceCooperation,
    this.voiceWasRunning = false,
    this.voiceState = MaintenanceVoiceState.none,
    this.voicePid,
    this.readinessReasons = const <String>[],
    this.hostIdentity,
    this.bindingDigest,
  });
  final String action;
  final MaintenanceState state;
  final String? reason;
  final int? pid;
  final String? revision;
  final MaintenanceVoiceCooperation? voiceCooperation;
  final bool voiceWasRunning;
  final MaintenanceVoiceState voiceState;
  final int? voicePid;
  final List<String> readinessReasons;
  final String? hostIdentity;
  final String? bindingDigest;

  MaintenanceReceipt copyWith({
    MaintenanceState? state,
    String? reason,
    int? pid,
    String? revision,
    MaintenanceVoiceCooperation? voiceCooperation,
    bool? voiceWasRunning,
    MaintenanceVoiceState? voiceState,
    int? voicePid,
    List<String>? readinessReasons,
    String? hostIdentity,
    String? bindingDigest,
  }) => MaintenanceReceipt(
    action,
    state ?? this.state,
    reason: reason ?? this.reason,
    pid: pid ?? this.pid,
    revision: revision ?? this.revision,
    voiceCooperation: voiceCooperation ?? this.voiceCooperation,
    voiceWasRunning: voiceWasRunning ?? this.voiceWasRunning,
    voiceState: voiceState ?? this.voiceState,
    voicePid: voicePid ?? this.voicePid,
    readinessReasons: readinessReasons ?? this.readinessReasons,
    hostIdentity: hostIdentity ?? this.hostIdentity,
    bindingDigest: bindingDigest ?? this.bindingDigest,
  );

  static final _reasonRe = RegExp(r'^[a-z0-9_]{1,64}$');
  static final _hex64Re = RegExp(r'^[0-9a-f]{64}$');

  static MaintenanceReceipt parse(
    String text,
    String action, {
    String expectedSource = maintenanceSource,
    String expectedPayload = maintenancePayloadSha256,
    String expectedBase = maintenanceBase,
    bool allowInspect = false,
  }) {
    final data = jsonDecode(text) as Map<String, dynamic>;
    if (data['schema'] != 1 ||
        data['action'] != action ||
        data['source'] != expectedSource ||
        data['payload'] != expectedPayload) {
      throw const FormatException('receipt_mismatch');
    }
    final rawReason = data['reason'];
    final parsedReason = rawReason is String && _reasonRe.hasMatch(rawReason)
        ? rawReason
        : null;
    final parsedPid = data['pid'] is int && (data['pid'] as int) > 1
        ? data['pid'] as int
        : null;

    if (data['state'] == 'inspected') {
      if (!allowInspect) {
        return MaintenanceReceipt(action, MaintenanceState.unknown);
      }
      final rawReasons = data['readiness_reasons'];
      final reasons = <String>[];
      var reasonsValid = rawReasons is List && rawReasons.length <= 32;
      if (reasonsValid) {
        for (final item in rawReasons) {
          if (item is String && _reasonRe.hasMatch(item)) {
            reasons.add(item);
          } else {
            reasonsValid = false;
            break;
          }
        }
      }
      final rawDigest = data['binding_digest'];
      final bindingDigest = rawDigest is String && _hex64Re.hasMatch(rawDigest)
          ? rawDigest
          : null;
      var cooperation = switch (data['voice_cooperation']) {
        'not_needed' => MaintenanceVoiceCooperation.notNeeded,
        'available' => MaintenanceVoiceCooperation.available,
        'busy' => MaintenanceVoiceCooperation.busy,
        'unsupported' => MaintenanceVoiceCooperation.unsupported,
        _ => MaintenanceVoiceCooperation.unsupported,
      };
      if (!reasonsValid || bindingDigest == null) {
        cooperation = MaintenanceVoiceCooperation.unsupported;
      } else if (cooperation == MaintenanceVoiceCooperation.available) {
        final eligible =
            data['voice_eligible'] == true &&
            data['voice_running'] == true &&
            data['voice_idle'] == true &&
            data['root_idle'] == true &&
            parsedPid != null &&
            reasons.isEmpty;
        if (!eligible) {
          cooperation = MaintenanceVoiceCooperation.unsupported;
        }
      }
      return MaintenanceReceipt(
        action,
        MaintenanceState.inspected,
        pid: parsedPid,
        reason: parsedReason,
        voiceCooperation: cooperation,
        voiceWasRunning: data['voice_running'] == true,
        readinessReasons: List.unmodifiable(reasons),
        bindingDigest: bindingDigest,
      );
    }

    var voiceWasRunning = false;
    var voiceState = MaintenanceVoiceState.none;
    int? voicePid;
    var voiceMalformed = false;
    final rawVoice = data['voice'];
    if (rawVoice != null) {
      if (rawVoice is! Map<String, dynamic> ||
          rawVoice['profile'] != 'voice' ||
          rawVoice['was_running'] is! bool) {
        voiceMalformed = true;
        voiceState = MaintenanceVoiceState.uncertain;
      } else {
        voiceWasRunning = rawVoice['was_running'] as bool;
        voiceState = switch (rawVoice['state']) {
          'stopping' => MaintenanceVoiceState.stopping,
          'stopped' => MaintenanceVoiceState.stopped,
          'paused' => MaintenanceVoiceState.paused,
          'restoring' => MaintenanceVoiceState.restoring,
          'restored' => MaintenanceVoiceState.restored,
          _ => MaintenanceVoiceState.uncertain,
        };
        if (voiceState == MaintenanceVoiceState.restored) {
          final rPid = rawVoice['restored_pid'];
          final rBirth = rawVoice['restored_birth'];
          final rUid = rawVoice['restored_uid'];
          final rSource = rawVoice['restored_source'];
          final sourceOk = rSource == expectedSource || rSource == expectedBase;
          if (rPid is int &&
              rPid > 1 &&
              rBirth is int &&
              rUid is int &&
              sourceOk) {
            voicePid = rPid;
          } else {
            voiceMalformed = true;
            voiceState = MaintenanceVoiceState.uncertain;
          }
        }
      }
    }

    var state = switch (data['state']) {
      'staged' => MaintenanceState.staged,
      'voice_stopped_staging'
          when voiceWasRunning && voiceState == MaintenanceVoiceState.stopped =>
        MaintenanceState.voiceStoppedStaging,
      'applied_awaiting_activation' =>
        MaintenanceState.appliedAwaitingActivation,
      'activated_awaiting_feature' => MaintenanceState.activatedAwaitingFeature,
      'rolled_back_stopped' => MaintenanceState.rolledBackStopped,
      'rolled_back_running' when data['active_source'] == expectedBase =>
        MaintenanceState.rolledBackRunning,
      'cancelled_voice_restored'
          when data['active_source'] == expectedBase &&
              voiceWasRunning &&
              voiceState == MaintenanceVoiceState.restored =>
        MaintenanceState.cancelledVoiceRestored,
      'terminal_verified'
          when data['revision'] == 'old' || data['revision'] == 'new' =>
        MaintenanceState.terminalVerified,
      'refused' => MaintenanceState.refused,
      _ => MaintenanceState.unknown,
    };
    if (voiceMalformed ||
        (voiceWasRunning &&
            (voiceState == MaintenanceVoiceState.stopping ||
                voiceState == MaintenanceVoiceState.restoring ||
                voiceState == MaintenanceVoiceState.uncertain))) {
      state = MaintenanceState.unknown;
    }
    return MaintenanceReceipt(
      action,
      state,
      revision: data['revision'] is String ? data['revision'] as String : null,
      pid: parsedPid,
      reason: parsedReason,
      voiceWasRunning: voiceWasRunning,
      voiceState: voiceState,
      voicePid: voicePid,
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

  static Future<List<int>> _asset() async =>
      utf8.encode(maintenanceRunnerPython);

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
    bool voiceConsent = false,
    MaintenanceReceipt? verifiedInspection,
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
      if (operation == MaintenanceOperation.inspect) {
        action = const Uuid().v4();
        final bytes = await _bytes();
        check();
        if (sha256.convert(bytes).toString() != _digest) {
          throw const FormatException('digest_mismatch');
        }
        final channel = await _connect(host, password, check);
        _channel = channel;
        try {
          check();
          final text = await channel.execute(operation, action, bytes, check);
          check();
          var receipt = MaintenanceReceipt.parse(
            text,
            action,
            expectedSource: maintenanceSource,
            expectedPayload: maintenancePayloadSha256,
            expectedBase: maintenanceBase,
            allowInspect: true,
          );
          if (receipt.state == MaintenanceState.inspected &&
              receipt.voiceCooperation ==
                  MaintenanceVoiceCooperation.available) {
            final pid = receipt.pid;
            check();
            final runtimeOk = pid != null && await verifyRuntime(pid, false);
            check();
            if (!runtimeOk) {
              receipt = receipt.copyWith(
                voiceCooperation: MaintenanceVoiceCooperation.unsupported,
              );
            }
          }
          check();
          return receipt.copyWith(hostIdentity: host.identity);
        } finally {
          channel.close();
          _channel = null;
        }
      }
      if (operation == MaintenanceOperation.stage ||
          operation == MaintenanceOperation.stageWithVoice) {
        if (prior != null) throw StateError('read_receipt_no_retry');
        if (operation == MaintenanceOperation.stageWithVoice) {
          final okInspect =
              voiceConsent &&
              verifiedInspection != null &&
              verifiedInspection.state == MaintenanceState.inspected &&
              verifiedInspection.voiceCooperation ==
                  MaintenanceVoiceCooperation.available &&
              verifiedInspection.hostIdentity == host.identity &&
              verifiedInspection.bindingDigest != null;
          if (!okInspect) throw StateError('voice_consent_required');
        }
        action = const Uuid().v4();
      } else {
        if (prior == null) throw StateError('missing_action');
        action = prior['action'] as String;
        if (operation == MaintenanceOperation.renew) {
          final voiceMustBeRestored = prior['voiceWasRunning'] == true;
          if (voiceMustBeRestored &&
              prior['voiceState'] != MaintenanceVoiceState.restored.name) {
            throw StateError('voice_not_restored');
          }
          if (prior['uncertain'] == true ||
              ![
                MaintenanceState.ready.name,
                MaintenanceState.rolledBackRunning.name,
                MaintenanceState.cancelledVoiceRestored.name,
              ].contains(prior['state'])) {
            throw StateError('not_verified_terminal');
          }
        } else if (operation != MaintenanceOperation.receipt) {
          if (prior['source'] != maintenanceSource ||
              prior['payload'] != maintenancePayloadSha256) {
            throw StateError('different_release_read_receipt_only');
          }
          if (operation == MaintenanceOperation.reconcileVoice) {
            if (prior['voiceWasRunning'] != true ||
                prior['uncertain'] != true ||
                ![
                  'stageWithVoice',
                  'restoreVoice',
                ].contains(prior['operation'])) {
              throw StateError('read_receipt_no_retry');
            }
          } else if (operation == MaintenanceOperation.restoreVoice) {
            final allowedOrigin = [
              MaintenanceState.ready.name,
              MaintenanceState.coreVerifiedAwaitingVoiceRestore.name,
              MaintenanceState.rolledBackRunning.name,
              MaintenanceState.staged.name,
              MaintenanceState.voiceStoppedStaging.name,
            ].contains(prior['state']);
            final voicePausedOrStopped =
                prior['voiceWasRunning'] == true &&
                (prior['voiceState'] == MaintenanceVoiceState.paused.name ||
                    prior['voiceState'] == MaintenanceVoiceState.stopped.name);
            if (!allowedOrigin ||
                !voicePausedOrStopped ||
                prior['uncertain'] == true) {
              throw StateError('read_receipt_no_retry');
            }
          } else {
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
      }
      final bytes = await _bytes();
      check();
      if (sha256.convert(bytes).toString() != _digest) {
        throw const FormatException('digest_mismatch');
      }
      final mutating =
          operation != MaintenanceOperation.receipt &&
          operation != MaintenanceOperation.reconcileVoice &&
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
        if (operation == MaintenanceOperation.stageWithVoice) ...{
          'voiceWasRunning': true,
          'voiceState': MaintenanceVoiceState.stopping.name,
        } else if (operation == MaintenanceOperation.restoreVoice) ...{
          'voiceWasRunning': true,
          'voiceState': MaintenanceVoiceState.restoring.name,
          'voiceRestoreOrigin': prior!['state'],
        } else if (prior?['voiceWasRunning'] == true) ...{
          'voiceWasRunning': true,
          'voiceState': prior!['voiceState'],
          if (prior['voicePid'] != null) 'voicePid': prior['voicePid'],
          if (prior['voiceRestoreOrigin'] != null)
            'voiceRestoreOrigin': prior['voiceRestoreOrigin'],
        },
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
              (prior!['state'] == MaintenanceState.rolledBackRunning.name ||
                  prior['state'] ==
                      MaintenanceState.cancelledVoiceRestored.name)
              ? 'old'
              : 'new';
          final pid = receipt.pid;
          final voiceOk =
              prior['voiceWasRunning'] != true ||
              (receipt.voiceWasRunning &&
                  receipt.voiceState == MaintenanceVoiceState.restored &&
                  receipt.voicePid != null);
          if (receipt.state != MaintenanceState.terminalVerified ||
              receipt.revision != revision ||
              !voiceOk ||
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
        if (ledger['voiceWasRunning'] == true && !receipt.voiceWasRunning) {
          throw const FormatException('voice_receipt_missing');
        }
        if (receipt.state == MaintenanceState.rolledBackRunning ||
            receipt.state == MaintenanceState.cancelledVoiceRestored) {
          final pid = receipt.pid;
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('rollback_process_unverified');
          }
          check();
        }
        if (receipt.state == MaintenanceState.staged ||
            receipt.state == MaintenanceState.voiceStoppedStaging) {
          final pid = receipt.pid;
          check();
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('gateway_process_mismatch');
          }
          check();
        }
        // A successful reconnect/read never admits an uncertain mutation again.
        // It may prove a completed step and allow its DISTINCT next operation.
        final restoreOrigin = ledger['voiceRestoreOrigin'] as String?;
        final completed = switch (ledger['operation']) {
          'stage' => receipt.state == MaintenanceState.staged,
          'stageWithVoice' =>
            (receipt.state == MaintenanceState.staged &&
                    receipt.voiceWasRunning &&
                    receipt.voiceState == MaintenanceVoiceState.paused) ||
                (receipt.state == MaintenanceState.voiceStoppedStaging &&
                    receipt.voiceWasRunning &&
                    receipt.voiceState == MaintenanceVoiceState.stopped),
          'apply' =>
            receipt.state == MaintenanceState.appliedAwaitingActivation,
          'activate' =>
            receipt.state == MaintenanceState.activatedAwaitingFeature,
          'rollback' => receipt.state == MaintenanceState.rolledBackStopped,
          'activateRollback' =>
            receipt.state == MaintenanceState.rolledBackRunning,
          'restoreVoice' =>
            receipt.voiceWasRunning &&
                receipt.voiceState == MaintenanceVoiceState.restored &&
                receipt.voicePid != null &&
                (((restoreOrigin == MaintenanceState.ready.name ||
                            restoreOrigin ==
                                MaintenanceState
                                    .coreVerifiedAwaitingVoiceRestore
                                    .name) &&
                        receipt.state ==
                            MaintenanceState.activatedAwaitingFeature) ||
                    (restoreOrigin == MaintenanceState.rolledBackRunning.name &&
                        receipt.state == MaintenanceState.rolledBackRunning) ||
                    ((restoreOrigin == MaintenanceState.staged.name ||
                            restoreOrigin ==
                                MaintenanceState.voiceStoppedStaging.name) &&
                        receipt.state ==
                            MaintenanceState.cancelledVoiceRestored)),
          _ => false,
        };
        if (completed) ledger['uncertain'] = false;
        if (ledger['uncertain'] == true &&
            receipt.state != MaintenanceState.refused) {
          receipt = MaintenanceReceipt(
            action,
            MaintenanceState.unknown,
            reason: 'read_receipt_no_retry',
            voiceWasRunning:
                receipt.voiceWasRunning || ledger['voiceWasRunning'] == true,
            voiceState: receipt.voiceWasRunning
                ? receipt.voiceState
                : MaintenanceVoiceState.uncertain,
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
            receipt = receipt.copyWith(
              state:
                  receipt.voiceWasRunning &&
                      receipt.voiceState != MaintenanceVoiceState.restored
                  ? MaintenanceState.coreVerifiedAwaitingVoiceRestore
                  : MaintenanceState.ready,
            );
          }
        }
        check();
        ledger['state'] = receipt.state.name;
        if (receipt.voiceWasRunning) {
          ledger['voiceWasRunning'] = true;
          ledger['voiceState'] = receipt.voiceState.name;
          if (receipt.voicePid != null) {
            ledger['voicePid'] = receipt.voicePid;
          }
        }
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
