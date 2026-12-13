import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/managed_server_installer.dart';
import '../services/server_maintenance.dart';
import '../services/server_maintenance_release.dart';
import '../workspace/ssh_terminal_dialog.dart';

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
  });
  final String scope, gatewayHost;
  final bool Function() isCurrent;
  final Future<bool> Function(int pid, bool requireFeature) verifyRuntime;
  final ServerMaintenanceController? controller;
  final Future<SshLogin?> Function(BuildContext context)? promptLogin;

  @override
  State<ServerMaintenanceScreen> createState() =>
      _ServerMaintenanceScreenState();
}

class _ServerMaintenanceScreenState extends State<ServerMaintenanceScreen> {
  late final bool _ownsController = widget.controller == null;
  late final ServerMaintenanceController controller =
      widget.controller ??
      ServerMaintenanceController(
        scope: widget.scope,
        gatewayHost: widget.gatewayHost,
        isCurrent: () => mounted && widget.isCurrent(),
        verifyRuntime: widget.verifyRuntime,
      );
  MaintenanceReceipt? receipt;
  MaintenanceReceipt? inspection;
  bool voiceConsent = false;
  bool busy = false, failed = false;

  @override
  void dispose() {
    if (_ownsController) controller.close();
    super.dispose();
  }

  bool get _voiceEligible =>
      receipt == null &&
      inspection?.state == MaintenanceState.inspected &&
      inspection?.voiceCooperation == MaintenanceVoiceCooperation.available;

