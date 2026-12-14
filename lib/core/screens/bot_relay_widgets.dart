// Cross-gateway Bot DM relay & teammate delivery status UI widgets:
// - `TeammateWaitsStrip` (`bot_delivery.list` read-only strip, Desktop parity)
// - `CrossGatewayBotRelaySheet` (explicit peer selection, cross-gateway DM
//   send via `bot_relay.deliver`, peer roster sync via `bot_relay.roster.sync`,
//   and bounded outbox relay via `bot_relay.outbox.drain` / `bot_relay.reply`).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/cross_machine_rooms.dart';
import '../services/live_change_refresher.dart';
import '../services/remote_workspace.dart';

String _formatCompactAge(double sinceEpochSeconds) {
  if (sinceEpochSeconds <= 0) return '';
  final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
  final delta = (now - sinceEpochSeconds).clamp(0, 86400 * 365).round();
  if (delta < 60) return '${delta}s';
  if (delta < 3600) return '${delta ~/ 60}m';
  if (delta < 86400) return '${delta ~/ 3600}h';
  return '${delta ~/ 86400}d';
}

String _deliveryRowLabel(AppLocalizations l, BotDeliveryRow row) {
  switch (row.state) {
    case 'queued':
      return l.ng_h1xm_waits_queued;
    case 'claimed':
      return l.ng_h1xm_waits_claimed;
    case 'working':
      return l.ng_h1xm_waits_working;
    case 'waiting_on_you':
      return row.waitingOn == 'approval'
          ? l.ng_h1xm_waits_approval
          : l.ng_h1xm_waits_clarify;
    case 'failed':
      if (row.isUnknownOutcome) return l.ng_h1xm_waits_unknown_outcome;
      final detail = (row.error ?? '').trim().isNotEmpty
          ? row.error!.trim()
          : (row.reason ?? 'unknown');
      return l.ng_h1xm_waits_failed(detail);
    default:
      return row.state;
  }
}

/// Read-only compact card rendering unsettled `bot_delivery.list` rows
/// (`apps/desktop/src/plugins/hermes-bots/teammate-waits.tsx`).
///
/// Nothing here ever resends a delivery. Dismissed failed IDs persist via
/// [BotDeliveryDismissStore].
class TeammateWaitsStrip extends StatelessWidget {
  const TeammateWaitsStrip({
    super.key,
    required this.rows,
    required this.dismissedIds,
    this.stale = false,
    this.onOpenTeammate,
    this.onDismiss,
  });

