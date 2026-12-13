import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/managed_server_installer.dart';
import '../services/server_maintenance.dart';
import '../services/server_maintenance_release.dart';
import '../workspace/ssh_terminal_dialog.dart';

/// Opened from the existing Settings Core card, with its original owner fence.
class ServerMaintenanceScreen extends StatefulWidget {
  const ServerMaintenanceScreen({
    super.key,
    required this.scope,
    required this.gatewayHost,
    required this.isCurrent,
    required this.verifyRuntime,
  });
  final String scope, gatewayHost;
  final bool Function() isCurrent;
  final Future<bool> Function(int pid, bool requireFeature) verifyRuntime;

  @override
  State<ServerMaintenanceScreen> createState() =>
      _ServerMaintenanceScreenState();
}

class _ServerMaintenanceScreenState extends State<ServerMaintenanceScreen> {
  late final controller = ServerMaintenanceController(
    scope: widget.scope,
    gatewayHost: widget.gatewayHost,
    isCurrent: () => mounted && widget.isCurrent(),
    verifyRuntime: widget.verifyRuntime,
  );
  MaintenanceReceipt? receipt;
  bool busy = false, failed = false;

  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  Future<void> run(MaintenanceOperation operation) async {
    if (busy || !widget.isCurrent()) return;
    final login = await showDialog<SshLogin>(
      context: context,
      builder: (_) =>
          SshTerminalDialog(title: context.sharedL10n.maintenance_title),
    );
    if (login == null || !mounted || !widget.isCurrent()) return;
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
                MaintenanceOperation.apply => l.maintenance_apply_consent,
                MaintenanceOperation.activate => l.maintenance_activate_consent,
                MaintenanceOperation.rollback => l.maintenance_rollback,
                MaintenanceOperation.activateRollback =>
                  l.maintenance_restart_old_consent,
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
        host: ManagedServerHost(login.host, login.port, login.user, login.pin),
        password: login.password,
        consent: true,
      );
      if (mounted && widget.isCurrent()) {
        setState(
          () => receipt = result.state == MaintenanceState.newActionReady
              ? null
              : result,
        );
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
          if (receipt case final result?) ...[
            Text(switch (result.state) {
              MaintenanceState.staged => l.maintenance_staged,
              MaintenanceState.appliedAwaitingActivation =>
                l.maintenance_applied,
              MaintenanceState.activatedAwaitingFeature =>
                l.maintenance_activated,
              MaintenanceState.ready => l.ng_core_handoff_supported,
              MaintenanceState.rolledBackStopped =>
                l.maintenance_rolled_back_stopped,
              MaintenanceState.rolledBackRunning =>
                l.maintenance_rolled_back_running,
              MaintenanceState.terminalVerified ||
              MaintenanceState.newActionReady => l.maintenance_unknown,
              MaintenanceState.refused => l.managed_server_refused(
                result.reason ?? 'unknown',
              ),
              MaintenanceState.unknown => l.maintenance_unknown,
            }),
            SelectableText(
              '${result.action}\n${result.state.name}\n${result.reason ?? ''}',
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('maintenance-stage'),
            onPressed: available && receipt == null
                ? () => run(MaintenanceOperation.stage)
                : null,
            child: Text(l.maintenance_stage),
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
            onPressed:
                available &&
                    (state == MaintenanceState.ready ||
                        state == MaintenanceState.rolledBackRunning)
                ? () => run(MaintenanceOperation.renew)
                : null,
            child: Text(l.maintenance_new_action),
          ),
        ],
      ),
    );
  }
}
