// Root of the NextGen interface. Picks the gateway in use (or shows the
// connect screen when there is none), keeps its live connection running and
// hosts NextGen's own navigator so every screen sees [NgScope].
import '../core/bubbles/agent_bubbles_controller.dart';
import '../core/bubbles/agent_bubbles_prefs.dart';
import '../core/free_models/free_models_assignments.dart'
    show readBotsFromWorkspace;
import '../core/free_models/free_models_monitor_service.dart';
import '../core/services/connector_push.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/services/android_auto_notifications.dart';
import '../core/services/android_share_intent_service.dart';
import '../core/services/android_launch_intent_service.dart';
import '../core/services/client_direct_voice.dart';
import '../core/services/composer_draft_store.dart';
import '../core/services/connection_manager.dart';
import '../core/services/connection_mutation_barrier.dart';
import '../core/services/gateway_fleet.dart';
import '../core/services/hermes_sign_in.dart';
import '../core/services/local_runtime_platform.dart';
import '../core/screens/provider_oauth_screen.dart';
import '../core/services/notification_approval_authority.dart';
import '../core/services/notification_prefs.dart';
import '../core/services/provider_oauth_flow_store.dart';
import '../core/services/server_profile_switcher.dart';
import '../core/services/tailnet_runtime.dart';
import '../core/services/turn_notification_service.dart';
import '../core/utils/platform_capabilities.dart';
import '../core/widgets/server_profile_sheet.dart';
import '../core/widgets/tailnet_connection_card.dart';
import '../core/workspace/profile_presentation_store.dart';
import 'data/chat_controller.dart';
import 'data/local_background_controller.dart';
import 'data/local_background_work.dart';
import 'data/model_capabilities.dart';
import 'data/nextgen_gateway.dart';
import 'data/silent_reply.dart';
import 'nextgen_preferences.dart';
import 'theme/nextgen_theme.dart';
import 'ui/connect_screen.dart';
import 'ui/first_run.dart';
import 'ui/local_runtime_screen.dart';
import 'ui/main_page.dart';
import 'ui/nextgen_scope.dart';
import 'ui/sign_in_web_page.dart';
import 'ui/widgets.dart';
import 'nextgen_l10n.dart';

class _RetainedNextGenGateway {
  _RetainedNextGenGateway({
    required this.gateway,
    required this.mutation,
    required this.requestSub,
    required this.withdrawnSub,
    required this.activityListener,
  });

  final NextGenGateway gateway;
  final Object? mutation;
  final StreamSubscription<NgServerRequest> requestSub;
  final StreamSubscription<String> withdrawnSub;
  final VoidCallback activityListener;
  bool settled = false;

  void detach() {
    unawaited(requestSub.cancel());
    unawaited(withdrawnSub.cancel());
    gateway.removeActivityListener(activityListener);
    gateway.onParkedTurnFinished = null;
  }

  void dispose() {
    detach();
    gateway.dispose();
  }
}

class NextGenHome extends StatefulWidget {
  const NextGenHome({
    super.key,
    required this.connManager,
    this.testGatewayFactory,
    this.testProfileLoader,
    this.shareIntents,
    this.launchIntents,
    this.localRuntime,
  });
  final AndroidShareIntentService? shareIntents;
  final AndroidLaunchIntentService? launchIntents;
  final ConnectionManager connManager;
  final LocalRuntimeController? localRuntime;
  @visibleForTesting
  final NextGenGateway Function(SavedConnection)? testGatewayFactory;
  @visibleForTesting
  final ServerProfileLoader? testProfileLoader;

  @override
  State<NextGenHome> createState() => _NextGenHomeState();
}

class _NextGenHomeState extends State<NextGenHome> with WidgetsBindingObserver {
  static const _maxSettledRetained = 2;
  static const _replyTurnId = 'nextgen-reply';

  var _navigator = GlobalKey<NavigatorState>();
  List<SavedConnection>? _connections;
  NextGenGateway? _gateway;
  final LinkedHashMap<String, _RetainedNextGenGateway> _retained =
      LinkedHashMap();
  String? _loadError;
  SavedConnection? _tailnetRecovery;
  String? _tailnetRecoveryError;
  int _reloadGeneration = 0;
  int _profileSwitchGeneration = 0;
  int _localResumeGeneration = 0;
  bool _localResuming = false;
  SavedConnection? _pendingLocalConnection;
  String? _localResumeError;
  bool _foreground = true;
  int _lifecycleTurn = 0;
  final LocalBackgroundWorkMonitor _localBackgroundWorkMonitor =
      LocalBackgroundWorkMonitor(sync: LocalBackgroundWorkSync.instance);
  late final FreeModelsMonitorService _freeModelsMonitor =
      FreeModelsMonitorService(prefs: _manager.prefs);

  LocalRuntimeController get _localRuntime =>
      widget.localRuntime ?? LocalRuntimeController.instance;

  bool _coldStart = true;
  late final ProviderOAuthFlowStore _oauthFlows = ProviderOAuthFlowStore(
    _manager.prefs,
  );
  bool _oauthRestoreQueued = false;