  bool get _canRestoreVoice {
    final current = receipt;
    if (current == null || !current.voiceWasRunning) return false;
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

  Future<void> run(MaintenanceOperation operation) async {
    if (busy || !widget.isCurrent()) return;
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
    final login = widget.promptLogin != null
        ? await widget.promptLogin!(context)
        : await showDialog<SshLogin>(
            context: context,
            builder: (_) =>
                SshTerminalDialog(title: context.sharedL10n.maintenance_title),
          );
    if (login == null || !mounted || !widget.isCurrent()) return;
    final targetHost = ManagedServerHost(
      login.host,
      login.port,
      login.user,
      login.pin,
    );
    if (operation == MaintenanceOperation.stageWithVoice &&
        capturedInspection?.hostIdentity != targetHost.identity) {
      setState(() {
        inspection = null;
        voiceConsent = false;
        failed = true;
      });
      return;
    }
    final l = context.sharedL10n;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.maintenance_title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(switch (operation) {
                MaintenanceOperation.inspect => l.maintenance_inspect_consent,
                MaintenanceOperation.stageWithVoice =>
                  l.maintenance_stage_voice_consent,
                MaintenanceOperation.apply => l.maintenance_apply_consent,
                MaintenanceOperation.activate => l.maintenance_activate_consent,
                MaintenanceOperation.rollback => l.maintenance_rollback,
                MaintenanceOperation.activateRollback =>
                  l.maintenance_restart_old_consent,
                MaintenanceOperation.restoreVoice =>
                  _isCancelVoiceRestore
                      ? l.maintenance_cancel_restore_voice_consent
                      : l.maintenance_restore_voice_consent,
                MaintenanceOperation.reconcileVoice =>
                  l.maintenance_reconcile_voice_consent,
                MaintenanceOperation.renew => l.maintenance_new_action_consent,
                _ => l.maintenance_body,
              }),
              const SizedBox(height: 16),
              SelectableText(
                '${login.user}@${login.host}:${login.port}\n${login.pin}\n'
                '$maintenanceBase → $maintenanceSource\n$maintenancePayloadSha256',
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
            child: Text(l.rel_ops_host_confirm),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted || !widget.isCurrent()) return;
    setState(() {
      busy = true;
      failed = false;
    });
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
      );
      if (mounted && widget.isCurrent()) {
        setState(() {
          if (operation == MaintenanceOperation.inspect) {
            inspection = result;
            voiceConsent = false;
          } else {
            inspection = null;
            voiceConsent = false;
            receipt = result.state == MaintenanceState.newActionReady
                ? null
                : result;
          }
        });
      }
    } catch (_) {
      if (mounted && widget.isCurrent()) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final state = receipt?.state;
    final available = !busy && widget.isCurrent();
    final canRenew =
        available &&
        (state == MaintenanceState.ready ||
            state == MaintenanceState.rolledBackRunning ||
            state == MaintenanceState.cancelledVoiceRestored) &&
        (!(receipt?.voiceWasRunning ?? false) ||
            receipt?.voiceState == MaintenanceVoiceState.restored);
    return Scaffold(
      appBar: AppBar(title: Text(l.maintenance_title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.maintenance_body),
          const SizedBox(height: 16),
          SelectableText(
            '$maintenanceBase → $maintenanceSource\n$maintenancePayloadSha256',
          ),
          if (busy) const LinearProgressIndicator(),
          if (failed) Text(l.maintenance_unknown),
          if (inspection case final inspected? when receipt == null) ...[
            const SizedBox(height: 12),
            Text(switch (inspected.voiceCooperation) {
              MaintenanceVoiceCooperation.notNeeded =>
                l.maintenance_voice_not_needed,
              MaintenanceVoiceCooperation.available =>
                l.maintenance_voice_available,
              MaintenanceVoiceCooperation.busy => l.maintenance_voice_busy,
              MaintenanceVoiceCooperation.unsupported ||
              null => l.maintenance_voice_unsupported,
            }),
            if (inspected.readinessReasons.isNotEmpty)
              SelectableText(inspected.readinessReasons.join(', ')),
          ],
          if (_voiceEligible)
            CheckboxListTile(
              key: const Key('maintenance-voice-consent'),
              contentPadding: EdgeInsets.zero,
              value: voiceConsent,
              onChanged: available
                  ? (value) {
                      if (!widget.isCurrent()) return;
                      setState(() => voiceConsent = value == true);
                    }
                  : null,
              title: Text(l.maintenance_voice_consent_checkbox),
            ),
          if (receipt case final result?) ...[
            const SizedBox(height: 12),
            Text(switch (result.state) {
              MaintenanceState.staged => l.maintenance_staged,
              MaintenanceState.voiceStoppedStaging =>
                l.maintenance_voice_stopped_staging,
              MaintenanceState.appliedAwaitingActivation =>
                l.maintenance_applied,
              MaintenanceState.activatedAwaitingFeature =>
                l.maintenance_activated,
              MaintenanceState.ready => l.ng_core_handoff_supported,
              MaintenanceState.coreVerifiedAwaitingVoiceRestore =>
                l.maintenance_core_verified_awaiting_voice,
              MaintenanceState.rolledBackStopped =>
                l.maintenance_rolled_back_stopped,
              MaintenanceState.rolledBackRunning =>
                l.maintenance_rolled_back_running,
              MaintenanceState.cancelledVoiceRestored =>
                l.maintenance_cancelled_voice_restored,
              MaintenanceState.inspected ||
              MaintenanceState.terminalVerified ||
              MaintenanceState.newActionReady => l.maintenance_unknown,
              MaintenanceState.refused => l.managed_server_refused(
                result.reason ?? 'unknown',
              ),
              MaintenanceState.unknown => l.maintenance_unknown,
            }),
            if (result.voiceWasRunning) ...[
              const SizedBox(height: 4),
              Text(switch (result.voiceState) {
                MaintenanceVoiceState.paused ||
                MaintenanceVoiceState.stopped => l.maintenance_voice_paused,
                MaintenanceVoiceState.restored => l.maintenance_voice_restored,
                _ => l.maintenance_unknown,
              }),
            ],
            SelectableText(
              '${result.action}\n${result.state.name}\n${result.reason ?? ''}',
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('maintenance-inspect'),
            onPressed: available && receipt == null
                ? () => run(MaintenanceOperation.inspect)
                : null,
            child: Text(l.maintenance_inspect),
          ),
          FilledButton(
            key: const Key('maintenance-stage'),
            onPressed: available && receipt == null
                ? () => run(
                    _voiceEligible && voiceConsent
                        ? MaintenanceOperation.stageWithVoice
                        : MaintenanceOperation.stage,
                  )
                : null,
            child: Text(
              _voiceEligible && voiceConsent
                  ? l.maintenance_stage_voice
                  : l.maintenance_stage,
            ),
          ),
          OutlinedButton(
            key: const Key('maintenance-apply'),
            onPressed: available && state == MaintenanceState.staged
                ? () => run(MaintenanceOperation.apply)
                : null,
            child: Text(l.maintenance_stop_apply),
          ),
          OutlinedButton(
            key: const Key('maintenance-activate'),
            onPressed:
                available && state == MaintenanceState.appliedAwaitingActivation
                ? () => run(MaintenanceOperation.activate)
                : null,
            child: Text(l.maintenance_activate),
          ),
          OutlinedButton(
            key: const Key('maintenance-rollback'),
            onPressed:
                available && state == MaintenanceState.appliedAwaitingActivation
                ? () => run(MaintenanceOperation.rollback)
                : null,
            child: Text(l.maintenance_rollback),
          ),
          OutlinedButton(
            key: const Key('maintenance-restore-voice'),
            onPressed: available && _canRestoreVoice
                ? () => run(MaintenanceOperation.restoreVoice)
                : null,
            child: Text(
              _isCancelVoiceRestore
                  ? l.maintenance_cancel_restore_voice
                  : l.maintenance_restore_voice,
            ),
          ),
          TextButton(
            key: const Key('maintenance-reconcile-voice'),
            onPressed: available && state == MaintenanceState.unknown
                ? () => run(MaintenanceOperation.reconcileVoice)
                : null,
            child: Text(l.maintenance_reconcile_voice),
          ),
          TextButton(
            key: const Key('maintenance-receipt'),
            onPressed: available
                ? () => run(MaintenanceOperation.receipt)
                : null,
            child: Text(l.managed_server_receipt),
          ),
          OutlinedButton(
            key: const Key('maintenance-restart-old'),
            onPressed: available && state == MaintenanceState.rolledBackStopped
                ? () => run(MaintenanceOperation.activateRollback)
                : null,
            child: Text(l.maintenance_restart_old),
          ),
          OutlinedButton(
            key: const Key('maintenance-new-action'),
            onPressed: canRenew ? () => run(MaintenanceOperation.renew) : null,
            child: Text(l.maintenance_new_action),
          ),
        ],
      ),
    );
  }
}
