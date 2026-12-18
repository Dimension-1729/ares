import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';

import 'server_maintenance.dart';
import 'server_maintenance_release.dart';

/// Allowlisted safe error categories for server maintenance operations.
/// Never carries raw exception prose, passwords, private keys, or stderr.
enum MaintenanceErrorCategory {
  wrongGatewayHost,
  invalidSshDetails,
  missingPassword,
  hostKeyMismatch,
  authFailed,
  connectionFailed,
  timeout,
  serverBusy,
  unsupportedTarget,
  targetOrLedgerChanged,
  differentReleasePending,
  pendingActionBlocked,
  voiceNotRestored,
  unverifiedRuntime,
  malformedReceipt,
  remoteDispatchUncertain,
  staleSession,
  unknownError,
}

/// Allowlisted grouping of backend refusal / readiness reason codes so main UI
/// text stays understandable while raw codes remain available in Details.
enum MaintenanceBackendReasonGroup {
  busy,

  /// Hermes on the server is restarting or between processes.
  restarting,
  otherGateway,
  unsupportedEnvironment,
  baselineMismatch,
  lifecycleUnconfirmed,
  voiceUnavailable,
  genericRefusal,
}

@immutable
class MaintenanceFailure {
  const MaintenanceFailure({
    required this.category,
    required this.code,
    required this.operation,
    required this.phase,
    required this.mayHaveExecutedRemotely,
    required this.occurredAt,
    this.requiredHost,
  });

  final MaintenanceErrorCategory category;

  /// Strictly allowlisted token (never raw exception text or stderr).
  final String code;
  final MaintenanceOperation operation;
  final MaintenancePhase? phase;
  final bool mayHaveExecutedRemotely;
  final DateTime occurredAt;
  final String? requiredHost;
}

const _stateErrorAllowlist = <String, MaintenanceErrorCategory>{
  'gateway_host_mismatch': MaintenanceErrorCategory.wrongGatewayHost,
  'target_changed': MaintenanceErrorCategory.targetOrLedgerChanged,
  'different_release_read_receipt_only':
      MaintenanceErrorCategory.differentReleasePending,
  'read_receipt_no_retry': MaintenanceErrorCategory.pendingActionBlocked,
  'missing_action': MaintenanceErrorCategory.pendingActionBlocked,
  'voice_consent_required': MaintenanceErrorCategory.pendingActionBlocked,
  'voice_not_restored': MaintenanceErrorCategory.voiceNotRestored,
  'not_verified_terminal': MaintenanceErrorCategory.pendingActionBlocked,
  'ledger_failed': MaintenanceErrorCategory.targetOrLedgerChanged,
  'ledger_mismatch': MaintenanceErrorCategory.targetOrLedgerChanged,
  'terminal_readback_failed': MaintenanceErrorCategory.unverifiedRuntime,
  'rollback_process_unverified': MaintenanceErrorCategory.unverifiedRuntime,
  'gateway_process_mismatch': MaintenanceErrorCategory.unverifiedRuntime,
  'stale_admission': MaintenanceErrorCategory.staleSession,
  'not_admitted': MaintenanceErrorCategory.pendingActionBlocked,
  'queue_not_eligible': MaintenanceErrorCategory.pendingActionBlocked,
  'queue_already_pending': MaintenanceErrorCategory.pendingActionBlocked,
  'queue_running': MaintenanceErrorCategory.pendingActionBlocked,
  'queue_not_cancellable': MaintenanceErrorCategory.pendingActionBlocked,
  'missing_queue': MaintenanceErrorCategory.pendingActionBlocked,
};

const _formatErrorAllowlist = <String, MaintenanceErrorCategory>{
  'invalid_ssh_identity': MaintenanceErrorCategory.invalidSshDetails,
  'missing_ssh_credential': MaintenanceErrorCategory.missingPassword,
  'digest_mismatch': MaintenanceErrorCategory.unsupportedTarget,
  'receipt_mismatch': MaintenanceErrorCategory.malformedReceipt,
  'oversized_receipt': MaintenanceErrorCategory.malformedReceipt,
  'unexpected_terminal_receipt': MaintenanceErrorCategory.malformedReceipt,
  'voice_receipt_missing': MaintenanceErrorCategory.malformedReceipt,
  'invalid_action': MaintenanceErrorCategory.malformedReceipt,
};