  MaterialPageRoute<void> _providerOAuthRoute(NextGenGateway gateway) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'provider-oauth-return-route'),
      builder: (_) => ProviderOAuthScreen(
        connection: gateway.connection,
        dashboardClient: gateway.dashboard,
        flowStore: _oauthFlows,
        onProviderChanged: () {
          unawaited(NgModelCapabilities.of(gateway.dashboard).invalidate());
        },
      ),
    );
  }

  void _queuePendingProviderRestore() {
    if (_oauthRestoreQueued) return;
    _oauthRestoreQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _oauthRestoreQueued = false;
      if (!mounted || !_foreground) return;
      final gateway = _gateway;
      if (gateway == null || gateway.isDisposed) return;
      final key = _oauthFlows.keyFor(gateway.connection);
      if (_oauthFlows.read(gateway.connection) == null ||
          ProviderOAuthScreen.hasMountedFlow(key)) {
        return;
      }
      final navigator = _navigator.currentState;
      if (navigator == null) return;
      unawaited(navigator.push(_providerOAuthRoute(gateway)));
    });
  }

  NgMainPage _mainPage() {
    final cold = _coldStart;
    _coldStart = false;
    return NgMainPage(
      coldStart: cold,
      shareIntents: widget.shareIntents,
      launchIntents: widget.launchIntents,
    );
  }

  ConnectionManager get _manager => widget.connManager;

  static String _slotKey(SavedConnection connection) =>
      connectionProfileScopeKey(connection.id, connection.gatewayProfile);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null) {
      _foreground =
          lifecycle == AppLifecycleState.resumed ||
          (!isWindowsPlatform && lifecycle == AppLifecycleState.inactive);
    }
    nextGenOpenRequest.addListener(_onOpenRequest);
    nextGenNotificationAnswer.addListener(_onNotificationAnswer);
    nextGenConnectionRequest.addListener(_onConnectionRequest);
    LocalCloudBackgroundController.instance.addListener(
      _syncLocalBackgroundWork,
    );
    _localRuntime.addListener(_onLocalRuntimeState);
    // Re-assert the saved "keep working in background" choice to the native
    // runtime (it may have restarted) so cloud turns can hold its service.
    if (isLocalRuntimeBuild) {
      unawaited(LocalCloudBackgroundController.instance.load());
    }
    if (supportsAgentBubbles) {
      unawaited(AgentBubblesPrefs.instance.load());
    }
    unawaited(_reload());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    _foreground =
        state == AppLifecycleState.resumed ||
        (!isWindowsPlatform && state == AppLifecycleState.inactive);
    if (_foreground != wasForeground) {
      _lifecycleTurn++;
    }
    if (!_foreground && wasForeground) {
      AgentBubblesController.instance.attachGateway(_gateway);
      unawaited(AgentBubblesController.instance.setMinimised(true));
      for (final entry in _retained.values.toList()) {
        unawaited(_notifyParkedOpenRequestsOnBackground(entry));
      }
    } else if (_foreground && !wasForeground) {
      unawaited(AgentBubblesController.instance.setMinimised(false));
      for (final entry in _retained.values.toList()) {
        _cancelParkedNotifications(entry.gateway);
      }
      final gateway = _gateway;
      if (gateway != null && gateway.connection.isLocalDevice) {
        unawaited(_recoverLocalRuntime(gateway, explicit: false));
      }
      if (state == AppLifecycleState.resumed) {
        unawaited(_freeModelsMonitor.checkOnResumeIfStale());
      }
      _queuePendingProviderRestore();
    }
  }

  // Foreground-return / Retry recovery of the on-device runtime. Android may
  // stop (trim) or freeze `:local_hermes` while Ares is backgrounded; the
  // chat's socket can then only redial a dead loopback port. Runtime policy
  // stays foreground-only: nothing here runs while Ares is in the background.
  int _localRecoveryGeneration = 0;
  NextGenGateway? _localRecoveryGateway;
  Future<void>? _localRecoveryFlight;

  Future<void> _recoverLocalRuntime(
    NextGenGateway gateway, {
    required bool explicit,
  }) {
    final flight = _localRecoveryFlight;
    if (flight != null && identical(_localRecoveryGateway, gateway)) {
      return flight;
    }
    final generation = ++_localRecoveryGeneration;
    late final Future<void> next;
    next = _performLocalRecovery(gateway, generation, explicit: explicit)
        .whenComplete(() {
          if (identical(_localRecoveryFlight, next)) {
            _localRecoveryFlight = null;
            _localRecoveryGateway = null;
          }
        });
    _localRecoveryGateway = gateway;
    _localRecoveryFlight = next;
    return next;
  }

  Future<void> _performLocalRecovery(
    NextGenGateway gateway,
    int generation, {
    required bool explicit,
  }) async {
    bool owns() =>
        mounted &&
        generation == _localRecoveryGeneration &&
        identical(_gateway, gateway) &&
        !gateway.isDisposed;
    if (!owns() || !gateway.connection.isLocalDevice) return;
    // A healthy connected socket is left alone: probing a runtime that is busy
    // generating is not evidence that it died.
    if (!explicit &&
        gateway.state.isConnected &&
        _localRuntime.matchesLiveEndpoint(gateway.connection)) {
      return;
    }
    final healthy = await _localRuntime.verifyLiveEndpoint(gateway.connection);
    if (!owns()) return;
    if (healthy) {
      // Same verified endpoint and credential: only the transport needs to
      // reconnect; the open chat, its receipts and WAL stay with this owner.
      if (!gateway.state.isConnected) gateway.retry();
      return;
    }
    if (!_foreground) return; // Foreground-only runtime: never start hidden.
    gateway.beginLocalRuntimeRecovery(ngL.ng_local_starting);
    SavedConnection? updated;
    Object? failure;
    try {
      updated = await _localRuntime.ensureRunningAndBind(
        _manager,
        // A rename since the gateway opened lives in the saved list.
        label: _savedLabel(gateway.connection),
        isCurrent: owns,
      );
    } catch (e) {
      failure = e;
    }
    if (!owns()) return;
    if (failure != null || updated == null) {
      gateway.endLocalRuntimeRecovery(
        failure: failure == null
            ? ngL.ng_local_stopped_status
            : _localFailureText(failure),
      );
      return;
    }
    if (_sameAccess(updated, gateway.connection)) {
      gateway.endLocalRuntimeRecovery();
      return;
    }
    // The restarted runtime rotated its loopback port/credential: rebind
    // through the same path as Settings → Use this device. The replacement
    // reopens the chat from durable history; an interrupted turn stays
    // uncertain under the existing receipt/WAL policy and is never resent.
    final list = await _manager.loadConnectionsWithSecrets();
    if (!owns()) return;
    setState(() => _connections = list);
    _use(updated, force: true, revokeSiblings: true);
  }

  static String _localFailureText(Object error) {
    final text = error is StateError ? error.message : '$error';
    return text.length > 160 ? '${text.substring(0, 160)}…' : text;
  }

  void _syncNextGenTurnActive() {
    final active =
        (_gateway?.hasRunningChat ?? false) ||
        _retained.values.any((e) => e.gateway.hasRunningChat);
    nextGenTurnActive.value = active;
    _syncLocalBackgroundWork();
  }

  void _onLocalRuntimeState() {
    if (!mounted) return;
    if (!_localRuntime.status.running) {
      // Native already drops its IDs on stop. Drop Dart's desired/confirmed
      // state too, so a stopped incarnation cannot be resurrected by a later
      // chat callback and a replacement runtime starts from a clean ledger.
      _localBackgroundWorkMonitor.bind(null);
      LocalBackgroundWorkSync.instance.clear();
      return;
    }
    _syncLocalBackgroundWork();
  }

  /// Cloud-model turns and server-reported non-local autonomous jobs on the
  /// on-device account hold the native background service while allowed.
  /// On-device-model work never does.
  void _syncLocalBackgroundWork() {
    final gateways = <NextGenGateway>[
      ?_gateway,
      for (final entry in _retained.values) entry.gateway,
    ];
    final localGateways = isLocalRuntimeBuild && _localRuntime.status.running
        ? gateways
              .where((gw) => !gw.isDisposed && gw.connection.isLocalDevice)
              .toList()
        : const <NextGenGateway>[];
    // During a same-account profile handoff, keep reading the connected
    // retained profile until its replacement has a live socket.
    final localGateway =
        localGateways
            .where((gw) => gw.socket?.isConnected == true)
            .firstOrNull ??
        localGateways.firstOrNull;
    _localBackgroundWorkMonitor.bind(
      localGateway == null
          ? null
          : LocalBackgroundWorkBinding(
              owner: localGateway,
              scope: connectionProfileScopeKey(
                localGateway.connection.id,
                localGateway.profile,
              ),
              socket: () => localGateway.socket,
              isValid: () =>
                  mounted &&
                  !localGateway.isDisposed &&
                  localGateway.socket?.isConnected == true,
              read: () => readLocalHermesBackgroundWork(localGateway),
            ),
    );
    LocalBackgroundWorkSync.instance.sync(
      localCloudWorkItems([
        for (final gw in gateways)
          if (!gw.isDisposed)
            LocalWorkAccount(
              connectionId: gw.connection.id,
              isLocalDevice:
                  gw.connection.isLocalDevice && _localRuntime.status.running,
              chats: gw.trackedChats,
            ),
      ], providerOf: (chat) => chat is NgChatController ? chat.provider : null),
    );
  }

  /// Switches to the connection something owned by it is waiting for.
  void _onConnectionRequest() {
    final id = nextGenConnectionRequest.value;
    final connections = _connections;
    if (id == null || connections == null) return;
    nextGenConnectionRequest.value = null;
    if (_gateway?.connection.id == id) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    unawaited(_switchTo(id));
  }

  SavedConnection? _resolveOpenTarget(
    List<SavedConnection> list,
    NgOpenRequest request,
  ) {
    final saved = list.where((c) => c.id == request.connectionId).firstOrNull;
    final fresh = _manager
        .getConnections()
        .where((c) => c.id == request.connectionId)
        .firstOrNull;
    final scope = pendingWindowsToastTarget;
    if (saved == null) {
      pendingWindowsToastTarget = null;
      nextGenOpenRequest.value = null;
      return null;
    }
    if (scope != null) {
      final resolved = scope.resolve(saved);
      if (resolved == null || scope.resolve(fresh) == null) {
        pendingWindowsToastTarget = null;
        nextGenOpenRequest.value = null;
        return null;
      }
      return resolved;
    }
    final SavedConnection candidate;
    if (request.hasProfile) {
      final targetProfile = normalizeServerProfile(request.profile);
      final savedProfile = normalizeServerProfile(saved.gatewayProfile);
      if (targetProfile == savedProfile) {
        candidate = saved;
      } else if (supportsServerProfileSwitching(saved)) {
        candidate = saved.copyWith(
          gatewayProfile: targetProfile,
          clearGatewayProfile: targetProfile == null,
        );
      } else {
        nextGenOpenRequest.value = null;
        return null;
      }
    } else {
      candidate = saved;
    }
    if (request.accountBinding != null || request.originMutation != null) {
      final freshCandidate = fresh == null
          ? null
          : (request.hasProfile &&
                    normalizeServerProfile(fresh.gatewayProfile) !=
                        normalizeServerProfile(candidate.gatewayProfile)
                ? (supportsServerProfileSwitching(fresh)
                      ? fresh.copyWith(
                          gatewayProfile: normalizeServerProfile(
                            candidate.gatewayProfile,
                          ),
                          clearGatewayProfile:
                              normalizeServerProfile(
                                candidate.gatewayProfile,
                              ) ==
                              null,
                        )
                      : null)
                : fresh);
      if (!NotificationApprovalAuthority.matchesOrigin(
            candidate,
            request.accountBinding,
            request.originMutation,
          ) ||
          freshCandidate == null ||
          !NotificationApprovalAuthority.matchesOrigin(
            freshCandidate,
            request.accountBinding,
            request.originMutation,
          )) {
        nextGenOpenRequest.value = null;
        return null;
      }
    }
    return candidate;
  }

  SavedConnection? _resolveAnswerTarget(
    List<SavedConnection> list,
    NgNotificationAnswer answer,
  ) {
    if (!answer.authority.isCurrent) {
      nextGenNotificationAnswer.value = null;
      return null;
    }
    final saved = list.where((c) => c.id == answer.connectionId).firstOrNull;
    if (saved == null) {
      nextGenNotificationAnswer.value = null;
      return null;
    }
    final targetProfile = normalizeServerProfile(answer.profile);
    final SavedConnection candidate;
    if (answer.hasProfile &&
        targetProfile != normalizeServerProfile(saved.gatewayProfile)) {
      if (!supportsServerProfileSwitching(saved)) {
        nextGenNotificationAnswer.value = null;
        return null;
      }
      candidate = saved.copyWith(
        gatewayProfile: targetProfile,
        clearGatewayProfile: targetProfile == null,
      );
    } else {
      candidate = saved;
    }
    if (!answer.authority.isCurrentFor(candidate)) {
      nextGenNotificationAnswer.value = null;
      return null;
    }
    return candidate;
  }

  SavedConnection? _pendingTarget(List<SavedConnection> list) {
    final request = nextGenOpenRequest.value;
    if (request != null) {
      return _resolveOpenTarget(list, request);
    }
    final answer = nextGenNotificationAnswer.value;
    if (answer != null) {
      return _resolveAnswerTarget(list, answer);
    }
    return null;
  }

  /// A notification named a chat: switch to its exact connection and immutable
  /// origin profile first; the main page opens the chat once that gateway is
  /// showing.
  void _onOpenRequest() {
    final request = nextGenOpenRequest.value;
    final connections = _connections;
    if (request == null || connections == null) return;
    final target = _resolveOpenTarget(connections, request);
    if (target == null) return;
    final current = _gateway?.connection;
    if (current != null &&
        current.id == target.id &&
        _sameAccess(current, target)) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    unawaited(_activateNotificationTarget(target));
  }

  /// An approval button pressed: answer directly on a matching retained sibling
  /// gateway if it owns the request, otherwise switch to the exact owning
  /// connection and profile so its main page handles it after validation.
  void _onNotificationAnswer() {
    final answer = nextGenNotificationAnswer.value;
    final connections = _connections;
    if (answer == null || connections == null) return;
    if (!answer.authority.isCurrent) {
      nextGenNotificationAnswer.value = null;
      return;
    }
    for (final entry in _retained.values.toList()) {
      final gw = entry.gateway;
      if (gw.isDisposed ||
          !answer.authority.isCurrentFor(gw.connection) ||
          !gw.openRequests.containsKey(answer.requestId)) {
        continue;
      }
      nextGenNotificationAnswer.value = null;
      unawaited(_answerRetainedRequest(gw, answer));
      return;
    }
    final current = _gateway?.connection;
    if (current != null && answer.authority.isCurrentFor(current)) {
      return;
    }
    final target = _resolveAnswerTarget(connections, answer);
    if (target == null) return;
    unawaited(_activateNotificationTarget(target));
  }

  Future<void> _answerRetainedRequest(
    NextGenGateway gateway,
    NgNotificationAnswer answer,
  ) async {
    if (!await answer.authority.validate()) return;
    if (!mounted ||
        gateway.isDisposed ||
        !answer.authority.isCurrentFor(gateway.connection)) {
      return;
    }
    final request = gateway.openRequests[answer.requestId];
    if (request == null) return;
    request.raw.respond({'choice': answer.choice});
    gateway.forgetRequest(answer.requestId);
    for (final chat in gateway.trackedChats) {
      if (chat is NgChatController) {
        chat.forgetRequest(answer.requestId);
      }
    }
    _cancelParkedRequest(gateway, answer.requestId);
  }

  Future<void> _activateNotificationTarget(SavedConnection target) async {
    final generation = ++_profileSwitchGeneration;
    final reloadGeneration = ++_reloadGeneration;
    var activeTarget = target;
    final saved = _connections?.where((c) => c.id == target.id).firstOrNull;
    if (saved != null &&
        supportsServerProfileSwitching(saved) &&
        normalizeServerProfile(saved.gatewayProfile) !=
            normalizeServerProfile(target.gatewayProfile)) {
      final persisted = await _manager.setGatewayProfile(
        target.id,
        target.gatewayProfile,
        current: saved,
      );
      if (!mounted ||
          generation != _profileSwitchGeneration ||
          reloadGeneration != _reloadGeneration) {
        return;
      }
      if (persisted != null) {
        activeTarget = persisted;
        final list = _connections;
        if (list != null) {
          setState(() {
            _connections = [
              for (final item in list)
                item.id == persisted.id ? persisted : item,
            ];
          });
        }
      }
    }
    if (activeTarget.tailnetEnabled) {
      final started = await _startTailnet(activeTarget, reloadGeneration);
      if (!started) return;
    } else if (mounted && reloadGeneration == _reloadGeneration) {
      setState(() {
        _tailnetRecovery = null;
        _tailnetRecoveryError = null;
      });
    }
    if (!mounted ||
        generation != _profileSwitchGeneration ||
        reloadGeneration != _reloadGeneration) {
      return;
    }
    _navigator.currentState?.popUntil((r) => r.isFirst);
    _use(activeTarget);
  }

  @override
  void dispose() {
    _profileSwitchGeneration++;
    _reloadGeneration++;
    _localResumeGeneration++;
    _localRecoveryGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    nextGenOpenRequest.removeListener(_onOpenRequest);
    nextGenNotificationAnswer.removeListener(_onNotificationAnswer);
    nextGenConnectionRequest.removeListener(_onConnectionRequest);
    LocalCloudBackgroundController.instance.removeListener(
      _syncLocalBackgroundWork,
    );
    _localRuntime.removeListener(_onLocalRuntimeState);
    _localBackgroundWorkMonitor.dispose();
    _freeModelsMonitor.dispose();
    LocalBackgroundWorkSync.instance.clear();
    _gateway?.removeActivityListener(_syncNextGenTurnActive);
    _gateway?.dispose();
    _gateway = null;
    for (final entry in _retained.values.toList()) {
      entry.dispose();
    }
    _retained.clear();
    nextGenTurnActive.value = false;
    super.dispose();
  }

  void _revokeRetainedFor(String connectionId) {
    final keys = _retained.entries
        .where((e) => e.value.gateway.connection.id == connectionId)
        .map((e) => e.key)
        .toList();
    for (final key in keys) {
      _retained.remove(key)?.dispose();
    }
    _syncNextGenTurnActive();
  }

  void _pruneInvalidRetained(List<SavedConnection> list) {
    final byId = {for (final c in list) c.id: c};
    final staleKeys = <String>[];
    for (final entry in _retained.entries) {
      final gw = entry.value.gateway;
      final saved = byId[gw.connection.id];
      final valid =
          saved != null &&
          !gw.isDisposed &&
          gw.draftAccountCurrent &&
          supportsServerProfileSwitching(saved) &&
          _sameServerAccessIgnoringProfile(gw.connection, saved);
      if (!valid) staleKeys.add(entry.key);
    }
    for (final key in staleKeys) {
      _retained.remove(key)?.dispose();
    }
    _evictOverflowSettledRetained();
    _syncNextGenTurnActive();
  }

  void _evictOverflowSettledRetained() {
    final settledKeys = [
      for (final entry in _retained.entries)
        if (entry.value.settled && !entry.value.gateway.hasOpenWork) entry.key,
    ];
    while (settledKeys.length > _maxSettledRetained) {
      final oldest = settledKeys.removeAt(0);
      _retained.remove(oldest)?.dispose();
    }
  }

  void _parkGateway(NextGenGateway gateway) {
    final slot = _slotKey(gateway.connection);
    gateway.removeActivityListener(_syncNextGenTurnActive);
    gateway.retainedInBackground = true;
    final mutation = ConnectionMutationBarrier.capture(gateway.connection.id);
    late final _RetainedNextGenGateway entry;
    void onActivity() {
      _syncNextGenTurnActive();
      if (!gateway.hasOpenWork) {
        entry.settled = true;
        _evictOverflowSettledRetained();
      } else {
        entry.settled = false;
      }
    }

    gateway.addActivityListener(onActivity);
    gateway.onParkedTurnFinished = (chat) {
      if (chat is NgChatController) {
        _onParkedTurnFinished(entry, chat);
      }
    };
    final requestSub = gateway.serverRequests.listen(
      (raw) => unawaited(_notifyParkedRequest(entry, raw)),
    );
    final withdrawnSub = gateway.withdrawnRequests.listen(
      (id) => _cancelParkedRequest(gateway, id),
    );
    entry = _RetainedNextGenGateway(
      gateway: gateway,
      mutation: mutation,
      requestSub: requestSub,
      withdrawnSub: withdrawnSub,
      activityListener: onActivity,
    );
    _retained.remove(slot)?.dispose();
    _retained[slot] = entry;
  }

  Future<void> _notifyParkedOpenRequestsOnBackground(
    _RetainedNextGenGateway entry,
  ) async {
    final turn = _lifecycleTurn;
    final gw = entry.gateway;
    await gw.revalidateOpenRequests();
    if (!mounted ||
        _foreground ||
        turn != _lifecycleTurn ||
        gw.isDisposed ||
        !gw.retainedInBackground) {
      return;
    }
    for (final raw in gw.openRequests.values.toList()) {
      await _notifyParkedRequest(entry, raw);
    }
  }

  Future<void> _notifyParkedRequest(
    _RetainedNextGenGateway entry,
    NgServerRequest raw,
  ) async {
    final gw = entry.gateway;
    if (_foreground || !mounted || gw.isDisposed || !gw.retainedInBackground) {
      return;
    }
    if (gw.postedNotificationRequests.containsKey(raw.id)) return;
    if (!gw.openRequests.containsKey(raw.id)) return;
    final input = NgInputRequest.parse(raw);
    if (input == null) return;
    if (!gw.rememberNotifiedRequest(raw.id)) return;
    final runtime = raw.sessionId;
    final stored = isWindowsPlatform
        ? (runtime == null ? null : gw.storedIdFor(runtime))
        : (runtime == null ? null : gw.storedIdFor(runtime) ?? runtime);
    final turn = _lifecycleTurn;
    bool stillNeeded() =>
        mounted &&
        !_foreground &&
        turn == _lifecycleTurn &&
        !gw.isDisposed &&
        gw.retainedInBackground &&
        (!isWindowsPlatform ||
            ConnectionMutationBarrier.isCurrent(
              gw.connection.id,
              entry.mutation,
            )) &&
        gw.awaitsAnswer(raw.id);
    final approval = input.kind == NgRequestKind.approval;
    final kind = approval
        ? HermesNotificationKind.approval
        : HermesNotificationKind.input;
    final posted = await TurnNotificationService.shared.showKind(
      origin: gw.connection,
      kind: kind,
      title: input.title,
      body: input.body.isNotEmpty
          ? input.body
          : (input.command ?? ngL.ng_hermes_is_waiting_for_you),
      eventId: raw.id,
      windowsStillNeeded: isWindowsPlatform ? stillNeeded : null,
      sessionId: stored,
      connectionId: gw.connection.id,
      profile: gw.profile,
      actions: approval
          ? [
              TurnNotificationAction(id: 'approve', label: ngL.ng_allow_once),
              TurnNotificationAction(id: 'reject', label: ngL.ng_deny),
            ]
          : const [],
      payload: jsonEncode({
        ...TurnNotificationService.originPayload(gw.connection),
        'sessionId': stored,
        'requestId': raw.id,
      }),
    );
    if (!posted) return;
    if (!stillNeeded()) {
      await TurnNotificationService.shared.cancelKind(
        kind: kind,
        eventId: raw.id,
        sessionId: stored,
        connectionId: gw.connection.id,
        profile: gw.profile,
      );
      return;
    }
    gw.postedNotificationRequests[raw.id] = (
      kind: kind,
      sessionId: stored,
      connectionId: gw.connection.id,
      profile: gw.profile,
    );
  }

  void _cancelParkedRequest(NextGenGateway gateway, String id) {
    final posted = gateway.postedNotificationRequests.remove(id);
    if (posted == null) return;
    unawaited(
      TurnNotificationService.shared.cancelKind(
        kind: posted.kind,
        eventId: id,
        sessionId: posted.sessionId,
        connectionId: posted.connectionId,
        profile: posted.profile,
      ),
    );
  }

  void _cancelParkedNotifications(NextGenGateway gateway) {
    for (final id in gateway.postedNotificationRequests.keys.toList()) {
      _cancelParkedRequest(gateway, id);
    }
    for (final sid in gateway.postedReplySessionIds.toList()) {
      gateway.postedReplySessionIds.remove(sid);
      unawaited(
        TurnNotificationService.shared.cancelTurnCompleted(
          _replyTurnId,
          sessionId: sid,
          connectionId: gateway.connection.id,
          profile: gateway.profile,
        ),
      );
    }
  }

  void _onParkedTurnFinished(
    _RetainedNextGenGateway entry,
    NgChatController chat,
  ) {
    final gw = entry.gateway;
    if (!mounted || gw.isDisposed) return;
    _syncNextGenTurnActive();
    if (!gw.hasOpenWork) {
      entry.settled = true;
      _evictOverflowSettledRetained();
    }
    final label = chat.title.isEmpty ? ngL.ng_hermes_replied : chat.title;
    // As the main page: a projected car still gets its conversation (#252).
    final route = AndroidAutoNotifications.replyRoute(
      onScreen: _foreground,
      stopped: chat.lastTurnInterrupted,
      serverPush: ConnectorPush.instance.state.value.deliversRepliesFor(
        gw.connection.id,
      ),
      failed: chat.lastTurnFailed,
    );
    if (route.skip case final reason?) {
      TurnNotificationService.recordAttempt(
        'reply',
        label,
        'skipped',
        detail: reason,
      );
      return;
    }
    if (ngTurnEndedSilently(chat)) {
      // `[SILENT]` means nothing to report, on the phone or in the car (#540).
      TurnNotificationService.recordAttempt(
        'reply',
        label,
        'skipped',
        detail: 'silent reply',
      );
      return;
    }
    final stored = chat.storedId;
    final reply = chat.items.whereType<NgAssistantItem>().lastOrNull;
    var text = reply?.text.trim() ?? '';
    final failed = chat.lastTurnFailed;
    if (failed && (chat.error?.isNotEmpty ?? false)) text = chat.error!;
    final title = chat.title.isEmpty ? ngL.ng_hermes_replied : chat.title;
    final body = text.isEmpty
        ? (failed ? ngL.ng_the_turn_failed : ngL.ng_the_turn_finished)
        : text.length > 180
        ? '${text.substring(0, 180)}…'
        : text;
    final conversation =
        ConnectionMutationBarrier.isCurrent(gw.connection.id, entry.mutation) &&
            text.isNotEmpty
        ? TurnNotificationService.conversationTarget(
            _manager,
            gw.connection,
            stored,
          )
        : null;
    final notifications = TurnNotificationService.shared;
    unawaited(
      failed
          ? notifications.showTurnFailed(
              origin: gw.connection,
              title: title,
              turnSummary: body,
              turnId: _replyTurnId,
              sessionId: stored,
              connectionId: gw.connection.id,
            )
          : notifications.showTurnCompleted(
              origin: gw.connection,
              title: title,
              turnSummary: body,
              turnId: _replyTurnId,
              sessionId: stored,
              connectionId: gw.connection.id,
              conversation: conversation,
              carOnlyElse: route.carOnlyElse,
            ),
    );
    if (stored != null) gw.postedReplySessionIds.add(stored);
  }

  Future<bool> _startTailnet(SavedConnection connection, int generation) async {
    if (!connection.tailnetEnabled) return true;
    if (!mounted || generation != _reloadGeneration) return false;
    final current = _gateway;
    final revokeCurrent =
        current != null &&
        current.connection.id == connection.id &&
        !current.connection.tailnetEnabled;
    final revokeRetained = _retained.values.any(
      (entry) =>
          entry.gateway.connection.id == connection.id &&
          !entry.gateway.connection.tailnetEnabled,
    );
    if (revokeRetained) _revokeRetainedFor(connection.id);
    if (revokeCurrent) {
      current.removeActivityListener(_syncNextGenTurnActive);
      current.retainedInBackground = false;
      current.dispose();
    }
    if (mounted && generation == _reloadGeneration) {
      setState(() {
        if (revokeCurrent) _gateway = null;
        _tailnetRecovery = connection;
        _tailnetRecoveryError = null;
      });
    }
    if (revokeCurrent) _syncNextGenTurnActive();
    try {
      await TailnetRuntime.instance.ensureStarted(connection);
    } catch (error) {
      if (mounted && generation == _reloadGeneration) {
        setState(() {
          _tailnetRecovery = connection;
          _tailnetRecoveryError = '$error';
        });
      }
      return false;
    }
    if (!mounted || generation != _reloadGeneration) return false;
    setState(() {
      _tailnetRecovery = null;
      _tailnetRecoveryError = null;
    });
    return true;
  }

  void _tailnetConnectionChanged(SavedConnection updated) {
    if (!mounted) return;
    setState(() {
      _tailnetRecovery = null;
      _tailnetRecoveryError = null;
      _loadError = null;
      _connections = _connections
          ?.map(
            (connection) => connection.id == updated.id ? updated : connection,
          )
          .toList();
    });
    // Reload immediately invalidates any older registration continuation. The
    // updated opt-in is authoritative; disabling never resurrects a saved
    // Tailscale-enabled gateway when the old native call completes.
    unawaited(_reload(select: updated.id, force: true));
  }

  Future<void> _reload({String? select, bool force = false}) async {
    final generation = ++_reloadGeneration;
    try {
      final list = await _manager.loadConnectionsWithSecrets();
      if (!mounted || generation != _reloadGeneration) return;
      // Anyone with a saved gateway is past first run, including upgraders:
      // signing out of the last one returns to the connect form.
      if (list.isNotEmpty &&
          _manager.prefs.getBool(ngFirstRunDoneKey) != true) {
        unawaited(
          _manager.prefs
              .setBool(ngFirstRunDoneKey, true)
              .catchError((Object _) => false),
        );
      }
      _pruneInvalidRetained(list);
      // A notification's connection (and immutable origin profile) is an
      // explicit choice. Always evaluate it: _pendingTarget also clears stale
      // requests.
      final pending = _pendingTarget(list);
      final explicitId = select ?? pending?.id;
      final primary = GatewayFleet.primaryId(_manager, list);
      final wanted =
          explicitId ??
          _gateway?.connection.id ??
          primary ??
          NextGenPreferences.currentConnectionId(_manager.prefs);
      SavedConnection? pick;
      if (select == null && pending != null) {
        pick = pending;
      } else {
        pick =
            list.where((c) => c.id == wanted).firstOrNull ??
            list.where((c) => c.singleLogin).firstOrNull ??
            list.firstOrNull;
      }
      setState(() {
        _connections = list;
        _loadError = null;
        _tailnetRecovery = null;
        _tailnetRecoveryError = null;
      });
      if (pick != null && pick.tailnetEnabled) {
        final started = await _startTailnet(pick, generation);
        if (!started) return;
      }
      if (!mounted || generation != _reloadGeneration) return;
      // Launching on the primary is routing, not a last-used choice. Keep that
      // true across later reloads of the same automatically chosen gateway.
      final automatic =
          explicitId == null &&
          pick != null &&
          pick.id == primary &&
          (_gateway == null || _startedOnPrimary);
      _use(pick, force: force, remember: !automatic, revokeSiblings: force);
      // A connection request that arrived before the list loaded.
      if (nextGenConnectionRequest.value != null) _onConnectionRequest();
    } catch (e) {
      if (mounted && generation == _reloadGeneration) {
        setState(() => _loadError = '$e');
      }
    }
  }

  bool _startedOnPrimary = false;

  void _use(
    SavedConnection? connection, {
    bool force = false,
    bool remember = true,
    bool revokeSiblings = false,
  }) {
    final current = _gateway;
    if (connection == null) {
      _localResumeGeneration++;
      _localResuming = false;
      _pendingLocalConnection = null;
      _localResumeError = null;
      current?.removeActivityListener(_syncNextGenTurnActive);
      current?.retainedInBackground = false;
      current?.dispose();
      for (final entry in _retained.values.toList()) {
        entry.dispose();
      }
      _retained.clear();
      _startedOnPrimary = false;
      setState(() => _gateway = null);
      _syncNextGenTurnActive();
      unawaited(
        NextGenPreferences.setCurrentConnectionId(_manager.prefs, null),
      );
      return;
    }
    if (connection.isLocalDevice &&
        !_localRuntime.matchesLiveEndpoint(connection)) {
      _localResumeGeneration++;
      final gen = _localResumeGeneration;
      _revokeRetainedFor(connection.id);
      current?.removeActivityListener(_syncNextGenTurnActive);
      current?.retainedInBackground = false;
      current?.dispose();
      _startedOnPrimary = !remember;
      if (remember) {
        unawaited(
          NextGenPreferences.setCurrentConnectionId(
            _manager.prefs,
            connection.id,
          ),
        );
      }
      setState(() {
        _gateway = null;
        _pendingLocalConnection = connection;
        _localResuming = true;
        _localResumeError = null;
      });
      _syncNextGenTurnActive();
      unawaited(_resumeLocalConnection(connection, gen));
      return;
    }
    _localResumeGeneration++;
    _localResuming = false;
    _pendingLocalConnection = null;
    _localResumeError = null;
    if (revokeSiblings) {
      _revokeRetainedFor(connection.id);
    }
    _startedOnPrimary = !remember;
    if (remember) {
      unawaited(
        NextGenPreferences.setCurrentConnectionId(
          _manager.prefs,
          connection.id,
        ),
      );
    }
    if (!force &&
        current != null &&
        current.connection.id == connection.id &&
        _sameAccess(current.connection, connection)) {
      return;
    }

    final nextSlot = _slotKey(connection);
    NextGenGateway? reused;
    if (!revokeSiblings) {
      final retainedEntry = _retained.remove(nextSlot);
      if (retainedEntry != null) {
        final candidate = retainedEntry.gateway;
        if (!candidate.isDisposed &&
            candidate.draftAccountCurrent &&
            _sameAccess(candidate.connection, connection)) {
          retainedEntry.detach();
          candidate.retainedInBackground = false;
          reused = candidate;
        } else {
          retainedEntry.dispose();
        }
      }
    }

    var retainCurrent = false;
    if (current != null) {
      final currentSlot = _slotKey(current.connection);
      retainCurrent =
          !revokeSiblings &&
          current.connection.id == connection.id &&
          currentSlot != nextSlot &&
          supportsServerProfileSwitching(connection) &&
          current.draftAccountCurrent &&
          current.hasOpenWork &&
          _sameServerAccessIgnoringProfile(current.connection, connection);
      if (retainCurrent) {
        _parkGateway(current);
      } else {
        current.removeActivityListener(_syncNextGenTurnActive);
        current.retainedInBackground = false;
      }
    }

    final next =
        reused ??
        ((widget.testGatewayFactory?.call(connection) ??
              NextGenGateway(connection))
          ..start());
    next.addActivityListener(_syncNextGenTurnActive);
    if (connection.isLocalDevice) {
      next.onLocalRuntimeRetry = () =>
          unawaited(_recoverLocalRuntime(next, explicit: true));
    }
    setState(() {
      _gateway = next;
      // A different gateway starts from a fresh navigator and chat.
      _navigator = GlobalKey<NavigatorState>();
    });
    if (current != null && !retainCurrent) {
      current.dispose();
    }
    _evictOverflowSettledRetained();
    _bindFreeModelsMonitor(next);
    _syncNextGenTurnActive();
  }

  void _bindFreeModelsMonitor(NextGenGateway gateway) {
    final conn = gateway.connection;
    _freeModelsMonitor.bind(
      connection: conn,
      gatewayIdentity: gateway,
      dashboardClient: conn.hasDashboardAuth ? gateway.dashboard : null,
      apiClient: conn.hasDashboardAuth ? null : ApiClient.forConnection(conn),
      readBots: conn.singleLogin
          ? () => readBotsFromWorkspace(gateway.workspace)
          : null,
      currentConnectionLookup: () =>
          _manager.getConnections().where((c) => c.id == conn.id).firstOrNull,
    );
  }

  static bool _sameServerAccessIgnoringProfile(
    SavedConnection a,
    SavedConnection b,
  ) =>
      a.id == b.id &&
      a.host == b.host &&
      a.port == b.port &&
      a.useHttps == b.useHttps &&
      a.gatewayPrefix == b.gatewayPrefix &&
      a.dashboardPrefix == b.dashboardPrefix &&
      a.dashboardPortOverride == b.dashboardPortOverride &&
      a.dashboardProxied == b.dashboardProxied &&
      a.singleLogin == b.singleLogin &&
      a.apiKey == b.apiKey &&
      a.deploymentToken == b.deploymentToken &&
      a.clientCertificate == b.clientCertificate &&
      a.desktopGatewayUrl == b.desktopGatewayUrl &&
      a.dashboardUsername == b.dashboardUsername &&
      a.dashboardPassword == b.dashboardPassword &&
      a.signInMethod == b.signInMethod &&
      a.tailnetEnabled == b.tailnetEnabled;

  static bool _sameAccess(SavedConnection a, SavedConnection b) =>
      _sameServerAccessIgnoringProfile(a, b) &&
      normalizeServerProfile(a.gatewayProfile) ==
          normalizeServerProfile(b.gatewayProfile);

  Future<void> _switchTo(String id) async {
    _profileSwitchGeneration++;
    final target = _connections?.where((c) => c.id == id).firstOrNull;
    if (target == null) return;
    final generation = ++_reloadGeneration;
    if (target.tailnetEnabled) {
      final started = await _startTailnet(target, generation);
      if (!started || !mounted || generation != _reloadGeneration) return;
    } else if (mounted && generation == _reloadGeneration) {
      setState(() {
        _tailnetRecovery = null;
        _tailnetRecoveryError = null;
      });
    }
    if (!mounted || generation != _reloadGeneration) return;
    _navigator.currentState?.popUntil((r) => r.isFirst);
    _use(target);
  }

  Future<void> _switchServerProfile(String? profile) async {
    final currentGateway = _gateway;
    if (currentGateway == null) return;
    final connection = currentGateway.connection;
    if (!supportsServerProfileSwitching(connection)) return;
    final nextProfile = normalizeServerProfile(profile);
    if (normalizeServerProfile(connection.gatewayProfile) == nextProfile) {
      return;
    }
    final generation = ++_profileSwitchGeneration;
    final updated = await _manager.setGatewayProfile(
      connection.id,
      nextProfile,
      current: connection,
    );
    if (!mounted ||
        generation != _profileSwitchGeneration ||
        updated == null ||
        _gateway?.connection.id != connection.id) {
      return;
    }
    final list = _connections;
    if (list != null) {
      setState(() {
        _connections = [
          for (final item in list) item.id == updated.id ? updated : item,
        ];
      });
    }
    _navigator.currentState?.popUntil((r) => r.isFirst);
    _use(updated);
  }

  String _savedLabel(SavedConnection connection) =>
      _connections?.where((c) => c.id == connection.id).firstOrNull?.label ??
      connection.label;

  /// Renames a saved gateway (#547): label only, persisted, then shown by
  /// every surface through the refreshed list and [NgScope.connection].
  Future<bool> _renameConnection(
    SavedConnection connection,
    String label,
  ) async {
    final SavedConnection? renamed;
    try {
      renamed = await _manager.renameConnection(connection.id, label);
    } catch (_) {
      return false;
    }
    if (renamed == null || !mounted) return false;
    final list = _connections;
    if (list != null) {
      setState(() {
        _connections = [
          for (final item in list)
            item.id == renamed!.id ? item.copyWith(label: renamed.label) : item,
        ];
      });
    }
    return true;
  }

  Future<void> _connectFlow({SavedConnection? existing}) async {
    final nav = _navigator.currentState;
    if (nav == null) return;
    await nav.push(
      MaterialPageRoute<void>(
        builder: (context) => NgConnectScreen(
          connManager: _manager,
          existing: existing,
          firstRun: false,
          localRuntime: _localRuntime,
          onCancel: () => Navigator.of(context).pop(),
          onConnected: (saved) async {
            Navigator.of(context).popUntil((r) => r.isFirst);
            // A fresh sign-in replaces the gateway and revokes all retained
            // sibling profile runtimes even when the id matches.
            await _reload(select: saved.id, force: true);
          },
        ),
      ),
    );
  }

  Future<void> _resumeLocalConnection(
    SavedConnection target,
    int generation,
  ) async {
    try {
      final updated = await _localRuntime.ensureRunningAndBind(
        _manager,
        label: target.label,
        isCurrent: () => mounted && generation == _localResumeGeneration,
      );
      if (!mounted || generation != _localResumeGeneration) return;
      if (updated == null) {
        setState(() {
          _localResuming = false;
          _localResumeError = ngL.ng_local_stopped_status;
        });
        return;
      }
      final list = await _manager.loadConnectionsWithSecrets();
      if (!mounted || generation != _localResumeGeneration) return;
      setState(() {
        _connections = list;
        _localResuming = false;
        _pendingLocalConnection = null;
        _localResumeError = null;
      });
      _use(updated, force: true, revokeSiblings: true);
    } catch (e) {
      if (!mounted || generation != _localResumeGeneration) return;
      setState(() {
        _localResuming = false;
        _localResumeError = '$e';
      });
    }
  }

  Future<void> _useLocalConnection(SavedConnection saved) async {
    _localResumeGeneration++;
    _revokeRetainedFor(saved.id);
    await _reload(select: saved.id, force: true);
  }

  Future<void> _signOut(SavedConnection connection) async {
    _profileSwitchGeneration++;
    _localResumeGeneration++;
    // Client-direct voice keys held in memory go first: nothing fetched for
    // this account may outlive the sign-out.
    VoiceClientRuntime.closeAll();
    // Revoke every retained sibling-profile gateway immediately.
    _revokeRetainedFor(connection.id);
    if (connection.isLocalDevice) {
      try {
        await _localRuntime.stopRuntime();
      } catch (_) {}
    } else {
      final gateway = _gateway;
      if (gateway != null && gateway.connection.id == connection.id) {
        try {
          final headers = await gateway.dashboard.authHeaders();
          await HermesSignIn().signOut(
            gateway.url,
            authHeaders: headers,
            certificate: connection.clientCertificate,
            customHeaders: connection.customHeaders,
          );
        } catch (_) {
          // Forgetting locally still signs this phone out.
        }
      }
      if (connection.usesBrowserSignIn) await NgSignInWebPage.forget();
    }
    await _manager.deleteConnection(connection.id);
    await ComposerDraftStore.removeConnection(connection.id);
    _navigator.currentState?.popUntil((r) => r.isFirst);
    await _reload(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final connections = _connections;
    final tailnetRecovery = _tailnetRecovery;
    if (tailnetRecovery != null) {
      return _tailnetRecoveryView(c, tailnetRecovery);
    }
    if (_loadError != null) {
      return Scaffold(
        backgroundColor: c.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              ngL.ng_couldn_t_read_your_saved_gateways(_loadError ?? ''),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (connections == null) {
      return Scaffold(
        backgroundColor: c.background,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final gateway = _gateway;
    if (_pendingLocalConnection != null) {
      return _localResumeView(c, connections);
    }
    if (gateway == null) {
      // A fresh install gets the guided first run; once it has finished (or
      // anything was ever saved) the plain connect form is the way back in.
      if (connections.isEmpty &&
          _manager.prefs.getBool(ngFirstRunDoneKey) != true) {
        return NgFirstRunFlow(
          connManager: _manager,
          localRuntime: _localRuntime,
          onConnected: (saved) => _reload(select: saved.id, force: true),
        );
      }
      return NgConnectScreen(
        connManager: _manager,
        firstRun: true,
        localRuntime: _localRuntime,
        onConnected: (saved) => _reload(select: saved.id, force: true),
      );
    }
    return NgScope(
      connManager: _manager,
      gateway: gateway,
      connections: connections,
      switchTo: _switchTo,
      switchServerProfile: _switchServerProfile,
      testProfileLoader: widget.testProfileLoader,
      onTurnActivityChanged: _syncNextGenTurnActive,
      addGateway: () => _connectFlow(),
      signOut: _signOut,
      reload: _reload,
      signInAgain: () => _connectFlow(
        existing: gateway.connection.copyWith(
          label: _savedLabel(gateway.connection),
        ),
      ),
      renameConnection: _renameConnection,
      localRuntime: _localRuntime,
      useLocalConnection: _useLocalConnection,
      freeModelsMonitor: _freeModelsMonitor,
      child: ProfileTheme(
        connection: gateway.connection,
        nextGen: true,
        child: NavigatorPopHandler(
          onPopWithResult: (_) => _navigator.currentState?.maybePop(),
          child: Navigator(
            key: _navigator,
            onGenerateInitialRoutes: (_, _) {
              final page = _mainPage();
              final routes = <MaterialPageRoute<void>>[
                MaterialPageRoute<void>(builder: (_) => page),
              ];
              if (_oauthFlows.read(gateway.connection) != null) {
                routes.add(_providerOAuthRoute(gateway));
              }
              return routes;
            },
          ),
        ),
      ),
    );
  }

  Widget _tailnetRecoveryView(NgColors c, SavedConnection connection) {
    final error = _tailnetRecoveryError;
    return Scaffold(
      backgroundColor: c.background,
      body: NgGlow(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: NgCard(
                  key: const ValueKey('ng-tailnet-recovery'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.dns_outlined, color: c.accentText),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              connection.label,
                              style: NgType.heading.copyWith(color: c.text),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (error == null)
                        const LinearProgressIndicator()
                      else
                        Text(
                          error,
                          key: const ValueKey('ng-tailnet-recovery-error'),
                          style: NgType.bodySmall.copyWith(color: c.danger),
                        ),
                      TailnetConnectionCard(
                        key: ValueKey('ng-tailnet-card-${connection.id}'),
                        connection: connection,
                        connectionManager: _manager,
                        onConnectionChanged: _tailnetConnectionChanged,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _localResumeView(NgColors c, List<SavedConnection> connections) {
    final target = _pendingLocalConnection!;
    final remoteOthers = connections.where((x) => !x.isLocalDevice).toList();
    return Scaffold(
      backgroundColor: c.background,
      body: NgGlow(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: NgCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _localRuntime.capabilities.desktopHost
                                ? Icons.computer_rounded
                                : Icons.phone_android_rounded,
                            color: c.accentText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _localRuntime.capabilities.desktopHost
                                  ? ngL.ng_desktop_local_resuming_title
                                  : ngL.ng_local_resuming_title,
                              style: NgType.heading.copyWith(color: c.text),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _localRuntime.capabilities.desktopHost
                            ? ngL.ng_desktop_local_resuming_body
                            : ngL.ng_local_resuming_body,
                        style: NgType.bodySmall.copyWith(color: c.text2),
                      ),
                      if (_localResuming) ...[
                        const SizedBox(height: 16),
                        const LinearProgressIndicator(),
                      ],
                      if (_localResumeError != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _localResumeError!,
                          key: const ValueKey('ng-local-resume-error'),
                          style: NgType.bodySmall.copyWith(color: c.danger),
                        ),
                        const SizedBox(height: 16),
                        NgPrimaryButton(
                          key: const ValueKey('ng-local-resume-retry'),
                          label: ngL.ng_local_start,
                          onPressed: () {
                            final gen = ++_localResumeGeneration;
                            setState(() {
                              _localResuming = true;
                              _localResumeError = null;
                            });
                            unawaited(_resumeLocalConnection(target, gen));
                          },
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('ng-local-resume-setup'),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => NgLocalRuntimeScreen(
                                    connManager: _manager,
                                    controller: _localRuntime,
                                    onConnected: (saved) async {
                                      Navigator.of(context).pop();
                                      await _useLocalConnection(saved);
                                    },
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.tune_rounded, size: 18),
                            label: Text(ngL.ng_local_open_setup),
                          ),
                          for (final other in remoteOthers)
                            TextButton.icon(
                              onPressed: () async {
                                _localResumeGeneration++;
                                await _reload(select: other.id, force: true);
                              },
                              icon: const Icon(Icons.dns_outlined, size: 18),
                              label: Text(other.label),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
