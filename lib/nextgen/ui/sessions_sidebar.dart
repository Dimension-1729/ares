// The NextGen sidebar (Kyllene's session drawer): search, shortcut tiles,
// pinned chats, All / Running / Needs you filters and the gateway switcher.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/bots/agent_activity.dart';
import '../../core/bots/bot_face_builder.dart';
import '../../core/bots/room_medallion.dart';
import '../../core/l10n/l10n.dart';
import '../../core/parked_automotive.dart';
import '../../core/models/hermes_project.dart';
import '../../core/models/projects_tree_overview.dart';
import '../../core/models/session.dart';
import '../../core/models/session_search_hit.dart';
import '../../core/services/live_change_refresher.dart'
    show BroadcastIdDeduper, matchesProjectsChanged;
import '../../core/services/projects_gateway_client.dart'
    show ProjectsUnsupportedException;
import '../../core/services/projects_repository.dart' show ProjectsSupport;
import '../../core/services/remote_workspace.dart'
    show BotRosterProfile, BotRosterSession, RoomSummary;
import '../../core/services/session_search_projection.dart';
import '../../core/services/session_search_preferences.dart';
import '../../core/widgets/session_search_mode_menu.dart';
import '../../core/services/session_search_client.dart';
import '../../core/services/composer_draft_store.dart';
import '../../core/services/dashboard_api_client.dart';
import '../../core/services/server_profile_switcher.dart';
import '../../core/services/session_source_filter_preference.dart';
import '../../core/utils/session_sources.dart';
import '../../core/widgets/copy_session_id.dart';
import '../../core/widgets/new_chat_sheet.dart' show ProjectPickerSheet;
import '../../core/widgets/server_profile_sheet.dart';
import '../../core/widgets/session_organisation.dart';
import '../data/routines_inbox.dart';
import '../data/chat_controller.dart' show NgInputRequest, NgRequestKind;
import '../data/seen_chats.dart';
import '../data/sidebar_attention_first_setting.dart';
import '../data/sidebar_agents.dart';
import '../data/sidebar_shortcuts.dart';
import '../../core/widgets/group_task_actions.dart';
import '../data/sidebar_room_status.dart';
import '../icon_scale.dart';
import 'gateway_label.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'sidebar_shortcuts_ui.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';

enum NgSidebarFilter { all, running, needsYou, crons }

/// How a chat row is highlighted, most urgent first: orange while the agent
/// waits on a question or approval, green when it finished with a reply
/// unread, blue while it runs with updates unread.
enum NgChatAttention { waiting, finished, updates, none }

enum NgDestination {
  scheduled,
  inbox,
  insights,
  capabilities,
  discover,
  archived,
  housekeeping,
  agents,
  kanban,
  projects,
  memory,
  skills,
  models,
  more,
  settings,
}

/// Holds the sidebar's session list so it survives the drawer closing.
class NgSessionsModel extends ChangeNotifier {
  NgSessionsModel(NgScope scope) : _scope = scope {
    _bindSearchAccess();
    _loadExcludedSources();
    sessionSourceFilterChanges.addListener(_onSourceFilterChanged);
    _listen();
  }

  Set<String> _excludedSources = const <String>{};
  String _loadedSourceScopeKey = '';

  String get _sourceScopeKey =>
      connectionProfileScopeKey(_scope.connection.id, _scope.gateway.profile);

  void _loadExcludedSources() {
    final key = _sourceScopeKey;
    _loadedSourceScopeKey = key;
    _excludedSources = readExcludedSessionSources(_scope.prefs, key);
  }

  void _onSourceFilterChanged() {
    final next = readExcludedSessionSources(_scope.prefs, _sourceScopeKey);
    if (setEquals(next, _excludedSources)) return;
    _excludedSources = next;
    notifyListeners();
    unawaited(refresh());
  }

  bool isSourceExcluded(String source) => _excludedSources.contains(source);

  late SessionSearchAccess searchAccess;
  void _bindSearchAccess() {
    searchAccess = SessionSearchAccess(
      SessionSearchPreferences(scope.prefs),
      sessionSearchIdentity(scope.connection),
    )..addListener(_modeChanged);
  }

  void _modeChanged() {
    if (query.isNotEmpty) {
      search(query);
    } else {
      notifyListeners();
    }
  }

  NgScope _scope;
  NgScope get scope => _scope;
  set scope(NgScope value) {
    final nextSourceScope = connectionProfileScopeKey(
      value.connection.id,
      value.gateway.profile,
    );
    if (identical(value.gateway, _scope.gateway) &&
        sessionSearchIdentity(value.connection) == searchAccess.identity) {
      final prefsChanged = !identical(value.prefs, _scope.prefs);
      _scope = value;
      if (prefsChanged || nextSourceScope != _loadedSourceScopeKey) {
        _loadExcludedSources();
        notifyListeners();
      }
      return;
    }
    _generation++;
    searchAccess.dispose();
    _scope = value;
    _bindSearchAccess();
    _loadExcludedSources();
    _seen = null;
    _unreadWriteGenerations.clear();
    _unreadWrites.clear();
    _showSubagents = null;
    _debounce?.cancel();
    _changedDebounce?.cancel();
    _projectsChangedDebounce?.cancel();
    _projectsBroadcasts.clear();
    _projectsOverviewGeneration++;
    _projectsOverview = null;
    _projectsOverviewLoading = false;
    _projectsOverviewStale = false;
    _projectTreeUnsupported = false;
    query = '';
    error = null;
    _browseRows = [];
    excerpts = {};
    sessions = [];
    _serverOffset = 0;
    hasMore = false;
    _listen();
    if (!projectsGroupingSupported && _group == SessionGroup.project) {
      _group = SessionGroup.standard;
    } else if (_group == SessionGroup.project) {
      unawaited(loadProjectsOverview());
    }
  }

  List<Session> sessions = [];
  List<Session> _browseRows = [];
  Map<String, String> excerpts = {};

  // Only older reads need this overlay. A later physical read can observe a
  // legitimate unarchive, so start a fresh set with each request generation.
  Set<String>? _removedDuringRead;
  bool _removed(Session row) =>
      _removedDuringRead?.contains(row.id) == true ||
      _removedDuringRead?.contains(row.lineageRootId) == true;

  void _projectSearch(Iterable<SessionSearchHit> hits) {
    final matches = projectSessionSearch(
      _browseRows,
      hits,
      query,
    ).where((h) => !h.session.isUntitledCronShell && !h.session.archived);
    sessions = [for (final h in matches) h.session];
    excerpts = {for (final h in matches) h.session.id: h.snippet};
  }

  bool _browsingCrons = false;
  bool? _showSubagents;

  /// Search retains its existing source scope. Normal chat presentation and
  /// filling share one policy, including badges and attention summaries.
  bool includesChat(Session session) =>
      !isCronSession(session) &&
      (query.isNotEmpty ||
          (!_excludedSources.contains(session.source) &&
              !isInternalListingSession(
                session,
                showSubagents: _showSubagents,
              )));

  void browseCrons(bool value) {
    if (_browsingCrons == value) return;
    _browsingCrons = value;
    _generation++;
    unawaited(refresh());
  }

  /// The chat on screen: never unread while it's shown.
  String? currentId;

  NgSeenStore? _seen;
  NgSeenStore get seen => _seen ??= NgSeenStore(
    scope.prefs,
    supportsServerProfileSwitching(scope.connection)
        ? connectionProfileScopeKey(scope.connection.id, scope.gateway.profile)
        : scope.connection.id,
  );

  final Map<String, int> _unreadWriteGenerations = {};
  final Map<String, Future<void>> _unreadWrites = {};
  int _nextUnreadWriteGeneration = 0;
  bool _disposed = false;

  void _writeSharedUnread(String id, {required bool unread}) {
    final targetScope = scope;
    final api = targetScope.gateway.api;
    final localSeen = seen.chats;
    final generation = ++_nextUnreadWriteGeneration;
    final previousWrite = _unreadWrites[id] ?? Future<void>.value();
    final queuedWrite = Completer<void>();
    _unreadWriteGenerations[id] = generation;
    _unreadWrites[id] = queuedWrite.future;
    localSeen.beginUnreadWrite(id, unread: unread);
    unawaited(() async {
      try {
        await previousWrite;
      } catch (_) {}
      var succeeded = false;
      try {
        await api.setSessionUnread(id, unread: unread);
        succeeded = true;
      } catch (_) {}
      if (_unreadWriteGenerations[id] == generation) {
        _unreadWriteGenerations.remove(id);
        localSeen.finishUnreadWrite(id);
        if (succeeded &&
            unread &&
            !_disposed &&
            identical(scope.gateway, targetScope.gateway)) {
          final i = sessions.indexWhere((s) => s.id == id);
          if (i >= 0) {
            sessions[i] = sessions[i].withReadState(
              unread: true,
              lastReadAt: 0,
            );
          }
        }
        if (!_disposed) notifyListeners();
      }
      queuedWrite.complete();
      if (identical(_unreadWrites[id], queuedWrite.future)) {
        _unreadWrites.remove(id);
      }
    }());
  }