bool isMutatingMaintenanceOperation(MaintenanceOperation operation) =>
    operation != MaintenanceOperation.inspect &&
    operation != MaintenanceOperation.receipt &&
    operation != MaintenanceOperation.reconcileVoice &&
    operation != MaintenanceOperation.renew;

/// Maps an arbitrary thrown error into a strictly allowlisted
/// [MaintenanceFailure]. Raw `toString()`, exception messages outside the
/// compile-time allowlist, credentials, and stderr are discarded.
MaintenanceFailure classifyMaintenanceError(
  Object error, {
  required MaintenanceOperation operation,
  required MaintenancePhase? phase,
  required String gatewayHost,
  DateTime? now,
}) {
  final timestamp = now ?? DateTime.now();
  final mutating = isMutatingMaintenanceOperation(operation);
  final afterDispatchPhase =
      phase == MaintenancePhase.sendingRequest ||
      phase == MaintenancePhase.waitingServerResult ||
      phase == MaintenancePhase.verifyingRuntime;

  if (error is StateError) {
    final matched = _stateErrorAllowlist[error.message];
    if (matched != null) {
      return MaintenanceFailure(
        category: matched,
        code: error.message,
        operation: operation,
        phase: phase,
        mayHaveExecutedRemotely:
            mutating &&
            afterDispatchPhase &&
            matched == MaintenanceErrorCategory.unverifiedRuntime,
        occurredAt: timestamp,
        requiredHost: matched == MaintenanceErrorCategory.wrongGatewayHost
            ? gatewayHost
            : null,
      );
    }
  }

  if (error is FormatException) {
    final matched = _formatErrorAllowlist[error.message];
    if (matched != null) {
      return MaintenanceFailure(
        category: matched,
        code: error.message,
        operation: operation,
        phase: phase,
        mayHaveExecutedRemotely:
            mutating &&
            afterDispatchPhase &&
            matched == MaintenanceErrorCategory.malformedReceipt,
        occurredAt: timestamp,
      );
    }
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.malformedReceipt,
      code: 'malformed_receipt',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: mutating && afterDispatchPhase,
      occurredAt: timestamp,
    );
  }

  if (error is TypeError) {
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.malformedReceipt,
      code: 'malformed_receipt',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: mutating && afterDispatchPhase,
      occurredAt: timestamp,
    );
  }

  if (error is SSHHostkeyError) {
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.hostKeyMismatch,
      code: 'ssh_host_key_mismatch',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: false,
      occurredAt: timestamp,
    );
  }

  if (error is SSHAuthError) {
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.authFailed,
      code: 'ssh_auth_failed',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: false,
      occurredAt: timestamp,
    );
  }

  if (error is TimeoutException) {
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.timeout,
      code: 'operation_timeout',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: mutating && afterDispatchPhase,
      occurredAt: timestamp,
    );
  }

  if (error is SocketException ||
      error is HandshakeException ||
      error is OSError ||
      error is SSHSocketError ||
      error is SSHHandshakeError ||
      error is SSHDisconnectError ||
      error is SSHError) {
    return MaintenanceFailure(
      category: MaintenanceErrorCategory.connectionFailed,
      code: error is SSHError
          ? 'ssh_connection_failed'
          : 'network_connection_failed',
      operation: operation,
      phase: phase,
      mayHaveExecutedRemotely: mutating && afterDispatchPhase,
      occurredAt: timestamp,
    );
  }

  return MaintenanceFailure(
    category: MaintenanceErrorCategory.unknownError,
    code: 'unexpected_error',
    operation: operation,
    phase: phase,
    mayHaveExecutedRemotely: mutating && afterDispatchPhase,
    occurredAt: timestamp,
  );
}

