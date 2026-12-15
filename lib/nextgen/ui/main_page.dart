// The NextGen main screen: the sidebar drawer beside one open chat.
import '../../core/services/connector_push.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/bots/bot_face_builder.dart';
import '../../core/free_models/free_models_entry.dart';
import '../../core/free_models/free_models_page.dart';
import '../../core/l10n/l10n.dart';
import '../../core/parked_automotive.dart';
import '../../core/services/android_auto_notifications.dart';
import '../../core/services/android_share_intent_service.dart';
import '../../core/services/android_launch_intent_service.dart';
import '../../core/models/hermes_project.dart';
import '../../core/models/session.dart';
import '../../core/services/notification_approval_authority.dart';
import '../../core/services/notification_prefs.dart';
import '../../core/services/connection_mutation_barrier.dart';
import '../../core/services/remote_workspace.dart'
    show
        BotRosterProfile,
        BotRosterSession,
        RoomSummary,
        RemoteWorkspaceOwner,
        WorkspaceRoute;
import '../../core/services/turn_notification_service.dart';
import '../../core/utils/adaptive_layout.dart';
import '../../core/utils/platform_capabilities.dart';
import '../../core/widgets/desktop_shortcuts.dart';
import '../../core/widgets/command_palette.dart';
import '../../core/widgets/keyboard_room.dart';
import '../../core/services/hermes_deeplink.dart';
import '../../core/services/server_profile_switcher.dart';
import '../../core/widgets/server_profile_sheet.dart';
import '../data/nextgen_gateway.dart';
import '../data/chat_controller.dart';
import '../data/routines_inbox.dart';
import '../data/sidebar_agents.dart';
import '../data/silent_reply.dart';
import '../data/agent_activity_feed.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import 'capabilities_page.dart';
import 'discover_page.dart';
import 'brand.dart';
import 'chat_view.dart';
import 'inbox_page.dart';
import 'insights_page.dart';
import '../../core/screens/bots_screen.dart';
import 'more_page.dart';
import '../../core/screens/kanban_board_screen.dart';
import '../../core/screens/memory_screen.dart';
import '../../core/screens/skills_screen.dart';
import 'models_page.dart';
import 'projects_page.dart';
import 'nextgen_scope.dart';
import 'scheduled_page.dart';
import 'session_housekeeping_page.dart';
import 'sessions_sidebar.dart';
import 'widgets.dart';
import 'settings_page.dart';
import '../../core/settings/settings_browser.dart';
import 'slash_suggestions.dart';
import '../nextgen_l10n.dart';
import '../../core/desktop/desktop_integration.dart';
import '../../core/desktop/quick_entry.dart';
import '../theme/system_accent.dart';

/// A room is not a stored chat session. Capture its exact workspace authority.
final class _MainRoomTarget {
  _MainRoomTarget(this.room, this.owner, this.route, this.initialBanner)
    : account = ConnectionMutationBarrier.capture(route.connectionId);
  final RoomSummary room;
  final RemoteWorkspaceOwner owner;
  final WorkspaceRoute route;
  final Object? account;
  final String? initialBanner;
}

class NgMainPage extends StatefulWidget {
  const NgMainPage({
    super.key,
    this.shareIntents,
    this.launchIntents,
    this.coldStart = true,
  });

  final AndroidShareIntentService? shareIntents;
  final AndroidLaunchIntentService? launchIntents;
  final bool coldStart;

  @override
  State<NgMainPage> createState() => _NgMainPageVisitState();
}

class _NgMainPageVisitState extends State<NgMainPage> {
  bool _coldStart = true;

  bool _takeColdStart() {
    final cold = _coldStart;
    _coldStart = false;
    return cold && widget.coldStart;
  }

  @override
  Widget build(BuildContext context) => _NgMainContent(
    key: ObjectKey(NgScope.of(context).gateway),
    takeColdStart: _takeColdStart,
    shareIntents: widget.shareIntents,
    launchIntents: widget.launchIntents,
  );
}

class _NgMainContent extends StatefulWidget {
  const _NgMainContent({
    super.key,
    required this.takeColdStart,
    this.shareIntents,
    this.launchIntents,
  });

  final AndroidShareIntentService? shareIntents;
  final AndroidLaunchIntentService? launchIntents;
  final bool Function() takeColdStart;

  @override
  State<_NgMainContent> createState() => _NgMainPageState();
}

