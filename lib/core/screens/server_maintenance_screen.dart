import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/managed_server_installer.dart';
import '../services/server_maintenance.dart';
import '../services/server_maintenance_diagnostics.dart';
import '../services/server_maintenance_release.dart';
import '../services/ssh_host_key_trust.dart';
import '../widgets/composer_context_status.dart' show ContextUsageBar;
import '../workspace/ssh_terminal_dialog.dart';

enum _StepStatus { pending, current, running, completed, blocked }

enum _BadgeTone { neutral, accent, success, warning, danger }

/// More -> Server plugins -> Group task completion, with its owner fence.
class ServerMaintenanceScreen extends StatefulWidget {
  const ServerMaintenanceScreen({
    super.key,
    required this.scope,
    required this.gatewayHost,
    required this.isCurrent,
    required this.verifyRuntime,
    this.controller,
    this.promptLogin,
    this.gatewayHostKeys,
    this.hostKeyResolver,
  });

  final String scope;
  final String gatewayHost;
  final bool Function() isCurrent;
  final Future<bool> Function(int pid, bool requireFeature) verifyRuntime;
  final ServerMaintenanceController? controller;
  final Future<SshLogin?> Function(BuildContext context)? promptLogin;

  /// SSH host key fingerprints the signed-in gateway reports for its own
  /// machine, so the user never has to find one. Null when unavailable.
  final GatewayHostKeysLoader? gatewayHostKeys;
  final HostKeyResolver? hostKeyResolver;

  @override
  State<ServerMaintenanceScreen> createState() =>
      _ServerMaintenanceScreenState();
}

class _ServerMaintenanceScreenState extends State<ServerMaintenanceScreen> {
  late bool _ownsController = widget.controller == null;
  late ServerMaintenanceController controller = _createController();

  ServerMaintenanceController _createController() =>
      widget.controller ??
      ServerMaintenanceController(
        scope: widget.scope,
        gatewayHost: widget.gatewayHost,
        isCurrent: () => mounted && widget.isCurrent(),
        verifyRuntime: widget.verifyRuntime,
      );

  MaintenanceReceipt? receipt;
  MaintenanceReceipt? inspection;
  MaintenancePendingAction? _pendingAction;
  MaintenanceFailure? _failure;
  MaintenanceProgress? _progress;
  MaintenanceOperation? _lastOperation;
  MaintenancePhase? _lastPhase;
  DateTime? _lastObservedAt;
  bool _fromLocalLedger = false;
  bool voiceConsent = false;
  bool busy = false;
  bool _inFlight = false;
  int _elapsedSeconds = 0;
  int _runGeneration = 0;
  Timer? _elapsedTimer;
  late Future<void> _ledgerLoadFuture;

  // Non-secret SSH convenience prefill scoped only to this screen instance.
  // Passwords are NEVER stored or cached.
  int? _lastPort;
  String? _lastUser;
  String? _lastPin;

  @override
  void initState() {
    super.initState();
    _ledgerLoadFuture = _loadPendingAction();
  }

  @override
  void didUpdateWidget(covariant ServerMaintenanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = widget.controller != oldWidget.controller;
    if (controllerChanged ||
        oldWidget.scope != widget.scope ||
        oldWidget.gatewayHost != widget.gatewayHost) {
      _runGeneration++;
      _stopElapsedTimer();
      if (_ownsController) controller.close();
      _ownsController = widget.controller == null;
      controller = _createController();
      receipt = null;
      inspection = null;
      _pendingAction = null;
      _failure = null;
      _progress = null;
      _lastOperation = null;
      _lastPhase = null;
      _lastObservedAt = null;
      _fromLocalLedger = false;
      voiceConsent = false;
      busy = false;
      _inFlight = false;
      _ledgerLoadFuture = _loadPendingAction();
    }
  }

  @override
  void dispose() {
    _runGeneration++;
    _stopElapsedTimer();
    if (_ownsController || busy) controller.close();
    super.dispose();
  }

  bool _isActive(int generation) =>
      mounted && widget.isCurrent() && generation == _runGeneration;

  Future<void> _loadPendingAction() async {
    final gen = _runGeneration;
    try {
      final pending = await controller.readPendingAction();
      if (!_isActive(gen)) return;
      if (pending != null) {
        setState(() {
          _pendingAction = pending;
          receipt = pending.toLocalReceipt();
          _fromLocalLedger = true;
          _lastOperation ??= pending.operation;
        });
      }
    } catch (_) {
      // Stale admission or unavailable prefs: leave clean initial state.
    }
  }