MaintenanceBackendReasonGroup classifyBackendReason(String? code) =>
    switch (code) {
      'busy' ||
      'maintenance_busy' ||
      'voice_busy' ||
      'root_busy' ||
      'backend_busy' ||
      'root_active_work_unknown' ||
      'root_active_agents_unknown' ||
      'voice_active_work_unknown' ||
      'root_status_stale' ||
      'voice_status_stale' ||
      'queue_already_pending' ||
      'queue_running' ||
      'active_turns' ||
      'gateway_stop_refused' ||
      'unknown_work' => MaintenanceBackendReasonGroup.busy,
      'root_not_running' ||
      'root_gateway_missing' ||
      'root_pid_unknown' ||
      'root_birth_unknown' ||
      'native_cli_process_mismatch' => MaintenanceBackendReasonGroup.restarting,
      'other_gateway_running' ||
      'unknown_other_gateway' ||
      'consumers_changed' => MaintenanceBackendReasonGroup.otherGateway,
      'native_interpreter_missing' ||
      'unknown_interpreter' ||
      'unknown_launcher' ||
      'unknown_supervisor' ||
      'foreign_service' ||
      'foreign_process' ||
      'unsupported_platform' ||
      'native_probe_unknown' ||
      'queue_runner_hash_mismatch' ||
      'queue_runner_path_mismatch' ||
      'invalid_queue_record' ||
      'command_refused' => MaintenanceBackendReasonGroup.unsupportedEnvironment,
      'baseline_mismatch' ||
      'dirty_checkout' ||
      'unknown_source' ||
      'hash_mismatch' => MaintenanceBackendReasonGroup.baselineMismatch,
      'not_stopped' ||
      'native_cli_refused' ||
      'stop_readback_unknown' ||
      'activation_readback_unknown' =>
        MaintenanceBackendReasonGroup.lifecycleUnconfirmed,
      'voice_cli_scope_unknown' ||
      'voice_stop_refused' ||
      'voice_start_refused' => MaintenanceBackendReasonGroup.voiceUnavailable,
      _ => MaintenanceBackendReasonGroup.genericRefusal,
    };

String shortMaintenanceHash(String value) =>
    value.length <= 8 ? value : value.substring(0, 8);

/// Builds a copyable typed diagnostic report from allowlisted fields only.
/// Never includes passwords, private keys, raw exception text, or stderr.
String formatMaintenanceDiagnosticReport({
  required String gatewayHost,
  required MaintenanceOperation? operation,
  required MaintenancePhase? phase,
  required MaintenanceReceipt? receipt,
  required MaintenanceReceipt? inspection,
  required MaintenancePendingAction? pendingAction,
  required MaintenanceFailure? failure,
  required DateTime? recordedAt,
}) {
  final stateName =
      receipt?.state.name ??
      (inspection != null ? inspection.state.name : 'not_checked');
  final actionId = receipt?.action ?? pendingAction?.action ?? 'none';
  final voiceState =
      receipt?.voiceState.name ??
      pendingAction?.voiceState.name ??
      inspection?.voiceCooperation?.name ??
      'none';
  final errorCategory = failure?.category.name ?? 'none';
  final errorCode = failure?.code ?? receipt?.reason ?? 'none';
  final readinessCodes =
      inspection != null && inspection.readinessReasons.isNotEmpty
      ? inspection.readinessReasons.join(',')
      : 'none';
  final timestamp = (recordedAt ?? DateTime.now()).toUtc().toIso8601String();
  return [
    'ARES Server Update Diagnostic',
    'target_host: $gatewayHost',
    'operation: ${operation?.name ?? 'none'}',
    'phase: ${phase?.name ?? 'idle'}',
    'state: $stateName',
    'error_category: $errorCategory',
    'error_code: $errorCode',
    'readiness_codes: $readinessCodes',
    'action_id: ${actionId.isEmpty ? 'none' : actionId}',
    'voice_state: $voiceState',
    'base_version: ${shortMaintenanceHash(maintenanceBase)} ($maintenanceBase)',
    'target_version: ${shortMaintenanceHash(maintenanceSource)} ($maintenanceSource)',
    'recorded_at: $timestamp',
  ].join('\n');
}