  StreamSubscription<dynamic>? _changes;
  Timer? _changedDebounce;
  StreamSubscription<dynamic>? _projectsChanges;
  Timer? _projectsChangedDebounce;
  final BroadcastIdDeduper _projectsBroadcasts = BroadcastIdDeduper();
  ProjectsTreeOverview? _projectsOverview;
  ProjectsTreeOverview? get projectsOverview => _projectsOverview;
  bool _projectsOverviewLoading = false;
  bool get projectsOverviewLoading => _projectsOverviewLoading;
  bool _projectsOverviewStale = false;
  bool _projectTreeUnsupported = false;
  int _projectsOverviewGeneration = 0;

  /// Whether "Group by project" can be offered on this gateway.
  /// Unknown support still shows the option and degrades gracefully if the
  /// gateway proves unsupported when the project tree is requested.
  bool get projectsGroupingSupported =>
      !_projectTreeUnsupported &&
      scope.gateway.projects(scope.prefs).repository.current.support !=
          ProjectsSupport.unsupported;

  /// Loads (or refreshes) the gateway's project tree overview for grouping
  /// chats by project without blocking the sidebar UI.
  Future<void> loadProjectsOverview({bool refresh = false}) async {
    if (_disposed || !projectsGroupingSupported) return;
    final targetGateway = scope.gateway;
    final generation = ++_projectsOverviewGeneration;
    _projectsOverviewLoading = true;
    notifyListeners();
    try {
      final overview = await targetGateway
          .projects(scope.prefs)
          .repository
          .overview(refresh: refresh);
      if (_disposed ||
          generation != _projectsOverviewGeneration ||
          !identical(scope.gateway, targetGateway)) {
        return;
      }
      _projectsOverview = overview;
      _projectsOverviewStale = false;
    } on ProjectsUnsupportedException {
      if (_disposed ||
          generation != _projectsOverviewGeneration ||
          !identical(scope.gateway, targetGateway)) {
        return;
      }
      _projectTreeUnsupported = true;
      _projectsOverview = null;
      _projectsOverviewStale = false;
      if (_group == SessionGroup.project) {
        _group = SessionGroup.standard;
      }
    } catch (_) {
      // Transient transport or superseded failure: keep any previously loaded
      // overview (or fall back to the flat list) without blocking the sidebar.
    } finally {
      if (!_disposed &&
          generation == _projectsOverviewGeneration &&
          identical(scope.gateway, targetGateway)) {
        _projectsOverviewLoading = false;
        notifyListeners();
      }
    }
  }

  /// When true (app backgrounded), socket-driven refreshes are suppressed.
  bool paused = false;

  /// Whether the sidebar drawer is open: use a shorter debounce when visible.
  bool drawerOpen = false;

  /// Another client (or a background turn) moved the gateway's chats on:
  /// read the list again so new progress shows as unread. Throttled to avoid
  /// 1 Hz HTTP churn while multiple chats stream.
  void _listen() {
    _changes?.cancel();
    _changes = scope.gateway.events.listen((event) {
      if (event.type == 'projects.changed') {
        if (!_projectsBroadcasts.accept(event.data['broadcast_id'])) return;
        if (!matchesProjectsChanged(
          event.data,
          profile: scope.gateway.profile,
        )) {
          return;
        }
        if (_group == SessionGroup.project && !paused) {
          _projectsChangedDebounce?.cancel();
          _projectsChangedDebounce = Timer(
            const Duration(milliseconds: 300),
            () => unawaited(loadProjectsOverview(refresh: true)),
          );
        } else {
          _projectsOverviewStale = true;
        }
        return;
      }
      if (event.type != 'sessions.changed' &&
          event.type != 'session.title' &&
          event.type != 'session.reclaimed') {
        return;
      }
      if (paused) return;
      _changedDebounce?.cancel();
      final delay = drawerOpen
          ? const Duration(seconds: 2)
          : const Duration(seconds: 5);
      _changedDebounce = Timer(delay, refresh);
    });
    _projectsChanges?.cancel();
    _projectsChanges = scope.gateway
        .projects(scope.prefs)
        .repository
        .changes
        .listen((view) {
          if (_disposed) return;
          if (view.support == ProjectsSupport.unsupported) {
            _projectsOverview = null;
            _projectsOverviewLoading = false;
            _projectsOverviewStale = false;
            if (_group == SessionGroup.project) {
              _group = SessionGroup.standard;
            }
          }
          notifyListeners();
        });
  }

  /// Whether [s] has progress the user hasn't seen (Kyllene's unread mark).
  bool isUnread(Session s) => s.id != currentId && seen.chats.isUnread(s);

  /// The highlight [s] gets in the list.
  NgChatAttention attentionOf(Session s, {Set<String>? needsYou}) {
    if ((needsYou ?? scope.gateway.needsYou).contains(s.id)) {
      return NgChatAttention.waiting;
    }
    if (!NextGenPreferences.highlightReplies(scope.prefs) || !isUnread(s)) {
      return NgChatAttention.none;
    }
    return s.isActive ? NgChatAttention.updates : NgChatAttention.finished;
  }

  /// Chats besides the one on screen with something to see, for the badge.
  int get unreadCount => sessions
      .where(
        (s) =>
            includesChat(s) &&
            s.id != currentId &&
            attentionOf(s) != NgChatAttention.none,
      )
      .length;

  /// The most urgent highlight among chats besides the one on screen.
  NgChatAttention get topAttention {
    final needsYou = scope.gateway.needsYou;
    var top = NgChatAttention.none;
    for (final s in sessions) {
      if (!includesChat(s) || s.id == currentId) continue;
      final a = attentionOf(s, needsYou: needsYou);
      if (a.index < top.index) top = a;
    }
    return top;
  }

  /// Records the user saw [id] up to now (or its newest activity), clearing
  /// the gateway's shared unread mark too when it keeps one.
  void markRead(String? id, {bool running = false}) {
    if (id == null || id.isEmpty) return;
    final i = sessions.indexWhere((s) => s.id == id);
    final row = i >= 0 ? sessions[i] : null;
    final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final activity = row == null
        ? 0.0
        : (row.lastActive > 0 ? row.lastActive : row.startedAt);
    seen.markLooked(id, activity > now ? activity : now, running: running);
    if (row != null) {
      sessions[i] = row.withReadState(unread: false, lastReadAt: now);
    }
    _writeSharedUnread(id, unread: false);
    notifyListeners();
  }

