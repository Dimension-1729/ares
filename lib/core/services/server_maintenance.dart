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
  queueWhenIdle,
  queueWhenIdleWithVoice,
  cancelQueue,
}

enum MaintenanceQueueState { queued, running, done, failed, expired, cancelled }

enum MaintenanceState {
  inspected,
  queued,
  queueRunning,
  queueDone,
  queueFailed,
  queueExpired,
  queueCancelled,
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

/// Real phases reached by [ServerMaintenanceController.run].
/// True when every readiness reason only says the server or Voice is busy
/// (or, because it is busy, cannot list its work) and at least one says busy.
@visibleForTesting
bool maintenanceReasonsOnlyBusy(List<String> reasons) {
  const busy = {'root_busy', 'backend_busy', 'voice_busy'};
  const becauseBusy = {
    ...busy,
    'root_active_work_unknown',
    'root_active_agents_unknown',
    'voice_active_work_unknown',
  };
  return reasons.isNotEmpty &&
      reasons.every(becauseBusy.contains) &&
      reasons.any(busy.contains);
}

const _rootBusyReasons = {
  'root_busy',
  'backend_busy',
  'root_active_work_unknown',
  'root_active_agents_unknown',
};

bool _reasonsOnlyRootBusy(List<String> reasons) =>
    reasons.isNotEmpty && reasons.every(_rootBusyReasons.contains);

@immutable
class MaintenanceQueueStatus {
  const MaintenanceQueueStatus({
    required this.action,
    required this.linkedAction,
    required this.state,
    required this.voice,
    required this.autoRollback,
    this.createdAt,
    this.expiresAt,
    this.lastCheckAt,
    this.lastWaitingReason,
    this.outcome,
    this.linkedState,
    this.linkedPid,
    this.linkedVoiceWasRunning = false,
    this.linkedVoiceState = MaintenanceVoiceState.none,
  });

  final String action;
  final String linkedAction;
  final MaintenanceQueueState state;
  final bool voice;
  final bool autoRollback;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final DateTime? lastCheckAt;
  final String? lastWaitingReason;
  final String? outcome;
  final String? linkedState;
  final int? linkedPid;
  final bool linkedVoiceWasRunning;
  final MaintenanceVoiceState linkedVoiceState;

  static final _uuidRe = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  static final _reasonRe = RegExp(r'^[a-z0-9_]{1,64}$');

  static MaintenanceQueueStatus? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final action = raw['action'];
    if (action is! String || !_uuidRe.hasMatch(action)) return null;
    final rawLinked = raw['linked_action'];
    final linkedAction = rawLinked is String && _uuidRe.hasMatch(rawLinked)
        ? rawLinked
        : action;
    final state = switch (raw['state']) {
      'queued' => MaintenanceQueueState.queued,
      'running' => MaintenanceQueueState.running,
      'done' => MaintenanceQueueState.done,
      'failed' => MaintenanceQueueState.failed,
      'expired' => MaintenanceQueueState.expired,
      'cancelled' => MaintenanceQueueState.cancelled,
      _ => null,
    };
    if (state == null) return null;
    DateTime? parseTime(Object? v) => v is String ? DateTime.tryParse(v) : null;
    String? parseReason(Object? v) =>
        v is String && _reasonRe.hasMatch(v) ? v : null;
    var linkedVoiceWasRunning = false;
    var linkedVoiceState = MaintenanceVoiceState.none;
    final rawLv = raw['linked_voice'];
    if (rawLv is Map<String, dynamic> && rawLv['was_running'] == true) {
      linkedVoiceWasRunning = true;
      linkedVoiceState = switch (rawLv['state']) {
        'stopping' => MaintenanceVoiceState.stopping,
        'stopped' => MaintenanceVoiceState.stopped,
        'paused' => MaintenanceVoiceState.paused,
        'restoring' => MaintenanceVoiceState.restoring,
        'restored' => MaintenanceVoiceState.restored,
        _ => MaintenanceVoiceState.uncertain,
      };
    }
    return MaintenanceQueueStatus(
      action: action,
      linkedAction: linkedAction,
      state: state,
      voice: raw['voice'] == true,
      autoRollback: raw['auto_rollback'] != false,
      createdAt: parseTime(raw['created_at']),
      expiresAt: parseTime(raw['expires_at']),
      lastCheckAt: parseTime(raw['last_check_at']),
      lastWaitingReason: parseReason(raw['last_waiting_reason']),
      outcome: parseReason(raw['outcome']),
      linkedState: parseReason(raw['linked_state']),
      linkedPid: raw['linked_pid'] is int && (raw['linked_pid'] as int) > 1
          ? raw['linked_pid'] as int
          : null,
      linkedVoiceWasRunning: linkedVoiceWasRunning,
      linkedVoiceState: linkedVoiceState,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'action': action,
    'linked_action': linkedAction,
    'state': state.name,
    'voice': voice,
    'auto_rollback': autoRollback,
    if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
    if (expiresAt != null) 'expires_at': expiresAt!.toUtc().toIso8601String(),
    if (lastCheckAt != null)
      'last_check_at': lastCheckAt!.toUtc().toIso8601String(),
    if (lastWaitingReason != null) 'last_waiting_reason': lastWaitingReason,
    if (outcome != null) 'outcome': outcome,
    if (linkedState != null) 'linked_state': linkedState,
    if (linkedPid != null) 'linked_pid': linkedPid,
  };
}

enum MaintenancePhase {
  preparing,
  connecting,
  sendingRequest,
  waitingServerResult,
  verifyingRuntime,
}

@immutable
class MaintenanceProgress {
  const MaintenanceProgress({
    required this.operation,
    required this.phase,
    required this.startedAt,
    required this.phaseStartedAt,
  });

