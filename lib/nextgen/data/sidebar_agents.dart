// Lazy, single-flight, generation-fenced data model for the collapsible Agents
// section in the NextGen sessions sidebar.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/bots/bot_face_builder.dart';
import '../../core/bots/pantheon.dart';
import '../../core/bots/room_image_store.dart';
import '../../core/services/bot_sections.dart';
import '../../core/services/remote_workspace.dart';
import '../nextgen_l10n.dart';
import '../nextgen_preferences.dart';
import '../ui/nextgen_scope.dart';
import '../../core/bots/agent_activity.dart';
import 'agent_activity_feed.dart';
import 'sidebar_room_status.dart';

/// One agent session entry surfaced in the sidebar's Agents section, pairing
/// the owning [bot] with its [session].
@immutable
final class NgSidebarAgentSession {
  const NgSidebarAgentSession({required this.bot, required this.session});

  final BotRosterProfile bot;
  final BotRosterSession session;
}

/// Holds the sidebar's Agents roster, group chats (rooms), and per-agent
/// sessions, scoped to one [NgScope] connection + gateway profile.
///
/// Loads lazily the first time the section is visible and expanded, refreshes
/// on sidebar open / pull-to-refresh / app resume with single-flight
/// coalescing, and never polls on a timer. Every awaited reply is fenced
/// against a monotonic generation counter so stale replies after an A→B→A
/// connection or profile switch are dropped.
class NgSidebarAgentsModel extends ChangeNotifier {
  NgSidebarAgentsModel(
    NgScope scope, {
    RemoteWorkspaceOwner? owner,
    DateTime Function()? clock,
  }) : _scope = scope,
       _clock = clock ?? DateTime.now,
       _ownerOverride = owner {
    _sectionExpanded = !NextGenPreferences.sidebarAgentsCollapsed(scope.prefs);
    _localPantheon = readLocalPantheonLooks(scope.prefs, scope.connection.id);
    _roomImages = RoomImageStore.readAll(scope.prefs, scope.connection.id);
    RoomImageStore.revision.addListener(_onRoomImagesChanged);
    nextGenSidebarAgentsEnabled.addListener(_onSettingChanged);
    _listenGateway();
    _feed = NgAgentActivityFeed.forGateway(scope.gateway);
    _feed.addListener(_onActivity);
  }

  final DateTime Function() _clock;
  late NgAgentActivityFeed _feed;
  final Map<String, ({SidebarRoomPhase phase, DateTime checked})>
  _roomActivity = {};
  bool _readingRoomActivity = false;
  bool _groupsVisible = true;

  void setGroupsVisible(bool visible) {
    if (_disposed || _groupsVisible == visible) return;
    _groupsVisible = visible;
    if (!visible) {
      _roomActivity.clear();
    } else {
      scheduleMicrotask(() => unawaited(_refreshRoomActivity()));
    }
  }

  AgentActivity activityOf(BotRosterProfile bot) => _feed.board.of(bot.name, [
    bot.canonicalSessionId,
    bot.workerSessionId,
    for (final session in bot.sessions) session.id,
  ]);
  AgentActivity sessionActivity(String id) => _feed.board.of('', [id]);
  bool get activityKnown => _feed.known;
  AgentActivityBoard get activityBoard => _feed.board;
  SidebarRoomPhase roomPhase(String id) {
    final value = _roomActivity[id];
    if (!_feed.foreground ||
        _target?.isCurrent != true ||
        value == null ||
        _clock().difference(value.checked) > const Duration(seconds: 8)) {
      return SidebarRoomPhase.unknown;
    }
    return value.phase;
  }

  AgentActivity? roomActivity(String id) {
    final phase = roomPhase(id);
    return phase == SidebarRoomPhase.unknown
        ? null
        : sidebarRoomActivity(phase);
  }