class _NgMainPageState extends State<_NgMainContent>
    with WidgetsBindingObserver {
  final _scaffold = GlobalKey<ScaffoldState>();

  /// Keeps the sidebar's search/filter/scroll state alive when it moves
  /// between the modal drawer (compact) and the docked pane (wide) as the
  /// window crosses the expanded breakpoint.
  final _sidebarKey = GlobalKey<NgSessionsSidebarState>();
  bool _focusDrawerSearch = false;

  /// Whether the user collapsed the docked sidebar on a wide window. Reset
  /// implicitly when the window leaves the expanded class.
  bool _dockedSidebarCollapsed = false;

  /// Desktop keyboard shortcut subscription (no-op on touch platforms).
  StreamSubscription<DesktopShortcut>? _desktopShortcutSub;
  VoidCallback? _deepLinkListener;
  VoidCallback? _quickEntryTargets;

  NgSessionsModel? _sessions;
  NgSidebarAgentsModel? _sidebarAgents;
  NgRoutinesInboxModel? _inbox;
  NgChatController? _chat;
  _MainRoomTarget? _roomTarget;

  bool _mainRouteCurrent = true;
  bool get _plainChatVisible =>
      _mainRouteCurrent && _roomTarget == null && !_landing;

  void _checkRoomAuthority() {
    final room = _roomTarget;
    final agents = _sidebarAgents;
    if (room == null || agents == null || !mounted) return;
    if (!identical(room.owner, agents.workspaceOwner) ||
        room.route != agents.workspaceRoute ||
        !ConnectionMutationBarrier.isCurrent(
          room.route.connectionId,
          room.account,
        )) {
      setState(() {
        _roomTarget = null;
        _landing = true;
      });
    }
  }

  void _showPlainChat() {
    if (_roomTarget == null) return;
    setState(() {
      _roomTarget = null;
      _landing = false;
    });
    _sessions?.currentId = _chat?.storedId;
    _sessions?.markRead(_chat?.storedId, running: _chat?.running ?? false);
    _cancelAttention();
  }

  /// The launch landing is dismissed permanently for this main-page visit
  /// when a chat is opened, started, or an external action is handled.
  AndroidSharePayload? _sharedPayload;
  bool _landing = false;
  bool _foreground = true;
  NextGenGateway? _notificationGateway;
  Object? _notificationMutation;
  VoidCallback? _onTurnActivityChanged;
  bool _answeringPending = false;

  /// LRU cache of recently-viewed chat controllers. Keeps parsed transcripts
  /// in memory so switching back doesn't re-fetch multi-MB history pages.
  /// Max 3 parked + 1 active = 4 total.
  final LinkedHashMap<String, NgChatController> _cache = LinkedHashMap();
  static const _maxCached = 3;

  @override
  void initState() {
    super.initState();
    widget.shareIntents?.pendingShare.addListener(_onExternalAction);
    widget.launchIntents?.pendingQuickChat.addListener(_onExternalAction);
    WidgetsBinding.instance.addObserver(this);
    _desktopShortcutSub = desktopShortcutBus.stream.listen(_onDesktopShortcut);
    _quickEntryTargets = QuickEntryTargets.register(
      _quickEntryChats,
      owner: _quickEntryOwner,
    );
    _deepLinkListener = _onPendingDeepLink;
    HermesDeepLinkService.shared.pendingLink.addListener(_deepLinkListener!);
    if (HermesDeepLinkService.shared.pendingLink.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onPendingDeepLink();
      });
    }
    ConnectionMutationBarrier.addListener(_checkRoomAuthority);
    nextGenOpenRequest.addListener(_onOpenRequest);
    nextGenFreeModelsOpenRequest.addListener(_onFreeModelsOpenRequest);
    nextGenNotificationAnswer.addListener(_onNotificationAnswer);
    if (nextGenFreeModelsOpenRequest.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onFreeModelsOpenRequest();
      });
    }
  }

  @override
  void dispose() {
    widget.shareIntents?.pendingShare.removeListener(_onExternalAction);
    widget.launchIntents?.pendingQuickChat.removeListener(_onExternalAction);
    _desktopShortcutSub?.cancel();
    _quickEntryTargets?.call();
    final deepLinkListener = _deepLinkListener;
    if (deepLinkListener != null) {
      HermesDeepLinkService.shared.pendingLink.removeListener(deepLinkListener);
    }
    ConnectionMutationBarrier.removeListener(_checkRoomAuthority);
    nextGenOpenRequest.removeListener(_onOpenRequest);
    nextGenFreeModelsOpenRequest.removeListener(_onFreeModelsOpenRequest);
    nextGenNotificationAnswer.removeListener(_onNotificationAnswer);
    _requestSub?.cancel();
    _withdrawnSub?.cancel();
    _watchedGateway?.removeListener(_onGatewayChanged);
    _pendingAnswerTimeout?.cancel();
    _chat?.removeListener(_onChatChanged);
    WidgetsBinding.instance.removeObserver(this);
    final gateway = _watchedGateway ?? _notificationGateway;
    if (gateway != null && gateway.retainedInBackground) {
      // Hand live chat controllers back to the retained gateway so running
      // turns and pending approvals survive switching to another profile.
      gateway.parkChats(active: _chat, cached: _cache);
      _cache.clear();
      _chat = null;
    } else {
      if (_onTurnActivityChanged != null) {
        _chat?.dispose();
        for (final c in _cache.values) {
          if (!identical(c, _chat)) c.dispose();
        }
        _cache.clear();
        _onTurnActivityChanged!.call();
      } else {
        nextGenTurnActive.value = false;
        _chat?.dispose();
        for (final c in _cache.values) {
          // A just-created Project chat may already be indexed by its stored id.
          if (!identical(c, _chat)) c.dispose();
        }
        _cache.clear();
      }
    }
    _sessions?.removeListener(_onSessionsChanged);
    _sessions?.dispose();
    _sidebarAgents?.dispose();
    _inbox?.dispose();
    super.dispose();
  }

  void _onExternalAction() {
    if (!mounted || _sessions == null) return;
    final share = widget.shareIntents?.takePendingShare();
    final quick = widget.launchIntents?.takePendingQuickChat() ?? false;
    if (share == null && !quick) return;
    _scaffold.currentState?.closeDrawer();
    _openId(null, '', initialText: share?.text);
    _sharedPayload = share;
  }

  /// The chat a notification tap asked for, when it belongs to this exact
  /// connection and profile. Consumed so it opens once; requests for another
  /// profile are left intact for [NextGenHome] to switch first.
  String? _takeOpenRequest(NgScope scope) {
    final request = nextGenOpenRequest.value;
    if (request == null || request.connectionId != scope.connection.id) {
      return null;
    }
    if (request.hasProfile &&
        normalizeServerProfile(request.profile) != scope.gateway.profile) {
      return null;
    }
    final target = pendingWindowsToastTarget;
    if (target != null) {
      final saved = scope.connManager
          .getConnections()
          .where((c) => c.id == scope.connection.id)
          .firstOrNull;
      if (!target.matchesExact(scope.connection)) {
        if (target.resolve(saved) != null) {
          // Valid toast for a different profile: let NextGenHome switch first.
          return null;
        }
        pendingWindowsToastTarget = null;
        nextGenOpenRequest.value = null;
        return null;
      }
      pendingWindowsToastTarget = null;
      nextGenOpenRequest.value = null;
      if (target.resolve(saved) == null) return null;
      return request.sessionId;
    }
    pendingWindowsToastTarget = null;
    nextGenOpenRequest.value = null;
    if (request.accountBinding != null || request.originMutation != null) {
      if (!NotificationApprovalAuthority.matchesOrigin(
        scope.connection,
        request.accountBinding,
        request.originMutation,
      )) {
        return null;
      }
    }
    return request.sessionId;
  }

  void _onOpenRequest() {
    // Consuming a request notifies every listener, including a page whose
    // gateway was just replaced (deactivated, not yet disposed) when a tap
    // switched connections; it must not look up its scope then.
    if (!mounted || nextGenOpenRequest.value == null) return;
    final scope = NgScope.of(context);
    final id = _takeOpenRequest(scope);
    if (id == null) return;
    _scaffold.currentState?.closeDrawer();
    if (id == _chat?.storedId) {
      _showPlainChat();
      return;
    }
    _openId(id, '');
  }

  void _onFreeModelsOpenRequest() {
    final request = nextGenFreeModelsOpenRequest.value;
    if (request == null || !mounted || isParkedAutomotive) return;
    final scope = NgScope.of(context);
    nextGenFreeModelsOpenRequest.value = null;
    if (ConnectionMutationBarrier.isPending(scope.connection.id)) return;
    final matchesAccount =
        scope.connection.id == request.connectionId &&
        (!request.hasProfile ||
            normalizeServerProfile(request.profile) == scope.gateway.profile);
    if (!matchesAccount) {
      ngToast(context, ngL.ng_free_models_tap_wrong_account);
      return;
    }
    if (request.accountBinding != null || request.originMutation != null) {
      if (!NotificationApprovalAuthority.matchesOrigin(
        scope.connection,
        request.accountBinding,
        request.originMutation,
      )) {
        return;
      }
    }
    _scaffold.currentState?.closeDrawer();
    final filter = switch (request.filter) {
      'new' => FreeModelsFilter.newModels,
      'assigned' => FreeModelsFilter.assigned,
      'removed' => FreeModelsFilter.removed,
      'paid' => FreeModelsFilter.noLongerFree,
      _ => FreeModelsFilter.allAvailable,
    };
    unawaited(
      openFreeModelsPage(
        context,
        initialProvider: request.provider,
        initialModelId: request.modelId,
        initialFilter: filter,
      ),
    );
  }

  void _bindChatCallbacks(NgScope scope, NgChatController chat) {
    chat.onCreated = (stored) {
      unawaited(
        NextGenPreferences.setLastSession(
          scope.prefs,
          scope.connection.id,
          stored,
          profile: scope.gateway.profile,
        ),
      );
      if (mounted && identical(_chat, chat)) _sessions?.currentId = stored;
      if (mounted && stored.isNotEmpty) _cache[stored] = chat;
      if (mounted) unawaited(_sessions?.refresh());
    };
    chat.onTurnFinished = () => _turnFinished(chat);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = NgScope.of(context);
    _mainRouteCurrent = ModalRoute.isCurrentOf(context) != false;
    _onTurnActivityChanged = scope.onTurnActivityChanged;
    if (!identical(_notificationGateway, scope.gateway)) {
      _notificationGateway = scope.gateway;
      _notificationMutation = ConnectionMutationBarrier.capture(
        scope.connection.id,
      );
    }
    final sessions = _sessions;
    if (sessions == null) {
      _sessions = NgSessionsModel(scope)..addListener(_onSessionsChanged);
      _sidebarAgents = NgSidebarAgentsModel(scope);
      _inbox = NgRoutinesInboxModel(scope.gateway);
      final parked = scope.gateway.takeParkedChats();
      for (final entry in parked.cached.entries) {
        final chat = entry.value;
        if (chat is NgChatController) {
          _bindChatCallbacks(scope, chat);
          _cache[entry.key] = chat;
        }
      }
      final parkedActive = parked.active is NgChatController
          ? parked.active as NgChatController
          : null;
      if (parkedActive != null) {
        _bindChatCallbacks(scope, parkedActive);
        final parkedId = parkedActive.storedId;
        if (parkedId != null && parkedId.isNotEmpty) {
          _cache[parkedId] = parkedActive;
        }
      }
      final requested = _takeOpenRequest(scope);
      final link = HermesDeepLinkService.shared.pendingLink.value;
      final action =
          link != null &&
          !link.isIgnored &&
          link.isFor(scope.connection.id, scope.connection.gatewayProfile);
      final external =
          widget.shareIntents?.pendingShare.value != null ||
          (widget.launchIntents?.pendingQuickChat.value ?? false);
      final answer = nextGenNotificationAnswer.value;
      final answering =
          answer != null && answer.authority.isCurrentFor(scope.connection);
      final coldStart = widget.takeColdStart();
      if (coldStart &&
          requested == null &&
          !action &&
          !external &&
          !answering &&
          parkedActive == null) {
        _landing = true;
      } else if (requested == null &&
          !action &&
          !external &&
          !answering &&
          parkedActive != null) {
        _adoptParkedActive(scope, parkedActive);
      } else {
        // Explicit activations never restore an unrelated last chat while
        // waiting for the link's session list or action destination.
        final id = !coldStart && !action && !external && !answering
            ? NextGenPreferences.launchSession(
                scope.prefs,
                scope.connection.id,
                profile: scope.gateway.profile,
                requested: requested,
              )
            : requested ?? (answering ? answer.sessionId : null);
        _openId(id, '', initial: true);
      }
      _listenForRequests(scope);
      if (answering) _onNotificationAnswer();
      unawaited(_sessions!.refresh());
      if (external) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _onExternalAction(),
        );
      }
    } else {
      sessions.scope = scope;
      _sidebarAgents?.scope = scope;
      _checkRoomAuthority();
    }
    _sessions?.currentId = _plainChatVisible && _foreground
        ? _chat?.storedId
        : null;
  }

  void _adoptParkedActive(NgScope scope, NgChatController chat) {
    final id = chat.storedId;
    if (id != null && id.isNotEmpty) {
      _cache.remove(id);
      _sessions?.currentId = id;
      _sessions?.markRead(id);
    }
    chat.addListener(_onChatChanged);
    _chatWasRunning = chat.running;
    _chat = chat;
    _syncTurnActivity(scope);
  }

  void _syncTurnActivity(NgScope scope) {
    final cb = scope.onTurnActivityChanged ?? _onTurnActivityChanged;
    if (cb != null) {
      cb();
    } else {
      nextGenTurnActive.value = scope.gateway.hasRunningChat;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    // In sight while resumed or only covered (the notification shade).
    _foreground =
        state == AppLifecycleState.resumed ||
        (!isWindowsPlatform && state == AppLifecycleState.inactive);
    final chat = _chat;
    if (!_foreground && wasForeground) {
      // Only the chat that was actually visible has just been seen. A room
      // must not mark its hidden ordinary controller read on backgrounding.
      if (chat != null && _plainChatVisible) {
        _sessions?.markRead(chat.storedId, running: chat.running);
      }
      _sessions?.currentId = null;
    }
    // Pause socket-driven session list refreshes while backgrounded.
    _sessions?.paused = !_foreground;
    if (!_foreground && wasForeground) {
      // A question that came in while in sight still needs its notification
      // now that the app isn't — if the server still waits on it.
      unawaited(_notifyOpenOnBackground(NgScope.of(context)));
    }
    if (_foreground && !wasForeground) {
      _lifecycleTurn++;
      _cancelAttention();
      // Catch the open chat up on what the socket may have missed, and drop
      // questions another device answered meanwhile (the needs-you mark).
      chat?.resync();
      unawaited(NgScope.of(context).gateway.revalidateOpenRequests());
    }
    if (_foreground) {
      _sessions?.currentId = _plainChatVisible ? chat?.storedId : null;
      final scope = NgScope.of(context);
      if (!scope.gateway.state.isConnected) scope.gateway.retry();
      unawaited(_sessions?.refresh());
      _sidebarAgents?.onAppResumed();
    }
  }

  void _openId(
    String? id,
    String title, {
    bool initial = false,
    String? workingDirectory,
    String? initialText,
  }) {
    final scope = NgScope.of(context);
    final old = _chat;
    final wasPlainChatVisible = _plainChatVisible;
    _roomTarget = null;
    if (initialText == null) _sharedPayload = null;

    // Try the LRU cache first: reuse the parsed transcript, just resync.
    NgChatController? cached;
    if (id != null && _cache.containsKey(id)) {
      cached = _cache.remove(id);
    }

    late final NgChatController chat;
    if (cached != null) {
      chat = cached;
      // Update the title in case it changed while parked.
      if (title.isNotEmpty) chat.title = title;
      // A parked chat keeps its draft; a link's prefill is appended to it
      // when the view mounts.
      if (initialText != null) chat.offerInitialText(initialText);
    } else {
      chat = NgChatController(
        scope.gateway,
        sessionId: id,
        title: title,
        workingDirectory: workingDirectory,
        initialText: initialText,
        onCreated: (stored) {
          unawaited(
            NextGenPreferences.setLastSession(
              scope.prefs,
              scope.connection.id,
              stored,
              profile: scope.gateway.profile,
            ),
          );
          if (identical(_chat, chat) && _plainChatVisible) {
            _sessions?.currentId = stored;
          }
          // Move into the cache under the new stored id.
          if (stored.isNotEmpty) _cache[stored] = chat;
          unawaited(_sessions?.refresh());
        },
        onTurnFinished: () => _turnFinished(chat),
      );
    }

    // Leaving a chat counts as having seen it so far; one left mid-turn shows
    // unread when its reply lands.
    if (wasPlainChatVisible) {
      _sessions?.markRead(old?.storedId, running: old?.running ?? false);
    }
    _sessions?.currentId = id;
    if (id != null) _sessions?.markRead(id);
    old?.removeListener(_onChatChanged);
    chat.addListener(_onChatChanged);
    _chatWasRunning = chat.running;
    _syncTurnActivity(scope);
    if (initial) {
      _chat = chat;
    } else {
      setState(() {
        _chat = chat;
        _landing = false;
      });
    }

    // Park the old controller in the LRU cache instead of disposing it.
    if (old != null && !identical(old, chat)) {
      final oldId = old.storedId;
      if (oldId != null && oldId.isNotEmpty) {
        _cache[oldId] = old;
        // Evict oldest parked controllers beyond the limit.
        while (_cache.length > _maxCached) {
          final evictKey = _cache.keys.first;
          final evicted = _cache.remove(evictKey);
          evicted?.dispose();
        }
      } else {
        old.dispose();
      }
    }

    if (cached != null) {
      // Cached transcript is already parsed; just catch up on missed events.
      chat.resync();
    } else {
      unawaited(chat.open());
    }
    unawaited(
      NextGenPreferences.setLastSession(
        scope.prefs,
        scope.connection.id,
        id,
        profile: scope.gateway.profile,
      ),
    );
  }

  // ── Notifications (Kyllene's ChatNotifier) ──────────────────────────
  //
  // Out of sight: a heads-up for every approval, question or secret the agent
  // waits on (approvals with Allow once / Deny buttons), and the open chat's
  // reply when its turn ends. Each comes down once answered, when a new turn
  // starts in that chat, or when the app is back in sight. While the open
  // chat's turn runs, the app root keeps the process up (foreground service)
  // so the socket survives the background.

  StreamSubscription<NgServerRequest>? _requestSub;
  StreamSubscription<String>? _withdrawnSub;
  NextGenGateway? _watchedGateway;

  /// Bumped on every trip out of and back into sight, so a background
  /// re-check that finishes after the app came back posts nothing.
  int _lifecycleTurn = 0;

  Future<void> _notifyOpenOnBackground(NgScope scope) async {
    final turn = ++_lifecycleTurn;
    // The socket only hears that a request was answered when the gateway says
    // so; ask it which are still open before posting any of them.
    await scope.gateway.revalidateOpenRequests();
    if (!mounted ||
        _foreground ||
        turn != _lifecycleTurn ||
        scope.gateway.retainedInBackground) {
      return;
    }
    for (final raw in scope.gateway.openRequests.values.toList()) {
      await _notifyRequest(scope, raw);
    }
  }

  static const _replyTurnId = 'nextgen-reply';

  void _listenForRequests(NgScope scope) {
    _requestSub?.cancel();
    _requestSub = scope.gateway.serverRequests.listen(
      (raw) => unawaited(_notifyRequest(scope, raw)),
    );
    // Answered here or elsewhere, withdrawn, or found settled by the server:
    // its notification comes down. A dropped socket alone settles nothing.
    _withdrawnSub?.cancel();
    _withdrawnSub = scope.gateway.withdrawnRequests.listen(_cancelRequest);
    _watchedGateway?.removeListener(_onGatewayChanged);
    _watchedGateway = scope.gateway..addListener(_onGatewayChanged);
  }

  String? _storedFor(NgScope scope, String? runtime) => runtime == null
      ? _chat?.storedId
      : scope.gateway.storedIdFor(runtime) ?? runtime;

  Future<void> _notifyRequest(NgScope scope, NgServerRequest raw) async {
    if ((_foreground &&
            _plainChatVisible &&
            _storedFor(scope, raw.sessionId) == _chat?.storedId) ||
        !mounted ||
        scope.gateway.retainedInBackground) {
      return;
    }
    if (scope.gateway.postedNotificationRequests.containsKey(raw.id)) return;
    if (scope.gateway.notifiedRequestIds.contains(raw.id)) return;
    // Answered elsewhere or withdrawn already: nothing to ask about.
    if (!scope.gateway.openRequests.containsKey(raw.id)) return;
    final input = NgInputRequest.parse(raw);
    if (input == null) return;
    if (!scope.gateway.rememberNotifiedRequest(raw.id)) return;
    // A missing session or unmapped runtime is not proof of the visible chat.
    // Keep the native alert, but make its activation focus-only in that case.
    final runtime = raw.sessionId;
    final stored = isWindowsPlatform
        ? (runtime == null ? null : scope.gateway.storedIdFor(runtime))
        : _storedFor(scope, runtime);
    final turn = _lifecycleTurn;
    bool stillNeeded() =>
        mounted &&
        !(_foreground && _plainChatVisible && stored == _chat?.storedId) &&
        turn == _lifecycleTurn &&
        !scope.gateway.retainedInBackground &&
        identical(_watchedGateway, scope.gateway) &&
        (!isWindowsPlatform ||
            ConnectionMutationBarrier.isCurrent(
              scope.connection.id,
              _notificationMutation,
            )) &&
        scope.gateway.awaitsAnswer(raw.id);
    final approval = input.kind == NgRequestKind.approval;
    final kind = approval
        ? HermesNotificationKind.approval
        : HermesNotificationKind.input;
    final posted = await TurnNotificationService.shared.showKind(
      origin: scope.connection,
      kind: kind,
      title: input.title,
      body: input.body.isNotEmpty
          ? input.body
          : (input.command ?? ngL.ng_hermes_is_waiting_for_you),
      eventId: raw.id,
      windowsStillNeeded: isWindowsPlatform ? stillNeeded : null,
      sessionId: stored,
      connectionId: scope.connection.id,
      profile: scope.gateway.profile,
      actions: approval
          ? [
              TurnNotificationAction(id: 'approve', label: ngL.ng_allow_once),
              TurnNotificationAction(id: 'reject', label: ngL.ng_deny),
            ]
          : const [],
      payload: jsonEncode({
        ...TurnNotificationService.originPayload(scope.connection),
        'sessionId': stored,
        'requestId': raw.id,
      }),
    );
    if (!posted) return;
    // Re-check after the last await. Cancel on the issuing connection, not a
    // replacement scope, even if the route has already been disposed.
    if (!stillNeeded()) {
      await TurnNotificationService.shared.cancelKind(
        kind: kind,
        eventId: raw.id,
        sessionId: stored,
        connectionId: scope.connection.id,
        profile: scope.gateway.profile,
      );
      return;
    }
    scope.gateway.postedNotificationRequests[raw.id] = (
      kind: kind,
      sessionId: stored,
      connectionId: scope.connection.id,
      profile: scope.gateway.profile,
    );
  }

  /// A request redelivered after a reconnect may be the one an approval
  /// button is waiting for.
  void _onGatewayChanged() {
    _checkRoomAuthority();
    _answerPending();
  }

  void _cancelRequest(String id) {
    final gw = _watchedGateway;
    if (gw == null || !mounted) return;
    final posted = gw.postedNotificationRequests.remove(id);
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

  void _cancelReply(String storedId) {
    final gw = _watchedGateway;
    if (gw == null || !mounted) return;
    if (!gw.postedReplySessionIds.remove(storedId)) return;
    unawaited(
      TurnNotificationService.shared.cancelTurnCompleted(
        _replyTurnId,
        sessionId: storedId,
        connectionId: gw.connection.id,
        profile: gw.profile,
      ),
    );
  }

  /// Back in sight: what was posted is on screen now.
  void _cancelAttention() {
    final gw = _watchedGateway;
    if (gw == null) return;
    if (!_plainChatVisible) return;
    final visible = _chat?.storedId;
    if (visible == null) return;
    for (final entry in gw.postedNotificationRequests.entries.toList()) {
      if (entry.value.sessionId == visible) _cancelRequest(entry.key);
    }
    if (gw.postedReplySessionIds.contains(visible)) _cancelReply(visible);
  }

  // An approval button pressed, answered on this socket once the request is
  // there (it is redelivered when the socket comes back) and authority is
  // re-validated.
  NgNotificationAnswer? _pendingAnswer;
  Timer? _pendingAnswerTimeout;

  void _onNotificationAnswer() {
    final answer = nextGenNotificationAnswer.value;
    if (answer == null || !mounted) return;
    final scope = NgScope.of(context);
    if (!answer.authority.isCurrent) {
      nextGenNotificationAnswer.value = null;
      return;
    }
    if (!answer.authority.isCurrentFor(scope.connection)) return;
    nextGenNotificationAnswer.value = null;
    _pendingAnswer = answer;
    _pendingAnswerTimeout?.cancel();
    _pendingAnswerTimeout = Timer(
      const Duration(seconds: 30),
      () => _pendingAnswer = null,
    );
    _answerPending();
  }

  void _answerPending() {
    if (_answeringPending) return;
    final answer = _pendingAnswer;
    final gateway = _watchedGateway;
    if (answer == null || gateway == null) return;
    if (!answer.authority.isCurrentFor(gateway.connection)) {
      _pendingAnswer = null;
      _pendingAnswerTimeout?.cancel();
      return;
    }
    if (!gateway.openRequests.containsKey(answer.requestId)) return;
    _answeringPending = true;
    unawaited(
      (() async {
        try {
          if (!await answer.authority.validate()) {
            if (identical(_pendingAnswer, answer)) {
              _pendingAnswer = null;
              _pendingAnswerTimeout?.cancel();
            }
            return;
          }
          if (!mounted ||
              !identical(_watchedGateway, gateway) ||
              !answer.authority.isCurrentFor(gateway.connection)) {
            return;
          }
          final request = gateway.openRequests[answer.requestId];
          if (request == null) return;
          if (identical(_pendingAnswer, answer)) {
            _pendingAnswer = null;
            _pendingAnswerTimeout?.cancel();
          }
          request.raw.respond({'choice': answer.choice});
          gateway.forgetRequest(answer.requestId);
          _chat?.forgetRequest(answer.requestId);
          _cancelRequest(answer.requestId);
        } finally {
          _answeringPending = false;
        }
      })(),
    );
  }

  bool _chatWasRunning = false;

  void _onChatChanged() {
    final chat = _chat;
    if (chat == null) return;
    if (chat.running && !_chatWasRunning && _plainChatVisible) {
      final stored = chat.storedId;
      if (stored != null) _cancelReply(stored);
    }
    _chatWasRunning = chat.running;
    if (mounted) _syncTurnActivity(NgScope.of(context));
  }

  void _turnFinished(NgChatController chat) {
    if (!mounted) {
      chat.gateway.onParkedTurnFinished?.call(chat);
      return;
    }
    unawaited(_sessions?.refresh());
    final label = chat.title.isEmpty ? ngL.ng_hermes_replied : chat.title;
    final onScreen = _foreground && _plainChatVisible && identical(chat, _chat);
    if (!onScreen && ngTurnEndedSilently(chat)) {
      // `[SILENT]` means nothing to report: no alert on the phone or in the
      // car, no unread mark (#540). Checked before the reply route so a
      // server-push connection keeps its read state too.
      TurnNotificationService.recordAttempt(
        'reply',
        label,
        'skipped',
        detail: 'silent reply',
      );
      final sessions = _sessions;
      final id = chat.storedId;
      if (sessions != null && id != null && id.isNotEmpty) {
        final row = sessions.sessions.where((s) => s.id == id).firstOrNull;
        ngKeepSilentTurnSeen(
          sessions.seen,
          id,
          row: row,
          wasUnread: row != null && sessions.isUnread(row),
        );
      }
      return;
    }
    // On screen, stopped, or server push (hermes-mobile-app-connector) owning
    // the phone alert: nothing for the shade, but a projected car still gets
    // its readable conversation (#252).
    final route = AndroidAutoNotifications.replyRoute(
      onScreen: onScreen,
      stopped: chat.lastTurnInterrupted,
      serverPush: ConnectorPush.instance.state.value.deliversRepliesFor(
        chat.gateway.connection.id,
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
    // On screen with a car projecting: a silent turn has nothing to read out.
    if (ngTurnEndedSilently(chat)) {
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
    final scope = NgScope.of(context);
    final connectionId = chat.gateway.connection.id;
    final conversation =
        identical(chat.gateway, scope.gateway) &&
            ConnectionMutationBarrier.isCurrent(
              connectionId,
              _notificationMutation,
            ) &&
            text.isNotEmpty
        ? TurnNotificationService.conversationTarget(
            scope.connManager,
            chat.gateway.connection,
            stored,
          )
        : null;
    final notifications = TurnNotificationService.shared;
    unawaited(
      failed
          ? notifications.showTurnFailed(
              origin: chat.gateway.connection,
              title: title,
              turnSummary: body,
              turnId: _replyTurnId,
              sessionId: stored,
              connectionId: connectionId,
            )
          : notifications.showTurnCompleted(
              origin: chat.gateway.connection,
              title: title,
              turnSummary: body,
              turnId: _replyTurnId,
              sessionId: stored,
              connectionId: connectionId,
              conversation: conversation,
              carOnlyElse: route.carOnlyElse,
            ),
    );
    if (stored != null) chat.gateway.postedReplySessionIds.add(stored);
  }

  /// Handles desktop keyboard shortcuts routed from the app root.
  void _onDesktopShortcut(DesktopShortcut shortcut) {
    if (!mounted) return;
    switch (shortcut) {
      case DesktopShortcut.commandPalette:
        _openCommandPalette();
      case DesktopShortcut.newChat:
        _newChat();
      case DesktopShortcut.search:
        if (isExpandedWindow(context)) {
          setState(() => _dockedSidebarCollapsed = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _sidebarKey.currentState?.focusSearch();
          });
        } else if (_scaffold.currentState?.isDrawerOpen ?? false) {
          _sidebarKey.currentState?.focusSearch();
        } else {
          _focusDrawerSearch = true;
          _scaffold.currentState?.openDrawer();
        }
      case DesktopShortcut.settings:
        _go(NgDestination.settings);
      case DesktopShortcut.tab1:
        if (!isExpandedWindow(context)) _scaffold.currentState?.openDrawer();
      case DesktopShortcut.tab2:
        _go(NgDestination.scheduled);
      case DesktopShortcut.tab3:
        _go(NgDestination.insights);
      case DesktopShortcut.tab4:
        _go(NgDestination.capabilities);
    }
  }

  void _onSessionsChanged() {
    if (!mounted) return;
    if (HermesDeepLinkService.shared.pendingLink.value != null) {
      _onPendingDeepLink();
    }
  }

  /// The connection and profile whose chats quick entry offers.
  HermesLinkOwner? _quickEntryOwner() {
    final connection = _notificationGateway?.connection;
    if (!mounted || connection == null) return null;
    return HermesLinkOwner(
      connectionId: connection.id,
      profile: connection.gatewayProfile,
    );
  }

  /// Recent chats offered to the desktop quick-entry window.
  List<QuickEntryChat> _quickEntryChats() => [
    for (final session in _sessions?.sessions ?? const <Session>[])
      QuickEntryChat(id: session.id, title: ngSessionTitle(session)),
  ];

  Future<void> _openQuickEntry() async {
    final desktop = DesktopIntegration.current;
    if (desktop == null) return;
    final opened = await desktop.openQuickEntry();
    if (opened || !mounted) return;
    ngToast(context, ngL.quick_entry_unavailable);
  }

  Future<void> _pickServerProfile() async {
    final scope = NgScope.of(context);
    final gateway = scope.gateway;
    if (!supportsServerProfileSwitching(scope.connection)) return;
    final selection = await showServerProfileSheet(
      context,
      connection: scope.connection,
      dashboard: gateway.dashboard,
      loadProfiles: scope.testProfileLoader,
      useNextGenTheme: true,
    );
    if (selection == null || !mounted) return;
    if (!identical(NgScope.of(context).gateway, gateway)) return;
    try {
      await scope.switchServerProfile?.call(selection.profile);
    } catch (_) {
      if (mounted) ngToast(context, ngL.server_profile_save_failed);
    }
  }

  /// Opens the shared app-wide command palette (same widget as Classic).
  void _openCommandPalette() {
    final scope = NgScope.of(context);
    final sessions = _sessions?.sessions ?? const <Session>[];
    final projects = scope.gateway.projects(scope.prefs).repository;
    final refresh = projects.refresh();
    final actions = [
      PaletteAction(
        id: 'new-chat',
        label: ngL.ng_new_chat,
        icon: Icons.add_comment_outlined,
        keywords: const ['compose', 'start', 'new', 'chat'],
      ),
      if (supportsServerProfileSwitching(scope.connection))
        PaletteAction(
          id: 'switch-server-profile',
          label: ngL.server_profile_switch,
          hint: scope.gateway.profile ?? ngL.ng_server_default,
          icon: Icons.layers_outlined,
          keywords: const ['profile', 'server', 'switch', 'agent'],
        ),
      PaletteAction(
        id: 'search',
        label: ngL.palette_search_sessions,
        icon: Icons.search,
        keywords: const ['find', 'sessions', 'chats', 'search'],
      ),
      if (DesktopIntegration.current != null)
        PaletteAction(
          id: 'quick-entry',
          label: ngL.quick_entry_title,
          icon: Icons.edit_note_outlined,
          keywords: const ['hud', 'quick', 'prompt', 'entry', 'hotkey'],
        ),
      PaletteAction(
        id: 'nav-scheduled',
        label: ngL.ng_scheduled,
        icon: Icons.schedule,
        keywords: const ['cron', 'scheduled', 'jobs'],
      ),
      if (_inbox?.available == true)
        PaletteAction(
          id: 'nav-inbox',
          label: ngL.ng_h1se_inbox_title,
          hint: (_inbox?.unreadCount ?? 0) > 0
              ? ngL.ng_h1se_inbox_unread_count(_inbox!.unreadCount)
              : null,
          icon: Icons.inbox_outlined,
          keywords: const ['inbox', 'routines', 'cron', 'scheduled', 'runs'],
        ),
      PaletteAction(
        id: 'nav-insights',
        label: ngL.palette_insights_usage,
        icon: Icons.insights_outlined,
        keywords: const ['usage', 'analytics', 'stats'],
      ),
      PaletteAction(
        id: 'nav-capabilities',
        label: ngL.ng_capabilities,
        icon: Icons.extension_outlined,
        keywords: const ['skills', 'plugins', 'mcp', 'tools'],
      ),
      if (!isParkedAutomotive)
        PaletteAction(
          id: 'nav-discover',
          label: ngL.ng_discover_title,
          icon: Icons.explore_outlined,
          keywords: const [
            'discover',
            'catalog',
            'plugins',
            'tools',
            'skills',
            'install',
          ],
        ),
      PaletteAction(
        id: 'nav-agents',
        label: ngL.ng_agents,
        icon: Icons.smart_toy_outlined,
        keywords: const ['agents', 'bots', 'rooms', 'routines', 'avatar'],
      ),
      PaletteAction(
        id: 'nav-archived',
        label: ngL.ng_archived_chats,
        icon: Icons.archive_outlined,
        keywords: const ['archive', 'archived'],
      ),
      PaletteAction(
        id: 'nav-housekeeping',
        label: ngL.ng_h1se_hk_title,
        icon: Icons.cleaning_services_outlined,
        keywords: const [
          'housekeeping',
          'cleanup',
          'prune',
          'bulk',
          'delete',
          'empty',
          'export',
          'import',
          'stats',
        ],
      ),
      PaletteAction(
        id: 'nav-more',
        label: ngL.palette_more_projects,
        icon: Icons.more_horiz,
        keywords: const ['projects', 'files', 'memory', 'models'],
      ),
      PaletteAction(
        id: 'settings',
        label: ngL.ng_settings,
        icon: Icons.settings,
        keywords: const [
          'preferences',
          'options',
          'shortcuts',
          'keep awake',
          'appearance',
          'notifications',
        ],
      ),
      for (final session in sessions)
        PaletteAction(
          id: 'session:${session.id}',
          label: ngSessionTitle(session),
          hint: session.id,
          icon: Icons.forum_outlined,
          keywords: [session.id, if (session.model.isNotEmpty) session.model],
        ),
    ];
    void select(PaletteAction action) {
      if (!mounted || !identical(scope.gateway, NgScope.of(context).gateway)) {
        return;
      }
      if (action.id.startsWith('setting:')) {
        _go(NgDestination.settings, settingsTarget: action.id.substring(8));
        return;
      }
      if (action.id.startsWith('theme:')) {
        unawaited(
          NextGenPreferences.setThemeMode(
            scope.prefs,
            ThemeMode.values.byName(action.id.substring(6)),
          ),
        );
        return;
      }
      if (action.id == 'accent:${NextGenPreferences.systemAccentValue}') {
        unawaited(NextGenPreferences.setMatchSystem(scope.prefs));
        return;
      }
      if (action.id.startsWith('accent:')) {
        unawaited(
          NextGenPreferences.setAccent(
            scope.prefs,
            NgAccent.values.byName(action.id.substring(7)),
          ),
        );
        return;
      }
      if (action.id.startsWith('project:')) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NgProjectsPage(
              initialProjectId: action.id.substring(8),
              onOpenSession: _open,
              onNewProjectChat: _newProjectChat,
            ),
          ),
        );
        return;
      }
      if (action.id.startsWith('session:')) {
        final id = action.id.substring('session:'.length);
        final match = _sessions?.sessions.where((s) => s.id == id).firstOrNull;
        if (match != null) {
          _open(match);
        } else {
          _openId(id, '');
        }
        return;
      }
      switch (action.id) {
        case 'new-chat':
          _newChat();
        case 'switch-server-profile':
          unawaited(_pickServerProfile());
        case 'search':
          if (isExpandedWindow(context)) {
            setState(() => _dockedSidebarCollapsed = false);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _sidebarKey.currentState?.focusSearch();
            });
          } else {
            _focusDrawerSearch = true;
            _scaffold.currentState?.openDrawer();
          }
        case 'quick-entry':
          unawaited(_openQuickEntry());
        case 'nav-scheduled':
          _go(NgDestination.scheduled);
        case 'nav-inbox':
          _go(NgDestination.inbox);
        case 'nav-insights':
          _go(NgDestination.insights);
        case 'nav-capabilities':
          _go(NgDestination.capabilities);
        case 'nav-discover':
          _go(NgDestination.discover);
        case 'nav-agents':
          _go(NgDestination.agents);
        case 'nav-archived':
          _go(NgDestination.archived);
        case 'nav-housekeeping':
          _go(NgDestination.housekeeping);
        case 'nav-more':
          _go(NgDestination.more);
        case 'settings':
          _go(NgDestination.settings);
      }
    }

    showCommandPaletteRoute(
      context,
      (_) => NgSettingsPage(
        catalogueBuilder: (items) => FutureBuilder(
          future: refresh,
          builder: (_, snapshot) => CommandPalette(
            rawSessionLabel: ngL.ng_brand_open_chat,
            onSelected: select,
            actions: [
              ...actions,
              for (final item in items)
                for (final entry in [
                  (item.id, item.title(ngL)),
                  for (final target in item.targets)
                    (target.id, target.title(ngL)),
                ])
                  PaletteAction(
                    id: 'setting:${entry.$1}',
                    label: entry.$2,
                    hint: item.category.title(ngL),
                    keywords: [
                      ngL.ng_settings,
                      item.title(ngL),
                      if (item.terms != null) item.terms!(ngL),
                    ],
                    icon: item.category.icon,
                  ),
              for (final mode in ThemeMode.values)
                PaletteAction(
                  id: 'theme:${mode.name}',
                  label: switch (mode) {
                    ThemeMode.system => ngL.ng_system,
                    ThemeMode.light => ngL.ng_light,
                    ThemeMode.dark => ngL.ng_dark,
                  },
                  hint: ngL.ng_theme,
                  icon: Icons.brightness_6_outlined,
                ),
              for (final accent in NgAccent.values)
                PaletteAction(
                  id: 'accent:${accent.name}',
                  label: switch (accent) {
                    NgAccent.blue => ngL.theme_palette_blue,
                    NgAccent.violet => ngL.theme_palette_purple,
                    NgAccent.green => ngL.theme_palette_green,
                    NgAccent.orange => ngL.theme_palette_orange,
                    NgAccent.pink => ngL.theme_palette_pink,
                    NgAccent.teal => ngL.theme_palette_teal,
                  },
                  hint: ngL.ng_accent,
                  keywords: [ngL.ng_theme],
                  icon: Icons.palette_outlined,
                ),
              if (NgSystemAccent.instance.available.value == true)
                PaletteAction(
                  id: 'accent:${NextGenPreferences.systemAccentValue}',
                  label: ngL.ng_misc_accent_match_system,
                  hint: ngL.ng_accent,
                  keywords: [ngL.ng_theme],
                  icon: Icons.wallpaper_outlined,
                ),
              for (final project
                  in (snapshot.data ?? projects.current).projects)
                PaletteAction(
                  id: 'project:${project.id}',
                  label: project.name,
                  hint: ngL.projects,
                  icon: Icons.folder_outlined,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Consumes a validated `hermes://` link. Never sends, never executes.
  void _onPendingDeepLink() {
    final peek = HermesDeepLinkService.shared.pendingLink.value;
    if (peek == null || !mounted) return;
    // A link that belongs to another connection or profile (a quick-entry
    // hand-back) waits until NextGen shows that connection.
    final shown = NgScope.of(context).connection;
    if (!peek.isFor(shown.id, shown.gatewayProfile)) return;
    if (peek.kind == HermesDeepLinkKind.session) {
      final id = peek.sessionId;
      final sessions = _sessions;
      if (id != null &&
          (sessions == null ||
              (sessions.loading &&
                  !sessions.sessions.any((s) => s.id == id)))) {
        // Wait for the initial session list load before deciding whether this
        // session exists on the connected gateway.
        return;
      }
    }
    final link = HermesDeepLinkService.shared.takePendingLink();
    if (link == null || !mounted || link.isIgnored) return;
    if (_landing) _openId(null, '');
    switch (link.kind) {
      case HermesDeepLinkKind.launch:
        return; // focus-only; no route, no prefill
      case HermesDeepLinkKind.settings:
        _go(
          NgDestination.settings,
          settingsCategory: SettingsCategory.fromPath(link.path),
        );
        return;
      case HermesDeepLinkKind.install:
        // Navigation-only: open Capabilities for explicit user review, never
        // auto-installing a skill, plugin or MCP server on link open.
        _go(NgDestination.capabilities);
        return;
      case HermesDeepLinkKind.open:
        final path = link.path ?? '';
        if (path.startsWith('/settings')) {
          _go(
            NgDestination.settings,
            settingsCategory: SettingsCategory.fromPath(path),
          );
        } else if (path == '/scheduled' ||
            path == '/crons' ||
            path == '/cron') {
          _go(NgDestination.scheduled);
        } else if (path == '/inbox' && _inbox?.available == true) {
          _go(NgDestination.inbox);
        } else if (path == '/insights' || path == '/activity') {
          _go(NgDestination.insights);
        } else if (path == '/capabilities' ||
            path == '/skills' ||
            path == '/plugins' ||
            path == '/mcp') {
          _go(NgDestination.capabilities);
        } else if (!isParkedAutomotive &&
            (path == '/discover' || path == '/catalog')) {
          _go(NgDestination.discover);
        } else if (path == '/agents' || path == '/bots') {
          _go(NgDestination.agents);
        } else if (path == '/archived') {
          _go(NgDestination.archived);
        } else if (path == '/more' || path == '/projects') {
          _go(NgDestination.more);
        } else if (path == '/chat' || path == '/chats') {
          if (link.prefill != null) {
            _scaffold.currentState?.closeDrawer();
            _openId(null, '', initialText: link.prefill);
          }
        }
        return;
      case HermesDeepLinkKind.session:
        final id = link.sessionId;
        if (id == null) return;
        final sessions = _sessions;
        final match = sessions?.sessions.where((s) => s.id == id).firstOrNull;
        if (match == null) {
          // A validated but unknown id must not create a chat — it would
          // either silently open an empty chat or pretend the session
          // exists. Surface honesty instead.
          ngToast(context, ngL.deeplink_chat_not_found);
          unawaited(sessions?.refresh());
          return;
        }
        _scaffold.currentState?.closeDrawer();
        final open = _chat;
        final prefill = link.prefill;
        if (open != null && open.storedId == id) {
          _showPlainChat();
          // Already open: the view appends the prefill to its draft.
          if (prefill != null) open.offerInitialText(prefill);
          return;
        }
        _openId(id, ngSessionTitle(match), initialText: prefill);
        return;
      case HermesDeepLinkKind.ignore:
        return;
    }
  }

  void _onBack(bool didPop) {
    if (didPop) return;
    final scaffold = _scaffold.currentState;
    if (scaffold == null) return;
    if (scaffold.isDrawerOpen) {
      // Back dismisses the open sidebar; it must not leave the app. The
      // drawer's local-history entry is cleared by the close animation.
      scaffold.closeDrawer();
    } else if (!NgSlashSuggestions.dismissForBack()) {
      // (An open `/` suggestions box takes Back first.)
      scaffold.openDrawer();
    }
  }

  void _open(Session s) {
    _scaffold.currentState?.closeDrawer();
    if (s.id == _chat?.storedId) {
      _showPlainChat();
      if (_landing) setState(() => _landing = false);
      return;
    }
    _openId(s.id, ngSessionTitle(s));
  }

  void _newChat() {
    _scaffold.currentState?.closeDrawer();
    if (_landing) setState(() => _landing = false);
    if (_chat?.isNew == true &&
        _chat!.items.isEmpty &&
        _chat!.workingDirectory == null) {
      _showPlainChat();
      return;
    }
    // Switching to a new conversation must not briefly view (and mark read)
    // the ordinary chat that was hidden behind the selected room.
    _openId(null, '');
  }

  void _newProjectChat(HermesProject project) {
    // Never let a stale/folderless Project silently become an unassigned chat.
    final cwd = project.workingDirectory;
    if (cwd == null || cwd.trim().isEmpty) return;
    _scaffold.currentState?.closeDrawer();
    _openId(null, '', workingDirectory: cwd);
  }

  Future<void> _openAgent(BotRosterProfile bot) async {
    _scaffold.currentState?.closeDrawer();
    final agents = _sidebarAgents;
    if (agents == null || !mounted) return;
    final scope = NgScope.of(context);
    final noModel = context.sharedL10n.ng_bots_no_model;
    await openBotCanonicalChat(
      context: context,
      resolveTarget: agents.resolveTarget,
      stillCurrent: agents.ownsTarget,
      connection: scope.connection,
      bot: bot,
      subtitle: botAgentLine(bot, noModelLabel: noModel),
      faceAt: (size) => buildBotFace(
        bot,
        size,
        picture: agents.avatarOf(bot),
        localPantheon: agents.localPantheon,
        activityBoard: NgAgentActivityFeed.boardForConnection(scope.connection),
      ),
      onError: (msg) {
        if (mounted) ngToast(context, msg);
      },
    );
  }

  void _openRoom(RoomSummary room, {String? initialBanner}) {
    _scaffold.currentState?.closeDrawer();
    final agents = _sidebarAgents;
    if (agents == null ||
        !mounted ||
        room.disbanded ||
        ConnectionMutationBarrier.isPending(
          agents.workspaceRoute.connectionId,
        )) {
      return;
    }
    final selected = _roomTarget;
    if (selected != null &&
        selected.room.roomId == room.roomId &&
        identical(selected.owner, agents.workspaceOwner) &&
        selected.route == agents.workspaceRoute &&
        ConnectionMutationBarrier.isCurrent(
          selected.route.connectionId,
          selected.account,
        )) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (_plainChatVisible) {
      _sessions?.markRead(_chat?.storedId, running: _chat?.running ?? false);
    }
    _sessions?.currentId = null;
    setState(() {
      _landing = false;
      _roomTarget = _MainRoomTarget(
        room,
        agents.workspaceOwner,
        agents.workspaceRoute,
        initialBanner,
      );
    });
  }

  void _openAgentSession(BotRosterProfile bot, BotRosterSession session) {
    _scaffold.currentState?.closeDrawer();
    final agents = _sidebarAgents;
    if (agents == null || !mounted) return;
    final scope = NgScope.of(context);
    final noModel = context.sharedL10n.ng_bots_no_model;
    unawaited(
      openBotSession(
        context: context,
        connection: scope.connection,
        bot: bot,
        session: session,
        subtitle: botAgentLine(bot, noModelLabel: noModel),
        faceAt: (size) => buildBotFace(
          bot,
          size,
          picture: agents.avatarOf(bot),
          localPantheon: agents.localPantheon,
          activityBoard: NgAgentActivityFeed.boardForConnection(
            scope.connection,
          ),
        ),
      ),
    );
  }

  void _go(
    NgDestination d, {
    SettingsCategory? settingsCategory,
    String? settingsTarget,
  }) {
    if (d == NgDestination.discover && isParkedAutomotive) return;
    _scaffold.currentState?.closeDrawer();
    final Widget page = switch (d) {
      NgDestination.scheduled => NgScheduledPage(
        onOpenSession: _open,
        inboxModel: _inbox,
        onOpenInbox: _inbox == null ? null : () => _go(NgDestination.inbox),
      ),
      NgDestination.inbox => NgInboxPage(
        model: _inbox!,
        onOpenSession: _open,
        onOpenScheduled: () => _go(NgDestination.scheduled),
      ),
      NgDestination.insights => const NgInsightsPage(),
      NgDestination.capabilities => const NgCapabilitiesPage(),
      NgDestination.discover => const NgDiscoverPage(),
      NgDestination.archived => NgArchivedPage(onOpenSession: _open),
      NgDestination.housekeeping => NgSessionHousekeepingPage(
        onSessionsMutated: () => unawaited(_sessions?.refresh()),
      ),
      NgDestination.agents => () {
        final scope = NgScope.of(context);
        final owner = scope.gateway.workspace;
        final account = ConnectionMutationBarrier.capture(scope.connection.id);
        return BotsScreen(
          owner: scope.gateway.workspace,
          route: scope.gateway.workspace.route(),
          connection: scope.connection,
          onOpenRoom: (room, {initialBanner}) {
            if (!mounted ||
                !identical(_sidebarAgents?.workspaceOwner, owner) ||
                !ConnectionMutationBarrier.isCurrent(
                  scope.connection.id,
                  account,
                )) {
              return;
            }
            Navigator.of(context).pop();
            _openRoom(room, initialBanner: initialBanner);
          },
        );
      }(),
      NgDestination.kanban => () {
        final scope = NgScope.of(context);
        return KanbanBoardScreen(
          owner: scope.gateway.workspace,
          route: scope.gateway.workspace.route(),
          connection: scope.connection,
        );
      }(),
      NgDestination.projects => NgProjectsPage(
        onOpenSession: _open,
        onNewProjectChat: _newProjectChat,
      ),
      NgDestination.memory => MemoryScreen(
        connection: NgScope.of(context).connection,
      ),
      NgDestination.skills => () {
        final scope = NgScope.of(context);
        return SkillsScreen(
          connection: scope.connection,
          events: scope.gateway.events,
        );
      }(),
      NgDestination.models => () {
        final scope = NgScope.of(context);
        return NgModelsPage(
          connection: scope.connection,
          client: scope.gateway.dashboard,
        );
      }(),
      NgDestination.more => NgMorePage(
        onOpenSession: _open,
        onNewProjectChat: _newProjectChat,
        onSessionsMutated: () => unawaited(_sessions?.refresh()),
      ),
      NgDestination.settings => NgSettingsPage(
        initialCategory: settingsCategory,
        initialTarget: settingsTarget,
      ),
    };
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page)).then((_) {
      if (mounted && d == NgDestination.settings) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    final c = NgColors.of(context);
    final expanded = isExpandedWindow(context);
    // Wide windows dock the sessions sidebar beside the chat; compact and
    // medium windows keep the modal drawer. The same sidebar State (search,
    // filter, scroll) is reused across the breakpoint via [_sidebarKey].
    final docked = expanded && !_dockedSidebarCollapsed;
    _sessions?.drawerOpen = docked;

    final sidebar = NgSessionsSidebar(
      key: _sidebarKey,
      model: _sessions!,
      agentsModel: _sidebarAgents,
      inboxModel: _inbox,
      currentSessionId: _plainChatVisible ? chat?.storedId : null,
      onOpen: _open,
      onNewChat: _newChat,
      onDestination: _go,
      onOpenAgent: _openAgent,
      onOpenRoom: _openRoom,
      onOpenAgentSession: _openAgentSession,
      docked: docked,
    );

    void toggleSidebar() {
      if (expanded) {
        setState(() => _dockedSidebarCollapsed = !_dockedSidebarCollapsed);
      } else {
        _scaffold.currentState?.openDrawer();
      }
    }

    final roomTarget = _roomTarget;
    final view = roomTarget != null
        ? BotRoomScreen(
            key: ObjectKey(roomTarget),
            owner: roomTarget.owner,
            route: roomTarget.route,
            connection: NgScope.of(context).connection,
            room: roomTarget.room,
            roster: _sidebarAgents!.agents,
            localPantheon: _sidebarAgents!.localPantheon,
            initialBanner: roomTarget.initialBanner,
            onOpenChats: toggleSidebar,
            onDisbanded: () {
              setState(() {
                _roomTarget = null;
                _landing = true;
              });
              unawaited(_sidebarAgents?.refresh());
            },
          )
        : _landing
        ? NgBrandLanding(
            sessions: _sessions!,
            docked: docked,
            onNewChat: _newChat,
            onOpen: _open,
            onOpenChats: toggleSidebar,
          )
        : chat == null
        ? const SizedBox.shrink()
        : NgChatView(
            key: ObjectKey(chat),
            chat: chat,
            initialSharedPayload: _sharedPayload,
            onOpenSidebar: toggleSidebar,
            sessions: _sessions,
            sidebarAgents: _sidebarAgents,
            onNewChat: _newChat,
            onOpenSessionId: (id, {title}) {
              unawaited(_sessions?.refresh());
              _openId(id, title ?? '');
            },
            onResume: (id, title) => _openId(id, title),
            onOpenCommandPalette: _openCommandPalette,
          );

    final chatView = view;

    final systemLeftBackGesture =
        Theme.of(context).platform == TargetPlatform.android &&
        MediaQuery.systemGestureInsetsOf(context).left > 0;

    // Back opens the sidebar; back again with the sidebar open closes it.
    // Pushed pages (settings, scheduled...) still pop normally first.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onBack(didPop),
      child: KeyboardInsetGuard(
        child: Scaffold(
          key: _scaffold,
          drawerEdgeDragWidth: 48,
          // Android gesture navigation uses the left edge for system Back. Leaving
          // the drawer's open-drag recognizer active there lets a left-edge back
          // swipe drag-open the drawer just before _onBack runs, which then sees
          // isDrawerOpen == true and closes it immediately.
          drawerEnableOpenDragGesture: !systemLeftBackGesture,
          onDrawerChanged: (open) {
            _sessions?.drawerOpen = open || docked;
            _sidebarAgents?.setSidebarOpen(open || docked);
            if (open) {
              if (_focusDrawerSearch) _sidebarKey.currentState?.focusSearch();
              _focusDrawerSearch = false;
              unawaited(_sessions?.refresh());
            }
          },
          drawer: docked ? null : sidebar,
          body: docked
              ? Row(
                  children: [
                    sidebar,
                    VerticalDivider(width: 1, thickness: 1, color: c.stroke),
                    Expanded(child: chatView),
                  ],
                )
              : chatView,
        ),
      ),
    );
  }
}