  final MaintenanceOperation operation;
  final MaintenancePhase phase;
  final DateTime startedAt;
  final DateTime phaseStartedAt;
}

/// Read-only snapshot of any persisted local maintenance action in the durable
/// ledger. Loaded locally without SSH or mutations.
@immutable
class MaintenancePendingAction {
  const MaintenancePendingAction({
    required this.action,
    required this.state,
    required this.uncertain,
    required this.operation,
    required this.source,
    required this.payload,
    required this.base,
    this.hostIdentity,
    this.sshHost,
    this.sshPort,
    this.sshUser,
    this.sshFingerprint,
    this.voiceWasRunning = false,
    this.voiceState = MaintenanceVoiceState.none,
    this.voicePid,
    this.voiceRestoreOrigin,
    this.queue,
  });

  final String action;
  final MaintenanceState state;
  final bool uncertain;
  final MaintenanceOperation? operation;
  final String source;
  final String payload;
  final String base;
  final String? hostIdentity;
  final String? sshHost;
  final int? sshPort;
  final String? sshUser;
  final String? sshFingerprint;
  final bool voiceWasRunning;
  final MaintenanceVoiceState voiceState;
  final int? voicePid;
  final String? voiceRestoreOrigin;
  final MaintenanceQueueStatus? queue;

  bool get isDifferentRelease =>
      source != maintenanceSource || payload != maintenancePayloadSha256;

  bool get canReconcileVoice =>
      voiceWasRunning &&
      uncertain &&
      (operation == MaintenanceOperation.stageWithVoice ||
          operation == MaintenanceOperation.restoreVoice);

  MaintenanceReceipt toLocalReceipt() => MaintenanceReceipt(
    action,
    uncertain ? MaintenanceState.unknown : state,
    voiceWasRunning: voiceWasRunning,
    voiceState: voiceState,
    voicePid: voicePid,
    hostIdentity: hostIdentity,
    queue: queue,
  );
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
    this.queueEligible = false,
    this.voiceQueueEligible = false,
    this.queue,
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
  final bool queueEligible;
  final bool voiceQueueEligible;
  final MaintenanceQueueStatus? queue;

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
    bool? queueEligible,
    bool? voiceQueueEligible,
    MaintenanceQueueStatus? queue,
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
    queueEligible: queueEligible ?? this.queueEligible,
    voiceQueueEligible: voiceQueueEligible ?? this.voiceQueueEligible,
    queue: queue ?? this.queue,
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