  void _onActivity() {
    if (_disposed) return;
    notifyListeners();
    if (!_feed.foreground || !_feed.known) _roomActivity.clear();
    if (_sidebarOpen && _feed.foreground) unawaited(_refreshRoomActivity());
  }

  Future<void> _refreshRoomActivity() async {
    if (_readingRoomActivity ||
        !_sidebarOpen ||
        !_groupsVisible ||
        !_sectionExpanded ||
        !_filterAllows ||
        !_feed.foreground ||
        _disposed ||
        !_hasLoaded ||
        _loading ||
        rooms.isEmpty) {
      return;
    }
    _readingRoomActivity = true;
    final generation = _generation;
    try {
      final target = await resolveTarget();
      if (!_sidebarOpen ||
          !_groupsVisible ||
          !_sectionExpanded ||
          !_filterAllows ||
          !_feed.foreground ||
          generation != _generation ||
          !ownsTarget(target)) {
        return;
      }
      // Each gateway states its own protocol: a group another profile owns is
      // read by that profile's, asked once per owner in this pass.
      final primaryByHome = <String, bool>{};
      primaryByHome[''] = (await target.roomCapabilities()).features.contains(
        RoomObservationFeatures.discussion,
      );
      for (final room in rooms) {
        if (!_sidebarOpen ||
            !_groupsVisible ||
            !_sectionExpanded ||
            !_filterAllows ||
            !_feed.foreground ||
            generation != _generation ||
            !ownsTarget(target)) {
          return;
        }
        var phase = SidebarRoomPhase.unknown;
        try {
          final home = target.roomHome(room.roomId) ?? '';
          final primary = primaryByHome[home] ??=
              (await target.roomCapabilities(
                roomId: room.roomId,
              )).features.contains(RoomObservationFeatures.discussion);
          final state = await target.roomState(room.roomId);
          phase = sidebarRoomPhase(state.driverStatus, primary: primary);
        } catch (_) {
          // Failed reads revoke the previous positive room-run state.
        }
        if (!_sidebarOpen ||
            !_groupsVisible ||
            !_sectionExpanded ||
            !_filterAllows ||
            !_feed.foreground ||
            generation != _generation ||
            !ownsTarget(target)) {
          return;
        }
        _roomActivity[room.roomId] = (phase: phase, checked: _clock());
      }
      if (!_disposed) notifyListeners();
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _roomActivity.clear();
        notifyListeners();
      }
    } finally {
      _readingRoomActivity = false;
    }
  }

  NgScope _scope;
  RemoteWorkspaceOwner? _ownerOverride;

  NgScope get scope => _scope;

  /// Replaces the bound scope (and optional test [owner]) when the active
  /// connection or server profile changes.
  void updateScope(NgScope value, {RemoteWorkspaceOwner? owner}) {
    final ownerChanged = owner != null && !identical(owner, _ownerOverride);
    final sameGateway =
        !ownerChanged &&
        identical(value.gateway, _scope.gateway) &&
        value.connection.id == _scope.connection.id &&
        value.gateway.profile == _scope.gateway.profile;
    if (sameGateway) {
      _scope = value;
      return;
    }
    _scope.gateway.removeListener(_onGatewayChanged);
    _feed.removeListener(_onActivity);
    if (_sidebarOpen) _feed.release();
    _roomActivity.clear();
    _feed = NgAgentActivityFeed.forGateway(value.gateway);
    _feed.addListener(_onActivity);
    if (_sidebarOpen) _feed.retain();
    _generation++;
    _bindingEpoch++;
    _refreshing = null;
    _pane?.close();
    _pane = null;
    _target = null;
    _scope = value;
    if (owner != null) _ownerOverride = owner;
    _agents = const [];
    _rooms = const [];
    _agentSessions = const [];
    _avatars = const {};
    _localPantheon = readLocalPantheonLooks(value.prefs, value.connection.id);
    _roomImages = RoomImageStore.readAll(value.prefs, value.connection.id);
    _hasLoaded = false;
    _loading = false;
    _unsupported = false;
    _roomsSupported = true;
    _error = null;
    _listenGateway();
    if (!_disposed) notifyListeners();
    _maybeLoad(force: true);
  }

  set scope(NgScope value) => updateScope(value);

  RemoteWorkspaceOwner get workspaceOwner =>
      _ownerOverride ?? _scope.gateway.workspace;

  WorkspaceRoute get workspaceRoute => workspaceOwner.route();

  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  int _generation = 0;
  int _bindingEpoch = 0;

  /// Captured by explicit task menus so a scope A-B-A never revives consent.
  int get bindingEpoch => _bindingEpoch;
  Future<void>? _refreshing;
  bool _disposed = false;

  bool _sidebarOpen = false;
  bool _sectionExpanded = true;
  bool _filterAllows = true;
  bool _wasReachable = false;

  List<BotRosterProfile> _agents = const [];
  List<RoomSummary> _rooms = const [];
  List<NgSidebarAgentSession> _agentSessions = const [];
  Map<String, String> _avatars = const {};
  Map<String, PantheonLook> _localPantheon = const {};
  Map<String, Uint8List> _roomImages = const {};

  bool _hasLoaded = false;
  bool _loading = false;
  bool _unsupported = false;
  bool _roomsSupported = true;
  String? _error;

  List<BotRosterProfile> get agents => _agents;
  List<RoomSummary> get rooms => _roomsSupported ? _rooms : const [];
  List<NgSidebarAgentSession> get agentSessions => _agentSessions;
  Map<String, PantheonLook> get localPantheon => _localPantheon;

  bool get hasLoaded => _hasLoaded;
  bool get loading => _loading;
  bool get unsupported => _unsupported;
  bool get roomsSupported => _roomsSupported;
  String? get error => _error;

  /// Decoded custom avatar bytes for [bot], or null when not loaded / absent.
  Uint8List? avatarOf(BotRosterProfile bot) =>
      bot.hasAvatar ? DisplayThumbnail.decode(_avatars[bot.name]) : null;

  /// On-device custom image bytes for group room [roomId], or null when unset.
  Uint8List? roomImageOf(String roomId) => _roomImages[roomId];

  void _onRoomImagesChanged() {
    if (_disposed) return;
    _roomImages = RoomImageStore.readAll(_scope.prefs, _scope.connection.id);
    notifyListeners();
  }

  bool get _settingEnabled => nextGenSidebarAgentsEnabled.value;

  bool get _canReachWorkspace {
    if (_ownerOverride != null) return true;
    final gateway = _scope.gateway;
    return _scope.connection.singleLogin &&
        (gateway.socket?.isConnected ?? false);
  }

  /// Whether the Agents section should appear in the sidebar (before checking
  /// sidebar filter / search query). Hidden when the setting is off, when the
  /// gateway does not support Bot Mode / workspace RPCs, or when there is no
  /// live workspace socket (e.g. REST-only connections).
  bool get isSectionVisible {
    if (!_settingEnabled || _unsupported) return false;
    if (_ownerOverride == null &&
        !_hasLoaded &&
        !_loading &&
        _error == null &&
        !_canReachWorkspace) {
      return false;
    }
    return true;
  }

  void _listenGateway() {
    _wasReachable = _canReachWorkspace;
    _scope.gateway.addListener(_onGatewayChanged);
  }

  void _onGatewayChanged() {
    if (_disposed) return;
    final reachable = _canReachWorkspace;
    final changed = reachable != _wasReachable;
    _wasReachable = reachable;
    if (changed) {
      notifyListeners();
      if (reachable) _maybeLoad(force: !_hasLoaded);
    }
  }

  void _onSettingChanged() {
    if (_disposed) return;
    notifyListeners();
    if (_settingEnabled) {
      _maybeLoad(force: !_hasLoaded);
    }
  }

  /// Called by the sidebar / main page when the drawer opens or closes, or
  /// when the docked sidebar becomes visible or collapses.
  void setSidebarOpen(bool open) {
    if (_disposed || _sidebarOpen == open) return;
    _sidebarOpen = open;
    if (open) {
      _feed.retain();
      _maybeLoad(force: true);
      unawaited(_refreshRoomActivity());
    } else {
      _feed.release();
      _roomActivity.clear();
    }
  }

  /// Called when the user collapses or expands the Agents section header.
  void setSectionExpanded(bool expanded) {
    if (_disposed || _sectionExpanded == expanded) return;
    _sectionExpanded = expanded;
    if (expanded) _maybeLoad(force: !_hasLoaded);
  }

  /// Called when the sidebar's filter/search allows the section (All + empty
  /// search query).
  void setFilterAllows(bool allows) {
    if (_disposed || _filterAllows == allows) return;
    _filterAllows = allows;
    if (allows) _maybeLoad(force: !_hasLoaded);
  }

  /// Called when the app returns to the foreground.
  void onAppResumed() {
    if (_disposed) return;
    _maybeLoad(force: true);
  }

  void _maybeLoad({required bool force}) {
    if (_disposed ||
        !_settingEnabled ||
        _unsupported ||
        !_sidebarOpen ||
        !_sectionExpanded ||
        !_filterAllows ||
        !_canReachWorkspace) {
      return;
    }
    if (force || !_hasLoaded) {
      // Defer to a microtask so lifecycle hooks called during build/initState
      // never notify listeners synchronously inside a widget build.
      scheduleMicrotask(() {
        if (_disposed ||
            !_settingEnabled ||
            _unsupported ||
            !_sidebarOpen ||
            !_sectionExpanded ||
            !_filterAllows ||
            !_canReachWorkspace) {
          return;
        }
        if (force || !_hasLoaded) {
          unawaited(refresh());
        }
      });
    }
  }

  /// Returns a bound [WorkspaceTarget] for this model's current scope. Reuses
  /// the live target while still current.
  Future<WorkspaceTarget> resolveTarget() async {
    final existing = _target;
    if (existing != null && existing.isCurrent) return existing;
    _pane?.close();
    final pane = _pane = workspaceOwner.pane();
    final bound = await pane.bind(workspaceRoute);
    if (_disposed || !identical(_pane, pane)) {
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
    _target = bound;
    return bound;
  }

  /// True while [target] is still this model's active bound workspace target.
  bool ownsTarget(WorkspaceTarget target) =>
      !_disposed && identical(target, _target) && target.isCurrent;

  /// Refreshes the roster, rooms, and per-agent sessions. Overlapping calls
  /// coalesce onto the active flight (single-flight). Does nothing when the
  /// setting is off or the gateway has no workspace socket.
  Future<void> refresh() {
    if (_disposed || !_settingEnabled || _unsupported || !_canReachWorkspace) {
      return Future.value();
    }
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;
    final generation = ++_generation;
    late final Future<void> flight;
    flight = _refreshOnce(generation).whenComplete(() {
      if (identical(_refreshing, flight)) {
        _refreshing = null;
      }
    });
    _refreshing = flight;
    return flight;
  }

  Future<void> _refreshOnce(int generation) async {
    bool isCurrent() => !_disposed && generation == _generation;

    _loading = true;
    notifyListeners();
    try {
      final target = await resolveTarget();
      if (!isCurrent()) return;

      final roster = await target.botRoster(includeSessions: true);
      if (!isCurrent()) return;

      final sorted = sortBotRoster(roster.profiles);
      final sessions = _collectAgentSessions(sorted);
      _agents = List<BotRosterProfile>.unmodifiable(sorted);
      _agentSessions = List<NgSidebarAgentSession>.unmodifiable(sessions);
      _hasLoaded = true;
      _error = null;
      notifyListeners();

      // Rooms are optional: a gateway without groups.* omits the sub-list
      // silently instead of failing the Agents section.
      try {
        await target.roomCapabilities();
        if (!isCurrent()) return;
        final rooms = await target.roomList(limit: 50);
        if (!isCurrent()) return;
        // Groups other profiles own: keep the last known ones on screen while
        // they are read again, so a refresh never drops them for a moment.
        _rooms = target.roomsWithElsewhere(rooms);
        _roomsSupported = true;
        // The agents and this home's groups are in: the list is no longer
        // loading. The other profiles are read behind it, so one that is
        // slow to answer does not keep the section busy.
        _loading = false;
        notifyListeners();
        final all = await target.roomListElsewhere(
          sorted.map((bot) => bot.name),
          home: rooms,
        );
        if (!isCurrent()) return;
        _rooms = all;
      } on WorkspaceException catch (e) {
        if (!isCurrent()) return;
        if (e.reason == WorkspaceFailure.unsupported) {
          _rooms = const [];
          _roomsSupported = false;
        }
      } catch (_) {
        if (!isCurrent()) return;
      }

      unawaited(_loadAvatars(target, generation, _agents));
    } on WorkspaceException catch (e) {
      if (!isCurrent()) return;
      if (e.reason == WorkspaceFailure.unsupported ||
          e.reason == WorkspaceFailure.insecure ||
          e.reason == WorkspaceFailure.denied) {
        _unsupported = true;
        _error = null;
        _agents = const [];
        _rooms = const [];
        _agentSessions = const [];
      } else {
        _error = ngL.ng_sidebar_agents_load_failed;
      }
    } catch (_) {
      if (!isCurrent()) return;
      _error = ngL.ng_sidebar_agents_load_failed;
    } finally {
      if (isCurrent()) {
        _loading = false;
        notifyListeners();
        unawaited(_refreshRoomActivity());
      }
    }
  }

  Future<void> _loadAvatars(
    WorkspaceTarget target,
    int generation,
    List<BotRosterProfile> roster,
  ) async {
    for (final bot in roster) {
      if (!bot.hasAvatar || _avatars.containsKey(bot.name)) continue;
      if (_disposed || generation != _generation || !target.isCurrent) return;
      try {
        final image = await target.botProfileAvatarUrl(bot.name);
        if (_disposed || generation != _generation || !target.isCurrent) return;
        if (image != null) {
          _avatars = {..._avatars, bot.name: image};
          notifyListeners();
        }
      } on WorkspaceException catch (e) {
        if (_disposed ||
            generation != _generation ||
            e.reason == WorkspaceFailure.unsupported) {
          return;
        }
      } catch (_) {
        if (_disposed || generation != _generation) return;
      }
    }
  }

  static List<NgSidebarAgentSession> _collectAgentSessions(
    List<BotRosterProfile> roster,
  ) {
    final seen = <String>{};
    final entries = <NgSidebarAgentSession>[];
    for (final bot in roster) {
      for (final session in bot.sessions) {
        final key = '${bot.name}\u0000${session.id}';
        if (!seen.add(key)) continue;
        entries.add(NgSidebarAgentSession(bot: bot, session: session));
      }
    }
    final indexed = entries.indexed.toList()
      ..sort((a, b) {
        final cmp = b.$2.session.lastActive.compareTo(a.$2.session.lastActive);
        return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
      });
    return [for (final (_, entry) in indexed) entry];
  }

  @override
  void dispose() {
    _disposed = true;
    _feed.removeListener(_onActivity);
    if (_sidebarOpen) _feed.release();
    _generation++;
    _bindingEpoch++;
    _refreshing = null;
    RoomImageStore.revision.removeListener(_onRoomImagesChanged);
    nextGenSidebarAgentsEnabled.removeListener(_onSettingChanged);
    _scope.gateway.removeListener(_onGatewayChanged);
    _pane?.close();
    _pane = null;
    _target = null;
    super.dispose();
  }
}