  final List<BotDeliveryRow> rows;
  final Set<String> dismissedIds;
  final bool stale;
  final void Function(String targetProfile)? onOpenTeammate;
  final void Function(String deliveryId)? onDismiss;

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final row in rows)
        if (!row.isFailed || !dismissedIds.contains(row.deliveryId)) row,
    ];
    if (visible.isEmpty) return const SizedBox.shrink();
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final anyUnknown = visible.any((row) => row.isUnknownOutcome);

    return Container(
      key: const Key('teammate-waits-strip'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Opacity(
        opacity: stale ? 0.65 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.forum_outlined, size: 15, color: c.text2),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.ng_h1xm_waits_title,
                    style: NgType.label.copyWith(color: c.text2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final row in visible)
              Padding(
                key: Key('teammate-wait-row-${row.deliveryId}'),
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '@${row.targetHandle.isNotEmpty ? row.targetHandle : row.target}',
                      style: NgType.caption.copyWith(
                        color: c.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _deliveryRowLabel(l, row),
                      style: NgType.caption.copyWith(
                        color: row.state == 'waiting_on_you'
                            ? c.accentText
                            : row.isFailed
                            ? c.danger
                            : c.text2,
                      ),
                    ),
                    if (row.since > 0)
                      Text(
                        _formatCompactAge(row.since),
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                    if (onOpenTeammate != null)
                      TextButton(
                        key: Key('teammate-wait-open-${row.deliveryId}'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 28),
                        ),
                        onPressed: () => onOpenTeammate!(row.target),
                        child: Text(l.ng_h1xm_waits_open),
                      ),
                    if (row.isFailed && onDismiss != null)
                      IconButton(
                        key: Key('teammate-wait-dismiss-${row.deliveryId}'),
                        tooltip: l.ng_h1xm_waits_dismiss,
                        icon: Icon(Icons.close, size: 16, color: c.text2),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => onDismiss!(row.deliveryId),
                      ),
                  ],
                ),
              ),
            if (stale) ...[
              const SizedBox(height: 4),
              Text(
                l.ng_h1xm_waits_stale,
                key: const Key('teammate-waits-stale'),
                style: NgType.caption.copyWith(color: c.text3),
              ),
            ],
            if (anyUnknown) ...[
              const SizedBox(height: 4),
              Text(
                l.ng_h1xm_waits_never_resent,
                key: const Key('teammate-waits-never-resent'),
                style: NgType.caption.copyWith(color: c.text3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Self-polling wrapper around [TeammateWaitsStrip] embedded above a bot's
/// canonical Bot Chat (`BotChatPage`).
///
/// Pauses automatically when backgrounded or covered by another route, hides
/// silently when the gateway lacks `bot_delivery.list` (`-32601`), and never
/// auto-resends anything.
class LiveTeammateWaitsBanner extends StatefulWidget {
  const LiveTeammateWaitsBanner({
    super.key,
    required this.owner,
    required this.profile,
    this.pollInterval = const Duration(seconds: 5),
  });

  final RemoteWorkspaceOwner owner;
  final String profile;
  final Duration pollInterval;

  @override
  State<LiveTeammateWaitsBanner> createState() =>
      _LiveTeammateWaitsBannerState();
}

class _LiveTeammateWaitsBannerState extends State<LiveTeammateWaitsBanner>
    with WidgetsBindingObserver {
  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  Timer? _timer;
  bool _appActive = true;
  bool _unsupported = false;
  bool _stale = false;
  List<BotDeliveryRow> _rows = const [];
  Set<String> _dismissed = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadDismissed());
    unawaited(_poll());
    if (widget.pollInterval > Duration.zero) {
      _timer = Timer.periodic(widget.pollInterval, (_) => unawaited(_poll()));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _pane?.close();
    super.dispose();
  }

  Future<void> _loadDismissed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _dismissed = BotDeliveryDismissStore.read(prefs));
    } catch (_) {
      // Non-fatal: keep empty dismissed set.
    }
  }

  Future<void> _dismiss(String deliveryId) async {
    setState(() => _dismissed = {..._dismissed, deliveryId});
    try {
      final prefs = await SharedPreferences.getInstance();
      await BotDeliveryDismissStore.dismiss(prefs, deliveryId);
    } catch (_) {
      // Already dismissed in memory for this session.
    }
  }

  Future<void> _poll() async {
    if (!mounted || _unsupported) return;
    if (!isWidgetRouteVisible(context, mounted: mounted, appActive: _appActive)) {
      return;
    }
    try {
      var target = _target;
      if (target == null || !target.isCurrent) {
        _pane?.close();
        final pane = _pane = widget.owner.pane();
        target = await pane.bind(widget.owner.route());
        if (!mounted || !identical(pane, _pane)) {
          pane.close();
          return;
        }
        _target = target;
      }
      final res = await target.botDeliveryList(widget.profile);
      if (!mounted || !identical(target, _target)) return;
      setState(() {
        _rows = res.deliveries;
        _stale = false;
      });
    } on WorkspaceException catch (e) {
      if (!mounted) return;
      if (e.reason == WorkspaceFailure.unsupported) {
        _timer?.cancel();
        setState(() {
          _unsupported = true;
          _rows = const [];
          _stale = false;
        });
        return;
      }
      if (_rows.isNotEmpty) setState(() => _stale = true);
    } catch (_) {
      if (mounted && _rows.isNotEmpty) setState(() => _stale = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unsupported || _rows.isEmpty) return const SizedBox.shrink();
    return TeammateWaitsStrip(
      rows: _rows,
      dismissedIds: _dismissed,
      stale: _stale,
      onDismiss: (id) => unawaited(_dismiss(id)),
    );
  }
}