    final parsedQueue = MaintenanceQueueStatus.tryParse(data['queue']);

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
      } else if (cooperation == MaintenanceVoiceCooperation.unsupported &&
          (maintenanceReasonsOnlyBusy(reasons) ||
              _reasonsOnlyRootBusy(reasons))) {
        // While Hermes has work running it does not list that work, so the
        // server adds "work unknown" beside "busy" and calls the setup
        // unsupported. That is a wait, not a blocked setup. Still not eligible.
        cooperation = MaintenanceVoiceCooperation.busy;
      }
      final voiceRunning = data['voice_running'] == true;
      final voiceIdle = data['voice_idle'] == true;
      final queueActive =
          parsedQueue?.state == MaintenanceQueueState.queued ||
          parsedQueue?.state == MaintenanceQueueState.running;
      final onlyRootBusy = _reasonsOnlyRootBusy(reasons);
      var queueEligible = false;
      var voiceQueueEligible = false;
      if (reasonsValid &&
          bindingDigest != null &&
          !queueActive &&
          onlyRootBusy) {
        if (data['queue_eligible'] is bool) {
          queueEligible =
              data['queue_eligible'] == true &&
              (!voiceRunning ||
                  (voiceIdle && data['voice_queue_eligible'] == true));
          voiceQueueEligible =
              queueEligible &&
              voiceRunning &&
              voiceIdle &&
              data['voice_queue_eligible'] == true;
        } else {
          queueEligible =
              cooperation == MaintenanceVoiceCooperation.busy &&
              (!voiceRunning || voiceIdle);
          voiceQueueEligible = queueEligible && voiceRunning && voiceIdle;
        }
      }
      return MaintenanceReceipt(
        action,
        MaintenanceState.inspected,
        pid: parsedPid,
        reason: parsedReason,
        voiceCooperation: cooperation,
        voiceWasRunning: voiceRunning,
        readinessReasons: List.unmodifiable(reasons),
        bindingDigest: bindingDigest,
        queueEligible: queueEligible,
        voiceQueueEligible: voiceQueueEligible,
        queue: parsedQueue,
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
      'queued' when parsedQueue?.state == MaintenanceQueueState.queued =>
        MaintenanceState.queued,
      'queue_running' => MaintenanceState.queueRunning,
      'queue_done' => MaintenanceState.queueDone,
      'queue_failed' => MaintenanceState.queueFailed,
      'queue_expired' => MaintenanceState.queueExpired,
      'queue_cancelled' => MaintenanceState.queueCancelled,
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
      queue: parsedQueue,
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
  void Function()? _onWaitingResult;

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
      check();
      _onWaitingResult?.call();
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
  final ValueNotifier<MaintenanceProgress?> _progress =
      ValueNotifier<MaintenanceProgress?>(null);
  static final Set<String> _active = {};
  String get _key =>
      'ares_maintenance_v1:${sha256.convert(utf8.encode(scope))}';

  /// Live progress for an active [run] call. Always cleared when finished or
  /// closed, and never delivers late phases after close or owner loss.
  ValueListenable<MaintenanceProgress?> get progress => _progress;

  static Future<List<int>> _asset() async =>
      utf8.encode(maintenanceRunnerPython);

  void check() {
    if (_closed || !isCurrent()) throw StateError('stale_admission');
  }

  void close() {
    _closed = true;
    _progress.value = null;
    _channel?.close();
  }

  /// Read-only inspection of any persisted local maintenance action in the
  /// durable ledger. Performs no SSH and makes no mutations.
  Future<MaintenancePendingAction?> readPendingAction() async {
    check();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    check();
    final saved = prefs.getString(_key);
    if (saved == null) return null;
    try {
      final data = jsonDecode(saved);
      if (data is! Map<String, dynamic>) {
        return const MaintenancePendingAction(
          action: '',
          state: MaintenanceState.unknown,
          uncertain: true,
          operation: null,
          source: maintenanceSource,
          payload: maintenancePayloadSha256,
          base: maintenanceBase,
        );
      }
      final action = data['action'] is String ? data['action'] as String : '';
      final stateName = data['state'] as String?;
      final parsedState = MaintenanceState.values
          .cast<MaintenanceState?>()
          .firstWhere(
            (s) => s?.name == stateName,
            orElse: () => MaintenanceState.unknown,
          )!;
      final opName = data['operation'] as String?;
      final parsedOp = MaintenanceOperation.values
          .cast<MaintenanceOperation?>()
          .firstWhere((o) => o?.name == opName, orElse: () => null);
      final voiceStateName = data['voiceState'] as String?;
      final parsedVoiceState = MaintenanceVoiceState.values
          .cast<MaintenanceVoiceState?>()
          .firstWhere(
            (v) => v?.name == voiceStateName,
            orElse: () => MaintenanceVoiceState.none,
          )!;
      final identity = data['identity'] is String
          ? data['identity'] as String
          : null;
      String? sshHost;
      int? sshPort;
      String? sshUser;
      String? sshFingerprint;
      if (identity != null) {
        try {
          final parts = jsonDecode(identity);
          if (parts is List && parts.length == 4) {
            if (parts[0] is String) sshHost = parts[0] as String;
            if (parts[1] is int) sshPort = parts[1] as int;
            if (parts[2] is String) sshUser = parts[2] as String;
            if (parts[3] is String) sshFingerprint = parts[3] as String;
          }
        } catch (_) {}
      }
      final uncertain =
          data['uncertain'] == true || parsedState == MaintenanceState.unknown;
      return MaintenancePendingAction(
        action: action,
        state: uncertain ? MaintenanceState.unknown : parsedState,
        uncertain: uncertain,
        operation: parsedOp,
        source: data['source'] is String
            ? data['source'] as String
            : maintenanceSource,
        payload: data['payload'] is String
            ? data['payload'] as String
            : maintenancePayloadSha256,
        base: data['base'] is String ? data['base'] as String : maintenanceBase,
        hostIdentity: identity,
        sshHost: sshHost,
        sshPort: sshPort,
        sshUser: sshUser,
        sshFingerprint: sshFingerprint,
        voiceWasRunning: data['voiceWasRunning'] == true,
        voiceState: parsedVoiceState,
        voicePid: data['voicePid'] is int ? data['voicePid'] as int : null,
        voiceRestoreOrigin: data['voiceRestoreOrigin'] is String
            ? data['voiceRestoreOrigin'] as String
            : null,
        queue: MaintenanceQueueStatus.tryParse(data['queue']),
      );
    } catch (_) {
      return const MaintenancePendingAction(
        action: '',
        state: MaintenanceState.unknown,
        uncertain: true,
        operation: null,
        source: maintenanceSource,
        payload: maintenancePayloadSha256,
        base: maintenanceBase,
      );
    }
  }

  Future<MaintenanceReceipt> run({
    required MaintenanceOperation operation,
    required ManagedServerHost host,
    required String password,
    required bool consent,
    bool voiceConsent = false,
    MaintenanceReceipt? verifiedInspection,
    void Function(MaintenanceProgress progress)? onProgress,
  }) async {
    check();
    host.validate();
    if (host.host != gatewayHost) throw StateError('gateway_host_mismatch');
    if (!consent || !_active.add(_key)) throw StateError('not_admitted');
    final startedAt = DateTime.now();
    void emit(MaintenancePhase phase) {
      if (_closed || !isCurrent()) return;
      final update = MaintenanceProgress(
        operation: operation,
        phase: phase,
        startedAt: startedAt,
        phaseStartedAt: DateTime.now(),
      );
      _progress.value = update;
      onProgress?.call(update);
    }

    String? action;
    bool admitted = false;
    try {
      emit(MaintenancePhase.preparing);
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
        emit(MaintenancePhase.connecting);
        final channel = await _connect(host, password, check);
        _channel = channel;
        try {
          check();
          emit(MaintenancePhase.sendingRequest);
          if (channel is MaintenanceSsh) {
            channel._onWaitingResult = () =>
                emit(MaintenancePhase.waitingServerResult);
          } else {
            emit(MaintenancePhase.waitingServerResult);
          }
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
              (receipt.voiceCooperation ==
                      MaintenanceVoiceCooperation.available ||
                  receipt.queueEligible)) {
            final pid = receipt.pid;
            check();
            emit(MaintenancePhase.verifyingRuntime);
            final runtimeOk = pid != null && await verifyRuntime(pid, false);
            check();
            if (!runtimeOk) {
              receipt = receipt.copyWith(
                voiceCooperation:
                    receipt.voiceCooperation ==
                        MaintenanceVoiceCooperation.available
                    ? MaintenanceVoiceCooperation.unsupported
                    : receipt.voiceCooperation,
                queueEligible: false,
                voiceQueueEligible: false,
              );
            }
          }
          check();
          return receipt.copyWith(hostIdentity: host.identity);
        } finally {
          if (channel is MaintenanceSsh) channel._onWaitingResult = null;
          channel.close();
          _channel = null;
        }
      }
      if (operation == MaintenanceOperation.stage ||
          operation == MaintenanceOperation.stageWithVoice ||
          operation == MaintenanceOperation.queueWhenIdle ||
          operation == MaintenanceOperation.queueWhenIdleWithVoice) {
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
        } else if (operation == MaintenanceOperation.queueWhenIdle ||
            operation == MaintenanceOperation.queueWhenIdleWithVoice) {
          final okQueueInspect =
              verifiedInspection != null &&
              verifiedInspection.state == MaintenanceState.inspected &&
              verifiedInspection.queueEligible &&
              verifiedInspection.hostIdentity == host.identity &&
              verifiedInspection.bindingDigest != null;
          if (!okQueueInspect) throw StateError('queue_not_eligible');
          if (operation == MaintenanceOperation.queueWhenIdleWithVoice &&
              (!voiceConsent || !verifiedInspection.voiceQueueEligible)) {
            throw StateError('voice_consent_required');
          }
        }
        action = const Uuid().v4();
      } else if (operation == MaintenanceOperation.cancelQueue &&
          prior == null) {
        final inspectedQueue = verifiedInspection?.queue;
        if (inspectedQueue == null ||
            inspectedQueue.state != MaintenanceQueueState.queued ||
            verifiedInspection?.hostIdentity != host.identity) {
          throw StateError('missing_queue');
        }
        action = inspectedQueue.action;
      } else {
        if (prior == null) throw StateError('missing_action');
        action = prior['action'] as String;
        if (operation == MaintenanceOperation.cancelQueue) {
          if (prior['state'] != MaintenanceState.queued.name ||
              prior['uncertain'] == true) {
            throw StateError('read_receipt_no_retry');
          }
        } else if (operation == MaintenanceOperation.renew) {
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
      emit(MaintenancePhase.connecting);
      final channel = await _connect(host, password, check);
      _channel = channel;
      try {
        check();
        // Connecting/authenticating cannot execute a maintenance operation.
        // Do not create a false uncertain mutation when connection fails.
        // Recheck any journal change during that await, then durably record
        // and read back intent BEFORE execute can dispatch remote code.
        await prefs.reload();
        check();
        if (prefs.getString(_key) != saved) {
          throw StateError('ledger_mismatch');
        }
        if (mutating) {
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
        admitted = mutating;
        emit(MaintenancePhase.sendingRequest);
        if (channel is MaintenanceSsh) {
          channel._onWaitingResult = () =>
              emit(MaintenancePhase.waitingServerResult);
        } else {
          emit(MaintenancePhase.waitingServerResult);
        }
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
          emit(MaintenancePhase.verifyingRuntime);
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
        // A queue that ended with no action left on the server has nothing to
        // restore from, so a missing Voice block is expected there and must
        // not hold this device's ledger for ever.
        final queueEndedWithoutAction =
            receipt.state == MaintenanceState.queueCancelled ||
            receipt.state == MaintenanceState.queueExpired ||
            (receipt.state == MaintenanceState.queueFailed &&
                receipt.queue?.linkedState == null);
        if (ledger['voiceWasRunning'] == true &&
            !receipt.voiceWasRunning &&
            !queueEndedWithoutAction) {
          throw const FormatException('voice_receipt_missing');
        }
        if (receipt.state == MaintenanceState.rolledBackRunning ||
            receipt.state == MaintenanceState.cancelledVoiceRestored) {
          final pid = receipt.pid;
          emit(MaintenancePhase.verifyingRuntime);
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('rollback_process_unverified');
          }
          check();
        }
        if (receipt.state == MaintenanceState.staged ||
            receipt.state == MaintenanceState.voiceStoppedStaging) {
          final pid = receipt.pid;
          check();
          emit(MaintenancePhase.verifyingRuntime);
          if (pid == null || !await verifyRuntime(pid, false)) {
            throw StateError('gateway_process_mismatch');
          }
          check();
        }
        // A successful reconnect/read never admits an uncertain mutation again.
        // It may prove a completed step and allow its DISTINCT next operation.
        final restoreOrigin = ledger['voiceRestoreOrigin'] as String?;
        final completed = switch (ledger['operation']) {
          'queueWhenIdle' || 'queueWhenIdleWithVoice' =>
            receipt.state == MaintenanceState.queued ||
                receipt.state == MaintenanceState.queueRunning ||
                receipt.state == MaintenanceState.queueDone ||
                receipt.state == MaintenanceState.queueFailed ||
                receipt.state == MaintenanceState.queueExpired ||
                receipt.state == MaintenanceState.queueCancelled ||
                receipt.state == MaintenanceState.staged ||
                receipt.state == MaintenanceState.voiceStoppedStaging ||
                receipt.state == MaintenanceState.appliedAwaitingActivation ||
                receipt.state == MaintenanceState.activatedAwaitingFeature ||
                receipt.state == MaintenanceState.rolledBackStopped ||
                receipt.state == MaintenanceState.rolledBackRunning ||
                receipt.state == MaintenanceState.cancelledVoiceRestored,
          'cancelQueue' =>
            receipt.state == MaintenanceState.queueCancelled ||
                receipt.state == MaintenanceState.queueExpired ||
                receipt.state == MaintenanceState.queueFailed ||
                receipt.state == MaintenanceState.activatedAwaitingFeature ||
                receipt.state == MaintenanceState.rolledBackRunning,
          'stage' => receipt.state == MaintenanceState.staged,
          'stageWithVoice' =>
            (receipt.state == MaintenanceState.staged &&
                    receipt.voiceWasRunning &&
                    receipt.voiceState == MaintenanceVoiceState.paused) ||
                (receipt.state == MaintenanceState.voiceStoppedStaging &&
                    receipt.voiceWasRunning &&
                    receipt.voiceState == MaintenanceVoiceState.stopped),
          // The server's own answer to THIS Install said its stop was refused
          // and it returned to the prepared step: nothing was stopped or
          // written, so Install may be tried again. A later "staged" readback
          // alone never clears an uncertain Install.
          'apply' =>
            receipt.state == MaintenanceState.appliedAwaitingActivation ||
                (operation == MaintenanceOperation.apply &&
                    receipt.state == MaintenanceState.staged &&
                    receipt.reason == 'gateway_stop_refused'),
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
            queue: receipt.queue,
          );
        }
        if (receipt.state == MaintenanceState.activatedAwaitingFeature) {
          // Authenticated, selected-account gateway readback, not SSH stdout or
          // a plugin listing. Failure remains unverified and never restarts.
          var feature = false;
          try {
            check();
            final pid = receipt.pid;
            emit(MaintenancePhase.verifyingRuntime);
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
        // Terminal queue states where NO Core mutation occurred can release the
        // local blocking ledger cleanly after server confirmation.
        final queueTerminalNoMutation =
            receipt.state == MaintenanceState.queueCancelled ||
            receipt.state == MaintenanceState.queueExpired ||
            (receipt.state == MaintenanceState.queueFailed &&
                receipt.queue?.linkedState == null);
        if (queueTerminalNoMutation) {
          if (!await prefs.remove(_key)) throw StateError('ledger_failed');
          check();
          return receipt;
        }
        ledger['state'] = receipt.state.name;
        if (receipt.queue != null) {
          ledger['queue'] = receipt.queue!.toJson();
        }
        if (receipt.voiceWasRunning) {
          ledger['voiceWasRunning'] = true;
          ledger['voiceState'] = receipt.voiceState.name;
          if (receipt.voicePid != null) {
            ledger['voicePid'] = receipt.voicePid;
          }
          if (receipt.state == MaintenanceState.unknown &&
              (ledger['operation'] == 'queueWhenIdle' ||
                  ledger['operation'] == 'queueWhenIdleWithVoice')) {
            if (receipt.voiceState == MaintenanceVoiceState.stopping) {
              ledger['operation'] = 'stageWithVoice';
            } else if (receipt.voiceState == MaintenanceVoiceState.restoring) {
              ledger['operation'] = 'restoreVoice';
            }
          }
        }
        if (!await prefs.setString(_key, jsonEncode(ledger))) {
          throw StateError('ledger_failed');
        }
        check();
        return receipt;
      } finally {
        if (channel is MaintenanceSsh) channel._onWaitingResult = null;
        channel.close();
        _channel = null;
      }
    } catch (_) {
      if (!admitted || action == null) rethrow;
      return MaintenanceReceipt(action, MaintenanceState.unknown);
    } finally {
      _progress.value = null;
      _active.remove(_key);
    }
  }
}