  void _startElapsedTimer(int generation) {
    _stopElapsedTimer();
    _elapsedSeconds = 0;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isActive(generation) || !busy) {
        timer.cancel();
        return;
      }
      setState(() => _elapsedSeconds++);
    });
  }

  void _stopElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  bool get _voiceEligible =>
      receipt == null &&
      inspection?.state == MaintenanceState.inspected &&
      inspection?.voiceCooperation == MaintenanceVoiceCooperation.available;

  bool get _canRestoreVoice {
    final current = receipt;
    if (current == null || _fromLocalLedger || !current.voiceWasRunning) {
      return false;
    }
    final pausedOrStopped =
        current.voiceState == MaintenanceVoiceState.paused ||
        current.voiceState == MaintenanceVoiceState.stopped;
    if (!pausedOrStopped) return false;
    return current.state == MaintenanceState.ready ||
        current.state == MaintenanceState.coreVerifiedAwaitingVoiceRestore ||
        current.state == MaintenanceState.rolledBackRunning ||
        current.state == MaintenanceState.staged ||
        current.state == MaintenanceState.voiceStoppedStaging;
  }

  bool get _isCancelVoiceRestore {
    final s = receipt?.state;
    return s == MaintenanceState.staged ||
        s == MaintenanceState.voiceStoppedStaging;
  }

  bool get _canReconcileVoice {
    if (receipt?.state != MaintenanceState.unknown) return false;
    if (_pendingAction?.canReconcileVoice == true) return true;
    final op = _pendingAction?.operation ?? _lastOperation;
    return (receipt?.voiceWasRunning ?? false) &&
        (op == MaintenanceOperation.stageWithVoice ||
            op == MaintenanceOperation.restoreVoice);
  }

  bool get _showVoiceStep =>
      voiceConsent ||
      (receipt?.voiceWasRunning ?? false) ||
      (_pendingAction?.voiceWasRunning ?? false);

  NgColors _colors(BuildContext context) =>
      Theme.of(context).extension<NgColors>() ??
      NgColors.build(Theme.of(context).brightness, NgAccent.blue, false, false);

  Future<void> run(MaintenanceOperation operation) async {
    if (busy || _inFlight || !widget.isCurrent()) return;
    _inFlight = true;
    final gen = ++_runGeneration;
    try {
      await _ledgerLoadFuture;
      if (!mounted || !_isActive(gen)) return;
      if (_pendingAction != null && operation == MaintenanceOperation.inspect) {
        return;
      }

      final capturedInspection = inspection;
      final capturedVoiceConsent =
          operation == MaintenanceOperation.stageWithVoice && voiceConsent;
      if (operation == MaintenanceOperation.stageWithVoice &&
          (!capturedVoiceConsent ||
              capturedInspection == null ||
              capturedInspection.voiceCooperation !=
                  MaintenanceVoiceCooperation.available)) {
        return;
      }

      final l = context.sharedL10n;
      final login = widget.promptLogin != null
          ? await widget.promptLogin!(context)
          : await showDialog<SshLogin>(
              context: context,
              builder: (_) => SshTerminalDialog(
                title: _operationTitle(l, operation),
                body: l.maintenance_ux_ssh_body(widget.gatewayHost),
                initialHost: widget.gatewayHost,
                initialPort: _lastPort ?? _pendingAction?.sshPort ?? 22,
                initialUser: _lastUser ?? _pendingAction?.sshUser,
                initialPin: _lastPin ?? _pendingAction?.sshFingerprint,
                fingerprintOptional: true,
                hostHelperText: l.maintenance_ux_ssh_host_helper(
                  widget.gatewayHost,
                ),
              ),
            );
      if (!mounted || login == null || !_isActive(gen)) return;

      // Remember only non-secret fields for this screen instance.
      _lastPort = login.port > 0 ? login.port : _lastPort;
      if (login.user.isNotEmpty) _lastUser = login.user;
      if (login.pin.isNotEmpty) _lastPin = login.pin;

      final pin = await _resolveHostKey(l, login, operation);
      if (pin == null || !mounted || !_isActive(gen)) return;

      final targetHost = ManagedServerHost(
        login.host.trim(),
        login.port,
        login.user.trim(),
        pin,
      );

      if (operation == MaintenanceOperation.stageWithVoice &&
          capturedInspection?.hostIdentity != targetHost.identity) {
        setState(() {
          inspection = null;
          voiceConsent = false;
          _lastOperation = operation;
          _lastPhase = MaintenancePhase.preparing;
          _failure = MaintenanceFailure(
            category: MaintenanceErrorCategory.targetOrLedgerChanged,
            code: 'target_changed',
            operation: operation,
            phase: MaintenancePhase.preparing,
            mayHaveExecutedRemotely: false,
            occurredAt: DateTime.now(),
          );
        });
        return;
      }

      final agreed = await _confirmOperation(
        l,
        operation: operation,
        target: '${targetHost.user}@${targetHost.host}:${targetHost.port}',
      );
      if (agreed != true || !_isActive(gen)) return;

      MaintenancePhase? latestPhase;
      setState(() {
        busy = true;
        _failure = null;
        _lastOperation = operation;
        _lastPhase = MaintenancePhase.preparing;
        _progress = MaintenanceProgress(
          operation: operation,
          phase: MaintenancePhase.preparing,
          startedAt: DateTime.now(),
          phaseStartedAt: DateTime.now(),
        );
      });
      _startElapsedTimer(gen);

      try {
        final result = await controller.run(
          operation: operation,
          host: targetHost,
          password: login.password,
          consent: true,
          voiceConsent: capturedVoiceConsent,
          verifiedInspection: operation == MaintenanceOperation.stageWithVoice
              ? capturedInspection
              : null,
          onProgress: (update) {
            latestPhase = update.phase;
            if (!_isActive(gen)) return;
            setState(() {
              _progress = update;
              _lastPhase = update.phase;
            });
          },
        );
        if (!_isActive(gen)) return;
        final latestPending = await _safeReadPending();
        if (!_isActive(gen)) return;
        final observedAt = DateTime.now();
        setState(() {
          _lastObservedAt = observedAt;
          _pendingAction = latestPending;
          _fromLocalLedger = false;
          if (operation == MaintenanceOperation.inspect) {
            inspection = result;
            voiceConsent = false;
            _failure = null;
          } else {
            inspection = null;
            voiceConsent = false;
            if (result.state == MaintenanceState.newActionReady) {
              receipt = null;
              _pendingAction = null;
              _failure = null;
            } else {
              receipt = result;
              _failure = result.state == MaintenanceState.unknown
                  ? MaintenanceFailure(
                      category:
                          MaintenanceErrorCategory.remoteDispatchUncertain,
                      code: result.reason ?? 'remote_result_uncertain',
                      operation: operation,
                      phase: latestPhase ?? _lastPhase,
                      mayHaveExecutedRemotely: true,
                      occurredAt: observedAt,
                    )
                  : null;
            }
          }
        });
      } catch (error) {
        if (!_isActive(gen)) return;
        final classified = classifyMaintenanceError(
          error,
          operation: operation,
          phase: latestPhase ?? _lastPhase,
          gatewayHost: widget.gatewayHost,
        );
        final latestPending = await _safeReadPending();
        if (!_isActive(gen)) return;
        setState(() {
          _failure = classified;
          _pendingAction = latestPending;
          if (latestPending != null) {
            receipt = latestPending.toLocalReceipt();
            _fromLocalLedger = latestPending.uncertain ? false : true;
          }
        });
      } finally {
        _stopElapsedTimer();
        if (mounted && gen == _runGeneration) {
          setState(() {
            busy = false;
            _progress = null;
          });
        }
      }
    } finally {
      _inFlight = false;
    }
  }

  Future<MaintenancePendingAction?> _safeReadPending() async {
    try {
      return await controller.readPendingAction();
    } catch (_) {
      return _pendingAction;
    }
  }

  Future<bool?> _confirmOperation(
    AppLocalizations l, {
    required MaintenanceOperation operation,
    required String target,
  }) {
    final c = _colors(context);
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_operationTitle(l, operation)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_confirmBody(l, operation)),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.stroke),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.maintenance_ux_confirm_target(target),
                      textDirection: TextDirection.ltr,
                      style: NgType.caption.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${shortMaintenanceHash(maintenanceBase)} → ${shortMaintenanceHash(maintenanceSource)}',
                      textDirection: TextDirection.ltr,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.rel_ops_host_cancel),
          ),
          FilledButton(
            key: const Key('maintenance-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_operationButtonLabel(l, operation)),
          ),
        ],
      ),
    );
  }

  Future<void> _copyDiagnosticReport(AppLocalizations l) async {
    final report = formatMaintenanceDiagnosticReport(
      gatewayHost: widget.gatewayHost,
      operation: _lastOperation,
      phase: _lastPhase,
      receipt: receipt,
      inspection: inspection,
      pendingAction: _pendingAction,
      failure: _failure,
      recordedAt: _failure?.occurredAt ?? _lastObservedAt,
    );
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l.maintenance_ux_diagnostic_copied)),
      );
  }

  String _formatClock(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  String _operationTitle(
    AppLocalizations l,
    MaintenanceOperation op,
  ) => switch (op) {
    MaintenanceOperation.inspect => l.maintenance_ux_cta_check,
    MaintenanceOperation.stage => l.maintenance_ux_cta_prepare,
    MaintenanceOperation.stageWithVoice => l.maintenance_ux_cta_prepare_voice,
    MaintenanceOperation.apply => l.maintenance_ux_cta_install,
    MaintenanceOperation.activate => l.maintenance_ux_cta_restart,
    MaintenanceOperation.rollback => l.maintenance_ux_cta_rollback,
    MaintenanceOperation.activateRollback => l.maintenance_ux_cta_restart_old,
    MaintenanceOperation.restoreVoice =>
      _isCancelVoiceRestore
          ? l.maintenance_ux_cta_cancel_voice
          : l.maintenance_ux_cta_restore_voice,
    MaintenanceOperation.reconcileVoice => l.maintenance_ux_cta_reconcile_voice,
    MaintenanceOperation.renew => l.maintenance_ux_cta_finish,
    MaintenanceOperation.receipt => l.maintenance_ux_cta_check_status,
  };

  String _operationButtonLabel(AppLocalizations l, MaintenanceOperation op) =>
      _operationTitle(l, op);

  String _confirmBody(AppLocalizations l, MaintenanceOperation op) =>
      switch (op) {
        MaintenanceOperation.inspect => l.maintenance_ux_confirm_inspect,
        MaintenanceOperation.stage => l.maintenance_ux_confirm_stage,
        MaintenanceOperation.stageWithVoice =>
          l.maintenance_ux_confirm_stage_voice,
        MaintenanceOperation.apply => l.maintenance_ux_confirm_apply,
        MaintenanceOperation.activate => l.maintenance_ux_confirm_activate,
        MaintenanceOperation.rollback => l.maintenance_ux_confirm_rollback,
        MaintenanceOperation.activateRollback =>
          l.maintenance_ux_confirm_restart_old,
        MaintenanceOperation.restoreVoice =>
          _isCancelVoiceRestore
              ? l.maintenance_ux_confirm_cancel_voice
              : l.maintenance_ux_confirm_restore_voice,
        MaintenanceOperation.reconcileVoice =>
          l.maintenance_ux_confirm_reconcile_voice,
        MaintenanceOperation.renew => l.maintenance_ux_confirm_renew,
        MaintenanceOperation.receipt => l.maintenance_ux_confirm_receipt,
      };

  /// The host key to pin for [login]: the one typed in, else the key the
  /// server presents when the gateway vouches for it or it was approved here
  /// before, else the user's one-time approval. Null stops the operation (a
  /// failure is shown when there is something to say). The real connection
  /// still refuses every other key.
  Future<String?> _resolveHostKey(
    AppLocalizations l,
    SshLogin login,
    MaintenanceOperation operation,
  ) async {
    final host = login.host.trim();
    final port = login.port;
    final manual = login.pin.trim();
    // Malformed details are reported by the normal validation, not probed.
    if (manual.isNotEmpty || host.isEmpty || port < 1 || port > 65535) {
      return manual;
    }
    void fail(MaintenanceErrorCategory category, String code) {
      if (!mounted) return;
      setState(() {
        _lastOperation = operation;
        _lastPhase = MaintenancePhase.connecting;
        _failure = MaintenanceFailure(
          category: category,
          code: code,
          operation: operation,
          phase: MaintenancePhase.connecting,
          mayHaveExecutedRemotely: false,
          occurredAt: DateTime.now(),
        );
      });
    }

    final sameHost = host.toLowerCase() == widget.gatewayHost.toLowerCase();
    final resolver = widget.hostKeyResolver ?? const HostKeyResolver();
    final result = await resolver.resolve(
      host: host,
      port: port,
      manualFingerprint: '',
      gatewayKeys: sameHost ? widget.gatewayHostKeys : null,
    );
    if (!mounted) return null;
    switch (result) {
      case HostKeyTrusted(:final fingerprint):
        return fingerprint;
      case HostKeyUnreachable():
        fail(MaintenanceErrorCategory.connectionFailed, 'host_key_unreachable');
        return null;
      case HostKeyMismatch(:final againstGateway):
        fail(
          MaintenanceErrorCategory.hostKeyMismatch,
          againstGateway ? 'host_key_gateway_mismatch' : 'host_key_changed',
        );
        return null;
      case HostKeyNeedsConfirmation(:final fingerprint):
        final trusted = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            key: const Key('maintenance-trust-host-key'),
            title: Text(l.maintenance_ux_trust_title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.maintenance_ux_trust_body(host)),
                  const SizedBox(height: 10),
                  SelectableText(
                    fingerprint,
                    textDirection: TextDirection.ltr,
                    style: NgType.code,
                  ),
                  const SizedBox(height: 10),
                  Text(l.maintenance_ux_trust_note),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.rel_ops_term_cancel),
              ),
              FilledButton(
                key: const Key('maintenance-trust-host-key-accept'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.maintenance_ux_trust_accept),
              ),
            ],
          ),
        );
        if (trusted != true || !mounted) return null;
        await resolver.store.remember(host, port, fingerprint);
        return fingerprint;
    }
  }

  String _phaseLabel(AppLocalizations l, MaintenancePhase phase) =>
      switch (phase) {
        MaintenancePhase.preparing => l.maintenance_ux_phase_preparing,
        MaintenancePhase.connecting => l.maintenance_ux_phase_connecting,
        MaintenancePhase.sendingRequest => l.maintenance_ux_phase_sending,
        MaintenancePhase.waitingServerResult => l.maintenance_ux_phase_waiting,
        MaintenancePhase.verifyingRuntime => l.maintenance_ux_phase_verifying,
      };

  String _reasonText(AppLocalizations l, String? code) =>
      switch (classifyBackendReason(code)) {
        MaintenanceBackendReasonGroup.busy => l.maintenance_ux_reason_busy,
        MaintenanceBackendReasonGroup.otherGateway =>
          l.maintenance_ux_reason_other_gateway,
        MaintenanceBackendReasonGroup.unsupportedEnvironment =>
          l.maintenance_ux_reason_unsupported_env,
        MaintenanceBackendReasonGroup.baselineMismatch =>
          l.maintenance_ux_reason_baseline,
        MaintenanceBackendReasonGroup.lifecycleUnconfirmed =>
          l.maintenance_ux_reason_lifecycle,
        MaintenanceBackendReasonGroup.voiceUnavailable =>
          l.maintenance_ux_reason_voice_unavail,
        MaintenanceBackendReasonGroup.genericRefusal =>
          l.maintenance_ux_reason_generic,
      };

  (String title, String body) _failureCopy(
    AppLocalizations l,
    MaintenanceFailure failure,
  ) => switch (failure.category) {
    MaintenanceErrorCategory.wrongGatewayHost => (
      l.maintenance_ux_err_wrong_host_title,
      l.maintenance_ux_err_wrong_host_body(
        failure.requiredHost ?? widget.gatewayHost,
      ),
    ),
    MaintenanceErrorCategory.invalidSshDetails => (
      l.maintenance_ux_err_invalid_ssh_title,
      l.maintenance_ux_err_invalid_ssh_body,
    ),
    MaintenanceErrorCategory.missingPassword => (
      l.maintenance_ux_err_missing_password_title,
      l.maintenance_ux_err_missing_password_body,
    ),
    MaintenanceErrorCategory.hostKeyMismatch => (
      l.maintenance_ux_err_host_key_title,
      switch (failure.code) {
        'host_key_gateway_mismatch' =>
          l.maintenance_ux_err_host_key_gateway_body,
        'host_key_changed' => l.maintenance_ux_err_host_key_changed_body,
        _ => l.maintenance_ux_err_host_key_body,
      },
    ),
    MaintenanceErrorCategory.authFailed => (
      l.maintenance_ux_err_auth_title,
      l.maintenance_ux_err_auth_body,
    ),
    MaintenanceErrorCategory.connectionFailed => (
      l.maintenance_ux_err_connection_title,
      failure.mayHaveExecutedRemotely
          ? l.maintenance_ux_err_connection_body_uncertain
          : l.maintenance_ux_err_connection_body_readonly,
    ),
    MaintenanceErrorCategory.timeout => (
      l.maintenance_ux_err_timeout_title,
      failure.mayHaveExecutedRemotely
          ? l.maintenance_ux_err_timeout_body_uncertain
          : l.maintenance_ux_err_timeout_body_readonly,
    ),
    MaintenanceErrorCategory.serverBusy => (
      l.maintenance_ux_badge_busy,
      l.maintenance_ux_state_busy_body,
    ),
    MaintenanceErrorCategory.unsupportedTarget => (
      l.maintenance_ux_badge_blocked,
      l.maintenance_ux_state_unsupported_body,
    ),
    MaintenanceErrorCategory.targetOrLedgerChanged => (
      l.maintenance_ux_err_target_changed_title,
      l.maintenance_ux_err_target_changed_body,
    ),
    MaintenanceErrorCategory.differentReleasePending => (
      l.maintenance_ux_err_diff_release_title,
      l.maintenance_ux_err_diff_release_body,
    ),
    MaintenanceErrorCategory.pendingActionBlocked => (
      l.maintenance_ux_err_blocked_title,
      l.maintenance_ux_err_blocked_body,
    ),
    MaintenanceErrorCategory.voiceNotRestored => (
      l.maintenance_ux_err_voice_not_restored_title,
      l.maintenance_ux_err_voice_not_restored_body,
    ),
    MaintenanceErrorCategory.unverifiedRuntime => (
      l.maintenance_ux_err_unverified_title,
      l.maintenance_ux_err_unverified_body,
    ),
    MaintenanceErrorCategory.malformedReceipt => (
      l.maintenance_ux_err_malformed_title,
      failure.mayHaveExecutedRemotely
          ? l.maintenance_ux_err_malformed_body_uncertain
          : l.maintenance_ux_err_malformed_body_readonly,
    ),
    MaintenanceErrorCategory.remoteDispatchUncertain => (
      l.maintenance_ux_badge_uncertain,
      l.maintenance_ux_state_unknown_body,
    ),
    MaintenanceErrorCategory.staleSession => (
      l.maintenance_ux_err_stale_title,
      l.maintenance_ux_err_stale_body,
    ),
    MaintenanceErrorCategory.unknownError => (
      l.maintenance_ux_err_unknown_title,
      failure.mayHaveExecutedRemotely
          ? l.maintenance_ux_err_unknown_body_uncertain
          : l.maintenance_ux_err_unknown_body_readonly,
    ),
  };

  (String label, _BadgeTone tone, IconData icon) _statusBadge(
    AppLocalizations l,
  ) {
    if (busy) {
      return (
        l.maintenance_ux_badge_checking,
        _BadgeTone.accent,
        Icons.sync_rounded,
      );
    }
    if (_fromLocalLedger && receipt != null) {
      return (
        l.maintenance_ux_badge_uncertain,
        _BadgeTone.warning,
        Icons.history_rounded,
      );
    }
    final state = receipt?.state;
    if (state != null) {
      return switch (state) {
        MaintenanceState.staged => (
          l.maintenance_ux_badge_prepared,
          _BadgeTone.accent,
          Icons.inventory_2_outlined,
        ),
        MaintenanceState.voiceStoppedStaging => (
          l.maintenance_ux_badge_voice_paused,
          _BadgeTone.warning,
          Icons.mic_off_outlined,
        ),
        MaintenanceState.appliedAwaitingActivation => (
          l.maintenance_ux_badge_restart_required,
          _BadgeTone.warning,
          Icons.restart_alt_rounded,
        ),
        MaintenanceState.activatedAwaitingFeature => (
          l.maintenance_ux_badge_awaiting_verify,
          _BadgeTone.warning,
          Icons.hourglass_top_rounded,
        ),
        MaintenanceState.coreVerifiedAwaitingVoiceRestore => (
          l.maintenance_ux_badge_voice_paused,
          _BadgeTone.warning,
          Icons.mic_off_outlined,
        ),
        MaintenanceState.ready => (
          l.maintenance_ux_badge_updated,
          _BadgeTone.success,
          Icons.check_circle_outline_rounded,
        ),
        MaintenanceState.rolledBackStopped => (
          l.maintenance_ux_badge_rolled_back,
          _BadgeTone.warning,
          Icons.undo_rounded,
        ),
        MaintenanceState.rolledBackRunning => (
          l.maintenance_ux_badge_rolled_back,
          _BadgeTone.neutral,
          Icons.undo_rounded,
        ),
        MaintenanceState.cancelledVoiceRestored => (
          l.maintenance_ux_badge_cancelled,
          _BadgeTone.neutral,
          Icons.cancel_outlined,
        ),
        MaintenanceState.refused => (
          l.maintenance_ux_badge_blocked,
          _BadgeTone.danger,
          Icons.block_rounded,
        ),
        MaintenanceState.unknown ||
        MaintenanceState.inspected ||
        MaintenanceState.terminalVerified ||
        MaintenanceState.newActionReady => (
          l.maintenance_ux_badge_uncertain,
          _BadgeTone.warning,
          Icons.help_outline_rounded,
        ),
      };
    }
    if (inspection case final inspected?) {
      return switch (inspected.voiceCooperation) {
        MaintenanceVoiceCooperation.notNeeded ||
        MaintenanceVoiceCooperation.available => (
          l.maintenance_ux_badge_ready_to_prepare,
          _BadgeTone.success,
          Icons.verified_outlined,
        ),
        MaintenanceVoiceCooperation.busy => (
          l.maintenance_ux_badge_busy,
          _BadgeTone.warning,
          Icons.schedule_rounded,
        ),
        MaintenanceVoiceCooperation.unsupported || null => (
          l.maintenance_ux_badge_blocked,
          _BadgeTone.danger,
          Icons.error_outline_rounded,
        ),
      };
    }
    if (_failure != null) {
      return (
        l.maintenance_ux_badge_blocked,
        _BadgeTone.danger,
        Icons.error_outline_rounded,
      );
    }
    return (
      l.maintenance_ux_badge_not_checked,
      _BadgeTone.neutral,
      Icons.radio_button_unchecked_rounded,
    );
  }

  List<(String label, _StepStatus status)> _steps(AppLocalizations l) {
    final activeOp = _progress?.operation;
    final state = receipt?.state;
    final inspected = inspection;
    final inspectPassed =
        inspected?.state == MaintenanceState.inspected &&
        (inspected?.voiceCooperation == MaintenanceVoiceCooperation.notNeeded ||
            inspected?.voiceCooperation ==
                MaintenanceVoiceCooperation.available);
    final inspectBlocked =
        inspected?.state == MaintenanceState.inspected && !inspectPassed;

    _StepStatus checkStatus;
    _StepStatus prepareStatus;
    _StepStatus installStatus;
    _StepStatus restartStatus;
    _StepStatus voiceStatus;

    if (busy && activeOp == MaintenanceOperation.inspect) {
      checkStatus = _StepStatus.running;
      prepareStatus = _StepStatus.pending;
      installStatus = _StepStatus.pending;
      restartStatus = _StepStatus.pending;
      voiceStatus = _StepStatus.pending;
    } else if (_fromLocalLedger && state != null) {
      checkStatus = _StepStatus.completed;
      prepareStatus = state == MaintenanceState.unknown
          ? _StepStatus.blocked
          : _StepStatus.completed;
      installStatus =
          (state == MaintenanceState.appliedAwaitingActivation ||
              state == MaintenanceState.activatedAwaitingFeature ||
              state == MaintenanceState.coreVerifiedAwaitingVoiceRestore ||
              state == MaintenanceState.ready)
          ? _StepStatus.completed
          : (state == MaintenanceState.unknown
                ? _StepStatus.blocked
                : _StepStatus.pending);
      restartStatus =
          (state == MaintenanceState.coreVerifiedAwaitingVoiceRestore ||
              state == MaintenanceState.ready)
          ? _StepStatus.completed
          : _StepStatus.blocked;
      voiceStatus = receipt?.voiceState == MaintenanceVoiceState.restored
          ? _StepStatus.completed
          : _StepStatus.blocked;
    } else if (state == null) {
      checkStatus = inspectPassed
          ? _StepStatus.completed
          : (inspectBlocked || _failure != null
                ? _StepStatus.blocked
                : _StepStatus.current);
      prepareStatus =
          busy &&
              (activeOp == MaintenanceOperation.stage ||
                  activeOp == MaintenanceOperation.stageWithVoice)
          ? _StepStatus.running
          : (inspectPassed ? _StepStatus.current : _StepStatus.pending);
      installStatus = _StepStatus.pending;
      restartStatus = _StepStatus.pending;
      voiceStatus = _StepStatus.pending;
    } else {
      checkStatus = _StepStatus.completed;
      switch (state) {
        case MaintenanceState.staged:
          prepareStatus = _StepStatus.completed;
          installStatus = busy && activeOp == MaintenanceOperation.apply
              ? _StepStatus.running
              : _StepStatus.current;
          restartStatus = _StepStatus.pending;
          voiceStatus = _StepStatus.pending;
        case MaintenanceState.voiceStoppedStaging:
          prepareStatus = _StepStatus.blocked;
          installStatus = _StepStatus.pending;
          restartStatus = _StepStatus.pending;
          voiceStatus = busy && activeOp == MaintenanceOperation.restoreVoice
              ? _StepStatus.running
              : _StepStatus.current;
        case MaintenanceState.appliedAwaitingActivation:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.completed;
          restartStatus = busy && activeOp == MaintenanceOperation.activate
              ? _StepStatus.running
              : _StepStatus.current;
          voiceStatus = _StepStatus.pending;
        case MaintenanceState.activatedAwaitingFeature:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.completed;
          restartStatus = busy && activeOp == MaintenanceOperation.receipt
              ? _StepStatus.running
              : _StepStatus.blocked;
          voiceStatus = _StepStatus.pending;
        case MaintenanceState.coreVerifiedAwaitingVoiceRestore:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.completed;
          restartStatus = _StepStatus.completed;
          voiceStatus = busy && activeOp == MaintenanceOperation.restoreVoice
              ? _StepStatus.running
              : _StepStatus.current;
        case MaintenanceState.ready:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.completed;
          restartStatus = _StepStatus.completed;
          voiceStatus = _StepStatus.completed;
        case MaintenanceState.rolledBackStopped:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.blocked;
          restartStatus =
              busy && activeOp == MaintenanceOperation.activateRollback
              ? _StepStatus.running
              : _StepStatus.current;
          voiceStatus = _StepStatus.pending;
        case MaintenanceState.rolledBackRunning:
          prepareStatus = _StepStatus.completed;
          installStatus = _StepStatus.blocked;
          restartStatus = _StepStatus.blocked;
          voiceStatus = _canRestoreVoice
              ? (busy && activeOp == MaintenanceOperation.restoreVoice
                    ? _StepStatus.running
                    : _StepStatus.current)
              : _StepStatus.completed;
        case MaintenanceState.cancelledVoiceRestored:
          prepareStatus = _StepStatus.blocked;
          installStatus = _StepStatus.pending;
          restartStatus = _StepStatus.pending;
          voiceStatus = _StepStatus.completed;
        case MaintenanceState.refused:
        case MaintenanceState.unknown:
        case MaintenanceState.inspected:
        case MaintenanceState.terminalVerified:
        case MaintenanceState.newActionReady:
          prepareStatus = _StepStatus.blocked;
          installStatus = _StepStatus.blocked;
          restartStatus = _StepStatus.blocked;
          voiceStatus = _StepStatus.blocked;
      }
    }

    return [
      (l.maintenance_ux_step_check, checkStatus),
      (l.maintenance_ux_step_prepare, prepareStatus),
      (l.maintenance_ux_step_install, installStatus),
      (l.maintenance_ux_step_restart, restartStatus),
      if (_showVoiceStep) (l.maintenance_ux_step_restore_voice, voiceStatus),
    ];
  }

  ({Key key, String label, MaintenanceOperation operation}) _primaryAction(
    AppLocalizations l,
  ) {
    if (_fromLocalLedger && receipt != null) {
      return (
        key: const Key('maintenance-receipt'),
        label: l.maintenance_ux_cta_check_status,
        operation: MaintenanceOperation.receipt,
      );
    }
    final state = receipt?.state;
    if (state == null) {
      final inspected = inspection;
      if (inspected != null && inspected.state == MaintenanceState.inspected) {
        if (inspected.voiceCooperation ==
                MaintenanceVoiceCooperation.notNeeded ||
            inspected.voiceCooperation ==
                MaintenanceVoiceCooperation.available) {
          final withVoice = _voiceEligible && voiceConsent;
          return (
            key: const Key('maintenance-stage'),
            label: withVoice
                ? l.maintenance_ux_cta_prepare_voice
                : l.maintenance_ux_cta_prepare,
            operation: withVoice
                ? MaintenanceOperation.stageWithVoice
                : MaintenanceOperation.stage,
          );
        }
        return (
          key: const Key('maintenance-inspect'),
          label: l.maintenance_ux_cta_check_again,
          operation: MaintenanceOperation.inspect,
        );
      }
      return (
        key: const Key('maintenance-inspect'),
        label: _failure != null
            ? l.maintenance_ux_cta_check_again
            : l.maintenance_ux_cta_check,
        operation: MaintenanceOperation.inspect,
      );
    }

    return switch (state) {
      MaintenanceState.staged => (
        key: const Key('maintenance-apply'),
        label: l.maintenance_ux_cta_install,
        operation: MaintenanceOperation.apply,
      ),
      MaintenanceState.voiceStoppedStaging => (
        key: const Key('maintenance-restore-voice'),
        label: l.maintenance_ux_cta_cancel_voice,
        operation: MaintenanceOperation.restoreVoice,
      ),
      MaintenanceState.appliedAwaitingActivation => (
        key: const Key('maintenance-activate'),
        label: l.maintenance_ux_cta_restart,
        operation: MaintenanceOperation.activate,
      ),
      MaintenanceState.activatedAwaitingFeature => (
        key: const Key('maintenance-receipt'),
        label: l.maintenance_ux_cta_check_status,
        operation: MaintenanceOperation.receipt,
      ),
      MaintenanceState.coreVerifiedAwaitingVoiceRestore => (
        key: const Key('maintenance-restore-voice'),
        label: l.maintenance_ux_cta_restore_voice,
        operation: MaintenanceOperation.restoreVoice,
      ),
      MaintenanceState.rolledBackStopped => (
        key: const Key('maintenance-restart-old'),
        label: l.maintenance_ux_cta_restart_old,
        operation: MaintenanceOperation.activateRollback,
      ),
      MaintenanceState.rolledBackRunning when _canRestoreVoice => (
        key: const Key('maintenance-restore-voice'),
        label: l.maintenance_ux_cta_restore_voice,
        operation: MaintenanceOperation.restoreVoice,
      ),
      MaintenanceState.ready ||
      MaintenanceState.rolledBackRunning ||
      MaintenanceState.cancelledVoiceRestored => (
        key: const Key('maintenance-new-action'),
        label: l.maintenance_ux_cta_finish,
        operation: MaintenanceOperation.renew,
      ),
      MaintenanceState.refused ||
      MaintenanceState.unknown ||
      MaintenanceState.inspected ||
      MaintenanceState.terminalVerified ||
      MaintenanceState.newActionReady => (
        key: const Key('maintenance-receipt'),
        label: l.maintenance_ux_cta_check_status,
        operation: MaintenanceOperation.receipt,
      ),
    };
  }

  ({Key key, String label, MaintenanceOperation operation})? _secondaryAction(
    AppLocalizations l,
  ) {
    if (_fromLocalLedger && receipt != null) {
      if (_canReconcileVoice) {
        return (
          key: const Key('maintenance-reconcile-voice'),
          label: l.maintenance_ux_cta_reconcile_voice,
          operation: MaintenanceOperation.reconcileVoice,
        );
      }
      return null;
    }
    final state = receipt?.state;
    if (state == null) {
      final inspected = inspection;
      if (inspected != null &&
          inspected.state == MaintenanceState.inspected &&
          (inspected.voiceCooperation ==
                  MaintenanceVoiceCooperation.notNeeded ||
              inspected.voiceCooperation ==
                  MaintenanceVoiceCooperation.available)) {
        return (
          key: const Key('maintenance-inspect'),
          label: l.maintenance_ux_cta_recheck,
          operation: MaintenanceOperation.inspect,
        );
      }
      return null;
    }
    if (state == MaintenanceState.staged && _canRestoreVoice) {
      return (
        key: const Key('maintenance-restore-voice'),
        label: l.maintenance_ux_cta_cancel_voice,
        operation: MaintenanceOperation.restoreVoice,
      );
    }
    if (state == MaintenanceState.unknown && _canReconcileVoice) {
      return (
        key: const Key('maintenance-reconcile-voice'),
        label: l.maintenance_ux_cta_reconcile_voice,
        operation: MaintenanceOperation.reconcileVoice,
      );
    }
    return null;
  }

  (Color fg, Color bg) _toneColors(NgColors c, _BadgeTone tone) =>
      switch (tone) {
        _BadgeTone.neutral => (c.text2, c.surface2),
        _BadgeTone.accent => (c.accentText, c.accentSoft),
        _BadgeTone.success => (c.success, c.successSoft),
        _BadgeTone.warning => (c.warning, c.warningSoft),
        _BadgeTone.danger => (c.danger, c.dangerSoft),
      };

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = _colors(context);
    final available = !busy && widget.isCurrent();
    final primary = _primaryAction(l);
    final secondary = _secondaryAction(l);
    final (badgeLabel, badgeTone, badgeIcon) = _statusBadge(l);
    final (badgeFg, badgeBg) = _toneColors(c, badgeTone);
    final showFailureCard =
        _failure != null &&
        !(receipt?.state == MaintenanceState.unknown &&
            _failure!.category ==
                MaintenanceErrorCategory.remoteDispatchUncertain);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        title: Text(l.maintenance_ux_title),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _buildHeaderCard(l, c, badgeLabel, badgeFg, badgeBg, badgeIcon),
            const SizedBox(height: 8),
            _buildStepperCard(l, c),
            if (busy) ...[const SizedBox(height: 8), _buildBusyCard(l, c)],
            if (showFailureCard) ...[
              const SizedBox(height: 8),
              _buildFailureCard(l, c, _failure!),
            ],
            const SizedBox(height: 8),
            _buildActionCard(l, c, available, primary, secondary),
            const SizedBox(height: 8),
            _buildDetailsCard(l, c, available, primary.operation),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(
    AppLocalizations l,
    NgColors c,
    String badgeLabel,
    Color badgeFg,
    Color badgeBg,
    IconData badgeIcon,
  ) {
    final String? observationText = _fromLocalLedger && _lastObservedAt == null
        ? l.maintenance_ux_saved_record_banner
        : _lastObservedAt != null
        ? l.maintenance_ux_last_checked(_formatClock(_lastObservedAt!))
        : null;
    final isLocalWarning = _fromLocalLedger && _lastObservedAt == null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.lg),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 14, color: badgeFg),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        badgeLabel,
                        style: NgType.caption.copyWith(
                          color: badgeFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                widget.gatewayHost,
                textDirection: TextDirection.ltr,
                style: NgType.code.copyWith(
                  color: c.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l.maintenance_ux_benefit,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          const SizedBox(height: 4),
          Text(
            l.maintenance_ux_how_it_works,
            key: const Key('maintenance-how-it-works'),
            style: NgType.caption.copyWith(color: c.text3),
          ),
          if (observationText != null) ...[
            const SizedBox(height: 4),
            Text(
              observationText,
              style: NgType.caption.copyWith(
                color: isLocalWarning ? c.warning : c.text3,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _stepDescription(AppLocalizations l, String label) {
    if (label == l.maintenance_ux_step_check) {
      return l.maintenance_ux_step_check_desc;
    }
    if (label == l.maintenance_ux_step_prepare) {
      return l.maintenance_ux_step_prepare_desc;
    }
    if (label == l.maintenance_ux_step_install) {
      return l.maintenance_ux_step_install_desc;
    }
    if (label == l.maintenance_ux_step_restart) {
      return l.maintenance_ux_step_restart_desc;
    }
    return null;
  }

  Widget _buildStepperCard(AppLocalizations l, NgColors c) {
    final items = _steps(l);
    // Say what the step at hand does, in plain words.
    final at = items.indexed
        .where(
          (e) =>
              e.$2.$2 == _StepStatus.running || e.$2.$2 == _StepStatus.current,
        )
        .firstOrNull;
    final description = at == null ? null : _stepDescription(l, at.$2.$1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.lg),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (index, step) in items.indexed)
                _buildStepChip(c, index + 1, step.$1, step.$2),
            ],
          ),
          if (at != null && description != null) ...[
            const SizedBox(height: 8),
            Text(
              '${at.$1 + 1}. ${at.$2.$1}: $description',
              key: const Key('maintenance-step-description'),
              style: NgType.caption.copyWith(color: c.text2),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepChip(
    NgColors c,
    int number,
    String label,
    _StepStatus status,
  ) {
    final (Color fg, Color bg, Color border, IconData icon) = switch (status) {
      _StepStatus.completed => (
        c.success,
        c.successSoft,
        c.success.withValues(alpha: 0.35),
        Icons.check_circle_rounded,
      ),
      _StepStatus.running => (
        c.accentText,
        c.accentSoft,
        c.accent.withValues(alpha: 0.45),
        Icons.sync_rounded,
      ),
      _StepStatus.current => (
        c.accentText,
        c.accentSoft,
        c.accent.withValues(alpha: 0.45),
        Icons.arrow_circle_right_outlined,
      ),
      _StepStatus.blocked => (
        c.warning,
        c.warningSoft,
        c.warning.withValues(alpha: 0.45),
        Icons.error_outline_rounded,
      ),
      _StepStatus.pending => (
        c.text3,
        c.surface2,
        c.stroke,
        Icons.radio_button_unchecked_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '$number. $label',
              style: NgType.caption.copyWith(
                color: fg,
                fontWeight:
                    status == _StepStatus.current ||
                        status == _StepStatus.running
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _elapsedLabel(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _buildBusyCard(AppLocalizations l, NgColors c) {
    final progress = _progress;
    final opTitle = progress != null
        ? _operationTitle(l, progress.operation)
        : l.maintenance_ux_badge_checking;
    final phase = progress?.phase ?? MaintenancePhase.preparing;
    final phaseText = _phaseLabel(l, phase);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('maintenance-busy-card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(NgRadii.lg),
          border: Border.all(color: c.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(opTitle, style: NgType.label.copyWith(color: c.text)),
            const SizedBox(height: 6),
            Text(phaseText, style: NgType.bodySmall.copyWith(color: c.text2)),
            const SizedBox(height: 10),
            // The same starfield bar as the context meter: filled to the
            // phase reached, with the elapsed time at its end.
            ContextUsageBar(
              key: const Key('maintenance-progress-bar'),
              value: (phase.index + 1) / MaintenancePhase.values.length,
              color: c.accent,
              backgroundColor: c.surface2,
              label: l.maintenance_ux_progress_step(
                phase.index + 1,
                MaintenancePhase.values.length,
              ),
              percent: _elapsedLabel(_elapsedSeconds),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFailureCard(
    AppLocalizations l,
    NgColors c,
    MaintenanceFailure failure,
  ) {
    final (title, body) = _failureCopy(l, failure);
    final isUncertain = failure.mayHaveExecutedRemotely;
    final fg = isUncertain ? c.warning : c.danger;
    final bg = isUncertain ? c.warningSoft : c.dangerSoft;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('maintenance-error-card'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(NgRadii.lg),
          border: Border.all(color: fg.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isUncertain
                      ? Icons.warning_amber_rounded
                      : Icons.error_outline_rounded,
                  size: 18,
                  color: fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: NgType.label.copyWith(color: fg)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(body, style: NgType.bodySmall.copyWith(color: c.text)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('maintenance-copy-diagnostic'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => unawaited(_copyDiagnosticReport(l)),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: Text(l.maintenance_ux_copy_diagnostic),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(
    AppLocalizations l,
    NgColors c,
    bool available,
    ({Key key, String label, MaintenanceOperation operation}) primary,
    ({Key key, String label, MaintenanceOperation operation})? secondary,
  ) {
    final isVerifiedReady =
        !_fromLocalLedger && receipt?.state == MaintenanceState.ready;
    final isVoiceAttention =
        !_fromLocalLedger &&
        (receipt?.state == MaintenanceState.coreVerifiedAwaitingVoiceRestore ||
            receipt?.state == MaintenanceState.voiceStoppedStaging ||
            (receipt?.state == MaintenanceState.staged && _canRestoreVoice));

    final cardBg = isVerifiedReady ? c.successSoft : c.surface;
    final cardBorder = isVerifiedReady
        ? c.success.withValues(alpha: 0.45)
        : isVoiceAttention
        ? c.warning.withValues(alpha: 0.45)
        : c.stroke;

    final narrative = _buildStateNarrative(l, c);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(NgRadii.lg),
          border: Border.all(color: cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...narrative,
            if (_voiceEligible) ...[
              const SizedBox(height: 10),
              Material(
                color: c.surface2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: c.stroke),
                ),
                clipBehavior: Clip.antiAlias,
                child: CheckboxListTile(
                  key: const Key('maintenance-voice-consent'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  value: voiceConsent,
                  onChanged: available
                      ? (value) {
                          if (!widget.isCurrent()) return;
                          setState(() => voiceConsent = value == true);
                        }
                      : null,
                  title: Text(
                    l.maintenance_voice_consent_checkbox,
                    style: NgType.bodySmall.copyWith(color: c.text),
                  ),
                ),
              ),
            ],
            if (narrative.isNotEmpty || _voiceEligible)
              const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: primary.key,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: available ? () => run(primary.operation) : null,
                child: Text(primary.label),
              ),
            ),
            if (secondary != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: secondary.key,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  onPressed: available ? () => run(secondary.operation) : null,
                  child: Text(secondary.label),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStateNarrative(AppLocalizations l, NgColors c) {
    if (_fromLocalLedger && receipt != null) {
      return [
        Text(
          l.maintenance_ux_state_pending_local_body,
          style: NgType.bodySmall.copyWith(color: c.text),
        ),
      ];
    }

    final current = receipt;
    if (current == null) {
      final inspected = inspection;
      if (inspected == null) {
        if (_failure != null) return const [];
        return [
          Text(
            l.maintenance_ux_not_checked_hint,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      }
      final reasons = inspected.readinessReasons
          .map((code) => _reasonText(l, code))
          .toSet()
          .toList();
      final body = switch (inspected.voiceCooperation) {
        MaintenanceVoiceCooperation.notNeeded =>
          l.maintenance_ux_state_ready_prepare_body,
        MaintenanceVoiceCooperation.available =>
          l.maintenance_ux_state_ready_prepare_voice_body,
        MaintenanceVoiceCooperation.busy => l.maintenance_ux_state_busy_body,
        MaintenanceVoiceCooperation.unsupported ||
        null => l.maintenance_ux_state_unsupported_body,
      };
      return [
        Text(body, style: NgType.bodySmall.copyWith(color: c.text)),
        for (final reason in reasons) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: c.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  reason,
                  style: NgType.bodySmall.copyWith(color: c.text2),
                ),
              ),
            ],
          ),
        ],
      ];
    }

    switch (current.state) {
      case MaintenanceState.staged:
        return [
          Text(
            l.maintenance_ux_state_staged_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          if (current.voiceWasRunning) ...[
            const SizedBox(height: 8),
            Text(
              l.maintenance_ux_state_staged_voice_note,
              style: NgType.bodySmall.copyWith(color: c.warning),
            ),
          ],
        ];
      case MaintenanceState.voiceStoppedStaging:
        return [
          Text(
            l.maintenance_ux_state_voice_stopped_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      case MaintenanceState.appliedAwaitingActivation:
        return [
          Text(
            l.maintenance_ux_state_applied_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          if (current.voiceWasRunning) ...[
            const SizedBox(height: 8),
            Text(
              l.maintenance_voice_paused,
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ],
        ];
      case MaintenanceState.activatedAwaitingFeature:
        return [
          Text(
            l.maintenance_ux_state_activated_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      case MaintenanceState.coreVerifiedAwaitingVoiceRestore:
        return [
          Text(
            l.maintenance_core_verified_awaiting_voice,
            style: NgType.label.copyWith(color: c.warning),
          ),
          const SizedBox(height: 6),
          Text(
            l.maintenance_ux_state_core_verified_voice_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      case MaintenanceState.ready:
        return [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 20, color: c.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.ng_core_handoff_supported,
                  style: NgType.label.copyWith(color: c.success),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l.maintenance_ux_state_ready_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          if (current.voiceWasRunning &&
              current.voiceState == MaintenanceVoiceState.restored) ...[
            const SizedBox(height: 6),
            Text(
              l.maintenance_ux_state_ready_voice_note,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
        ];
      case MaintenanceState.rolledBackStopped:
        return [
          Text(
            l.maintenance_ux_state_rolled_back_stopped_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      case MaintenanceState.rolledBackRunning:
        return [
          Text(
            l.maintenance_ux_state_rolled_back_running_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          if (_canRestoreVoice) ...[
            const SizedBox(height: 6),
            Text(
              l.maintenance_voice_paused,
              style: NgType.bodySmall.copyWith(color: c.warning),
            ),
          ],
        ];
      case MaintenanceState.cancelledVoiceRestored:
        return [
          Text(
            l.maintenance_ux_state_cancelled_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
      case MaintenanceState.refused:
        return [
          Text(
            l.maintenance_ux_state_refused_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          const SizedBox(height: 6),
          Text(
            _reasonText(l, current.reason),
            style: NgType.bodySmall.copyWith(color: c.danger),
          ),
        ];
      case MaintenanceState.unknown:
      case MaintenanceState.inspected:
      case MaintenanceState.terminalVerified:
      case MaintenanceState.newActionReady:
        return [
          Text(
            l.maintenance_ux_state_unknown_body,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
        ];
    }
  }

  Widget _buildDetailsCard(
    AppLocalizations l,
    NgColors c,
    bool available,
    MaintenanceOperation primaryOp,
  ) {
    final canRollback =
        !_fromLocalLedger &&
        receipt?.state == MaintenanceState.appliedAwaitingActivation;
    final canReadReceiptInDetails =
        receipt != null && primaryOp != MaintenanceOperation.receipt;
    final rawCode = _failure?.code ?? receipt?.reason;
    final actionId = receipt?.action ?? _pendingAction?.action;

    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NgRadii.lg),
        side: BorderSide(color: c.stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: const Key('maintenance-details-toggle'),
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          title: Text(
            l.maintenance_ux_details_title,
            style: NgType.bodySmall.copyWith(
              color: c.text2,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: [
            _detailRow(
              c,
              l.maintenance_ux_details_version,
              '${shortMaintenanceHash(maintenanceBase)} → ${shortMaintenanceHash(maintenanceSource)}\n'
              '$maintenanceBase\n$maintenanceSource\n$maintenancePayloadSha256',
            ),
            if (actionId != null && actionId.isNotEmpty)
              _detailRow(c, l.maintenance_ux_details_action_id, actionId),
            if (receipt != null)
              _detailRow(
                c,
                l.maintenance_ux_details_raw_state,
                '${receipt!.state.name}${receipt!.voiceWasRunning ? ' (voice: ${receipt!.voiceState.name})' : ''}',
              ),
            if (rawCode != null && rawCode.isNotEmpty)
              _detailRow(c, l.maintenance_ux_details_raw_code, rawCode),
            if (inspection != null && inspection!.readinessReasons.isNotEmpty)
              _detailRow(
                c,
                l.maintenance_ux_details_raw_code,
                inspection!.readinessReasons.join(', '),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('maintenance-copy-diagnostic-details'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => unawaited(_copyDiagnosticReport(l)),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(l.maintenance_ux_copy_diagnostic),
              ),
            ),
            if (canRollback || canReadReceiptInDetails) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l.maintenance_ux_details_recovery,
                  style: NgType.caption.copyWith(
                    color: c.text3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (canRollback)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('maintenance-rollback'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      foregroundColor: c.danger,
                    ),
                    onPressed: available
                        ? () => run(MaintenanceOperation.rollback)
                        : null,
                    child: Text(l.maintenance_ux_cta_rollback),
                  ),
                ),
              if (canRollback && canReadReceiptInDetails)
                const SizedBox(height: 8),
              if (canReadReceiptInDetails)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('maintenance-receipt'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: available
                        ? () => run(MaintenanceOperation.receipt)
                        : null,
                    child: Text(l.maintenance_ux_cta_check_status),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailRow(NgColors c, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: NgType.caption.copyWith(color: c.text3)),
        const SizedBox(height: 2),
        SelectableText(
          value,
          textDirection: TextDirection.ltr,
          style: NgType.code.copyWith(color: c.text2),
        ),
      ],
    ),
  );
}