/// Interactive sheet for inspecting a bot's unsettled teammate deliveries
/// (`bot_delivery.list`) and performing explicit cross-gateway bot DM sends,
/// peer roster sync, and bounded outbox relaying (`bot_relay.*`) over isolated
/// short-lived peer clients.
class CrossGatewayBotRelaySheet extends StatefulWidget {
  const CrossGatewayBotRelaySheet({
    super.key,
    required this.homeOwner,
    required this.homeRoute,
    required this.homeConnection,
    required this.senderBot,
    required this.peerConnectionsLoader,
    this.openPeerSession,
    this.onOpenLocalTeammate,
  });

  final RemoteWorkspaceOwner homeOwner;
  final WorkspaceRoute homeRoute;
  final SavedConnection homeConnection;
  final BotRosterProfile senderBot;
  final PeerConnectionsLoader peerConnectionsLoader;
  final PeerGatewaySessionOpener? openPeerSession;
  final void Function(String targetProfile)? onOpenLocalTeammate;

  @override
  State<CrossGatewayBotRelaySheet> createState() =>
      _CrossGatewayBotRelaySheetState();
}

class _CrossGatewayBotRelaySheetState extends State<CrossGatewayBotRelaySheet> {
  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  Object? _homeAccount;
  void Function()? _unwatchOutbox;
  late final CrossGatewayBotRelayService _relayService;

  bool _loadingDeliveries = true;
  bool _deliveriesUnsupported = false;
  bool _deliveriesStale = false;
  List<BotDeliveryRow> _deliveries = const [];
  Set<String> _dismissed = const {};

  List<SavedConnection> _peers = const [];
  String? _selectedPeerId;
  int _peerPickerEpoch = 0;
  int _peerRefreshGen = 0;
  bool _disposed = false;
  bool _discoveringPeer = false;
  String? _peerDiscoverError;
  List<BotRosterProfile> _peerBots = const [];
  String? _selectedTargetProfile;

  final _dmController = TextEditingController();
  bool _busy = false;
  bool _outboxPendingSignaled = false;
  CrossGatewayDmResult? _lastDmResult;
  String? _relayError;
  List<OutboxRelayItemResult> _outboxResults = const [];

  @override
  void initState() {
    super.initState();
    _homeAccount = ConnectionMutationBarrier.capture(widget.homeConnection.id);
    _relayService = CrossGatewayBotRelayService(
      homeConnection: widget.homeConnection,
      openPeerSession: widget.openPeerSession,
    );
    ConnectionMutationBarrier.addListener(_onConnectionChanged);
    unawaited(_init());
  }

  @override
  void dispose() {
    _disposed = true;
    ConnectionMutationBarrier.removeListener(_onConnectionChanged);
    _unwatchOutbox?.call();
    _unwatchOutbox = null;
    _dmController.dispose();
    _pane?.close();
    _pane = null;
    _target = null;
    super.dispose();
  }

  void _onConnectionChanged() {
    if (!mounted || _disposed) return;
    if (!ConnectionMutationBarrier.isCurrent(
      widget.homeConnection.id,
      _homeAccount,
    )) {
      _pane?.invalidate();
      _target = null;
      setState(() {
        _relayError = context.sharedL10n.ng_bots_account_changed_refresh;
      });
    }
    if (_peers.any((p) => !p.isSnapshotCurrent)) {
      _invalidateStalePeers(context.sharedL10n.ng_h1xm_peer_changed_refresh);
      unawaited(_refreshPeers(preserveSelection: false));
    }
  }

  void _invalidateStalePeers(String message) {
    if (!mounted || _disposed) return;
    setState(() {
      _peerBots = const [];
      _selectedTargetProfile = null;
      _peerDiscoverError = null;
      _lastDmResult = null;
      _selectedPeerId = null;
      _peerPickerEpoch++;
      _relayError = message;
    });
  }

  Future<void> _refreshPeers({required bool preserveSelection}) async {
    if (!mounted || _disposed) return;
    final gen = ++_peerRefreshGen;
    try {
      final peers = await widget.peerConnectionsLoader();
      if (!mounted || _disposed || gen != _peerRefreshGen) return;
      setState(() {
        _peers = peers;
        if (preserveSelection) {
          _selectedPeerId = peers.isNotEmpty ? peers.first.id : null;
        } else if (_selectedPeerId != null &&
            !peers.any(
              (p) => p.id == _selectedPeerId && p.isSnapshotCurrent,
            )) {
          _selectedPeerId = null;
        }
        _peerPickerEpoch++;
      });
    } catch (_) {
      // Leave peer list unchanged/empty.
    }
  }

