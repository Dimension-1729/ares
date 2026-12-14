import 'dart:async';

import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../l10n/workspace_strings.dart';

import '../services/cloud_machines_service.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/gateway_fleet.dart';
import '../services/remote_workspace.dart';
import 'fleet_screen.dart' show enrollFleetAddress, fleetError;

class FleetWebappScreen extends StatefulWidget {
  const FleetWebappScreen({
    super.key,
    required this.owner,
    required this.label,
    required this.fleet,
    this.cloudMachinesService,
  });
  final RemoteWorkspaceOwner owner;
  final String label;
  final GatewayFleet fleet;
  @visibleForTesting
  final CloudMachinesService? cloudMachinesService;
  @override
  State<FleetWebappScreen> createState() => _FleetWebappScreenState();
}

class _FleetWebappScreenState extends State<FleetWebappScreen> {
  late final pane = widget.owner.pane();
  late final epoch = ConnectionMutationBarrier.capture(
    widget.owner.connectionId,
  );
  late final CloudMachinesService _cloudMachines =
      widget.cloudMachinesService ?? widget.owner.createCloudMachinesService();
  WorkspaceTarget? target;
  String Function(AppLocalizations)? message;
  CloudInventory? cloud;
  WebappRegistry? registry;
  WebappDirection? direction;
  bool busy = false;

  bool _disposed = false;
  int _cloudGen = 0;
  bool _cloudSupported = true;
  bool _cloudLoading = false;
  bool _cloudRefreshing = false;
  CloudMachinesSnapshot? _cloudSnapshot;
  String Function(AppLocalizations)? _cloudNotice;
  final Set<String> _cloudBusyMachines = <String>{};
  double? _lastMinBalanceUsd;
  Timer? _backoffTimer;

  @override
  void initState() {
    super.initState();
    ConnectionMutationBarrier.addListener(changed);
    unawaited(_loadCloudMachines());
  }

  bool _isCloudCurrent(int generation) =>
      !_disposed &&
      mounted &&
      generation == _cloudGen &&
      ConnectionMutationBarrier.isCurrent(widget.owner.connectionId, epoch);