  /// Marks [s] unread here and, when the gateway keeps read state, for every
  /// client.
  void markUnread(Session s) {
    seen.markUnread(s.id);
    final i = sessions.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      sessions[i] = sessions[i].withReadState(unread: true, lastReadAt: 0);
    }
    _writeSharedUnread(s.id, unread: true);
    notifyListeners();
  }

  bool loading = false;
  bool hasMore = false;

  /// One server page. Browse reads several when cron or internal runs fill
  /// an older server's first pages with rows the chat list hides.
  static const int _pageSize = 60;

  /// Stop filling once the chat list has this many rows to show.
  static const int _targetChats = 20;

  /// Hard bound on one refresh so a cron-heavy store cannot turn it into an
  /// unbounded scan; Load more continues past it.
  static const int _maxRefreshPages = 10;

  /// Raw rows consumed from the current server scope. Shell suppression and
  /// visible-source filtering must never be used as a server offset.
  int _serverOffset = 0;

  String? error;
  String query = '';
  SessionSort sort = SessionSort.recent;
  SessionGroup _group = SessionGroup.standard;
  SessionGroup get group => _group;
  set group(SessionGroup value) {
    if (_group == value) return;
    _group = value;
    notifyListeners();
    if (value == SessionGroup.project) {
      unawaited(loadProjectsOverview(refresh: _projectsOverviewStale));
    }
  }

  bool details = false;
  Timer? _debounce;
  int _generation = 0;
  Future<void>? _refreshing;
  bool _refreshPending = false;

  /// Coalesces bursts from lifecycle, drawer and socket events into one active
  /// request and at most one trailing request with the latest query.
  Future<void> refresh() {
    _refreshPending = true;
    return _refreshing ??= _drainRefreshes();
  }

  Future<void> _drainRefreshes() async {
    try {
      while (_refreshPending) {
        _refreshPending = false;
        await _refreshOnce();
      }
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _refreshOnce() async {
    final generation = ++_generation;
    _removedDuringRead = {};
    final api = scope.gateway.api;
    final access = searchAccess;
    bool maySearch() =>
        generation == _generation &&
        identical(access, searchAccess) &&
        access.isActive &&
        access.value;
    final browsingCrons = _browsingCrons;
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (query.isNotEmpty) {
        if (!searchAccess.value) {
          _projectSearch(const []);
          hasMore = false;
          return;
        }
        // Search is one server-side read; it does not page.
        final page = await api.getSessionsPage(
          limit: _pageSize,
          title: query,
          maySendSearch: maySearch,
        );
        if (!maySearch()) return;
        _projectSearch([
          for (final row in page.sessions)
            if (!_removed(row))
              SessionSearchHit(
                session: row,
                snippet: page.searchExcerpts[row.id] ?? '',
              ),
        ]);
        _serverOffset = 0;
        hasMore = false;
      } else {
        if (_group == SessionGroup.project && projectsGroupingSupported) {
          unawaited(loadProjectsOverview(refresh: true));
        }
        // A profile-local read preserves the gateway's Show subagents choice
        // even on servers that ignore exclude_sources. Never write config.
        if (!browsingCrons) {
          final showSubagents = await api.showSubagentSessions();
          if (generation != _generation) return;
          _showSubagents = showSubagents;
        }
        // Older gateways may ignore exclusions. Count only visible rows, but
        // advance through raw windows so machine-heavy pages cannot starve
        // real chats (#297, #362). Crons retains its unfiltered transport.
        final collected = <Session>[];
        final seenIds = <String>{};
        var offset = 0;
        var pages = 0;
        var more = false;
        while (pages < _maxRefreshPages) {
          final page = await api.getSessionsPage(
            limit: _pageSize,
            offset: offset,
            excludeSources: browsingCrons ? null : kChatListingExcludedSources,
          );
          if (generation != _generation) return;
          pages++;
          offset += page.sessions.length;
          for (final s in page.sessions) {
            if (s.isUntitledCronShell || !seenIds.add(s.id)) continue;
            collected.add(s);
          }
          more = page.hasMore;
          if (!more || page.sessions.isEmpty) break;
          final visible = collected
              .where(browsingCrons ? isCronSession : includesChat)
              .length;
          if (visible >= _targetChats) break;
        }
        if (generation != _generation) return;
        _browseRows = sessions = collected.where((s) => !_removed(s)).toList();
        _serverOffset = offset;
        hasMore = more;
      }
      for (final row in sessions) {
        seen.chats.observeServerRead(row);
      }
      // The chat on screen is read through whatever the list now says.
      final current = currentId;
      if (current != null) {
        final row = sessions.where((s) => s.id == current).firstOrNull;
        if (row != null && seen.chats.isUnread(row)) {
          markRead(current);
        }
      }
    } catch (e) {
      if (generation != _generation) return;
      if (query.isNotEmpty) _projectSearch(const []);
      error = query.isEmpty
          ? '$e'.replaceFirst('Exception: ', '')
          : e is SessionSearchException
          ? e.message
          : ngL.ng_release_message_search_unavailable;
    } finally {
      if (generation == _generation) {
        _removedDuringRead = null;
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (loading || !hasMore || query.isNotEmpty) return;
    final generation = _generation;
    _removedDuringRead = {};
    loading = true;
    notifyListeners();
    try {
      final api = scope.gateway.api;
      final browsingCrons = _browsingCrons;
      final collected = [...sessions];
      final known = collected.map((s) => s.id).toSet();
      var addedVisible = 0;
      for (var pages = 0; pages < _maxRefreshPages; pages++) {
        final page = await api.getSessionsPage(
          limit: _pageSize,
          offset: _serverOffset,
          excludeSources: browsingCrons ? null : kChatListingExcludedSources,
        );
        if (generation != _generation) return;
        _serverOffset += page.sessions.length;
        for (final session in page.sessions) {
          if (session.isUntitledCronShell || !known.add(session.id)) continue;
          collected.add(session);
          if (browsingCrons ? isCronSession(session) : includesChat(session)) {
            addedVisible++;
          }
        }
        _browseRows = sessions = collected.where((s) => !_removed(s)).toList();
        for (final row in sessions) {
          seen.chats.observeServerRead(row);
        }
        hasMore = page.sessions.isNotEmpty && page.hasMore;
        if (!hasMore || addedVisible >= _targetChats) break;
      }
    } catch (_) {
      if (generation != _generation) return;
      hasMore = false;
    } finally {
      if (generation == _generation) {
        _removedDuringRead = null;
        loading = false;
        notifyListeners();
      }
    }
  }

  void search(String value) {
    ++_generation; // Invalidate in-flight hits before the debounce fires.
    query = value.trim();
    error = null;
    loading = query.isEmpty || searchAccess.value;
    hasMore = false;
    if (query.isEmpty) {
      sessions = _browseRows;
      excerpts = {};
    } else {
      _projectSearch(const []);
    }
    notifyListeners();
    _debounce?.cancel();
    if (loading) _debounce = Timer(const Duration(milliseconds: 300), refresh);
  }

  void clearSearch() {
    _debounce?.cancel();
    ++_generation;
    query = '';
    sessions = _browseRows;
    excerpts = {};
    unawaited(refresh());
  }

  void replace(Session updated) {
    final browseIndex = _browseRows.indexWhere((s) => s.id == updated.id);
    if (browseIndex >= 0) _browseRows[browseIndex] = updated;
    final i = sessions.indexWhere((s) => s.id == updated.id);
    if (i >= 0) {
      sessions[i] = updated;
      notifyListeners();
    }
  }

  void remove(String id) {
    final removed = _removedDuringRead;
    if (removed != null) {
      removed.add(id);
      for (final row in [...sessions, ..._browseRows]) {
        if (row.id == id && row.lineageRootId != null) {
          removed.add(row.lineageRootId!);
        }
      }
    }
    excerpts.remove(id);
    _browseRows.removeWhere((s) => s.id == id);
    sessions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    sessionSourceFilterChanges.removeListener(_onSourceFilterChanged);
    _unreadWriteGenerations.clear();
    _unreadWrites.clear();
    searchAccess.dispose();
    _generation++;
    _projectsOverviewGeneration++;
    _refreshPending = false;
    _debounce?.cancel();
    _changedDebounce?.cancel();
    _changes?.cancel();
    _projectsChangedDebounce?.cancel();
    _projectsChanges?.cancel();
    super.dispose();
  }
}

String ngSessionTitle(Session s) {
  if (s.title.trim().isNotEmpty) return s.title.trim();
  if (s.preview.trim().isNotEmpty) return s.preview.trim();
  return ngL.ng_new_chat;
}

DateTime? ngSessionTime(Session s) {
  final t = s.lastActive > 0 ? s.lastActive : s.startedAt;
  if (t <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch((t * 1000).round());
}

/// One of a chat row's actions: the value [NgSessionsSidebarState] runs,
/// and how both the long-press sheet and the desktop menu show it.
typedef _NgChatAction = ({
  String value,
  IconData icon,
  String label,
  bool danger,
});

/// Desktop platforms, where a mouse is the main pointer: the open chat's row
/// keeps its ⋯ button in view there.
bool get _desktopPointer => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => false,
};

class NgSessionsSidebar extends StatefulWidget {
  const NgSessionsSidebar({
    super.key,
    required this.model,
    required this.currentSessionId,
    required this.onOpen,
    required this.onNewChat,
    required this.onDestination,
    this.agentsModel,
    this.inboxModel,
    this.onOpenAgent,
    this.onOpenRoom,
    this.onOpenAgentSession,
    this.docked = false,
  });

  final NgSessionsModel model;
  final NgSidebarAgentsModel? agentsModel;
  final NgRoutinesInboxModel? inboxModel;
  final String? currentSessionId;
  final ValueChanged<Session> onOpen;
  final VoidCallback onNewChat;
  final ValueChanged<NgDestination> onDestination;
  final Future<void> Function(BotRosterProfile bot)? onOpenAgent;
  final void Function(RoomSummary room)? onOpenRoom;
  final void Function(BotRosterProfile bot, BotRosterSession session)?
  onOpenAgentSession;

  /// When true the sidebar renders as a persistent docked pane (wide windows)
  /// rather than a modal [Drawer]. The search/filter/scroll state is identical
  /// in both modes so resizing across the breakpoint preserves it.
  final bool docked;

  @override
  State<NgSessionsSidebar> createState() => NgSessionsSidebarState();
}

class NgSessionsSidebarState extends State<NgSessionsSidebar> {
  void focusSearch() => _searchFocus.requestFocus();
  final _search = TextEditingController();
  late SessionSearchAccess _searchOwner;
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  NgSidebarFilter _filter = NgSidebarFilter.all;
  bool _agentsCollapsed = false;
  bool _groupsCollapsed = false;
  String? _foldConnection;

  String get _groupsFoldKey =>
      '${NextGenPreferences.sidebarGroupsCollapsedKeyPrefix}'
      '${widget.model.scope.connection.id}';

  void _loadGroupsFold({bool force = false}) {
    final id = widget.model.scope.connection.id;
    if (!force && _foldConnection == id) return;
    _foldConnection = id;
    _groupsCollapsed =
        widget.model.scope.prefs.getBool(_groupsFoldKey) ?? false;
    widget.agentsModel?.setSectionExpanded(
      !_agentsCollapsed || !_groupsCollapsed || _search.text.trim().isNotEmpty,
    );
  }

  void _toggleGroupsCollapsed() {
    setState(() => _groupsCollapsed = !_groupsCollapsed);
    widget.agentsModel?.setSectionExpanded(
      !_agentsCollapsed || !_groupsCollapsed,
    );
    unawaited(
      widget.model.scope.prefs
          .setBool(_groupsFoldKey, _groupsCollapsed)
          .catchError((Object _) => false),
    );
  }

  /// Agents whose sessions are folded away (kept per connection), and agents
  /// showing every session instead of the first few.
  Set<String> _collapsedAgents = {};
  final Set<String> _showAllAgentSessions = {};
  static const int _initialAgentSessionsCap = 5;

  String get _collapsedAgentsKey =>
      '${NextGenPreferences.sidebarCollapsedAgentsKeyPrefix}'
      '${widget.model.scope.gateway.connection.id}';

  void _loadCollapsedAgents() {
    try {
      _collapsedAgents = {
        ...?widget.model.scope.prefs.getStringList(_collapsedAgentsKey),
      };
    } catch (_) {
      _collapsedAgents = {};
    }
  }

  void _toggleAgentCollapsed(String name) {
    setState(() {
      if (!_collapsedAgents.remove(name)) _collapsedAgents.add(name);
    });
    // The fold still holds for this visit if storage fails.
    unawaited(
      widget.model.scope.prefs
          .setStringList(_collapsedAgentsKey, _collapsedAgents.toList()..sort())
          .catchError((Object _) => false),
    );
  }

  /// Re-reads the fold state that [initState] copies into widget fields.
  /// A settings import rewrites the prefs and broadcasts through
  /// [NextGenLook]; a sidebar that stays mounted must follow the import
  /// without waiting for a drawer reopen.
  void _reloadFoldState() {
    _agentsCollapsed = NextGenPreferences.sidebarAgentsCollapsed(
      widget.model.scope.prefs,
    );
    _loadGroupsFold(force: true);
    _loadCollapsedAgents();
    _syncAgentsVisibility();
  }

  // The import path ends in a look broadcast; follow it like a theme flip.
  void _onLookRestyled() {
    if (mounted) setState(_reloadFoldState);
  }

  bool get _agentsFilterAllows => _filter == NgSidebarFilter.all;

  void _syncAgentsVisibility() {
    final agents = widget.agentsModel;
    if (agents == null) return;
    agents.setSectionExpanded(
      !_agentsCollapsed || !_groupsCollapsed || _search.text.trim().isNotEmpty,
    );
    agents.setFilterAllows(_agentsFilterAllows);
    agents.setSidebarOpen(true);
  }

  void _toggleAgentsCollapsed() {
    setState(() => _agentsCollapsed = !_agentsCollapsed);
    widget.agentsModel?.setSectionExpanded(
      !_agentsCollapsed || !_groupsCollapsed,
    );
    unawaited(
      NextGenPreferences.setSidebarAgentsCollapsed(
        widget.model.scope.prefs,
        _agentsCollapsed,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _searchOwner = widget.model.searchAccess;
    _search.text = widget.model.query;
    // The model and its server cursor outlive the drawer. Reopening it must
    // not show All while still paging the unfiltered Crons authority.
    _filter = widget.model._browsingCrons
        ? NgSidebarFilter.crons
        : NgSidebarFilter.all;
    _reloadFoldState();
    nextGenSidebarAttentionFirst.addListener(_onAttentionFirstChanged);
    NextGenLook.instance.addListener(_onLookRestyled);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) widget.model.loadMore();
    });
  }

  // Rebuild on both transitions so an open sidebar follows the switch.
  void _onAttentionFirstChanged() {
    if (mounted) setState(() {});
  }

  void _syncSearchOwner() {
    final owner = widget.model.searchAccess;
    if (identical(owner, _searchOwner)) return;
    _searchOwner = owner;
    // The retained field must not keep a departed profile's query while the
    // model has already cleared it. Re-entering the same text must be a real
    // edit for the newly scoped browser, not an ignored identical value.
    _search.text = widget.model.query;
  }

  @override
  void didUpdateWidget(covariant NgSessionsSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSearchOwner();
    if (!identical(oldWidget.agentsModel, widget.agentsModel)) {
      oldWidget.agentsModel?.setSidebarOpen(false);
      _showAllAgentSessions.clear();
      _loadCollapsedAgents();
      _syncAgentsVisibility();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSearchOwner();
  }

  @override
  void dispose() {
    nextGenSidebarAttentionFirst.removeListener(_onAttentionFirstChanged);
    NextGenLook.instance.removeListener(_onLookRestyled);
    widget.agentsModel?.setSidebarOpen(false);
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The actions offered for [s], in order. The long-press sheet and the
  /// mouse/keyboard menu both show exactly these.
  List<_NgChatAction> _actionItems(Session s) {
    final unread = widget.model.isUnread(s);
    return [
      if (s.pinKnown)
        (
          value: 'pin',
          icon: s.pinned ? Icons.push_pin_outlined : Icons.push_pin,
          label: s.pinned ? ngL.ng_unpin : ngL.ng_pin,
          danger: false,
        ),
      if (s.id != widget.currentSessionId)
        (
          value: 'read',
          icon: unread
              ? Icons.mark_chat_read_outlined
              : Icons.mark_chat_unread_outlined,
          label: unread ? ngL.ng_mark_as_read : ngL.ng_mark_as_unread,
          danger: false,
        ),
      if (canCopySessionId(s))
        (
          value: 'copyId',
          icon: Icons.copy_outlined,
          label: ngL.copy_session_id,
          danger: false,
        ),
      (
        value: 'moveToProject',
        icon: Icons.folder_outlined,
        label: context.l10n.move_to_project,
        danger: false,
      ),
      (
        value: 'rename',
        icon: Icons.edit_outlined,
        label: ngL.ng_rename,
        danger: false,
      ),
      (
        value: 'archive',
        icon: Icons.archive_outlined,
        label: ngL.ng_archive,
        danger: false,
      ),
      (
        value: 'delete',
        icon: Icons.delete_outline,
        label: ngL.ng_delete,
        danger: true,
      ),
    ];
  }

  /// Opens [s]'s actions: a menu at the global point [at] for a mouse or
  /// keyboard, otherwise (long-press) the bottom sheet.
  Future<void> _actions(Session s, {Offset? at}) async {
    final api = NgScope.of(context).gateway.api;
    final choice = at == null
        ? await _actionSheet(s)
        : await _actionMenu(s, at);
    if (!mounted ||
        choice == null ||
        !identical(widget.model.scope.gateway.api, api)) {
      return;
    }
    final current = widget.model.sessions
        .where((row) => row.id == s.id)
        .firstOrNull;
    if (current == null ||
        !_actionItems(current).any((a) => a.value == choice)) {
      return;
    }
    await _runAction(current, choice, api);
  }

  Future<String?> _actionSheet(Session s) {
    final c = NgColors.of(context);
    return showNgSheet<String>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                  ngSessionTitle(s),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.heading.copyWith(color: c.text),
                ),
              ),
              for (final a in _actionItems(s))
                ListTile(
                  leading: Icon(a.icon, color: a.danger ? c.danger : null),
                  title: Text(
                    a.label,
                    style: a.danger ? TextStyle(color: c.danger) : null,
                  ),
                  onTap: () => Navigator.pop(context, a.value),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The desktop presentation: a compact menu anchored at [at].
  Future<String?> _actionMenu(Session s, Offset at) {
    final c = NgColors.of(context);
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    return showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(at) & Size.zero,
        Offset.zero & overlay.size,
      ),
      color: c.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NgRadii.md),
        side: BorderSide(color: c.stroke),
      ),
      items: [
        for (final a in _actionItems(s))
          PopupMenuItem<String>(
            value: a.value,
            height: 40,
            child: Row(
              children: [
                Icon(a.icon, size: 18, color: a.danger ? c.danger : c.text3),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    a.label,
                    style: NgType.bodySmall.copyWith(
                      color: a.danger ? c.danger : c.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _runAction(
    Session s,
    String choice,
    DashboardApiClient api,
  ) async {
    bool currentOwner() =>
        mounted && identical(widget.model.scope.gateway.api, api);
    try {
      switch (choice) {
        case 'copyId':
          await copySessionId(context, s);
        case 'read':
          if (widget.model.isUnread(s)) {
            widget.model.markRead(s.id);
          } else {
            widget.model.markUnread(s);
          }
        case 'pin':
          final pinned = await api.setSessionPinned(
            sessionId: s.id,
            pinned: !s.pinned,
          );
          if (!currentOwner()) return;
          widget.model.replace(s.withPinned(pinned));
          await widget.model.refresh();
        case 'moveToProject':
          final scope = widget.model.scope;
          final repo = scope.gateway.projects(scope.prefs).repository;
          if (repo.current.projects.isEmpty) {
            await repo.refresh();
          }
          if (!currentOwner()) return;
          final activeProjects = repo.current.projects
              .where((p) => !p.archived)
              .toList();
          if (activeProjects.isEmpty) {
            if (mounted) ngToast(context, context.l10n.no_projects_yet);
            return;
          }
          if (!mounted || !currentOwner()) return;
          final picked = await showModalBottomSheet<HermesProject>(
            context: context,
            isScrollControlled: true,
            builder: (_) => ProjectPickerSheet(projects: activeProjects),
          );
          if (picked == null || !currentOwner()) return;
          final reason = await repo.moveSessionToProject(
            s.id,
            picked.id,
            storedSessionKey: scope.gateway.storedIdFor(s.id),
          );
          if (!mounted || !currentOwner()) return;
          if (reason == null && widget.model.group == SessionGroup.project) {
            unawaited(widget.model.loadProjectsOverview(refresh: true));
          }
          ngToast(context, reason ?? picked.name);
        case 'rename':
          final title = await ngPromptText(
            context,
            title: ngL.ng_rename_chat,
            initial: ngSessionTitle(s),
          );
          if (title == null || title.trim().isEmpty || !currentOwner()) return;
          final saved = await api.renameSession(sessionId: s.id, title: title);
          if (!currentOwner()) return;
          widget.model.replace(s.withTitle(saved));
          await widget.model.refresh();
        case 'archive':
          await api.setSessionArchived(
            sessionId: s.id,
            archived: true,
            clearPin: true,
          );
          if (!currentOwner()) return;
          widget.model.remove(s.id);
          if (mounted) ngToast(context, ngL.ng_archived);
        case 'delete':
          final ok = await ngConfirm(
            context,
            title: ngL.ng_delete_this_chat,
            body: ngL.ng_it_is_removed_from_the_gateway,
          );
          if (!ok || !currentOwner()) return;
          final ownerGateway = widget.model.scope.gateway;
          await api.deleteSession(s.id);
          await ComposerDraftStore.remove(
            connectionId: ownerGateway.connection.id,
            profile: ownerGateway.profile,
            sessionId: s.id,
          );
          if (!currentOwner()) return;
          widget.model.remove(s.id);
      }
    } catch (e) {
      if (mounted) ngToast(context, '$e'.replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final scope = NgScope.of(context);
    final content = SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.model,
          scope.gateway,
          nextGenSidebarAgentsEnabled,
          nextGenSidebarGroupsFirst,
          if (widget.agentsModel != null) widget.agentsModel!,
        ]),
        builder: (context, _) {
          final needsYou = scope.gateway.needsYou;
          final all = widget.model.sessions;
          final chats = all.where(widget.model.includesChat).toList();
          final filtered = widget.model.sort.apply(switch (_filter) {
            NgSidebarFilter.all => chats,
            NgSidebarFilter.running => chats.where((s) => s.isActive).toList(),
            NgSidebarFilter.needsYou =>
              chats
                  .where(
                    (s) => needsYou.contains(s.id) || widget.model.isUnread(s),
                  )
                  .toList(),
            NgSidebarFilter.crons =>
              all
                  .where(
                    (s) =>
                        isCronSession(s) &&
                        !widget.model.isSourceExcluded(s.source),
                  )
                  .toList(),
          });
          final pinned = _filter == NgSidebarFilter.all
              ? filtered.where((s) => s.pinned).toList()
              : <Session>[];
          var rest = filtered.where((s) => !pinned.contains(s)).toList();
          // The classic Home ranked attention work above idle recency; that
          // intent survives the shell replacement for the default recent
          // order. An explicit sort stays literal — the user asked for it.
          // Only with "Show chats that need you first" on (default off).
          if (nextGenSidebarAttentionFirst.value &&
              widget.model.sort == SessionSort.recent) {
            final waiting = rest.where((s) => needsYou.contains(s.id)).toList();
            if (waiting.isNotEmpty) {
              rest = [
                ...waiting,
                ...rest.where((s) => !needsYou.contains(s.id)),
              ];
            }
          }
          final agentsModel = widget.agentsModel;
          final showAgentsSection =
              agentsModel != null &&
              _agentsFilterAllows &&
              agentsModel.isSectionVisible;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: TextField(
                  key: const Key('ng-session-search'),
                  controller: _search,
                  focusNode: _searchFocus,
                  onChanged: (value) {
                    widget.model.search(value);
                    _syncAgentsVisibility();
                    setState(() {});
                  },
                  style: NgType.body.copyWith(color: c.text),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: c.input,
                    prefixIcon: SessionSearchModeMenu(
                      widget.model.searchAccess,
                    ),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            key: const Key('ng-clear-search'),
                            tooltip: ngL.clear_search,
                            icon: const Icon(Icons.clear, size: 18),
                            color: c.text3,
                            constraints: const BoxConstraints.tightFor(
                              width: 40,
                              height: 40,
                            ),
                            onPressed: () {
                              _search.clear();
                              widget.model.clearSearch();
                              widget.agentsModel?.setFilterAllows(
                                _agentsFilterAllows,
                              );
                              _searchFocus.requestFocus();
                              setState(() {});
                            },
                          ),
                    hintText: ngL.ng_search_chats,
                    hintStyle: NgType.body.copyWith(color: c.textMuted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(NgRadii.full),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    final futures = <Future<void>>[widget.model.refresh()];
                    if (showAgentsSection &&
                        (!_agentsCollapsed || !_groupsCollapsed)) {
                      futures.add(agentsModel.refresh());
                    }
                    await Future.wait(futures);
                  },
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                    children: [
                      _tiles(c),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _filters(
                              c,
                              chats
                                  .where(
                                    (s) =>
                                        needsYou.contains(s.id) ||
                                        widget.model.isUnread(s),
                                  )
                                  .length,
                            ),
                          ),
                          SessionOrganisationMenu(
                            sort: widget.model.sort,
                            group: widget.model.group,
                            rows: filtered,
                            details: widget.model.details,
                            projects: widget.model.projectsGroupingSupported,
                            onSort: (s) =>
                                setState(() => widget.model.sort = s),
                            onGroup: (g) =>
                                setState(() => widget.model.group = g),
                            onDetails: () => setState(
                              () =>
                                  widget.model.details = !widget.model.details,
                            ),
                          ),
                        ],
                      ),
                      if (showAgentsSection) ..._agentsSection(c, agentsModel),
                      if (pinned.isNotEmpty) ...[
                        NgSectionLabel(ngL.ng_pinned),
                        for (final s in pinned) _tile(c, s, needsYou),
                      ],
                      if (pinned.isNotEmpty &&
                          rest.isNotEmpty &&
                          !(widget.model.group == SessionGroup.project &&
                              widget.model.projectsOverview != null))
                        NgSectionLabel(ngL.ng_recent),
                      if (widget.model.error != null &&
                          (widget.model.query.isNotEmpty || all.isEmpty))
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            widget.model.error!,
                            style: NgType.bodySmall.copyWith(color: c.danger),
                          ),
                        )
                      else if (!widget.model.loading && filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            switch (_filter) {
                              _ when widget.model.query.isNotEmpty =>
                                ngL.ng_no_chats_match,
                              NgSidebarFilter.all => ngL.ng_no_chats_yet,
                              NgSidebarFilter.running =>
                                ngL.ng_nothing_is_running,
                              NgSidebarFilter.needsYou =>
                                ngL.ng_nothing_is_waiting_on_you,
                              NgSidebarFilter.crons =>
                                ngL.cron_conversations_empty,
                            },
                            textAlign: TextAlign.center,
                            style: NgType.bodySmall.copyWith(color: c.text3),
                          ),
                        ),
                      if (widget.model.group == SessionGroup.status)
                        for (final g in labelledGroups(
                          rest,
                          (s) => needsYou.contains(s.id)
                              ? ngL.ng_needs_you_2
                              : s.isActive
                              ? ngL.ng_running
                              : ngL.status_idle,
                        ).entries) ...[
                          NgSectionLabel(g.key),
                          for (final s in g.value) _tile(c, s, needsYou),
                        ]
                      else if (widget.model.group == SessionGroup.project &&
                          widget.model.projectsOverview != null)
                        for (final g in labelledGroups(
                          rest,
                          (s) =>
                              widget.model.projectsOverview!.ownerLabelOf(
                                s.id,
                              ) ??
                              ngL.ng_no_project,
                        ).entries) ...[
                          NgSectionLabel(g.key),
                          for (final s in g.value) _tile(c, s, needsYou),
                        ]
                      else
                        for (final s in rest) _tile(c, s, needsYou),
                      // A short list has no scroll extent, so scroll-only
                      // paging cannot grow it; offer an explicit read on.
                      if (widget.model.hasMore &&
                          !widget.model.loading &&
                          widget.model.query.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Center(
                            child: TextButton.icon(
                              key: const Key('ng-sessions-load-more'),
                              onPressed: widget.model.loadMore,
                              icon: const Icon(Icons.expand_more, size: 18),
                              label: Text(ngL.load_more),
                            ),
                          ),
                        ),
                      if (widget.model.loading)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _footer(c, scope),
            ],
          );
        },
      ),
    );
    if (widget.docked) {
      return Material(
        color: c.sidebar,
        child: SizedBox(width: 330, child: content),
      );
    }
    return Drawer(
      backgroundColor: c.sidebar,
      width: 330,
      shape: const RoundedRectangleBorder(),
      child: content,
    );
  }

  Widget _tiles(NgColors c) {
    Widget tile(
      IconData icon,
      String label,
      NgDestination d, {
      Key? key,
      VoidCallback? onLongPress,
    }) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(NgRadii.md),
          child: Semantics(
            onLongPressHint: onLongPress == null
                ? null
                : ngL.ng_sidebar_shortcuts_change,
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(NgRadii.md),
              onTap: () => widget.onDestination(d),
              onLongPress: onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Icon(icon, size: 20, color: c.text2),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.caption.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Widget shortcut(List<NgSidebarShortcut> shortcuts, int slot) {
      final info = sidebarShortcutInfo(
        effectiveSidebarShortcut(
          shortcuts[slot],
          parkedAutomotive: isParkedAutomotive,
        ),
      );
      return tile(
        info.icon,
        info.label,
        info.destination,
        key: ValueKey('ng-sidebar-shortcut-$slot'),
        onLongPress: () => showSidebarShortcutPicker(
          context,
          prefs: widget.model.scope.prefs,
          slot: slot,
          parkedAutomotive: isParkedAutomotive,
        ),
      );
    }

    return Column(
      children: [
        // Four tiles the user chooses (long-press, or Settings > Chat);
        // More and Settings always stay.
        ValueListenableBuilder<List<NgSidebarShortcut>>(
          valueListenable: nextGenSidebarShortcuts,
          builder: (context, shortcuts, _) => Column(
            children: [
              Row(
                children: [
                  shortcut(shortcuts, 0),
                  shortcut(shortcuts, 1),
                  shortcut(shortcuts, 2),
                ],
              ),
              Row(
                children: [
                  shortcut(shortcuts, 3),
                  tile(Icons.apps, ngL.ng_more, NgDestination.more),
                  tile(
                    Icons.settings_outlined,
                    ngL.ng_settings,
                    NgDestination.settings,
                  ),
                ],
              ),
            ],
          ),
        ),
        if (widget.inboxModel != null)
          ListenableBuilder(
            listenable: widget.inboxModel!,
            builder: (context, _) {
              final inbox = widget.inboxModel!;
              if (!inbox.available) return const SizedBox.shrink();
              final unread = inbox.unreadCount;
              return Padding(
                padding: const EdgeInsets.all(3),
                child: Material(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(NgRadii.md),
                  child: InkWell(
                    key: const ValueKey('ng-sidebar-inbox-tile'),
                    borderRadius: BorderRadius.circular(NgRadii.md),
                    onTap: () => widget.onDestination(NgDestination.inbox),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.inbox_outlined,
                            size: 20,
                            color: unread > 0 ? c.accentText : c.text2,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              ngL.ng_h1se_inbox_title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.label.copyWith(
                                color: unread > 0 ? c.text : c.text2,
                              ),
                            ),
                          ),
                          if (unread > 0)
                            NgPill(
                              '$unread',
                              key: const ValueKey('ng-sidebar-inbox-unread'),
                              tone: NgTone.accent,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _filters(NgColors c, int waiting) {
    Widget chip(NgSidebarFilter f, String label) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == f,
        showCheckmark: false,
        labelStyle: NgType.label.copyWith(
          color: _filter == f ? c.text : c.text3,
        ),
        selectedColor: c.thumb,
        backgroundColor: Colors.transparent,
        side: BorderSide(color: _filter == f ? c.strokeStrong : c.stroke),
        shape: const StadiumBorder(),
        onSelected: (_) {
          setState(() => _filter = f);
          widget.model.browseCrons(f == NgSidebarFilter.crons);
          widget.agentsModel?.setFilterAllows(_agentsFilterAllows);
        },
      ),
    );
    // Scrolls sideways when translated labels don't fit the drawer.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          chip(NgSidebarFilter.all, ngL.ng_all),
          chip(NgSidebarFilter.running, ngL.ng_running),
          chip(
            NgSidebarFilter.needsYou,
            waiting > 0 ? ngL.ng_needs_you(waiting) : ngL.ng_needs_you_2,
          ),
          chip(NgSidebarFilter.crons, ngL.crons),
        ],
      ),
    );
  }

  List<Widget> _agentsSection(NgColors c, NgSidebarAgentsModel agents) {
    _loadGroupsFold();
    final taskBindingEpoch = agents.bindingEpoch;
    final query = _search.text.trim().toLowerCase();
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    agents.setGroupsVisible(!_groupsCollapsed || query.isNotEmpty);
    final roster = agents.agents
        .where(
          (bot) =>
              query.isEmpty ||
              bot.title.toLowerCase().contains(query) ||
              bot.name.toLowerCase().contains(query),
        )
        .toList();
    final rooms = agents.rooms
        .where(
          (room) =>
              query.isEmpty ||
              room.name.toLowerCase().contains(query) ||
              room.roomId.toLowerCase().contains(query),
        )
        .toList();
    // Each agent's sessions sit under that agent, newest first as loaded.
    final sessionsOf = <String, List<NgSidebarAgentSession>>{};
    for (final entry in agents.agentSessions) {
      (sessionsOf[entry.bot.name] ??= []).add(entry);
    }
    final hasAnyRows = roster.isNotEmpty;

    final groupRows = <Widget>[
      Row(
        key: const ValueKey('ng-sidebar-groups-header'),
        children: [
          IconButton(
            key: const ValueKey('ng-sidebar-groups-toggle'),
            tooltip: _groupsCollapsed
                ? ngL.ng_group_workspace_expand_groups
                : ngL.ng_group_workspace_collapse_groups,
            onPressed: _toggleGroupsCollapsed,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: EdgeInsets.zero,
            iconSize: 18,
            color: c.text3,
            icon: Icon(
              _groupsCollapsed
                  ? (isRtl ? Icons.chevron_left : Icons.chevron_right)
                  : Icons.expand_more,
            ),
          ),
          Expanded(
            child: Text(
              ngL.ng_sidebar_agents_group_chats,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NgType.eyebrow.copyWith(color: c.text3),
            ),
          ),
          IconButton(
            tooltip: ngL.ng_sidebar_agents_open_menu,
            onPressed: () => widget.onDestination(NgDestination.agents),
            icon: Icon(Icons.add_circle_outline, color: c.text3, size: 18),
          ),
        ],
      ),
      if (!_groupsCollapsed || query.isNotEmpty) ...[
        if (agents.loading && !agents.hasLoaded)
          const LinearProgressIndicator(),
        if (agents.error != null)
          TextButton(onPressed: agents.refresh, child: Text(ngL.ng_retry)),
        if (agents.hasLoaded &&
            !agents.loading &&
            agents.error == null &&
            rooms.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 8),
            child: Text(
              agents.roomsSupported
                  ? ngL.ng_group_workspace_no_rooms
                  : ngL.ng_group_workspace_rooms_unsupported,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ),
        for (final room in rooms) _roomRow(c, agents, room),
      ],
    ];
    final agentRows = <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          key: const ValueKey('ng-sidebar-agents-header'),
          children: [
            IconButton(
              key: const ValueKey('ng-sidebar-agents-toggle'),
              tooltip: _agentsCollapsed
                  ? ngL.ng_sidebar_agents_expand
                  : ngL.ng_sidebar_agents_collapse,
              onPressed: _toggleAgentsCollapsed,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: EdgeInsets.zero,
              iconSize: 18,
              color: c.text3,
              icon: Icon(
                _agentsCollapsed
                    ? (isRtl ? Icons.chevron_left : Icons.chevron_right)
                    : Icons.expand_more,
              ),
            ),
            Expanded(
              child: Tooltip(
                message: ngL.ng_sidebar_agents_open_menu,
                child: Semantics(
                  button: true,
                  label: ngL.ng_sidebar_agents_open_menu,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                    child: InkWell(
                      key: const ValueKey('ng-sidebar-agents-header-link'),
                      borderRadius: BorderRadius.circular(NgRadii.sm),
                      onTap: () => widget.onDestination(NgDestination.agents),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            4,
                            8,
                            8,
                            8,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              ngL.ng_agents,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.eyebrow.copyWith(color: c.text3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            GroupTaskActions(
              connectionId: agents.scope.connection.id,
              resolveTarget: agents.resolveTarget,
              isCurrent: (target) =>
                  mounted &&
                  identical(widget.agentsModel, agents) &&
                  taskBindingEpoch == agents.bindingEpoch &&
                  agents.ownsTarget(target),
            ),
          ],
        ),
      ),
      if (!_agentsCollapsed) ...[
        if (agents.loading && !agents.hasLoaded)
          Padding(
            key: const ValueKey('ng-sidebar-agents-loading'),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 8),
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: c.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ngL.ng_sidebar_agents_loading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ),
              ],
            ),
          ),
        if (agents.error != null)
          Padding(
            key: const ValueKey('ng-sidebar-agents-error'),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  agents.error!,
                  style: NgType.caption.copyWith(color: c.danger),
                ),
                TextButton(
                  key: const ValueKey('ng-sidebar-agents-retry'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    // 40 dp visual, 48 dp hit area (#541).
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: agents.refresh,
                  child: Text(ngL.ng_retry),
                ),
              ],
            ),
          ),
        if (agents.hasLoaded &&
            !agents.loading &&
            agents.error == null &&
            !hasAnyRows)
          Padding(
            key: const ValueKey('ng-sidebar-agents-empty'),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 8),
            child: Text(
              ngL.ng_sidebar_agents_empty,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ),
        for (final bot in roster) ...[
          _agentRow(
            c,
            agents,
            bot,
            sessionCount: sessionsOf[bot.name]?.length ?? 0,
          ),
          if (sessionsOf[bot.name] case final own?
              when !_collapsedAgents.contains(bot.name)) ...[
            for (final entry
                in _showAllAgentSessions.contains(bot.name)
                    ? own
                    : own.take(_initialAgentSessionsCap))
              _agentSessionRow(c, agents, entry),
            if (own.length > _initialAgentSessionsCap)
              _agentsShowAllRow(c, bot.name, own.length),
          ],
        ],
      ],
    ];
    final groups = Column(
      key: const ValueKey('ng-sidebar-groups-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: groupRows,
    );
    final agentSection = Column(
      key: const ValueKey('ng-sidebar-agent-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: agentRows,
    );
    return [
      if (nextGenSidebarGroupsFirst.value && groupRows.isNotEmpty) groups,
      if (roster.isNotEmpty ||
          (query.isEmpty &&
              (rooms.isEmpty || agents.loading || agents.error != null)))
        agentSection,
      if (!nextGenSidebarGroupsFirst.value && groupRows.isNotEmpty) groups,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Divider(height: 1, thickness: 1, color: c.stroke),
      ),
    ];
  }

  Widget _agentRow(
    NgColors c,
    NgSidebarAgentsModel agents,
    BotRosterProfile bot, {
    int sessionCount = 0,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(NgRadii.sm),
      child: InkWell(
        key: ValueKey('ng-sidebar-agent-${bot.name}'),
        borderRadius: BorderRadius.circular(NgRadii.sm),
        onTap: widget.onOpenAgent == null
            ? null
            : () => unawaited(widget.onOpenAgent!(bot)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 8, 6),
            child: Row(
              children: [
                buildBotFace(
                  bot,
                  26,
                  picture: agents.avatarOf(bot),
                  localPantheon: agents.localPantheon,
                  activityBoard: agents.activityBoard,
                  activityOverride: agents.activityOf(bot),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ListenableBuilder(
                    listenable: agents.activityBoard,
                    builder: (context, _) {
                      final activity = agents.activityOf(bot);
                      final (statusText, statusColor) = switch (activity) {
                        AgentActivity.idle => (
                          agents.activityKnown
                              ? null
                              : ngL.ng_bots_room_unknown,
                          c.text3,
                        ),
                        AgentActivity.working => (
                          ngL.ng_agent_status_working,
                          c.success,
                        ),
                        AgentActivity.waiting => (
                          ngL.ng_agent_status_waiting,
                          c.warning,
                        ),
                        AgentActivity.error => (
                          ngL.ng_agent_status_error,
                          c.danger,
                        ),
                      };
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            bot.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.label.copyWith(
                              color: c.text2,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (statusText != null)
                            Text(
                              statusText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.caption.copyWith(
                                color: statusColor,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                if (sessionCount > 0)
                  IconButton(
                    key: ValueKey('ng-sidebar-agent-fold-${bot.name}'),
                    tooltip: _collapsedAgents.contains(bot.name)
                        ? ngL.ng_sidebar_agent_sessions_show(bot.title)
                        : ngL.ng_sidebar_agent_sessions_hide(bot.title),
                    onPressed: () => _toggleAgentCollapsed(bot.name),
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    color: c.text3,
                    icon: Icon(
                      _collapsedAgents.contains(bot.name)
                          ? Icons.expand_more
                          : Icons.expand_less,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _roomRow(NgColors c, NgSidebarAgentsModel agents, RoomSummary room) {
    const faceBox = 26.0;
    final phase = agents.roomPhase(room.roomId);
    final (Color? tone, String? status) = switch (phase) {
      SidebarRoomPhase.working => (c.accent, ngL.ng_agent_status_working),
      SidebarRoomPhase.waiting => (c.warning, ngL.ng_agent_status_waiting),
      SidebarRoomPhase.finished => (c.success, ngL.ng_loop_finished),
      SidebarRoomPhase.error => (c.danger, ngL.ng_agent_status_error),
      SidebarRoomPhase.paused => (c.warning, ngL.ng_paused),
      SidebarRoomPhase.unknown => (null, ngL.ng_bots_room_unknown),
      SidebarRoomPhase.idle => (null, null),
    };
    final updated = room.updatedAt;
    final when = updated != null && updated > 0
        ? ngAgo(DateTime.fromMillisecondsSinceEpoch((updated * 1000).round()))
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: tone?.withValues(alpha: .12) ?? Colors.transparent,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        child: InkWell(
          key: ValueKey('ng-sidebar-room-${room.roomId}'),
          borderRadius: BorderRadius.circular(NgRadii.sm),
          onTap: widget.onOpenRoom == null
              ? null
              : () => widget.onOpenRoom!(room),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 8, 6),
              child: Row(
                children: [
                  Semantics(
                    value: status,
                    child: AgentActivityHalo(
                      activity: sidebarRoomActivity(phase),
                      activityColor: tone,
                      size: faceBox,
                      child: RoomMedallion(
                        key: ValueKey(
                          'ng-sidebar-room-medallion-${room.roomId}',
                        ),
                        members: room.members,
                        roster: agents.agents,
                        avatarOf: agents.avatarOf,
                        localPantheon: agents.localPantheon,
                        customImage: agents.roomImageOf(room.roomId),
                        size: faceBox,
                        semanticLabel: room.name,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          room.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.label.copyWith(
                            color: c.text2,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (status != null)
                          Text(
                            status,
                            key: ValueKey(
                              'ng-sidebar-room-status-${room.roomId}',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.caption.copyWith(
                              color: tone ?? c.text3,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (when.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      when,
                      style: NgType.caption.copyWith(color: c.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _agentSessionRow(
    NgColors c,
    NgSidebarAgentsModel agents,
    NgSidebarAgentSession entry,
  ) {
    final when = entry.session.lastActive > 0
        ? ngAgo(
            DateTime.fromMillisecondsSinceEpoch(
              (entry.session.lastActive * 1000).round(),
            ),
          )
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        child: InkWell(
          key: ValueKey(
            'ng-sidebar-agent-session-${entry.bot.name}-${entry.session.id}',
          ),
          borderRadius: BorderRadius.circular(NgRadii.sm),
          onTap: widget.onOpenAgentSession == null
              ? null
              : () => widget.onOpenAgentSession!(entry.bot, entry.session),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              // In line with the agent's name above it.
              padding: const EdgeInsetsDirectional.fromSTEB(46, 6, 8, 6),
              child: Row(
                children: [
                  buildBotFace(
                    entry.bot,
                    18,
                    picture: agents.avatarOf(entry.bot),
                    localPantheon: agents.localPantheon,
                    activityBoard: agents.activityBoard,
                    activityOverride: agents.sessionActivity(entry.session.id),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.session.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  ),
                  if (when.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      when,
                      style: NgType.caption.copyWith(color: c.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _agentsShowAllRow(NgColors c, String agent, int total) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(NgRadii.sm),
      child: InkWell(
        key: ValueKey('ng-sidebar-agents-show-all-$agent'),
        borderRadius: BorderRadius.circular(NgRadii.sm),
        onTap: () => setState(() {
          if (!_showAllAgentSessions.remove(agent)) {
            _showAllAgentSessions.add(agent);
          }
        }),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(46, 6, 8, 6),
            child: Row(
              children: [
                Icon(
                  _showAllAgentSessions.contains(agent)
                      ? Icons.expand_less
                      : Icons.expand_more,
                  size: 16,
                  color: c.accentText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _showAllAgentSessions.contains(agent)
                        ? ngL.ng_sidebar_agents_show_less
                        : ngL.ng_sidebar_agents_show_all(total),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(
                      color: c.accentText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// Why a waiting row waits, mirroring the notification kinds: an approval
  /// (or phone-action approval) outranks every other prompt; anything else
  /// — clarify, sudo, secret, vault — is generic input.
  String _attentionReason(NgScope scope, Session s) {
    for (final r in scope.gateway.openRequests.values) {
      final runtime = r.sessionId;
      if (runtime == null) continue;
      if ((scope.gateway.storedIdFor(runtime) ?? runtime) != s.id) continue;
      if (NgInputRequest.parse(r)?.kind == NgRequestKind.approval) {
        return context.sharedL10n.approval_needed;
      }
    }
    return context.sharedL10n.input_needed;
  }

  Widget _tile(NgColors c, Session s, Set<String> needsYou) {
    final selected = s.id == widget.currentSessionId;
    final waiting = needsYou.contains(s.id);
    final attention = selected
        ? NgChatAttention.none
        : widget.model.attentionOf(s, needsYou: needsYou);
    final marked = attention != NgChatAttention.none;
    final (Color tone, Color tint, String label) = switch (attention) {
      NgChatAttention.waiting => (
        c.warning,
        c.warningSoft,
        ngL.ng_hermes_is_waiting_for_you,
      ),
      NgChatAttention.finished => (
        c.success,
        c.successSoft,
        ngL.ng_unread_finished,
      ),
      NgChatAttention.updates => (
        c.accent,
        c.accentSoft,
        ngL.ng_unread_updates,
      ),
      NgChatAttention.none => (c.accent, Colors.transparent, ''),
    };
    final time = Text(
      ngAgo(ngSessionTime(s)),
      style: NgType.caption.copyWith(
        color: marked ? c.text2 : c.textMuted,
        fontWeight: marked ? FontWeight.w600 : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: _NgRowActions(
        alwaysShow: selected && _desktopPointer,
        onMenu: (at) => _actions(s, at: at),
        builder: (context, showMore, openMenu) => Material(
          key: ValueKey(
            'ng-session-${s.id}${marked ? '-${attention.name}' : ''}',
          ),
          color: selected ? c.surface2 : tint,
          borderRadius: BorderRadius.circular(NgRadii.sm),
          child: Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(NgRadii.sm),
                onTap: () => widget.onOpen(s),
                onLongPress: () => _actions(s),
                onSecondaryTapUp: (d) => openMenu(d.globalPosition),
                // Rows are at least one 48 dp touch target tall (#541).
                child: Container(
                  constraints: const BoxConstraints(minHeight: kNgMinTapTarget),
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: [
                      if (waiting || s.isActive)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 10),
                          child: AgentActivityHalo(
                            activity: waiting
                                ? AgentActivity.waiting
                                : AgentActivity.working,
                            size: 16,
                            child: Icon(
                              Icons.chat_bubble_outline,
                              size: 14,
                              color: waiting ? c.warning : c.success,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              ngSessionTitle(s),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.label.copyWith(
                                color: selected || marked ? c.text : c.text2,
                                fontWeight: marked
                                    ? FontWeight.w700
                                    : selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                            if (nextGenSidebarAttentionFirst.value &&
                                attention == NgChatAttention.waiting)
                              Text(
                                _attentionReason(NgScope.of(context), s),
                                key: ValueKey('ng-session-${s.id}-reason'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.caption.copyWith(
                                  color: c.warning,
                                ),
                              ),
                            if (widget.model.details)
                              Text(
                                sessionDetails(s),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.caption.copyWith(color: c.text3),
                              ),
                            if (widget.model.excerpts[s.id] case final snippet?
                                when snippet.isNotEmpty)
                              Text(
                                snippet,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.caption.copyWith(color: c.text3),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // The ⋯ button takes the time's place rather than
                      // adding width, so the title never moves. Where a
                      // pointer can show ⋯, the slot is wide enough for its
                      // 48 dp target to clear the title (#541).
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: _desktopPointer ? 40 : 0,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          widthFactor: 1,
                          child: Visibility(
                            visible: !showMore,
                            maintainSize: true,
                            maintainAnimation: true,
                            maintainState: true,
                            child: time,
                          ),
                        ),
                      ),
                      if (marked)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Semantics(
                            label: label,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: tone,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (showMore)
                Positioned(
                  top: 0,
                  bottom: 0,
                  // Over the time, clear of the unread dot.
                  right: marked ? 20 : 4,
                  child: Center(
                    child: Builder(
                      // An 18 dp glyph in a 48 dp hit area (#541).
                      builder: (context) => IconButton(
                        key: ValueKey('ng-session-more-${s.id}'),
                        tooltip: ngL.chat_actions,
                        icon: const Icon(Icons.more_horiz),
                        iconSize: NgIconScale.size(context, 18),
                        color: c.text2,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: kNgMinTapTarget,
                          height: kNgMinTapTarget,
                        ),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          final box = context.findRenderObject()! as RenderBox;
                          openMenu(
                            box.localToGlobal(box.size.bottomLeft(Offset.zero)),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer(NgColors c, NgScope scope) {
    final state = scope.gateway.state;
    final tone = switch (state.phase) {
      _ when state.isConnected => c.success,
      _ => c.warning,
    };
    final canSwitchProfile = supportsServerProfileSwitching(scope.connection);
    final activeProfile = scope.gateway.profile ?? ngL.ng_server_default;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.stroke)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canSwitchProfile) ...[
            InkWell(
              key: const ValueKey('ng-server-profile-button'),
              borderRadius: BorderRadius.circular(NgRadii.md),
              onTap: () => _pickServerProfile(scope),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.layers_outlined, size: 16, color: c.accentText),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ngL.server_profile_label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.caption.copyWith(color: c.text3),
                          ),
                          Text(
                            activeProfile,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.label.copyWith(color: c.text),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.unfold_more, size: 18, color: c.text3),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('ng-gateway-switcher-button'),
                  borderRadius: BorderRadius.circular(NgRadii.md),
                  onTap: () => _switcher(scope),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scope.connection.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.label.copyWith(color: c.text),
                              ),
                              Text(
                                state.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.caption.copyWith(color: c.text3),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.unfold_more, size: 18, color: c.text3),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: widget.onNewChat,
                  icon: const Icon(Icons.edit_square, size: 18),
                  label: Text(
                    ngL.ng_new_chat,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickServerProfile(NgScope scope) async {
    final gateway = scope.gateway;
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

  Future<void> _switcher(NgScope scope) async {
    final c = NgColors.of(context);
    final picked = await showNgSheet<String>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    ngL.ng_gateways,
                    style: NgType.title.copyWith(color: c.text),
                  ),
                ),
              ),
              // Read the live scope so a rename shows while the sheet is open.
              for (final conn
                  in (NgScope.maybeOf(context) ?? scope).connections)
                ListTile(
                  key: ValueKey('ng-gateway-switch-${conn.id}'),
                  // Long-press renames (#547).
                  onLongPress: () => ngRenameGateway(context, conn),
                  leading: Icon(
                    conn.id == scope.connection.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: conn.id == scope.connection.id ? c.accent : c.text3,
                  ),
                  title: Text(conn.label),
                  subtitle: Text(
                    conn.singleLogin
                        ? (conn.gatewayProfile != null
                              ? '${conn.singleLoginUrl ?? conn.baseUrl} · ${conn.gatewayProfile}'
                              : (conn.singleLoginUrl ?? conn.baseUrl))
                        : ngL.ng_classic_connection(conn.baseUrl),
                  ),
                  onTap: () => Navigator.pop(context, conn.id),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(ngL.ng_add_a_gateway),
                onTap: () => Navigator.pop(context, '+'),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    if (picked == '+') {
      await scope.addGateway();
    } else if (picked != scope.connection.id) {
      await scope.switchTo(picked);
    }
  }
}

/// Tracks whether a chat row is under a mouse, holds keyboard focus or has
/// its menu open, which is when its ⋯ button shows, and opens the row's menu
/// from the keyboard (Shift+F10 or the context-menu key). Touch never hovers,
/// so a phone's rows look exactly as they did.
class _NgRowActions extends StatefulWidget {
  const _NgRowActions({
    required this.alwaysShow,
    required this.onMenu,
    required this.builder,
  });

  /// Show the ⋯ button even without hover or focus.
  final bool alwaysShow;

  /// Opens the row's menu at a global point and runs the chosen action.
  final Future<void> Function(Offset at) onMenu;

  /// Builds the row; `openMenu` opens its menu at a global point.
  final Widget Function(
    BuildContext context,
    bool showMore,
    ValueChanged<Offset> openMenu,
  )
  builder;

  @override
  State<_NgRowActions> createState() => _NgRowActionsState();
}

class _NgRowActionsState extends State<_NgRowActions> {
  bool _hovered = false;
  bool _focused = false;
  bool _menuOpen = false;

  void _update({bool? hovered, bool? focused, bool? menuOpen}) {
    if (!mounted) return;
    setState(() {
      _hovered = hovered ?? _hovered;
      _focused = focused ?? _focused;
      _menuOpen = menuOpen ?? _menuOpen;
    });
  }

  /// Keeps the ⋯ button up while its menu (and the chosen action) is open.
  Future<void> _openMenu(Offset at) async {
    _update(menuOpen: true);
    try {
      await widget.onMenu(at);
    } finally {
      _update(menuOpen: false);
    }
  }

  void _keyboardMenu() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _openMenu(box.localToGlobal(box.size.bottomLeft(const Offset(12, 0))));
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _update(hovered: true),
    onExit: (_) => _update(hovered: false),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => _update(focused: focused),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f10, shift: true):
              _keyboardMenu,
          const SingleActivator(LogicalKeyboardKey.contextMenu): _keyboardMenu,
        },
        child: widget.builder(
          context,
          widget.alwaysShow || _hovered || _focused || _menuOpen,
          _openMenu,
        ),
      ),
    ),
  );
}