  bool _owns(WorkspaceTarget target) =>
      mounted &&
      !_disposed &&
      identical(target, _target) &&
      target.isCurrent &&
      ConnectionMutationBarrier.isCurrent(
        widget.homeConnection.id,
        _homeAccount,
      );

  Future<WorkspaceTarget> _bound() async {
    if (!mounted || _disposed) {
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
    final existing = _target;
    if (existing != null && existing.isCurrent) return existing;
    _unwatchOutbox?.call();
    _unwatchOutbox = null;
    _pane?.close();
    final pane = _pane = widget.homeOwner.pane();
    final bound = await pane.bind(widget.homeRoute);
    if (!mounted || _disposed || !identical(pane, _pane)) {
      pane.close();
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
    _target = bound;
    _unwatchOutbox = bound.liveEventWatcher?.call(
      const {'bot_relay.outbox.pending'},
      (_) {
        if (mounted && !_disposed) {
          setState(() => _outboxPendingSignaled = true);
        }
      },
    );
    return bound;
  }

  Future<void> _init() async {
    if (!mounted || _disposed) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _disposed) return;
      setState(() => _dismissed = BotDeliveryDismissStore.read(prefs));
    } catch (_) {
      if (!mounted || _disposed) return;
    }
    try {
      final peers = await widget.peerConnectionsLoader();
      if (!mounted || _disposed) return;
      setState(() {
        _peers = peers;
        _selectedPeerId = peers.isNotEmpty ? peers.first.id : null;
        _peerPickerEpoch++;
      });
    } catch (_) {
      if (!mounted || _disposed) return;
    }
    if (!mounted || _disposed) return;
    await _refreshDeliveries();
  }