  void changed() {
    if (!ConnectionMutationBarrier.isCurrent(
      widget.owner.connectionId,
      epoch,
    )) {
      pane.invalidate();
      _cloudGen++;
      _backoffTimer?.cancel();
      _backoffTimer = null;
      if (mounted) {
        setState(() {
          cloud = null;
          _cloudSnapshot = null;
          _cloudNotice = null;
          _cloudBusyMachines.clear();
          target = null;
          registry = null;
          direction = null;
          message = (l10n) => l10n
              .release_core_fleet_webapp_screen_account_changed_reopen_this_page;
        });
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cloudGen++;
    _backoffTimer?.cancel();
    _backoffTimer = null;
    ConnectionMutationBarrier.removeListener(changed);
    pane.close();
    super.dispose();
  }

  void _scheduleBackoffRefresh(int seconds) {
    _backoffTimer?.cancel();
    if (_disposed || seconds <= 0) return;
    _backoffTimer = Timer(Duration(seconds: seconds), () {
      _backoffTimer = null;
      if (mounted && !_disposed) setState(() {});
    });
  }

  String _formatUsd(double amount) => '\$${amount.toStringAsFixed(2)} USD';

  String Function(AppLocalizations) _cloudErrorCopy(Object error) {
    if (error is CloudMachinesException) {
      switch (error.code) {
        case 'insufficient_balance':
          final min = error.minBalanceUsd;
          if (min != null) {
            final formatted = _formatUsd(min);
            return (l) =>
                l.ng_h1cp_cloud_err_insufficient_balance_min(formatted);
          }
          return (l) => l.ng_h1cp_cloud_err_insufficient_balance;
        case 'rate_limited':
          final wait = error.retryAfterSeconds;
          if (wait != null && wait > 0) {
            return (l) => l.ng_h1cp_cloud_err_rate_limited_wait(wait);
          }
          return (l) => l.ng_h1cp_cloud_err_rate_limited;
        case 'portal_signin_required':
        case 'org_selection_required':
          return (l) => l.ng_h1cp_cloud_err_signin_required;
        case 'insufficient_scope':
        case cloudScopeRequiredCode:
          return (l) => l.ng_h1cp_cloud_scope_required;
        case 'forbidden':
        case 'agent_manage_forbidden':
        case 'org_access_denied':
        case 'owner_left_team':
        case 'account_deletion_pending':
          return (l) => l.ng_h1cp_cloud_err_forbidden;
        case 'not_connectable':
        case 'not_startable':
        case 'migration_in_progress':
          return (l) => l.ng_h1cp_cloud_err_not_ready;
        case 'agent_not_found':
        case 'invalid_agent_id':
        case 'invalid_target':
        case 'unknown_account':
        case 'org_not_found':
          return (l) => l.ng_h1cp_cloud_err_not_found;
        case 'busy':
          return (l) => l.ng_h1cp_cloud_err_busy;
        case 'portal_unreachable':
        case 'temporarily_unavailable':
          return (l) => l.ng_h1cp_cloud_err_unreachable;
      }
    }
    return (l) => l.ng_h1cp_cloud_load_failed;
  }

  Future<void> _loadCloudMachines() async {
    final gen = ++_cloudGen;
    if (mounted) {
      setState(() {
        _cloudLoading = true;
        _cloudNotice = null;
      });
    }
    try {
      final snap = await _cloudMachines.snapshot(
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      setState(() {
        _cloudSupported = true;
        _cloudSnapshot = snap;
        _cloudNotice = null;
      });
    } on CloudMachinesException catch (e) {
      if (!_isCloudCurrent(gen)) return;
      if (e.code == 'cancelled') return;
      if (e.isRouteMissing) {
        // Older gateway without `/api/cloud/machines`: hide section quietly.
        setState(() {
          _cloudSupported = false;
          _cloudSnapshot = null;
          _cloudNotice = null;
        });
        return;
      }
      setState(() => _cloudNotice = _cloudErrorCopy(e));
    } catch (_) {
      if (!_isCloudCurrent(gen)) return;
      setState(() => _cloudNotice = (l) => l.ng_h1cp_cloud_load_failed);
    } finally {
      if (mounted && !_disposed && gen == _cloudGen) {
        setState(() => _cloudLoading = false);
      }
    }
  }

  Future<void> _refreshCloudMachines({String? accountId}) async {
    if (_cloudRefreshing) return;
    final gen = _cloudGen;
    setState(() {
      _cloudRefreshing = true;
      _cloudNotice = null;
    });
    try {
      final snap = await _cloudMachines.refresh(
        accountId: accountId,
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      setState(() {
        _cloudSnapshot = snap;
        _cloudNotice = null;
      });
    } on CloudMachinesException catch (e) {
      if (!_isCloudCurrent(gen) || e.code == 'cancelled') return;
      if (e.isRouteMissing) {
        setState(() {
          _cloudSupported = false;
          _cloudSnapshot = null;
          _cloudNotice = null;
        });
        return;
      }
      setState(() => _cloudNotice = _cloudErrorCopy(e));
    } catch (_) {
      if (!_isCloudCurrent(gen)) return;
      setState(() => _cloudNotice = (l) => l.ng_h1cp_cloud_load_failed);
    } finally {
      if (mounted && !_disposed && gen == _cloudGen) {
        setState(() => _cloudRefreshing = false);
      }
    }
  }

  Future<bool> _confirmStartMachine(CloudMachineItem machine) async {
    final l = context.sharedL10n;
    final minBalance = _lastMinBalanceUsd;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('cloud-start-confirm-dialog'),
        title: Text(l.ng_h1cp_cloud_start_confirm_title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.ng_h1cp_cloud_start_confirm_body(machine.name)),
            if (minBalance != null) ...[
              const SizedBox(height: 8),
              Text(l.ng_h1cp_cloud_start_min_balance(_formatUsd(minBalance))),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('cloud-start-confirm-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('cloud-start-confirm-yes'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.ng_h1cp_cloud_start),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _startCloudMachine(
    CloudMachineAccount account,
    CloudMachineItem machine,
  ) async {
    if (_cloudBusyMachines.contains(machine.id)) return;
    final confirmed = await _confirmStartMachine(machine);
    final gen = _cloudGen;
    if (!confirmed || !_isCloudCurrent(gen)) return;
    setState(() {
      _cloudBusyMachines.add(machine.id);
      _cloudNotice = null;
    });
    try {
      final result = await _cloudMachines.startMachine(
        accountId: account.id,
        machineId: machine.id,
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      final refreshed = await _cloudMachines.refresh(
        accountId: account.id,
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      setState(() {
        _cloudSnapshot = refreshed;
        _cloudNotice = result.statusCode == 202
            ? (l) => l.ng_h1cp_cloud_starting_notice(machine.name)
            : (l) => l.ng_h1cp_cloud_started(machine.name);
      });
    } on CloudMachinesException catch (e) {
      if (!_isCloudCurrent(gen) || e.code == 'cancelled') return;
      if (e.minBalanceUsd != null) {
        _lastMinBalanceUsd = e.minBalanceUsd;
      }
      if (e.retryAfterSeconds != null && e.retryAfterSeconds! > 0) {
        _scheduleBackoffRefresh(e.retryAfterSeconds!);
      }
      setState(() => _cloudNotice = _cloudErrorCopy(e));
    } catch (_) {
      if (!_isCloudCurrent(gen)) return;
      setState(() => _cloudNotice = (l) => l.ng_h1cp_cloud_load_failed);
    } finally {
      if (mounted && !_disposed) {
        setState(() => _cloudBusyMachines.remove(machine.id));
      }
    }
  }

  Future<void> _reconnectCloudMachine(
    CloudMachineAccount account,
    CloudMachineItem machine,
  ) async {
    if (_cloudBusyMachines.contains(machine.id)) return;
    final gen = _cloudGen;
    setState(() {
      _cloudBusyMachines.add(machine.id);
      _cloudNotice = null;
    });
    try {
      final snap = await _cloudMachines.reconnectMachine(
        accountId: account.id,
        machineId: machine.id,
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      setState(() {
        _cloudSnapshot = snap;
        _cloudNotice = (l) => l.ng_h1cp_cloud_reconnected(machine.name);
      });
    } on CloudMachinesException catch (e) {
      if (!_isCloudCurrent(gen) || e.code == 'cancelled') return;
      setState(() => _cloudNotice = _cloudErrorCopy(e));
    } catch (_) {
      if (!_isCloudCurrent(gen)) return;
      setState(() => _cloudNotice = (l) => l.ng_h1cp_cloud_load_failed);
    } finally {
      if (mounted && !_disposed) {
        setState(() => _cloudBusyMachines.remove(machine.id));
      }
    }
  }

  Future<void> _connectCloudMachine(
    CloudMachineAccount account,
    CloudMachineItem machine,
  ) async {
    if (_cloudBusyMachines.contains(machine.id)) return;
    if (!account.canConnect) {
      if (machine.dashboardUrl != null && mounted) {
        await enrollFleetAddress(
          context,
          widget.fleet,
          address: machine.dashboardUrl,
          label: machine.name,
        );
      }
      return;
    }
    final gen = _cloudGen;
    setState(() {
      _cloudBusyMachines.add(machine.id);
      _cloudNotice = null;
    });
    try {
      await _cloudMachines.connectWithAgentPass(
        machine: machine,
        connectionManager: widget.fleet.manager,
        isCurrent: () => _isCloudCurrent(gen),
      );
      if (!_isCloudCurrent(gen)) return;
      setState(() {
        _cloudNotice = (l) => l.ng_h1cp_cloud_connected(machine.name);
      });
    } on CloudMachinesException catch (e) {
      if (!_isCloudCurrent(gen) || e.code == 'cancelled') return;
      if (e.retryAfterSeconds != null && e.retryAfterSeconds! > 0) {
        _scheduleBackoffRefresh(e.retryAfterSeconds!);
      }
      if (e.shouldFallbackToManualSignIn &&
          machine.dashboardUrl != null &&
          mounted) {
        setState(() => _cloudNotice = _cloudErrorCopy(e));
        await enrollFleetAddress(
          context,
          widget.fleet,
          address: machine.dashboardUrl,
          label: machine.name,
        );
        return;
      }
      setState(() => _cloudNotice = _cloudErrorCopy(e));
    } catch (_) {
      if (!_isCloudCurrent(gen)) return;
      setState(() => _cloudNotice = (l) => l.ng_h1cp_cloud_load_failed);
    } finally {
      if (mounted && !_disposed) {
        setState(() => _cloudBusyMachines.remove(machine.id));
      }
    }
  }

  Widget _statusPill(
    BuildContext context,
    String text, {
    required Color foreground,
    required Color background,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: NgType.caption.copyWith(color: foreground),
      softWrap: true,
    ),
  );

  (String, Color, Color) _statusBadgeStyle(
    CloudMachineItem machine,
    NgColors colors,
    AppLocalizations l,
  ) => switch (machine.statusKind) {
    CloudMachineStatusKind.running => (
      l.ng_h1cp_cloud_status_running,
      colors.success,
      colors.successSoft,
    ),
    CloudMachineStatusKind.sleeping => (
      l.ng_h1cp_cloud_status_sleeping,
      colors.text2,
      colors.surface2,
    ),
    CloudMachineStatusKind.starting => (
      l.ng_h1cp_cloud_status_starting,
      colors.warning,
      colors.warningSoft,
    ),
    CloudMachineStatusKind.stopped => (
      l.ng_h1cp_cloud_status_stopped,
      colors.text2,
      colors.surface2,
    ),
    CloudMachineStatusKind.error => (
      l.ng_h1cp_cloud_status_error,
      colors.danger,
      colors.dangerSoft,
    ),
    CloudMachineStatusKind.unknown => (
      machine.status,
      colors.text2,
      colors.surface2,
    ),
  };

  List<Widget> _buildCloudMachinesSection(BuildContext context) {
    if (!_cloudSupported) return const [];
    final colors = NgColors.of(context);
    final l = context.sharedL10n;
    final snap = _cloudSnapshot;
    final startBackoff = _cloudMachines.startBackoffRemainingSeconds;
    return [
      KeyedSubtree(
        key: const ValueKey('cloud-machines-section'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  l.ng_h1cp_cloud_machines_title,
                  style: NgType.heading.copyWith(color: colors.text),
                ),
                TextButton.icon(
                  key: const Key('cloud-machines-refresh-all'),
                  onPressed: _cloudRefreshing || _cloudLoading
                      ? null
                      : () => _refreshCloudMachines(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(l.ng_h1cp_cloud_refresh),
                ),
              ],
            ),
            if (_cloudLoading || _cloudRefreshing)
              const LinearProgressIndicator(),
            if (_cloudNotice case final notice?)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Text(
                  notice(l),
                  key: const Key('cloud-machines-notice'),
                  style: NgType.bodySmall.copyWith(color: colors.text2),
                ),
              ),
            if (snap != null && snap.accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l.ng_h1cp_cloud_no_accounts,
                  key: const Key('cloud-machines-no-accounts'),
                  style: NgType.bodySmall.copyWith(color: colors.text2),
                ),
              ),
            if (snap != null)
              for (final entry in snap.accounts)
                Container(
                  key: ValueKey('cloud-account-${entry.account.id}'),
                  margin: const EdgeInsets.only(top: 8, bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.stroke),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.account.teamDisplayName,
                                  style: NgType.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.text,
                                  ),
                                ),
                                if (entry.account.label case final acctLabel?)
                                  Text(
                                    acctLabel,
                                    style: NgType.caption.copyWith(
                                      color: colors.text2,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key(
                              'cloud-account-refresh-${entry.account.id}',
                            ),
                            tooltip: l.ng_h1cp_cloud_refresh,
                            onPressed: _cloudRefreshing
                                ? null
                                : () => _refreshCloudMachines(
                                    accountId: entry.account.id,
                                  ),
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                      if (entry.scopeRequired)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l.ng_h1cp_cloud_scope_required,
                            key: Key('cloud-scope-${entry.account.id}'),
                            style: NgType.bodySmall.copyWith(
                              color: colors.warning,
                            ),
                          ),
                        ),
                      if (entry.isStaleError)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l.ng_h1cp_cloud_list_stale,
                            style: NgType.caption.copyWith(color: colors.text2),
                          ),
                        ),
                      if (entry.machines.isEmpty && !entry.scopeRequired)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            l.ng_h1cp_cloud_no_machines,
                            style: NgType.bodySmall.copyWith(
                              color: colors.text2,
                            ),
                          ),
                        ),
                      for (final machine in entry.machines)
                        _buildMachineTile(
                          context,
                          snap,
                          entry.account,
                          machine,
                          colors,
                          l,
                          startBackoff: startBackoff,
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    ];
  }

  Widget _buildMachineTile(
    BuildContext context,
    CloudMachinesSnapshot snap,
    CloudMachineAccount account,
    CloudMachineItem machine,
    NgColors colors,
    AppLocalizations l, {
    required int startBackoff,
  }) {
    final isSelf = snap.isSelf(machine);
    final isBusy = _cloudBusyMachines.contains(machine.id);
    final (statusText, statusFg, statusBg) = _statusBadgeStyle(
      machine,
      colors,
      l,
    );
    final healthUpper = machine.health.toUpperCase();
    final healthLabel = healthUpper == 'DEGRADED'
        ? l.ng_h1cp_cloud_health_degraded
        : healthUpper == 'UNHEALTHY'
        ? l.ng_h1cp_cloud_health_unhealthy
        : null;
    final subtitleText = isSelf
        ? l.ng_h1cp_cloud_this_device_desc
        : machine.missing
        ? l.ng_h1cp_cloud_missing
        : machine.dashboardUrl?.host;

    return Container(
      key: ValueKey('cloud-machine-${machine.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                machine.name,
                style: NgType.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
              if (!machine.missing)
                _statusPill(
                  context,
                  statusText,
                  foreground: statusFg,
                  background: statusBg,
                ),
              if (isSelf)
                _statusPill(
                  context,
                  l.ng_h1cp_cloud_this_device,
                  foreground: colors.accentText,
                  background: colors.accentSoft,
                ),
              if (machine.disconnected && !machine.missing && !isSelf)
                _statusPill(
                  context,
                  l.ng_h1cp_cloud_disconnected,
                  foreground: colors.text2,
                  background: colors.surface3,
                ),
              if (healthLabel != null)
                _statusPill(
                  context,
                  healthLabel,
                  foreground: colors.warning,
                  background: colors.warningSoft,
                ),
            ],
          ),
          if (subtitleText != null && subtitleText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitleText,
                style: NgType.caption.copyWith(color: colors.text2),
              ),
            ),
          if (!isSelf && !machine.missing)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (machine.disconnected)
                    OutlinedButton(
                      key: Key('cloud-machine-reconnect-${machine.id}'),
                      onPressed: isBusy
                          ? null
                          : () => _reconnectCloudMachine(account, machine),
                      child: Text(l.ng_h1cp_cloud_reconnect),
                    )
                  else if (machine.isConnectable)
                    FilledButton(
                      key: Key('cloud-machine-connect-${machine.id}'),
                      onPressed: isBusy
                          ? null
                          : () => _connectCloudMachine(account, machine),
                      child: Text(l.ng_h1cp_cloud_connect),
                    )
                  else if (machine.isAsleepOrStopped && account.canCreate)
                    OutlinedButton(
                      key: Key('cloud-machine-start-${machine.id}'),
                      onPressed: isBusy || startBackoff > 0
                          ? null
                          : () => _startCloudMachine(account, machine),
                      child: Text(l.ng_h1cp_cloud_start),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> run(
    Future<void> Function(WorkspaceTarget) job, {
    bool fresh = false,
  }) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
      if (fresh) {
        cloud = null;
        registry = null;
        direction = null;
        target = null;
      }
    });
    try {
      final t = target ?? await pane.bind(widget.owner.route());
      t.checkCurrent();
      target = t;
      await job(t);
      t.checkCurrent();
    } catch (e) {
      if (mounted) {
        setState(() {
          message = (l10n) => fleetError(e, l10n);
          if (target?.isCurrent != true) {
            cloud = null;
            registry = null;
            direction = null;
            target = null;
          }
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmPrimary(WorkspaceTarget t, WebappGateway row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          context
              .sharedL10n
              .release_core_fleet_webapp_screen_set_the_webapp_s_primary_gateway,
        ),
        content: Text(
          context.sharedL10n
              .release_core_fleet_webapp_screen_this_changes_the_shared_registry_not_the_last(
                (widget.label).toString(),
                (row.label).toString(),
                (row.id).toString(),
              ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.sharedL10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.sharedL10n.release_core_fleet_webapp_screen_set_primary,
            ),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    t.checkCurrent();
    registry = await t.setWebappPrimary(row);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.sharedL10n.release_core_fleet_screen_cloud_and_desktop_webapp,
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          title: Text(widget.label),
          subtitle: Text(
            widget.owner.profile ??
                context
                    .sharedL10n
                    .release_core_fleet_webapp_screen_serving_profile,
          ),
        ),
        Text(context.sharedL10n.release_core_fleet_webapp_screen_hermes_cloud),
        ..._buildCloudMachinesSection(context),
        TextButton(
          onPressed: busy
              ? null
              : () => run((t) async {
                  cloud = await t.discoverCloud();
                }, fresh: true),
          child: Text(
            context
                .sharedL10n
                .release_core_fleet_webapp_screen_discover_signed_in_agents,
          ),
        ),
        if (cloud case final c?) ...[
          if (c.org case final org?)
            ListTile(
              title: Text(
                context.sharedL10n
                    .release_core_fleet_webapp_screen_organisation(
                      (org.name).toString(),
                    ),
              ),
            ),
          for (final o in c.choices)
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text(o.name),
              subtitle: Text(o.id),
              onTap: busy
                  ? null
                  : () => run((t) async {
                      cloud = null;
                      cloud = await t.discoverCloud(orgId: o.id);
                    }),
            ),
          for (final a in c.agents)
            ListTile(
              title: Text(a.name),
              subtitle: Text(
                [
                  cloudAgentStatusLabel(context.sharedL10n, a.status),
                  a.address?.toString() ??
                      context.sharedL10n.release_core_fleet_no_address,
                ].join(' · '),
              ),
              onTap: a.address == null || busy
                  ? null
                  : () => run((t) async {
                      final latest = await t.discoverCloud(orgId: c.org?.id);
                      t.checkCurrent();
                      if (latest.org?.id != c.org?.id ||
                          !latest.agents.contains(a)) {
                        throw const WorkspaceException(
                          WorkspaceFailure.mismatch,
                        );
                      }
                      if (context.mounted) {
                        await enrollFleetAddress(
                          context,
                          widget.fleet,
                          address: a.address,
                          label: a.name,
                        );
                      }
                    }),
            ),
          if (c.agents.isEmpty && c.choices.isEmpty)
            Text(
              context
                  .sharedL10n
                  .release_core_fleet_webapp_screen_no_agents_available,
            ),
        ],
        const Divider(),
        Text(
          context
              .sharedL10n
              .release_core_fleet_webapp_screen_existing_desktop_webapp,
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => run((t) async {
                  final d = await t.fleetDiagnostics();
                  t.checkCurrent();
                  message = (l10n) =>
                      l10n.release_core_fleet_diagnostics(d.version, d.access);
                }, fresh: true),
          child: Text(
            context
                .sharedL10n
                .release_core_fleet_webapp_screen_check_gateway_and_web_access_status,
          ),
        ),
        Text(
          context
              .sharedL10n
              .release_core_fleet_webapp_screen_these_settings_belong_to_the_machine_serving_this,
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => run((t) async {
                  registry = await t.webappRegistry();
                }, fresh: true),
          child: Text(
            context
                .sharedL10n
                .release_core_fleet_webapp_screen_read_webapp_gateway_registry,
          ),
        ),
        if (registry case final r?)
          for (final entry in r.entries)
            ListTile(
              title: Text(entry.label),
              subtitle: Text(
                [
                  entry.kind,
                  entry.id,
                  if (r.lastUsed == entry.id)
                    context
                        .sharedL10n
                        .release_core_fleet_webapp_screen_last_used,
                  if (r.primary == entry.id)
                    context.sharedL10n.release_core_fleet_webapp_screen_primary,
                ].join(' · '),
              ),
              trailing: IconButton(
                tooltip: context.sharedL10n
                    .release_core_fleet_webapp_screen_set_primary_2(
                      (entry.label).toString(),
                    ),
                icon: Icon(
                  r.primary == entry.id ? Icons.star : Icons.star_border,
                ),
                onPressed: busy || r.primary == entry.id
                    ? null
                    : () => run((t) => confirmPrimary(t, entry)),
              ),
            ),
        TextButton(
          onPressed: busy
              ? null
              : () => run((t) async {
                  direction = await t.webappDirection();
                }, fresh: true),
          child: Text(
            context
                .sharedL10n
                .release_core_fleet_webapp_screen_read_shared_display_preferences,
          ),
        ),
        if (direction case final value?)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context
                    .sharedL10n
                    .release_core_fleet_webapp_screen_chat_text_direction_on_this_webapp_and_desktop,
              ),
              Wrap(
                children: [
                  for (final d in WebappDirection.values)
                    ChoiceChip(
                      label: Text(
                        d.name == 'auto'
                            ? context.sharedL10n.appearance_automatic
                            : d.name.toUpperCase(),
                      ),
                      selected: value == d,
                      onSelected: busy || d == value
                          ? null
                          : (_) => run((t) async {
                              direction = await t.setWebappDirection(d);
                            }),
                    ),
                ],
              ),
            ],
          ),
        if (busy) const LinearProgressIndicator(),
        if (message case final msg?) Text(msg(context.sharedL10n)),
      ],
    ),
  );
}