  Future<void> _refreshDeliveries() async {
    if (!mounted || _disposed) return;
    if (!ConnectionMutationBarrier.isCurrent(
      widget.homeConnection.id,
      _homeAccount,
    )) {
      setState(() => _loadingDeliveries = false);
      return;
    }
    setState(() {
      _loadingDeliveries = true;
      _deliveriesStale = false;
    });
    try {
      final target = await _bound();
      if (!_owns(target)) return;
      final res = await target.botDeliveryList(widget.senderBot.name);
      if (!_owns(target)) return;
      setState(() {
        _deliveries = res.deliveries;
        _deliveriesUnsupported = false;
        _deliveriesStale = false;
        _loadingDeliveries = false;
      });
    } on WorkspaceException catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _loadingDeliveries = false;
        if (e.reason == WorkspaceFailure.unsupported) {
          _deliveriesUnsupported = true;
          _deliveries = const [];
        } else {
          _deliveriesStale = _deliveries.isNotEmpty;
        }
      });
    } catch (_) {
      if (!mounted || _disposed) return;
      setState(() {
        _loadingDeliveries = false;
        _deliveriesStale = _deliveries.isNotEmpty;
      });
    }
  }

  Future<void> _dismissDelivery(String deliveryId) async {
    setState(() => _dismissed = {..._dismissed, deliveryId});
    try {
      final prefs = await SharedPreferences.getInstance();
      await BotDeliveryDismissStore.dismiss(prefs, deliveryId);
    } catch (_) {
      // Keep in-memory dismiss.
    }
  }

  SavedConnection? get _selectedPeer =>
      _peers.where((p) => p.id == _selectedPeerId).firstOrNull;

  Future<void> _discoverPeerBots() async {
    final peer = _selectedPeer;
    if (peer == null || _discoveringPeer || _busy) return;
    final l = context.sharedL10n;
    if (!peer.isSnapshotCurrent) {
      _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
      await _refreshPeers(preserveSelection: false);
      return;
    }
    setState(() {
      _discoveringPeer = true;
      _peerDiscoverError = null;
      _peerBots = const [];
      _selectedTargetProfile = null;
    });
    final opener = widget.openPeerSession ?? DesktopPeerGatewaySession.new;
    final session = opener(peer);
    try {
      final peerTarget = await session.bindTarget();
      if (!mounted ||
          _disposed ||
          !ConnectionMutationBarrier.isCurrent(
            widget.homeConnection.id,
            _homeAccount,
          ) ||
          !peer.isSnapshotCurrent) {
        if (mounted && !_disposed && !peer.isSnapshotCurrent) {
          setState(() => _discoveringPeer = false);
          _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
          await _refreshPeers(preserveSelection: false);
        }
        return;
      }
      final roster = await peerTarget.botRoster(includeSessions: false);
      if (!mounted || _disposed || !peer.isSnapshotCurrent) {
        if (mounted && !_disposed && !peer.isSnapshotCurrent) {
          setState(() => _discoveringPeer = false);
          _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
          await _refreshPeers(preserveSelection: false);
        }
        return;
      }
      setState(() {
        _peerBots = roster.profiles;
        _selectedTargetProfile = roster.profiles.isNotEmpty
            ? roster.profiles.first.name
            : null;
        _discoveringPeer = false;
        if (roster.profiles.isEmpty) {
          _peerDiscoverError = l.ng_h1xm_peer_no_bots(peer.label);
        }
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _discoveringPeer = false;
        _peerDiscoverError = l.ng_h1xm_peer_discover_failed(peer.label, '$e');
      });
    } finally {
      session.close();
    }
  }

  Future<void> _confirmAndSendDm() async {
    final peer = _selectedPeer;
    final targetProfile = _selectedTargetProfile;
    final body = _dmController.text.trim();
    if (peer == null || targetProfile == null || body.isEmpty || _busy) return;
    final l = context.sharedL10n;
    if (!peer.isSnapshotCurrent) {
      _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
      await _refreshPeers(preserveSelection: false);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('bot-relay-dm-confirm-dialog'),
        title: Text(l.ng_h1xm_dm_confirm_title),
        content: Text(
          l.ng_h1xm_dm_confirm_body(
            widget.senderBot.handle,
            widget.homeConnection.label,
            targetProfile,
            peer.label,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('bot-relay-dm-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('bot-relay-dm-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.ng_h1xm_dm_send_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _disposed) return;
    if (!peer.isSnapshotCurrent) {
      _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
      await _refreshPeers(preserveSelection: false);
      return;
    }

    setState(() {
      _busy = true;
      _relayError = null;
      _lastDmResult = null;
    });
    try {
      final result = await _relayService.sendCrossGatewayDm(
        peerConnection: peer,
        senderProfile: widget.senderBot.name,
        senderHandle: widget.senderBot.handle,
        senderTitle: widget.senderBot.title,
        targetProfile: targetProfile,
        body: body,
        homeStillCurrent: () =>
            mounted &&
            !_disposed &&
            ConnectionMutationBarrier.isCurrent(
              widget.homeConnection.id,
              _homeAccount,
            ),
      );
      if (!mounted || _disposed) return;
      setState(() {
        _lastDmResult = result;
        _busy = false;
      });
      if (result.outcome == CrossGatewayDmOutcome.settled) {
        _dmController.clear();
      }
    } on WorkspaceException catch (e) {
      if (!mounted || _disposed) return;
      if (e.reason == WorkspaceFailure.stale && !peer.isSnapshotCurrent) {
        setState(() => _busy = false);
        _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
        await _refreshPeers(preserveSelection: false);
        return;
      }
      setState(() {
        _busy = false;
        _relayError = '$e';
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _busy = false;
        _relayError = '$e';
      });
    }
  }

  Future<void> _drainOutbox() async {
    final peer = _selectedPeer;
    if (peer == null || _busy) return;
    final l = context.sharedL10n;
    if (!peer.isSnapshotCurrent) {
      _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
      await _refreshPeers(preserveSelection: false);
      return;
    }
    setState(() {
      _busy = true;
      _relayError = null;
      _outboxResults = const [];
    });
    try {
      final target = await _bound();
      if (!_owns(target)) return;
      final results = await _relayService.drainAndRelayOutbox(
        homeTarget: target,
        selectedPeers: [peer],
      );
      if (!mounted || _disposed) return;
      setState(() {
        _busy = false;
        _outboxPendingSignaled = false;
        _outboxResults = results;
      });
    } on WorkspaceException catch (e) {
      if (!mounted || _disposed) return;
      if (e.reason == WorkspaceFailure.stale && !peer.isSnapshotCurrent) {
        setState(() => _busy = false);
        _invalidateStalePeers(l.ng_h1xm_peer_changed_refresh);
        await _refreshPeers(preserveSelection: false);
        return;
      }
      setState(() {
        _busy = false;
        _relayError = '$e';
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _busy = false;
        _relayError = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final peer = _selectedPeer;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: SingleChildScrollView(
            key: const Key('bot-relay-sheet-scroll'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${l.ng_h1xm_relay_sheet_title} · @${widget.senderBot.handle}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: l.close,
                      icon: const Icon(Icons.close),
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // ── Section 1: Teammate deliveries (`bot_delivery.list`) ──
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.ng_h1xm_waits_title,
                        style: NgType.label.copyWith(color: c.text),
                      ),
                    ),
                    IconButton(
                      key: const Key('bot-relay-refresh-deliveries'),
                      tooltip: l.refresh,
                      icon: const Icon(Icons.refresh, size: 18),
                      onPressed: _loadingDeliveries
                          ? null
                          : () => unawaited(_refreshDeliveries()),
                    ),
                  ],
                ),
                if (_loadingDeliveries)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  )
                else if (_deliveriesUnsupported)
                  Text(
                    l.ng_h1xm_waits_unsupported,
                    key: const Key('bot-relay-deliveries-unsupported'),
                    style: NgType.caption.copyWith(color: c.text2),
                  )
                else if (_deliveries.isEmpty)
                  Text(
                    l.ng_h1xm_waits_empty,
                    key: const Key('bot-relay-deliveries-empty'),
                    style: NgType.caption.copyWith(color: c.text2),
                  )
                else
                  TeammateWaitsStrip(
                    rows: _deliveries,
                    dismissedIds: _dismissed,
                    stale: _deliveriesStale,
                    onOpenTeammate: widget.onOpenLocalTeammate,
                    onDismiss: (id) => unawaited(_dismissDelivery(id)),
                  ),
                const SizedBox(height: 14),
                // ── Section 2: Peer gateway selection ─────────────────────
                if (_peers.isEmpty)
                  Text(
                    l.ng_h1xm_relay_no_peers,
                    key: const Key('bot-relay-no-peers'),
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  )
                else ...[
                  KeyedSubtree(
                    key: ValueKey(_peerPickerEpoch),
                    child: DropdownButtonFormField<String>(
                      key: const Key('bot-relay-peer-picker'),
                      isExpanded: true,
                      initialValue: peer?.id,
                      decoration: InputDecoration(
                        labelText: l.ng_h1xm_peer_gateway_label,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final p in _peers)
                          DropdownMenuItem<String>(
                            value: p.id,
                            child: Text(
                              p.label.isNotEmpty ? p.label : p.host,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy || _discoveringPeer
                          ? null
                          : (id) => setState(() {
                              _selectedPeerId = id;
                              _peerBots = const [];
                              _selectedTargetProfile = null;
                              _peerDiscoverError = null;
                              _relayError = null;
                            }),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('bot-relay-discover-peer'),
                      icon: _discoveringPeer
                          ? const SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.travel_explore_outlined, size: 18),
                      label: Text(l.ng_h1xm_peer_discover_action),
                      onPressed: _busy || _discoveringPeer || peer == null
                          ? null
                          : () => unawaited(_discoverPeerBots()),
                    ),
                  ),
                  if (_peerDiscoverError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _peerDiscoverError!,
                      key: const Key('bot-relay-discover-error'),
                      style: NgType.caption.copyWith(color: c.danger),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // ── Section 3: Cross-gateway bot DM ───────────────────────
                  Text(
                    l.ng_h1xm_dm_section,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                  const SizedBox(height: 8),
                  if (_peerBots.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      key: const Key('bot-relay-target-bot-picker'),
                      isExpanded: true,
                      initialValue: _selectedTargetProfile,
                      decoration: InputDecoration(
                        labelText: l.ng_h1xm_dm_target_bot,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final b in _peerBots)
                          DropdownMenuItem<String>(
                            value: b.name,
                            child: Text(
                              '${b.title} (@${b.handle})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (val) =>
                                setState(() => _selectedTargetProfile = val),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('bot-relay-dm-input'),
                      controller: _dmController,
                      enabled: !_busy,
                      maxLines: 3,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l.ng_h1xm_dm_message_label,
                        hintText: l.ng_h1xm_dm_message_hint(
                          widget.senderBot.handle,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FilledButton.icon(
                        key: const Key('bot-relay-dm-send'),
                        icon: const Icon(Icons.send_outlined, size: 18),
                        label: Text(l.ng_h1xm_dm_send_action),
                        onPressed:
                            !_busy &&
                                _selectedTargetProfile != null &&
                                _dmController.text.trim().isNotEmpty
                            ? () => unawaited(_confirmAndSendDm())
                            : null,
                      ),
                    ),
                  ],
                  if (_lastDmResult != null) ...[
                    const SizedBox(height: 8),
                    _DmOutcomeBanner(result: _lastDmResult!),
                  ],
                  const SizedBox(height: 14),
                  // ── Section 4: Peer roster sync & outbox relay ────────────
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.ng_h1xm_relay_ops_section,
                          style: NgType.label.copyWith(color: c.text),
                        ),
                      ),
                      if (_outboxPendingSignaled)
                        Container(
                          key: const Key('bot-relay-outbox-pending-badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.warningSoft,
                            borderRadius: BorderRadius.circular(NgRadii.sm),
                          ),
                          child: Text(
                            l.ng_h1xm_relay_outbox_pending_badge,
                            style: NgType.caption.copyWith(color: c.warning),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('bot-relay-drain-outbox'),
                        icon: const Icon(Icons.outbox_outlined, size: 18),
                        label: Text(l.ng_h1xm_relay_drain_action),
                        onPressed: _busy || peer == null
                            ? null
                            : () => unawaited(_drainOutbox()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.ng_h1xm_relay_sync_unavailable,
                    key: const Key('bot-relay-sync-unavailable'),
                    style: NgType.caption.copyWith(color: c.text2),
                  ),
                  if (_outboxResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      l.ng_h1xm_relay_drain_summary('${_outboxResults.length}'),
                      key: const Key('bot-relay-drain-summary'),
                      style: NgType.caption.copyWith(color: c.text2),
                    ),
                    for (final item in _outboxResults)
                      Padding(
                        key: Key('bot-relay-outbox-item-${item.envelope.id}'),
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${item.envelope.fromHandle} → @${item.envelope.targetHandle}: ${item.outcome.name}${item.detail != null && item.detail!.isNotEmpty ? ' (${item.detail})' : ''}',
                          style: NgType.caption.copyWith(
                            color: item.outcome == CrossGatewayDmOutcome.settled
                                ? c.text2
                                : c.danger,
                          ),
                        ),
                      ),
                  ],
                ],
                if (_relayError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _relayError!,
                    key: const Key('bot-relay-error'),
                    style: NgType.caption.copyWith(color: c.danger),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DmOutcomeBanner extends StatelessWidget {
  const _DmOutcomeBanner({required this.result});

  final CrossGatewayDmResult result;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final isError =
        result.outcome == CrossGatewayDmOutcome.failed ||
        result.outcome == CrossGatewayDmOutcome.unknownOutcome;
    final text = switch (result.outcome) {
      CrossGatewayDmOutcome.settled => l.ng_h1xm_dm_settled(
        result.targetProfile,
        result.replyText ?? '',
      ),
      CrossGatewayDmOutcome.inProgress => l.ng_h1xm_dm_in_progress(
        result.targetProfile,
        result.reasonCode ?? 'queued',
      ),
      CrossGatewayDmOutcome.failed => l.ng_h1xm_dm_failed(
        result.targetProfile,
        result.errorText ?? result.reasonCode ?? 'failed',
      ),
      CrossGatewayDmOutcome.unknownOutcome => l.ng_h1xm_dm_unknown(
        result.targetProfile,
      ),
    };
    return Container(
      key: const Key('bot-relay-dm-outcome'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isError ? c.dangerSoft : c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(
          color: isError ? c.danger.withValues(alpha: 0.4) : c.stroke,
        ),
      ),
      child: Text(
        text,
        style: NgType.caption.copyWith(color: isError ? c.danger : c.text),
      ),
    );
  }
}
