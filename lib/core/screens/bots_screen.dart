import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../bots/agent_activity.dart';
import '../bots/bot_face_builder.dart';
import '../bots/pantheon.dart';
import '../bots/pantheon_picker.dart';
import '../bots/room_image_store.dart';
import '../bots/room_medallion.dart';
import '../bubbles/agent_bubbles_controller.dart';
import '../bubbles/agent_bubbles_prefs.dart';
import '../l10n/l10n.dart';
import '../l10n/room_send_l10n.dart';
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/bot_desktop_session.dart';
import '../services/bot_sections.dart';
import '../services/cross_machine_rooms.dart';
import '../services/live_change_refresher.dart';
import '../services/profile_file_save.dart';
import '../services/remote_files_client.dart';
import '../services/remote_workspace.dart';
import '../theme/hermes_theme.dart';
import '../widgets/bot_desktop_viewer.dart';
import '../widgets/desktop_shortcuts.dart' show SendOnEnter;
import '../widgets/group_conversation_options.dart';
import '../widgets/group_task_actions.dart';
import '../../nextgen/data/chat_controller.dart';
import '../../nextgen/data/nextgen_gateway.dart';
import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/ui/chat_view.dart';
import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/model_sheet.dart' show showNgModelWheelPicker;
import '../../nextgen/ui/nextgen_scope.dart';
import '../../nextgen/ui/widgets.dart' show ngAgo;
import 'bot_profile_forms.dart';
import 'bot_relay_widgets.dart';
import 'bot_room_widgets.dart';
import 'bots_roster_widgets.dart';
import 'cross_machine_room_widgets.dart';
import 'room_settings_screen.dart';
import 'room_conversation_widgets.dart';
import 'room_message_body.dart';
import 'room_working_agents.dart';
import 'room_execution_feedback.dart';
import 'room_kanban_dock.dart';
import '../services/chat_kanban_dock.dart';
import '../widgets/kanban_dock.dart' show openChatKanban;
import '../widgets/room_tasks_sheet.dart';
import '../../nextgen/ui/composer_primitives.dart';
import '../../nextgen/data/agent_activity_feed.dart';
import 'room_transcript_overlay.dart';
import 'room_agent_mentions.dart';
import '../widgets/slash_command_highlight.dart';
import 'room_conversation_history.dart';

/// Native Bot Mode workspace (`F11`): the bot roster, canonical bot chats,
/// per-bot routines, multi-bot rooms and the Bot Desktop (status, start/stop,
/// thumbnail, takeover lease and sandbox-image switch), scoped to [owner] and
/// [route]. All gateway calls go through the owner's fenced target so late
/// replies never land on a different account or profile.
class BotsScreen extends StatefulWidget {
  const BotsScreen({
    super.key,
    required this.owner,
    required this.route,
    required this.connection,
    this.displayConnector,
    this.openBotChat,
    this.pickAvatarImage,
    this.chatGatewayFactory,
    this.peerConnectionsLoader,
    this.openPeerSession,
    this.onOpenRoom,
  });

  /// Main-shell hosts select rooms inline; isolated hosts keep the route.
  final void Function(RoomSummary room, {String? initialBanner})? onOpenRoom;

  /// Builds the gateway of a chat opened beside the roster. Tests supply
  /// one; production lets the chat build its own.
  @visibleForTesting
  final NextGenGateway Function(SavedConnection connection)? chatGatewayFactory;

  /// Loads other saved gateway connections for cross-machine rooms / bot relay.
  /// Production reads them from [NgScope.connManager]; tests inject fakes.
  @visibleForTesting
  final PeerConnectionsLoader? peerConnectionsLoader;

  /// Opens an isolated short-lived peer gateway client. Production uses
  /// [DesktopPeerGatewaySession]; tests inject loopback or fake clients.
  @visibleForTesting
  final PeerGatewaySessionOpener? openPeerSession;

  final RemoteWorkspaceOwner owner;
  final WorkspaceRoute route;
  final SavedConnection connection;

  /// Picks an avatar picture as a PNG data URL. Production opens the file
  /// picker ([pickBotAvatarImage]); tests supply one.
  @visibleForTesting
  final Future<String?> Function()? pickAvatarImage;

  /// Opens the live screen for a `display.observe` ticket. Production dials
  /// the gateway's `/api/display/ws`; tests supply an in-memory screen.
  @visibleForTesting
  final BotDisplayConnector? displayConnector;

  /// Shows a bot's chat page. Production pushes it; tests inspect it.
  @visibleForTesting
  final Future<void> Function(BuildContext context, BotChatPage page)?
  openBotChat;

  @override
  State<BotsScreen> createState() => _BotsScreenState();
}

enum _BotsTab { roster, rooms, screen, routines }

class _BotsScreenState extends State<BotsScreen> with WidgetsBindingObserver {
  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  Object? _account;
  Object _token = Object();

  // One counter per kind of read: only the newest request may land.
  int _roomsRequest = 0;
  int _routinesRequest = 0;
  int _screenRequest = 0;
  int _thumbnailRequest = 0;

  _BotsTab _tab = _BotsTab.roster;
  bool _loading = true;
  WorkspaceFailure? _failure;
  String? _errorDetail;

  // Roster
  List<BotRosterProfile> _roster = const [];
  bool _botModeProtocol = false;
  String? _installId;
  String _search = '';
  final _searchController = TextEditingController();

  /// Stored avatar pictures (data URLs) by bot, read on [_avatarTarget].
  Map<String, String> _avatars = const {};
  WorkspaceTarget? _avatarTarget;

  /// Roster sections (Desktop's user-sections.ts): this device's list for
  /// the connection, the sections whose delete is still clearing members,
  /// and the blocks collapsed for this visit.
  List<BotSection> _sections = const [];
  String? _sectionsScope;
  final _sectionDeletes = <String>{};
  final _collapsed = <String>{};
  final _backfilled = <String>{};

  /// The agent whose chat is open beside the roster (wide layouts only).
  String? _selected;
  BotChatPage? _panePage;
  bool _paneLoading = false;
  String? _paneError;
  int _paneRequest = 0;

  // Rooms
  RoomCapabilities? _roomsCaps;
  List<RoomSummary> _rooms = const [];
  bool _roomsLoading = false;
  final _peerCreateIntent = CrossMachineRoomCreationIntent();

  Future<List<SavedConnection>> _loadPeerConnections() async {
    final override = widget.peerConnectionsLoader;
    if (override != null) return override();
    final manager = mounted ? NgScope.maybeOf(context)?.connManager : null;
    if (manager == null) return const [];
    return loadEligiblePeerConnections(manager, widget.connection);
  }

  // Screen
  String? _screenProfile; // null = current row in roster
  DisplayStatus? _display;

  /// The take-over in progress: the live viewer and the lease it holds.
  BotDesktopSession? _session;

  /// The package install this screen started, with its output so far.
  _BotInstall? _install;
  void Function()? _installUnwatch;
  DisplayThumbnail? _thumbnail;
  ImageProvider? _thumbnailImage;
  bool _thumbnailSuppressed = false;
  Timer? _thumbnailTimer;
  bool _screenBusy = false;

  // Routines
  String? _routinesProfile; // null = _screenProfile or current
  List<RoutineJob> _routines = const [];
  String? _routinesScope;
  bool _routinesLoading = false;

  @override
  void initState() {
    super.initState();
    _account = ConnectionMutationBarrier.capture(widget.route.connectionId);
    ConnectionMutationBarrier.addListener(_onAccountChanged);
    WidgetsBinding.instance.addObserver(this);
    _roomsRefresher = LiveChangeRefresher(
      refresh: () async {
        final target = _target;
        if (target == null || !_owns(target)) return;
        // The server said the groups changed: read the other profiles again.
        await _loadRooms(target, quiet: true, force: true);
      },
      isVisible: () =>
          _tab == _BotsTab.rooms &&
          isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: !_activityPaused,
          ),
    );
    _routinesRefresher = LiveChangeRefresher(
      refresh: () async {
        final target = _target;
        if (target == null || !_owns(target)) return;
        await _loadRoutines(target, quiet: true);
      },
      isVisible: () =>
          _tab == _BotsTab.routines &&
          isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: !_activityPaused,
          ),
    );
    _screenRefresher = LiveChangeRefresher(
      refresh: () async {
        final target = _target;
        if (target == null || !_owns(target)) return;
        await _loadScreen(target);
      },
      isVisible: () =>
          _tab == _BotsTab.screen &&
          isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: !_activityPaused,
          ),
    );
    _searchController.addListener(() {
      final next = _searchController.text.trim();
      if (next != _search && mounted) setState(() => _search = next);
    });
    unawaited(_load());
    unawaited(_loadLocalPantheon());
    unawaited(_loadRoomImages());
    RoomImageStore.revision.addListener(_onRoomImagesChanged);
    // Live agent activity for the avatars' halos, while the screen is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_pollActivity());
    });
  }

  NgAgentActivityFeed? _activityFeed;
  bool _activityPaused = false;
  void Function()? _unwatchLiveEvents;
  final _groupsBroadcasts = BroadcastIdDeduper();
  LiveChangeRefresher? _roomsRefresher;
  LiveChangeRefresher? _routinesRefresher;
  LiveChangeRefresher? _screenRefresher;

  /// Reads Hermes's live sessions (`session.active_list`) for the halos:
  /// every few seconds while this screen is up and the app is in front.
  /// A gateway without the method is asked again only rarely.
  void _activityChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pollActivity() async {
    if (!mounted) return;
    final gateway = context.getInheritedWidgetOfExactType<NgScope>()?.gateway;
    if (gateway == null || gateway.connection.id != widget.connection.id) {
      return;
    }
    final feed = NgAgentActivityFeed.forGateway(gateway);
    if (identical(feed, _activityFeed)) return;
    _activityFeed?.removeListener(_activityChanged);
    _activityFeed?.release();
    _activityFeed = feed;
    feed.addListener(_activityChanged);
    feed.retain();
  }

  @override
  void didUpdateWidget(covariant BotsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.owner != widget.owner || oldWidget.route != widget.route) {
      _closePaneAfterHandBack();
      _pane = null;
      _target = null;
      _account = ConnectionMutationBarrier.capture(widget.route.connectionId);
      _cancelThumbnail();
      // Sections are this connection's: the next roster reads its own.
      unawaited(_pollActivity());
      _sectionsScope = null;
      _sections = const [];
      _sectionDeletes.clear();
      _collapsed.clear();
      _paneRequest++;
      _selected = null;
      _panePage = null;
      _paneLoading = false;
      _paneError = null;
      _roomImages = const {};
      unawaited(_load());
      unawaited(_loadRoomImages());
    }
  }

  @override
  void dispose() {
    RoomImageStore.revision.removeListener(_onRoomImagesChanged);
    _activityFeed?.removeListener(_activityChanged);
    _activityFeed?.release();
    _unwatchLiveEvents?.call();
    _unwatchLiveEvents = null;
    _roomsRefresher?.dispose();
    _routinesRefresher?.dispose();
    _screenRefresher?.dispose();
    ConnectionMutationBarrier.removeListener(_onAccountChanged);
    _cancelThumbnail();
    _thumbnailImage?.evict();
    _searchController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _stopInstallWatch();
    _closePaneAfterHandBack();
    super.dispose();
  }

  /// Leaving never keeps the bot locked out: the lease is released on the
  /// pane it was taken on, and only then is that pane closed.
  void _closePaneAfterHandBack() {
    final pane = _pane;
    final session = _session;
    _session = null;
    if (session == null) {
      pane?.close();
      return;
    }
    session.removeListener(_onSessionChanged);
    unawaited(session.close().whenComplete(() => pane?.close()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _activityPaused = state != AppLifecycleState.resumed;
    if (_activityPaused) {
      _roomsRefresher?.cancelPending();
      _routinesRefresher?.cancelPending();
      _screenRefresher?.cancelPending();
    }
    // In the background the user can neither see nor drive the screen.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_endSession(BotDesktopClose.background));
    }
  }

  void _onSessionChanged() {
    // The viewer dropped or was evicted: the session has released the lease.
    if (_session?.isClosed == true) {
      unawaited(_endSession(_session!.closedBecause!));
    }
  }

  /// Ends the take-over (if any) and repaints the lease the gateway reports.
  Future<void> _endSession(BotDesktopClose because) async {
    final session = _session;
    if (session == null) return;
    _session = null;
    session.removeListener(_onSessionChanged);
    await session.close(because: because);
    if (!_ownsScreen(session.target, session.profile)) return;
    setState(() => _display = _display?.copyWith(lease: session.lease));
    unawaited(_loadScreen(session.target));
  }

  void _onAccountChanged() {
    if (ConnectionMutationBarrier.isCurrent(
      widget.route.connectionId,
      _account,
    )) {
      return;
    }
    _pane?.invalidate();
    _target = null;
    _cancelThumbnail();
    if (mounted) {
      setState(() {
        _loading = false;
        _failure = WorkspaceFailure.stale;
      });
    }
  }

  /// Swaps the decoded frame. The frame it replaces is dropped from the
  /// image cache once the new one has painted, so a 4 s poll keeps one frame
  /// in memory; nothing is written to disk.
  void _showThumbnail(Uint8List? bytes) {
    final previous = _thumbnailImage;
    _thumbnailImage = bytes == null
        ? null
        : ResizeImage.resizeIfNeeded(
            _thumbnailDecodeWidth,
            null,
            MemoryImage(bytes),
          );
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.evict());
    }
  }

  static const _thumbnailDecodeWidth = 1280;

  void _cancelThumbnail() {
    _thumbnailTimer?.cancel();
    _thumbnailTimer = null;
  }

  Future<WorkspaceTarget> _bound() async {
    final existing = _target;
    if (existing != null && existing.isCurrent) return existing;
    _unwatchLiveEvents?.call();
    _unwatchLiveEvents = null;
    _pane?.close();
    final pane = _pane = widget.owner.pane();
    final bound = await pane.bind(widget.route);
    if (!mounted || !identical(pane, _pane)) return bound;
    _target = bound;
    _unwatchLiveEvents = bound.liveEventWatcher?.call(
      const {
        'groups.changed',
        'cron.changed',
        'display.status',
        'display.lease',
      },
      (event) {
        switch (event.type) {
          case 'groups.changed':
            if (_groupsBroadcasts.accept(event.data['broadcast_id'])) {
              _roomsRefresher?.notify();
            }
          case 'cron.changed':
            _routinesRefresher?.notify();
          case 'display.status' || 'display.lease':
            if (matchesDisplayProfile(event.data, profileKey: _screenProfile)) {
              _screenRefresher?.notify();
            }
        }
      },
    );
    return bound;
  }

  Future<void> _load() async {
    final token = _token = Object();
    setState(() {
      _loading = true;
      _failure = null;
      _errorDetail = null;
    });
    try {
      final target = await _bound();
      if (!mounted || !identical(token, _token)) return;
      final roster = await target.botRoster(includeSessions: true);
      if (!mounted || !identical(token, _token)) return;
      setState(() {
        _roster = roster.profiles;
        AgentBubblesController.instance.updateRoster(
          _roster,
          pantheonOf: _pantheonOf,
        );
        _botModeProtocol = roster.botModeProtocol;
        _installId = roster.installId;
        _loading = false;
        _screenProfile ??= _roster.firstOrNull?.name;
        _routinesProfile ??= _screenProfile;
      });
      unawaited(_loadAvatars(target, roster.profiles));
      unawaited(_syncSections(target, roster.profiles));
      // The roster lists the rooms above the agents: read them quietly.
      unawaited(_loadRooms(target, quiet: _tab != _BotsTab.rooms));
      if (_tab == _BotsTab.routines) unawaited(_loadRoutines(target));
      if (_tab == _BotsTab.screen) unawaited(_loadScreen(target));
    } on WorkspaceException catch (e) {
      if (!mounted || !identical(token, _token)) return;
      setState(() {
        _loading = false;
        _failure = e.reason;
      });
    } catch (_) {
      if (!mounted || !identical(token, _token)) return;
      setState(() {
        _loading = false;
        _failure = WorkspaceFailure.unavailable;
      });
    }
  }

  /// True while [target] is still this screen's gateway: the same
  /// connection, account and profile it was bound for. Every request captures
  /// its target (and its bot) before the first await and checks again after
  /// each one, so a late reply is dropped instead of landing on whatever is
  /// selected now.
  bool _owns(WorkspaceTarget target) =>
      mounted && identical(target, _target) && target.isCurrent;

  bool _ownsScreen(WorkspaceTarget target, String bot) =>
      _owns(target) && _screenProfile == bot;

  bool _ownsRoutines(WorkspaceTarget target, String bot) =>
      _owns(target) && _routinesProfile == bot;

  /// Reads the stored pictures of the bots that have one (Desktop's
  /// `pullServerAvatars`), one at a time, on [target] only.
  Future<void> _loadAvatars(
    WorkspaceTarget target,
    List<BotRosterProfile> roster,
  ) async {
    if (!identical(_avatarTarget, target)) {
      _avatarTarget = target;
      _avatars = const {};
    }
    for (final bot in roster) {
      if (!bot.hasAvatar || _avatars.containsKey(bot.name)) continue;
      try {
        final image = await target.botProfileAvatarUrl(bot.name);
        if (!_owns(target) || !identical(_avatarTarget, target)) return;
        if (image != null) {
          setState(() => _avatars = {..._avatars, bot.name: image});
        }
      } on WorkspaceException catch (e) {
        if (!_owns(target) || e.reason == WorkspaceFailure.unsupported) return;
      }
    }
  }

  Uint8List? _avatarOf(BotRosterProfile bot) =>
      identical(_avatarTarget, _target) && bot.hasAvatar
      ? DisplayThumbnail.decode(_avatars[bot.name])
      : null;

  // ── Pantheon avatars ──────────────────────────────────────────────────

  /// Picks kept on this device, for a gateway that cannot store them.
  Map<String, PantheonLook> _localPantheon = const {};

  /// Custom group room images kept on this device for [widget.connection].
  Map<String, Uint8List> _roomImages = const {};

  void _onRoomImagesChanged() {
    unawaited(_loadRoomImages());
  }

  Future<void> _loadRoomImages() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on Exception {
      return;
    }
    if (!mounted) return;
    final images = RoomImageStore.readAll(prefs, widget.connection.id);
    setState(() => _roomImages = images);
  }

  String get _pantheonPrefsKey => botPantheonPrefsKey(widget.connection.id);

  Future<void> _loadLocalPantheon() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on Exception {
      // No preference store (or it failed): only the gateway's picks show.
      return;
    }
    if (!mounted) return;
    final looks = readLocalPantheonLooks(prefs, widget.connection.id);
    if (looks.isNotEmpty) setState(() => _localPantheon = looks);
  }

  Future<void> _keepLocalPantheon(String name, PantheonLook look) async {
    setState(() => _localPantheon = {..._localPantheon, name: look});
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _pantheonPrefsKey,
        jsonEncode({
          for (final entry in _localPantheon.entries)
            entry.key: entry.value.toMeta(),
        }),
      );
    } on Exception {
      // The pick still shows for this visit.
    }
  }

  /// The agent's god: the one stored on its profile, else the one kept on
  /// this device, else the one its title or name gives it.
  PantheonLook _pantheonOf(BotRosterProfile bot) =>
      botPantheonLook(bot, _localPantheon);

  /// The agent's face. Only the roster's own is [keyed]: the same agent is
  /// also drawn in rooms and in the overview.
  /// It wears the agent's live activity: a green, yellow or red halo, and
  /// moves while it works or waits.
  Widget _face(BotRosterProfile bot, double size, {bool keyed = true}) =>
      buildBotFace(
        bot,
        size,
        picture: _avatarOf(bot),
        localPantheon: _localPantheon,
        faceKey: keyed ? Key('bots-face-${bot.name}') : null,
        activityBoard: NgAgentActivityFeed.boardForConnection(
          widget.connection,
        ),
      );

  /// Opens the picker and stores the choice on the agent's profile, so every
  /// device draws the same god. A gateway that cannot store it keeps the
  /// pick on this device.
  Future<void> _changeAvatar(BotRosterProfile bot) async {
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l10n = context.sharedL10n;
    final brightness = Theme.of(context).brightness;
    final choice = await showPantheonPicker(
      context,
      name: bot.title,
      title: bot.description,
      initial: _pantheonOf(bot),
    );
    if (choice == null || !mounted || !_owns(target)) return;
    final meta = <String, dynamic>{...choice.look.toMeta()};
    var remove = const <String>{};
    try {
      if (choice.publish) {
        final png = await renderPantheonPng(
          choice.look,
          brightness: brightness,
          accent: NextGenLook.instance.accent,
        );
        await target.botProfileSetAvatar(bot.name, png.dataUrl);
        if (!_owns(target)) return;
        meta['asset_sha'] = sha256.convert(png.bytes).toString();
        if (identical(_avatarTarget, target)) {
          _avatars = {..._avatars, bot.name: png.dataUrl};
        }
      } else {
        remove = const {'asset_sha'};
      }
      final saved = await target.botSaveAresMeta(
        bot.name,
        meta,
        remove: remove,
      );
      if (!mounted || !_owns(target)) return;
      if (saved == BotLookSave.failed) {
        setState(() => _errorDetail = l10n.ng_pantheon_save_failed);
        return;
      }
      if (saved == BotLookSave.unsupported) {
        await _keepLocalPantheon(bot.name, choice.look);
        if (mounted) {
          setState(() => _errorDetail = l10n.ng_pantheon_saved_local);
        }
        return;
      }
      setState(() {
        _roster = [
          for (final row in _roster)
            row.name == bot.name
                ? row.withAresMeta(
                    {...row.aresMeta, ...meta}
                      ..removeWhere((key, _) => remove.contains(key)),
                  )
                : row,
        ];
      });
      unawaited(_load());
    } on WorkspaceException {
      if (mounted && _owns(target)) {
        setState(() => _errorDetail = l10n.ng_pantheon_save_failed);
      }
    }
  }

  // ── New Bot ───────────────────────────────────────────────────────────

  /// The model wheel for the agent forms, over this connection's models.
  /// Null outside NextGen (no scope to read them from): the forms then take
  /// a typed provider and model.
  BotModelPicker? _modelPicker() {
    final scope = context.getInheritedWidgetOfExactType<NgScope>();
    if (scope == null) return null;
    return (formContext, {provider, model}) async {
      final choice = await showNgModelWheelPicker(
        formContext,
        scope: scope,
        provider: provider,
        model: model,
      );
      return choice == null
          ? null
          : (provider: choice.provider, model: choice.model);
    };
  }

  /// The agent forms' fallback list: this connection's config API, named
  /// to the agent's own profile. Null outside NextGen, or when the scope's
  /// gateway is another connection's.
  BotFallbackStore? _fallbackStore() {
    final scope = context.getInheritedWidgetOfExactType<NgScope>();
    if (scope == null || scope.gateway.connection.id != widget.connection.id) {
      return null;
    }
    final client = scope.gateway.dashboard;
    return BotFallbackStore(
      load: (profile) => client.getFallbackConfig(profile: profile),
      save: (profile, entries, before) async {
        final was = before ?? await client.getFallbackConfig(profile: profile);
        if (!await client.setFallbackProviders(entries, profile: profile)) {
          return false;
        }
        final now = await client.getFallbackConfig(profile: profile);
        return now.confirms(entries, was);
      },
    );
  }

  void _openNewBot() {
    final target = _target;
    if (target == null || !_owns(target)) return;
    final fallbacks = _fallbackStore();
    unawaited(
      showBotForm(
        context,
        BotCreateForm(
          roster: _roster,
          pickImage: widget.pickAvatarImage ?? pickBotAvatarImage,
          pickModel: _modelPicker(),
          fallbacks: fallbacks,
          onSubmit: (draft) => _createBot(target, draft, fallbacks),
        ),
      ),
    );
  }

  /// Desktop's New Bot submit: `profiles.create`, then the look on the new
  /// profile's record and its picture. Every step is fenced to [target]: a
  /// reply that arrives after the connection changed is dropped.
  Future<BotFormResult> _createBot(
    WorkspaceTarget target,
    BotCreateDraft draft, [
    BotFallbackStore? fallbacks,
  ]) async {
    final l10n = context.sharedL10n;
    final brightness = Theme.of(context).brightness;
    if (!_owns(target)) return const BotFormDropped();
    final BotProfileCreated created;
    try {
      created = await target.botProfileCreate(
        name: draft.name,
        description: draft.description,
        cloneFrom: draft.cloneFrom,
        noSkills: draft.noSkills,
        shareAuth: draft.shareAuth,
        soul: draft.soul,
        model: draft.model,
        provider: draft.provider,
      );
    } on BotProfileRefusal catch (e) {
      if (!_owns(target)) return const BotFormDropped();
      return BotFormFailed(e.message);
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return const BotFormDropped();
      return BotFormFailed(l10n.ng_bots_request_failed(e.reason.name));
    }
    if (!_owns(target)) return const BotFormDropped();
    // The profile exists from here on; the look is best-effort, as in
    // Desktop, and Edit Profile can finish it.
    var lookSaved = true;
    try {
      final saved = await target.botSaveLook(created.name, draft.look);
      if (!_owns(target)) return const BotFormDropped();
      lookSaved = saved != BotLookSave.failed;
      final image = draft.image;
      final pantheon = draft.pantheon;
      if (image != null) {
        await target.botProfileSetAvatar(created.name, image);
        if (!_owns(target)) return const BotFormDropped();
      }
      if (pantheon != null) {
        // The god goes on the profile too. Without a picture of its own the
        // agent also gets the god as a picture, for apps that only show
        // pictures; an uploaded picture is left as the one that shows.
        final meta = <String, dynamic>{...pantheon.toMeta()};
        if (image == null) {
          final png = await renderPantheonPng(
            pantheon,
            brightness: brightness,
            accent: NextGenLook.instance.accent,
          );
          await target.botProfileSetAvatar(created.name, png.dataUrl);
          if (!_owns(target)) return const BotFormDropped();
          meta['asset_sha'] = sha256.convert(png.bytes).toString();
        }
        final kept = await target.botSaveAresMeta(created.name, meta);
        if (!_owns(target)) return const BotFormDropped();
        if (kept == BotLookSave.failed) lookSaved = false;
        if (kept == BotLookSave.unsupported) {
          await _keepLocalPantheon(created.name, pantheon);
        }
      }
    } on WorkspaceException {
      if (!_owns(target)) return const BotFormDropped();
      lookSaved = false;
    }
    final shown = draft.title.isNotEmpty ? draft.title : created.name;
    // Fallbacks go on the new profile's own config; like the look, a failure
    // leaves the agent created and Edit profile can finish it.
    var fallbacksSaved = true;
    if (fallbacks != null && draft.fallbacks.isNotEmpty) {
      try {
        fallbacksSaved = await fallbacks.save(
          created.name,
          draft.fallbacks,
          null,
        );
      } catch (_) {
        fallbacksSaved = false;
      }
      if (!_owns(target)) return const BotFormDropped();
    }
    _toast(
      [
        l10n.ng_bots_created(shown),
        if (!lookSaved) l10n.ng_bots_look_failed,
        if (!fallbacksSaved) l10n.ng_bots_fallback_create_failed(shown),
        ...created.warnings,
      ].join('\n'),
    );
    unawaited(_refreshRoster(target));
    return const BotFormDone();
  }

  /// Re-reads the roster after a write without the loading screen.
  Future<void> _refreshRoster(WorkspaceTarget target) async {
    try {
      final roster = await target.botRoster(includeSessions: true);
      if (!_owns(target)) return;
      setState(() => _roster = roster.profiles);
      unawaited(_loadAvatars(target, roster.profiles));
      await _syncSections(target, roster.profiles);
    } on WorkspaceException {
      // The roster on screen stays; Refresh retries.
    }
  }

  // ── Sections ──────────────────────────────────────────────────────────

  String get _sectionScope =>
      BotSectionStore.key(widget.route.connectionId, widget.route.profile);

  void _saveSections() =>
      unawaited(BotSectionStore.save(_sectionScope, _sections));

  /// Reads this connection's sections once, adopts the ones other devices
  /// made from what their members carry, and stamps the name on members
  /// filed before names rode along (Desktop's adopt and backfill).
  Future<void> _syncSections(
    WorkspaceTarget target,
    List<BotRosterProfile> roster,
  ) async {
    final scope = _sectionScope;
    if (_sectionsScope != scope) {
      final loaded = await BotSectionStore.load(scope);
      if (!_owns(target) || scope != _sectionScope) return;
      _sectionsScope = scope;
      _sections = loaded;
    }
    final next = adoptBotSections(_sections, roster, _sectionDeletes);
    final changed = !listEquals(next, _sections);
    setState(() => _sections = next);
    if (changed) _saveSections();
    final known = {for (final s in _sections) s.id};
    for (final bot in roster) {
      final id = bot.sectionId;
      if (id == null ||
          !known.contains(id) ||
          bot.sectionName != null ||
          !_backfilled.add('$scope|${bot.name}')) {
        continue;
      }
      if (!await _fileBots(target, [bot], id, refresh: false)) return;
    }
  }

  /// Desktop's `moveBotsToSection`: one look write per bot, in sequence,
  /// with the section's name riding along (null clears both). Shown at once,
  /// confirmed by the next roster read.
  Future<bool> _fileBots(
    WorkspaceTarget target,
    List<BotRosterProfile> bots,
    String? sectionId, {
    bool refresh = true,
  }) async {
    final l10n = context.sharedL10n;
    for (final bot in bots) {
      // Deleted while this walked its members: do not refile the rest.
      if (sectionId != null && !_sections.any((s) => s.id == sectionId)) {
        return false;
      }
      final name = sectionId == null
          ? null
          : _sections.firstWhere((s) => s.id == sectionId).name;
      // Compared with the row as it is now, not as the caller saw it (an
      // Undo refiles members its delete has already cleared).
      final current = _roster.where((r) => r.name == bot.name).firstOrNull;
      if (current == null) continue;
      if (current.sectionId == sectionId && current.sectionName == name) {
        continue;
      }
      final fields = {'sectionId': sectionId, 'sectionName': name};
      setState(() {
        _roster = [
          for (final row in _roster)
            row.name == bot.name ? row.withLook({...row.look, ...fields}) : row,
        ];
      });
      String? failure;
      try {
        final saved = await target.botSaveLook(bot.name, fields);
        if (!_owns(target)) return false;
        if (saved == BotLookSave.failed) failure = 'ui_meta';
      } on BotProfileRefusal catch (e) {
        if (!_owns(target)) return false;
        failure = e.message;
      } on WorkspaceException catch (e) {
        if (!_owns(target)) return false;
        failure = e.reason.name;
      }
      if (failure != null) {
        _toast(l10n.ng_bots_section_move_failed(failure));
        unawaited(_refreshRoster(target));
        return false;
      }
    }
    if (refresh) unawaited(_refreshRoster(target));
    return true;
  }

  Future<String?> _askSectionName({
    required String title,
    required String ok,
    String initial = '',
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) =>
          _SectionNameDialog(title: title, ok: ok, initial: initial),
    );
    final clean = name?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }

  /// New section, filing [bot] into it when its menu asked.
  Future<void> _newSection([BotRosterProfile? bot]) async {
    final target = _target;
    if (target == null) return;
    final l10n = context.sharedL10n;
    final name = await _askSectionName(
      title: l10n.ng_bots_section_new,
      ok: l10n.ng_bots_section_create,
    );
    if (name == null || !_owns(target)) return;
    final section = BotSection(newBotSectionId(), name);
    setState(() => _sections = [..._sections, section]);
    _saveSections();
    if (bot != null) await _fileBots(target, [bot], section.id);
  }

  Future<void> _renameSection(BotSection section) async {
    final target = _target;
    if (target == null) return;
    final l10n = context.sharedL10n;
    final name = await _askSectionName(
      title: l10n.ng_bots_section_rename,
      ok: l10n.rename,
      initial: section.name,
    );
    if (name == null || !_owns(target)) return;
    setState(() {
      _sections = [
        for (final s in _sections)
          s.id == section.id ? BotSection(s.id, name) : s,
      ];
    });
    _saveSections();
    // Members carry the name: re-stamping them takes it to other devices.
    await _fileBots(target, [
      for (final bot in _roster)
        if (bot.sectionId == section.id) bot,
    ], section.id);
  }

  void _moveSection(String id, int delta) {
    final from = _sections.indexWhere((s) => s.id == id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= _sections.length) return;
    setState(() {
      final next = [..._sections];
      next.insert(to, next.removeAt(from));
      _sections = next;
    });
    _saveSections();
  }

  /// Deletes the section only: its bots fall back to Unassigned, so there is
  /// nothing to confirm, and Undo puts the section and its bots back.
  Future<void> _deleteSection(BotSection section) async {
    final target = _target;
    if (target == null) return;
    final l10n = context.sharedL10n;
    final index = _sections.indexOf(section);
    final members = [
      for (final bot in _roster)
        if (bot.sectionId == section.id) bot,
    ];
    _sectionDeletes.add(section.id);
    setState(
      () => _sections = [
        for (final s in _sections)
          if (s.id != section.id) s,
      ],
    );
    _saveSections();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
            l10n.ng_bots_section_deleted(section.name, members.length),
          ),
          action: SnackBarAction(
            key: const Key('bots-section-undo'),
            label: l10n.ng_bots_undo,
            onPressed: () {
              if (!_owns(target)) return;
              _sectionDeletes.remove(section.id);
              setState(() {
                final next = [
                  for (final s in _sections)
                    if (s.id != section.id) s,
                ];
                next.insert(index.clamp(0, next.length), section);
                _sections = next;
              });
              _saveSections();
              unawaited(_fileBots(target, members, section.id));
            },
          ),
        ),
      );
    await _fileBots(target, members, null);
    _sectionDeletes.remove(section.id);
  }

  Future<void> _openMoveTo(BotRosterProfile bot) async {
    final target = _target;
    if (target == null) return;
    // Not section ids: those are trimmed.
    const fresh = ' new', none = ' none';
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        key: const Key('bots-move-to'),
        title: Text(ctx.sharedL10n.ng_bots_section_move_to),
        children: [
          for (final s in _sections)
            SimpleDialogOption(
              key: Key('bots-move-to-${s.id}'),
              onPressed: () => Navigator.pop(ctx, s.id),
              child: Row(
                children: [
                  Icon(
                    s.id == bot.sectionId ? Icons.check : Icons.folder_outlined,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(s.name)),
                ],
              ),
            ),
          SimpleDialogOption(
            key: const Key('bots-move-to-new'),
            onPressed: () => Navigator.pop(ctx, fresh),
            child: Text(ctx.sharedL10n.ng_bots_section_new_ellipsis),
          ),
          if (bot.sectionId != null)
            SimpleDialogOption(
              key: const Key('bots-move-to-none'),
              onPressed: () => Navigator.pop(ctx, none),
              child: Text(ctx.sharedL10n.ng_bots_section_remove),
            ),
        ],
      ),
    );
    if (choice == null || !_owns(target)) return;
    if (choice == fresh) return _newSection(bot);
    await _fileBots(target, [bot], choice == none ? null : choice);
  }

  // ── Edit Profile ──────────────────────────────────────────────────────

  void _openEditProfile(BotRosterProfile bot) {
    final target = _target;
    if (target == null || !_owns(target)) return;
    final fallbacks = _fallbackStore();
    unawaited(
      showBotForm(
        context,
        BotEditForm(
          bot: bot,
          pantheon: _pantheonOf(bot),
          image: identical(_avatarTarget, target) ? _avatars[bot.name] : null,
          pickImage: widget.pickAvatarImage ?? pickBotAvatarImage,
          pickModel: _modelPicker(),
          fallbacks: fallbacks,
          loadAdvanced: () async {
            final described = await target.botProfileDescribe(bot.name);
            if (!_owns(target)) {
              throw const WorkspaceException(WorkspaceFailure.stale);
            }
            return described;
          },
          confirm: (title, message, ok) =>
              _confirm(title: title, message: message, confirmLabel: ok),
          onSubmit: (edit) => _saveProfile(target, bot.name, edit, fallbacks),
        ),
      ),
    );
  }

  /// Desktop's Edit Profile save: the changed look fields over the bot's
  /// current record (CAS), the picture only when it changed, and one
  /// `profiles.configure` for the description and the dirty Advanced
  /// sections. A guarded model asks with the gateway's own message and is
  /// resent alone with `confirm_expensive_model`.
  Future<BotFormResult> _saveProfile(
    WorkspaceTarget target,
    String name,
    BotProfileEdit edit, [
    BotFallbackStore? fallbacks,
  ]) async {
    final l10n = context.sharedL10n;
    if (!_owns(target)) return const BotFormDropped();
    final failed = <String>[];
    var modelKept = false;
    try {
      if (edit.look != null || edit.lookRemove.isNotEmpty) {
        final saved = await target.botSaveLook(
          name,
          edit.look ?? const {},
          remove: edit.lookRemove,
        );
        if (!_owns(target)) return const BotFormDropped();
        if (saved == BotLookSave.failed) failed.add('ui_meta');
      }
      if (edit.pantheon case final look?) {
        final meta = look.toMeta();
        final saved = await target.botSaveAresMeta(
          name,
          meta,
          remove: const {'asset_sha'},
        );
        if (!_owns(target)) return const BotFormDropped();
        if (saved == BotLookSave.failed) {
          failed.add('ares_meta');
        } else if (saved == BotLookSave.unsupported) {
          await _keepLocalPantheon(name, look);
        } else if (mounted) {
          setState(() {
            _roster = [
              for (final row in _roster)
                row.name == name
                    ? row.withAresMeta(
                        {...row.aresMeta, ...meta}..remove('asset_sha'),
                      )
                    : row,
            ];
          });
        }
      }
      if (edit.imageChanged) {
        await target.botProfileSetAvatar(name, edit.image);
        if (!_owns(target)) return const BotFormDropped();
        if (identical(_avatarTarget, target)) {
          final image = edit.image;
          _avatars = {..._avatars}..remove(name);
          if (image != null) _avatars = {..._avatars, name: image};
        }
      }
      if (edit.description != null || edit.advanced) {
        final result = await target.botProfileConfigure(
          name,
          description: edit.description,
          soul: edit.soul,
          model: edit.model,
          provider: edit.provider,
          disabledSkills: edit.disabledSkills,
          enabledToolsets: edit.enabledToolsets,
          enabledMcpServers: edit.enabledMcpServers,
        );
        if (!_owns(target)) return const BotFormDropped();
        failed.addAll(result.failed);
        final message = result.confirmMessage;
        if (message != null && edit.model != null) {
          final ok = await _confirm(
            title: l10n.ng_bots_model_confirm_title,
            message: message,
            confirmLabel: l10n.ng_bots_model_confirm_ok,
          );
          if (!_owns(target)) return const BotFormDropped();
          if (ok) {
            final confirmed = await target.botProfileConfigure(
              name,
              model: edit.model,
              provider: edit.provider,
              confirmExpensiveModel: true,
            );
            if (!_owns(target)) return const BotFormDropped();
            failed.addAll(confirmed.failed);
          } else {
            modelKept = true;
          }
        }
      }
      if ((edit.fallbacks, fallbacks) case (final list?, final store?)) {
        var saved = false;
        try {
          saved = await store.save(name, list, edit.fallbacksBefore);
        } catch (_) {}
        if (!_owns(target)) return const BotFormDropped();
        if (!saved) failed.add('fallback_providers');
      }
    } on BotProfileRefusal catch (e) {
      if (!_owns(target)) return const BotFormDropped();
      return BotFormFailed(e.message);
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return const BotFormDropped();
      return BotFormFailed(l10n.ng_bots_request_failed(e.reason.name));
    }
    unawaited(_refreshRoster(target));
    if (failed.isNotEmpty) {
      return BotFormFailed(l10n.ng_bots_sections_failed(failed.join(', ')));
    }
    final shown = edit.look?['title'] is String && edit.look!['title'] != ''
        ? edit.look!['title'] as String
        : (_roster.where((b) => b.name == name).firstOrNull?.title ?? name);
    _toast(
      [
        l10n.ng_bots_updated(shown),
        if (modelKept) l10n.ng_bots_model_not_switched,
      ].join('\n'),
    );
    return const BotFormDone();
  }

  /// Reads the rooms. A [quiet] read is the roster's own: it shows no
  /// spinner and no error, since a gateway without rooms is not a fault of
  /// the agent list.
  Future<void> _loadRooms(
    WorkspaceTarget target, {
    bool quiet = false,
    bool force = false,
  }) async {
    final request = ++_roomsRequest;
    bool current() => request == _roomsRequest && _owns(target);
    if (!quiet) setState(() => _roomsLoading = true);
    try {
      final caps = await target.roomCapabilities();
      if (!current()) return;
      final rooms = await target.roomList(limit: 50);
      if (!current()) return;
      setState(() {
        _roomsCaps = caps;
        _rooms = target.roomsWithElsewhere(rooms);
        _roomsLoading = false;
      });
      // Groups other profiles on this server own (Hermes Desktop makes a
      // group on the profile selected there). Optional: never an error here.
      try {
        final all = await target.roomListElsewhere(
          _roster.map((bot) => bot.name),
          home: rooms,
          force: force,
        );
        if (!current()) return;
        setState(() => _rooms = all);
      } catch (_) {
        return;
      }
    } catch (e) {
      if (!current()) return;
      if (quiet) {
        setState(() => _roomsLoading = false);
        return;
      }
      setState(() {
        _roomsLoading = false;
        _roomsCaps = null;
        _rooms = const [];
        _errorDetail = context.sharedL10n.ng_bots_rooms_load_failed('$e');
      });
    }
  }

  Future<void> _loadRoutines(
    WorkspaceTarget target, {
    bool quiet = false,
  }) async {
    final bot = _routinesProfile;
    if (bot == null) return;
    final request = ++_routinesRequest;
    bool current() => request == _routinesRequest && _ownsRoutines(target, bot);
    setState(() => _routinesLoading = true);
    try {
      final result = await target.botRoutinesWithLegacyPause(bot);
      if (!current()) return;
      setState(() {
        _routines = result.jobs;
        _routinesScope = result.scoped;
        _routinesLoading = false;
      });
    } on WorkspaceException catch (e) {
      if (!current()) return;
      setState(() {
        _routinesLoading = false;
        _routines = const [];
        if (!quiet) {
          _errorDetail = context.sharedL10n.ng_bots_routines_load_failed(
            e.reason.name,
          );
        }
      });
    } catch (_) {
      if (!current()) return;
      setState(() => _routinesLoading = false);
    }
  }

  Future<void> _loadScreen(WorkspaceTarget target) async {
    final bot = _screenProfile;
    if (bot == null) return;
    final request = ++_screenRequest;
    bool current() => request == _screenRequest && _ownsScreen(target, bot);
    try {
      final status = await target.displayStatus(bot);
      if (!current()) return;
      setState(() {
        _display = status;
        _thumbnailSuppressed = false;
      });
      if (status.running) {
        await _refreshThumbnail(target, bot);
        if (!current()) return;
        _scheduleThumbnail(target, bot);
      } else {
        _cancelThumbnail();
      }
    } on WorkspaceException catch (e) {
      if (!current()) return;
      setState(() {
        _display = null;
        _errorDetail = context.sharedL10n.ng_bots_desktop_failed(e.reason.name);
      });
    } catch (_) {
      if (!current()) return;
      setState(() => _display = null);
    }
  }

  Future<void> _refreshThumbnail(WorkspaceTarget target, String bot) async {
    final request = ++_thumbnailRequest;
    try {
      final thumb = await target.displayThumbnail(bot);
      if (request != _thumbnailRequest || !_ownsScreen(target, bot)) return;
      setState(() {
        _thumbnail = thumb;
        _thumbnailSuppressed = thumb.suppressed != null;
        _showThumbnail(thumb.bytes);
      });
    } catch (_) {
      // Thumbnail poll must not spam errors; leave the last frame.
    }
  }

  void _scheduleThumbnail(WorkspaceTarget target, String bot) {
    _cancelThumbnail();
    _thumbnailTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_ownsScreen(target, bot)) {
        timer.cancel();
        return;
      }
      if (_tab == _BotsTab.screen) unawaited(_refreshThumbnail(target, bot));
    });
  }

  /// Runs one Bot Desktop action for the bot selected when it was tapped.
  /// [apply] only runs if that bot (and this gateway) is still the one shown
  /// when the reply arrives.
  Future<void> _screenAction<T>({
    required Future<T> Function(WorkspaceTarget target, String bot) send,
    required void Function(WorkspaceTarget target, String bot, T value) apply,
    required String failure,
  }) async {
    final target = _target;
    final bot = _screenProfile;
    if (target == null || bot == null) return;
    setState(() => _screenBusy = true);
    try {
      final value = await send(target, bot);
      if (!_ownsScreen(target, bot)) return;
      apply(target, bot, value);
    } catch (e) {
      if (_ownsScreen(target, bot)) _toast('$failure: $e');
    } finally {
      if (mounted) setState(() => _screenBusy = false);
    }
  }

  void _stopInstallWatch() {
    _installUnwatch?.call();
    _installUnwatch = null;
  }

  /// `display.install` only starts the package manager on the gateway host.
  /// Its output arrives as `display.install.log` events, its end as
  /// `display.install.done`, and its sudo prompt as a request this screen
  /// answers; all three are followed from before the call is sent.
  Future<void> _startInstalling() async {
    final target = _target;
    final bot = _screenProfile;
    if (target == null || bot == null || _install?.running == true) return;
    final profileKey = _display?.profileKey;
    final install = _BotInstall(bot);
    _stopInstallWatch();
    final unwatchLog = target.watchDisplayInstall(
      profileKey: profileKey,
      onLog: (line) {
        if (!mounted) return;
        setState(() {
          install.lines.add(line);
          if (install.lines.length > _BotInstall.keep) {
            install.lines.removeAt(0);
          }
        });
      },
      onDone: (code, status) => _installDone(target, install, code, status),
    );
    final unwatchSudo = target.answerDisplayInstallSudo(
      profileKey: profileKey,
      onAsked: (request) => unawaited(_askSudo(install, request)),
    );
    _installUnwatch = () {
      unwatchLog();
      unwatchSudo();
    };
    setState(() {
      _install = install;
      _screenBusy = true;
    });
    try {
      final result = await target.displayInstall(bot);
      if (!mounted) return;
      if (!result.started) {
        _installFailed(install, context.sharedL10n.ng_bots_install_not_started);
      } else if (result.command case final command?) {
        setState(() => install.lines.insert(0, '\$ $command'));
      }
    } catch (e) {
      _installFailed(
        install,
        context.sharedL10n.ng_bots_install_failed_error('$e'),
      );
    } finally {
      if (mounted) setState(() => _screenBusy = false);
    }
  }

  void _installFailed(_BotInstall install, String message) {
    if (identical(_install, install)) _stopInstallWatch();
    if (!mounted) return;
    setState(() {
      install.running = false;
      install.error = message;
    });
  }

  void _installDone(
    WorkspaceTarget target,
    _BotInstall install,
    int code,
    DisplayStatus? status,
  ) {
    if (code != 0 || status?.installed != true) {
      _installFailed(install, switch (code) {
        -1 => context.sharedL10n.ng_bots_install_cancelled,
        -2 => context.sharedL10n.ng_bots_install_no_sudo,
        _ => context.sharedL10n.ng_bots_install_exit_code('$code'),
      });
      return;
    }
    if (identical(_install, install)) _stopInstallWatch();
    if (!mounted) return;
    setState(() {
      install.running = false;
      if (identical(_install, install)) _install = null;
      if (_ownsScreen(target, install.bot)) _display = status;
    });
    _toast(context.sharedL10n.ng_bots_install_done(install.bot));
  }

  /// The gateway's sudo prompt for the install this screen started. The
  /// password is read from an obscured field and goes straight into the
  /// response to that one request: it is never stored, logged or put in any
  /// call's params. Cancelling answers empty, which the gateway reads as
  /// "skipped".
  Future<void> _askSudo(
    _BotInstall install,
    DisplayInstallSudoRequest request,
  ) async {
    if (!mounted) {
      request.skip();
      return;
    }
    final password = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SudoPasswordDialog(bot: install.bot),
    );
    if (password == null || password.isEmpty) {
      request.skip();
    } else {
      request.answer(password);
    }
  }

  Future<void> _startScreen() => _screenAction(
    send: (target, bot) => target.displayStart(bot),
    apply: (target, bot, status) {
      setState(() => _display = status);
      if (status.running) {
        unawaited(_refreshThumbnail(target, bot));
        _scheduleThumbnail(target, bot);
      }
    },
    failure: context.sharedL10n.ng_bots_start_failed,
  );

  Future<void> _stopScreen() async {
    final profile = _screenProfile;
    if (_target == null || profile == null) return;
    // The gateway refuses to stop a screen a person is driving unless told
    // to (methods_display.py); say so before asking.
    final humanHeld = _display?.lease.isAgent == false;
    final confirmed = await _confirm(
      title: context.sharedL10n.ng_bots_stop_title(profile),
      message: humanHeld
          ? context.sharedL10n.ng_bots_stop_human_held
          : context.sharedL10n.ng_bots_stop_body,
      confirmLabel: context.sharedL10n.ng_stop,
    );
    if (!confirmed || !mounted || _screenProfile != profile) return;
    await _screenAction(
      send: (target, bot) => target.displayStop(bot, force: humanHeld),
      apply: (target, bot, status) {
        _cancelThumbnail();
        setState(() => _display = status);
      },
      failure: context.sharedL10n.ng_bots_stop_refused,
    );
  }

  /// Take over = open the live viewer, then take the lease. Without a live
  /// viewer nothing is acquired; when the viewer closes, for any reason, the
  /// lease goes back.
  Future<void> _takeOverScreen() async {
    final l10n = context.sharedL10n;
    final target = _target;
    final profile = _screenProfile;
    if (target == null || profile == null || _session != null) return;
    setState(() => _screenBusy = true);
    BotDesktopSession? session;
    try {
      session = await BotDesktopSession.open(
        target,
        profile,
        connect: widget.displayConnector,
        reason: l10n.ng_bots_take_over_reason,
      );
      final foreground =
          WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (!mounted || !_ownsScreen(target, profile) || !foreground) {
        await session.close();
        return;
      }
      _session = session;
      session.addListener(_onSessionChanged);
      setState(() {
        _screenBusy = false;
        _display = _display?.copyWith(lease: session!.lease);
      });
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              BotDesktopViewerPage(session: session!, botName: profile),
        ),
      );
      // The viewer was closed: hand back.
      await _endSession(BotDesktopClose.handedBack);
    } catch (e) {
      await session?.close();
      if (_ownsScreen(target, profile)) {
        _toast(l10n.ng_bots_take_over_failed('$e'));
        unawaited(_loadScreen(target));
      }
    } finally {
      if (mounted && _screenBusy) setState(() => _screenBusy = false);
    }
  }

  /// The way out when a lease outlived its viewer (a crash, a dropped link,
  /// another device): give the screen back to the bot.
  Future<void> _forceHandBack() async {
    final profile = _screenProfile;
    if (_target == null || profile == null) return;
    final confirmed = await _confirm(
      title: context.sharedL10n.ng_bots_force_hand_back_title(profile),
      message: context.sharedL10n.ng_bots_force_hand_back_body,
      confirmLabel: context.sharedL10n.ng_bots_hand_back,
    );
    if (!confirmed || !mounted || _screenProfile != profile) return;
    await _screenAction(
      send: (target, bot) => target.displayLeaseRelease(bot, force: true),
      apply: (target, bot, lease) =>
          setState(() => _display = _display?.copyWith(lease: lease)),
      failure: context.sharedL10n.ng_bots_hand_back_failed,
    );
  }

  Future<void> _switchSandboxImage() async {
    final profile = _screenProfile;
    if (_target == null || profile == null) return;
    final pending = _display?.imageSwitch;
    final confirmed = await _confirm(
      title: context.sharedL10n.ng_bots_adopt_title,
      message: context.sharedL10n.ng_bots_adopt_body(
        profile,
        '${pending?['current_image'] ?? '?'}',
        '${pending?['target_image'] ?? '?'}',
      ),
      confirmLabel: context.sharedL10n.ng_bots_adopt_image,
    );
    if (!confirmed || !mounted || _screenProfile != profile) return;
    await _screenAction(
      send: (target, bot) =>
          target.displaySwitchSandboxImage(bot, approve: true),
      apply: (target, bot, status) => setState(() => _display = status),
      failure: context.sharedL10n.ng_bots_image_switch_failed,
    );
  }

  Future<void> _keepCurrentImage() => _screenAction(
    send: (target, bot) =>
        target.displaySwitchSandboxImage(bot, approve: false),
    apply: (target, bot, status) => setState(() => _display = status),
    failure: context.sharedL10n.ng_bots_keep_refused,
  );

  /// Asks before stopping, replacing or removing something a bot is using.
  /// False on Cancel or dismissal: the caller then sends nothing.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('bots-confirm-dialog'),
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            key: const Key('bots-confirm-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.sharedL10n.cancel),
          ),
          FilledButton(
            key: const Key('bots-confirm-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// What an agent is, in a line: its role when that is short, and its
  /// model.
  String _agentLine(BotRosterProfile bot) =>
      botAgentLine(bot, noModelLabel: context.sharedL10n.ng_bots_no_model);

  BotChatPage _chatPage(
    BotRosterProfile bot,
    CanonicalChat chat, {
    bool embedded = false,
  }) => buildBotChatPage(
    connection: widget.connection,
    bot: bot,
    storedId: chat.sessionId,
    title: botCanonicalChatTitle,
    subtitle: _agentLine(bot),
    faceAt: (size) => _face(bot, size, keyed: false),
    embedded: embedded,
    gatewayFactory: widget.chatGatewayFactory,
  );

  void _openCanonicalChat(BotRosterProfile bot) {
    unawaited(() async {
      final opened = await openBotCanonicalChat(
        context: context,
        resolveTarget: _bound,
        stillCurrent: _owns,
        connection: widget.connection,
        bot: bot,
        subtitle: _agentLine(bot),
        faceAt: (size) => _face(bot, size, keyed: false),
        openPage: widget.openBotChat,
        gatewayFactory: widget.chatGatewayFactory,
        onError: _toast,
      );
      if (opened && mounted) setState(() {});
    }());
  }

  /// Wide layouts: opens the agent's chat beside the roster, with its
  /// routines in the overview.
  Future<void> _selectAgent(BotRosterProfile bot) async {
    final request = ++_paneRequest;
    final l10n = context.sharedL10n;
    setState(() {
      _tab = _BotsTab.roster;
      _selected = bot.name;
      _panePage = null;
      _paneError = null;
      _paneLoading = true;
      if (_routinesProfile != bot.name) {
        _routinesProfile = bot.name;
        _routines = const [];
        _routinesScope = null;
      }
    });
    bool current(WorkspaceTarget target) =>
        _owns(target) && request == _paneRequest;
    try {
      final target = await _bound();
      if (!mounted || request != _paneRequest) return;
      unawaited(_loadRoutines(target, quiet: true));
      final chat = await target.resolveCanonicalChat(bot.name);
      if (!mounted || !current(target)) return;
      final open = widget.openBotChat;
      if (open != null) {
        setState(() => _paneLoading = false);
        await open(context, _chatPage(bot, chat));
        return;
      }
      setState(() {
        _panePage = _chatPage(bot, chat, embedded: true);
        _paneLoading = false;
      });
    } on WorkspaceException catch (e) {
      if (!mounted || request != _paneRequest) return;
      setState(() {
        _paneLoading = false;
        _paneError = l10n.ng_bots_chat_open_failed(e.reason.name);
      });
    } catch (e) {
      if (!mounted || request != _paneRequest) return;
      setState(() {
        _paneLoading = false;
        _paneError = l10n.ng_bots_chat_open_failed('$e');
      });
    }
  }

  /// Two panes from this width (the roster and a chat), three from
  /// [_overviewWidth] (and the agent's overview).
  static const double _wideWidth = 1024;
  static const double _overviewWidth = 1240;

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 480;
    final c = NgColors.of(context);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < _wideWidth) {
              return Column(
                children: [
                  _header(),
                  _tabs(),
                  Expanded(child: _guard(() => _tabView(isNarrow))),
                ],
              );
            }
            final selected = _selectedBot;
            final onRoster = _tab == _BotsTab.roster;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 340,
                  child: Column(
                    children: [
                      _header(),
                      _tabs(),
                      Expanded(
                        child: _guard(
                          () => _rosterView(isNarrow, side: true),
                          banner: false,
                        ),
                      ),
                    ],
                  ),
                ),
                VerticalDivider(width: 1, color: c.stroke),
                Expanded(
                  child: onRoster
                      ? _guard(_chatPane, quiet: true)
                      : _guard(() => _tabView(isNarrow), quiet: true),
                ),
                if (onRoster &&
                    selected != null &&
                    box.maxWidth >= _overviewWidth) ...[
                  VerticalDivider(width: 1, color: c.stroke),
                  SizedBox(width: 280, child: _overviewPane(selected)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  BotRosterProfile? get _selectedBot {
    final name = _selected;
    if (name == null) return null;
    for (final bot in _roster) {
      if (bot.name == name) return bot;
    }
    return null;
  }

  Widget _header() {
    final l10n = context.sharedL10n;
    final taskTarget = _target;
    return AgentsHeader(
      title: l10n.ng_agents,
      subtitle: [
        if (!_loading && _failure == null) l10n.ng_agents_count(_roster.length),
        widget.connection.label,
      ].join(' · '),
      onBack: Navigator.of(context).canPop()
          ? () => Navigator.of(context).maybePop()
          : null,
      actions: [
        if (taskTarget != null)
          GroupTaskActions(
            connectionId: widget.connection.id,
            resolveTarget: () async => taskTarget,
            isCurrent: (target) => !_activityPaused && _owns(target),
          ),
        if (_botModeProtocol)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Tooltip(
              message: l10n.ng_bots_protocol_tooltip,
              child: const Icon(Icons.auto_awesome_outlined, size: 18),
            ),
          ),
        IconButton(
          tooltip: l10n.refresh,
          icon: const Icon(Icons.refresh),
          onPressed: () => unawaited(_load()),
        ),
        AgentsPlusButton(
          key: const Key('bots-new-bot'),
          tooltip: l10n.ng_bots_new_bot,
          onPressed: _target == null ? null : _openNewBot,
        ),
      ],
    );
  }

  List<(_BotsTab, String, IconData)> get _tabSpecs => [
    (_BotsTab.roster, context.sharedL10n.ng_agents, Icons.people_outline),
    (
      _BotsTab.rooms,
      context.sharedL10n.ng_bots_tab_rooms,
      Icons.groups_outlined,
    ),
    (
      _BotsTab.routines,
      context.sharedL10n.ng_bots_tab_routines,
      Icons.schedule_outlined,
    ),
    (
      _BotsTab.screen,
      context.sharedL10n.ng_bots_tab_screen,
      Icons.desktop_windows_outlined,
    ),
  ];

  Widget _tabs() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
    child: AgentsSegments<_BotsTab>(
      key: const Key('bots-tabs'),
      segments: _tabSpecs,
      selected: _tab,
      onChanged: _onTabChanged,
    ),
  );

  void _onTabChanged(_BotsTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    final target = _target;
    if (target == null) return;
    switch (tab) {
      case _BotsTab.rooms:
        unawaited(_loadRooms(target));
      case _BotsTab.routines:
        _routinesProfile ??= _screenProfile;
        unawaited(_loadRoutines(target));
      case _BotsTab.screen:
        _screenProfile ??= _roster.firstOrNull?.name;
        unawaited(_loadScreen(target));
      case _BotsTab.roster:
        break;
    }
  }

  /// [content] once the roster is read; until then the spinner, or what
  /// went wrong. A [quiet] guard shows neither (another pane already does).
  Widget _guard(
    Widget Function() content, {
    bool banner = true,
    bool quiet = false,
  }) {
    if (quiet && (_loading || _failure != null)) return const SizedBox();
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failure != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.sharedL10n.ng_bots_unavailable(_failure!.name),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _failure == WorkspaceFailure.stale
                    ? context.sharedL10n.ng_bots_account_changed
                    : context.sharedL10n.ng_bots_try_refresh,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => unawaited(_load()),
                child: Text(context.sharedL10n.refresh),
              ),
            ],
          ),
        ),
      );
    }
    final message = banner && !quiet ? _errorDetail : null;
    return Column(
      children: [
        if (message != null)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.sharedL10n.ng_dismiss,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _errorDetail = null),
                  ),
                ],
              ),
            ),
          ),
        Expanded(child: content()),
      ],
    );
  }

  Widget _tabView(bool isNarrow) => switch (_tab) {
    _BotsTab.roster => _rosterView(isNarrow),
    _BotsTab.rooms => _roomsView(),
    _BotsTab.screen => _screenView(isNarrow),
    _BotsTab.routines => _routinesView(isNarrow),
  };

  // ── Roster ────────────────────────────────────────────────────────────

  /// The roster narrowed by the search field, as Desktop's filterBots.
  List<BotRosterProfile> get _visibleRoster =>
      filterBotRoster(_roster, _search);

  Widget _rosterView(bool isNarrow, {bool side = false}) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final rooms = _search.isEmpty
        ? [
            for (final room in _rooms)
              if (!room.disbanded) room,
          ]
        : const <RoomSummary>[];
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: NgType.bodySmall.copyWith(color: c.text),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: l10n.ng_bots_search,
                    filled: true,
                    fillColor: c.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(NgRadii.sm + 2),
                      borderSide: BorderSide(color: c.stroke),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(NgRadii.sm + 2),
                      borderSide: BorderSide(color: c.stroke),
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const Key('bots-new-section'),
                tooltip: l10n.ng_bots_section_new,
                icon: const Icon(Icons.create_new_folder_outlined),
                onPressed: _target == null
                    ? null
                    : () => unawaited(_newSection()),
              ),
            ],
          ),
        ),
        if (rooms.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 4),
            child: AgentsSectionLabel(
              l10n.ng_bots_tab_rooms,
              key: const Key('bots-roster-rooms'),
            ),
          ),
          for (final room in rooms) _roomRow(room, side: side),
        ],
        if (_visibleRoster.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Center(
              child: Text(
                l10n.ng_bots_none_found,
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
            ),
          ),
        // Without sections, and with rooms above, the agents get a heading
        // of their own.
        if (_sections.isEmpty && rooms.isNotEmpty && _visibleRoster.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 4),
            child: AgentsSectionLabel(l10n.ng_agents),
          ),
        ..._rosterRows(side: side),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Text(
            _installId != null
                ? l10n.ng_bots_install_id(_installId!, '$_botModeProtocol')
                : l10n.ng_bots_protocol_note,
            style: NgType.caption.copyWith(color: c.text3),
          ),
        ),
      ],
    );
  }

  /// A room in the roster: its medallion (custom picture or members in a
  /// circle), name, member count, and settings overflow / long-press.
  Widget _roomRow(RoomSummary room, {bool side = false}) {
    final l10n = context.sharedL10n;
    final size = side ? 32.0 : 38.0;
    final updated = room.updatedAt;
    return AgentRow(
      key: Key('bots-roster-room-${room.roomId}'),
      face: RoomMedallion(
        key: Key('bots-room-medallion-${room.roomId}'),
        members: room.members,
        roster: _roster,
        avatarOf: _avatarOf,
        localPantheon: _localPantheon,
        customImage: _roomImages[room.roomId],
        size: size,
        semanticLabel: room.name,
      ),
      name: room.name,
      subtitle: l10n.ng_bots_member_count(room.members.length),
      when: updated != null && updated > 0
          ? ngAgo(DateTime.fromMillisecondsSinceEpoch((updated * 1000).round()))
          : '',
      onTap: () => _openRoom(room),
      onLongPress: () => unawaited(_openRoomSettings(room)),
      trailing: PopupMenuButton<String>(
        key: Key('bots-room-menu-${room.roomId}'),
        tooltip: l10n.ng_room_options(room.name),
        onSelected: (action) {
          if (action == 'settings') {
            unawaited(_openRoomSettings(room));
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem<String>(
            key: Key('bots-room-settings-${room.roomId}'),
            value: 'settings',
            child: Text(l10n.ng_room_settings),
          ),
        ],
      ),
    );
  }

  /// The roster in Desktop's order (pinned, then newest activity), grouped
  /// into sections when there are any: sections in their order, then
  /// Unassigned. A search looks in every section and opens them all.
  List<Widget> _rosterRows({bool side = false}) {
    final rows = sortBotRoster(_visibleRoster);
    if (_sections.isEmpty) {
      return [for (final bot in rows) _botCard(bot, side: side)];
    }
    final searching = _search.isNotEmpty;
    final l10n = context.sharedL10n;
    return [
      for (final block in groupBotsBySection(rows, _sections))
        // An empty Unassigned is not worth a heading; an empty section is
        // somewhere the user made.
        if (block.rows.isNotEmpty || block.id != null) ...[
          _sectionHeader(block, searching),
          if (searching || !_collapsed.contains(block.key))
            if (block.rows.isEmpty)
              Padding(
                key: Key('bots-section-empty-${block.id}'),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  l10n.ng_bots_section_empty,
                  style: NgType.caption.copyWith(
                    color: NgColors.of(context).text3,
                  ),
                ),
              )
            else
              for (final bot in block.rows) _botCard(bot, side: side),
        ],
    ];
  }

  Widget _sectionHeader(BotSectionBlock block, bool searching) {
    final l10n = context.sharedL10n;
    final id = block.id;
    final name = id == null ? l10n.ng_bots_section_unassigned : block.name;
    final collapsed = !searching && _collapsed.contains(block.key);
    final order = _sections.indexWhere((s) => s.id == id);
    return Semantics(
      button: true,
      expanded: !collapsed,
      label: l10n.ng_bots_section_toggle(name),
      child: InkWell(
        key: Key('bots-section-${id ?? 'unassigned'}'),
        onTap: searching
            ? null
            : () => setState(() {
                if (!_collapsed.remove(block.key)) _collapsed.add(block.key);
              }),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 0, 0),
          child: Row(
            children: [
              Icon(
                collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 18,
                color: NgColors.of(context).text3,
              ),
              const SizedBox(width: 2),
              Expanded(child: AgentsSectionLabel(name)),
              Text(
                '${block.rows.length}',
                style: NgType.caption.copyWith(
                  color: NgColors.of(context).text3,
                ),
              ),
              if (id != null)
                PopupMenuButton<String>(
                  key: Key('bots-section-menu-$id'),
                  tooltip: l10n.ng_bots_section_options(name),
                  onSelected: (action) {
                    final section = _sections.firstWhere((s) => s.id == id);
                    switch (action) {
                      case 'rename':
                        unawaited(_renameSection(section));
                      case 'up':
                        _moveSection(id, -1);
                      case 'down':
                        _moveSection(id, 1);
                      case 'delete':
                        unawaited(_deleteSection(section));
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: const Key('bots-section-rename'),
                      value: 'rename',
                      child: Text(l10n.ng_bots_section_rename),
                    ),
                    PopupMenuItem(
                      key: const Key('bots-section-up'),
                      value: 'up',
                      enabled: order > 0,
                      child: Text(l10n.ng_bots_section_move_up),
                    ),
                    PopupMenuItem(
                      key: const Key('bots-section-down'),
                      value: 'down',
                      enabled: order >= 0 && order < _sections.length - 1,
                      child: Text(l10n.ng_bots_section_move_down),
                    ),
                    PopupMenuItem(
                      key: const Key('bots-section-delete'),
                      value: 'delete',
                      child: Text(l10n.ng_bots_section_delete),
                    ),
                  ],
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }

  /// A roster row, after the approved mock-up: the face, the name, what the
  /// agent is, the latest line from its chat and when it was last active.
  /// A tap opens its chat; a long press, or the menu, opens its details.
  Widget _botCard(BotRosterProfile bot, {bool side = false}) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final preview = bot.activityPreview?.trim() ?? '';
    final when = bot.lastActive > 0
        ? ngAgo(
            DateTime.fromMillisecondsSinceEpoch(
              (bot.lastActive * 1000).round(),
            ),
          )
        : '';
    return KeyedSubtree(
      key: Key('bots-row-${bot.name}'),
      child: AgentRow(
        face: _face(bot, side ? 32 : 38),
        name: bot.title,
        subtitle: _agentLine(bot),
        preview: preview.isEmpty ? null : preview,
        when: when,
        selected: side && _selected == bot.name,
        onTap: side
            ? () => unawaited(_selectAgent(bot))
            : () => _openCanonicalChat(bot),
        onLongPress: () => _openRosterDetail(bot),
        trailing: PopupMenuButton<String>(
          key: Key('bots-row-menu-${bot.name}'),
          tooltip: l10n.ng_bots_bot_actions(bot.title),
          icon: Icon(Icons.more_vert, size: 20, color: c.text3),
          onSelected: (action) => switch (action) {
            'details' => _openRosterDetail(bot),
            'avatar' => unawaited(_changeAvatar(bot)),
            'bubble' => unawaited(_toggleBubblePin(bot)),
            'edit' => _openEditProfile(bot),
            _ => unawaited(_openMoveTo(bot)),
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              key: const Key('bots-row-details'),
              value: 'details',
              child: Text(l10n.ng_agents_details),
            ),
            PopupMenuItem(
              key: const Key('bots-row-avatar'),
              value: 'avatar',
              child: Text(l10n.ng_pantheon_change),
            ),
            if (supportsAgentBubbles)
              PopupMenuItem(
                key: const Key('bots-row-bubble'),
                value: 'bubble',
                child: Text(
                  AgentBubblesPrefs.instance.isPinned(bot.name)
                      ? l10n.ng_bubbles_unpin
                      : l10n.ng_bubbles_pin,
                ),
              ),
            PopupMenuItem(
              key: const Key('bots-row-edit'),
              value: 'edit',
              child: Text(l10n.ng_bots_edit_profile),
            ),
            PopupMenuItem(
              key: const Key('bots-row-move'),
              value: 'move',
              child: Text(l10n.ng_bots_section_move_to),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleBubblePin(BotRosterProfile bot) async {
    final prefs = AgentBubblesPrefs.instance;
    if (!prefs.loaded) await prefs.load();
    final wasPinned = prefs.isPinned(bot.name);
    final ok = await prefs.setPinned(bot.name, !wasPinned);
    AgentBubblesController.instance.updateRoster(
      _roster,
      pantheonOf: _pantheonOf,
    );
    if (!mounted) return;
    setState(() {});
    if (!ok) {
      _toast(context.sharedL10n.ng_bubbles_pin_limit(maxPinnedAgentBubbles));
    } else {
      _toast(
        wasPinned
            ? context.sharedL10n.ng_bubbles_unpinned_toast(bot.title)
            : context.sharedL10n.ng_bubbles_pinned_toast(bot.title),
      );
    }
  }

  /// What draws the agent's face: "Athena · Your theme"; null for a
  /// picture of its own.
  String? _avatarLine(BotRosterProfile bot) {
    if (botShowsPicture(bot, _avatarOf(bot))) return null;
    final look = _pantheonOf(bot);
    final l10n = context.sharedL10n;
    return [
      (pantheonGod(look.god) ?? pantheonGods.first).name,
      look.tone == pantheonToneMono
          ? l10n.ng_pantheon_tone_mono
          : l10n.ng_pantheon_tone_theme,
    ].join(' · ');
  }

  List<(String, String)> _agentFacts(BotRosterProfile bot) {
    final l10n = context.sharedL10n;
    return [
      (l10n.ng_gateway_2, widget.connection.label),
      (
        l10n.ng_model,
        [
          bot.model.isNotEmpty ? bot.model : l10n.ng_bots_no_model,
          if (bot.provider.isNotEmpty) bot.provider,
        ].join(' · '),
      ),
      (l10n.ng_skills, '${bot.skillCount}'),
      (l10n.ng_bots_field_name, '@${bot.handle}'),
    ];
  }

  void _showScreenOf(BotRosterProfile bot) {
    setState(() {
      _screenProfile = bot.name;
      _tab = _BotsTab.screen;
    });
    final target = _target;
    if (target != null) unawaited(_loadScreen(target));
  }

  /// The middle pane of a wide layout: the selected agent's chat.
  Widget _chatPane() {
    final c = NgColors.of(context);
    final page = _panePage;
    if (page != null && _selectedBot != null) return page;
    final error = _paneError;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _paneLoading
            ? const CircularProgressIndicator()
            : Text(
                error ?? context.sharedL10n.ng_agents_pick,
                key: const Key('bots-pane-empty'),
                textAlign: TextAlign.center,
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
      ),
    );
  }

  /// The right-hand pane of the widest layout: the selected agent, its
  /// facts and its routines.
  Widget _overviewPane(BotRosterProfile bot) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final mine = _routinesProfile == bot.name;
    return SingleChildScrollView(
      key: const Key('bots-overview'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: AgentOverview(
        face: _face(bot, 76, keyed: false),
        name: bot.title,
        avatarLine: _avatarLine(bot),
        changeAvatarLabel: l10n.ng_pantheon_change,
        onChangeAvatar: () => unawaited(_changeAvatar(bot)),
        description: bot.description,
        factsTitle: l10n.ng_agents_details,
        facts: _agentFacts(bot),
        children: [
          const SizedBox(height: 16),
          AgentsSectionLabel(l10n.ng_bots_tab_routines),
          const SizedBox(height: 4),
          if (mine && _routinesLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (mine)
            for (final job in _routines)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title.isNotEmpty ? job.title : job.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text),
                        ),
                        if (job.schedule.isNotEmpty)
                          Text(
                            job.schedule,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.caption.copyWith(
                              color: c.text3,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Switch(
                    value: job.enabled,
                    onChanged: _routinesLoading
                        ? null
                        : (on) => unawaited(
                            _routineAction(on ? 'resume' : 'pause', job),
                          ),
                  ),
                ],
              ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('bots-overview-new-routine'),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.ng_bots_new_routine),
              onPressed: mine && !_routinesLoading ? _openRoutineDialog : null,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('bots-edit-profile'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(l10n.ng_bots_edit_profile),
            onPressed: () => _openEditProfile(bot),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.desktop_windows_outlined),
            label: Text(l10n.ng_bots_desktop),
            onPressed: () => _showScreenOf(bot),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('bots-cross-gateway-relay'),
            icon: const Icon(Icons.hub_outlined),
            label: Text(l10n.ng_h1xm_bots_relay_action),
            onPressed: () => _openCrossGatewayRelaySheet(bot),
          ),
        ],
      ),
    );
  }

  void _openCrossGatewayRelaySheet(BotRosterProfile bot) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NgColors.of(context).sheet,
      builder: (_) => CrossGatewayBotRelaySheet(
        homeOwner: widget.owner,
        homeRoute: widget.route,
        homeConnection: widget.connection,
        senderBot: bot,
        peerConnectionsLoader: _loadPeerConnections,
        openPeerSession: widget.openPeerSession,
        onOpenLocalTeammate: (targetProfile) {
          final match = _roster
              .where((b) => b.name == targetProfile)
              .firstOrNull;
          if (match != null) {
            Navigator.of(context).pop();
            _openCanonicalChat(match);
          }
        },
      ),
    );
  }

  void _openRosterDetail(BotRosterProfile bot) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NgColors.of(context).sheet,
      builder: (sheetContext) => _RosterDetailSheet(
        bot: bot,
        face: _face(bot, 76, keyed: false),
        avatarLine: _avatarLine(bot),
        facts: _agentFacts(bot),
        onChangeAvatar: () {
          Navigator.of(sheetContext).pop();
          unawaited(_changeAvatar(bot));
        },
        onEditProfile: () {
          Navigator.of(sheetContext).pop();
          _openEditProfile(bot);
        },
        onOpenChat: () {
          Navigator.of(sheetContext).pop();
          _openCanonicalChat(bot);
        },
        onOpenRoutines: () {
          Navigator.of(sheetContext).pop();
          setState(() {
            _routinesProfile = bot.name;
            _tab = _BotsTab.routines;
          });
          final target = _target;
          if (target != null) unawaited(_loadRoutines(target));
        },
        onOpenScreen: () {
          Navigator.of(sheetContext).pop();
          _showScreenOf(bot);
        },
        onOpenCrossGatewayRelay: () {
          Navigator.of(sheetContext).pop();
          _openCrossGatewayRelaySheet(bot);
        },
      ),
    );
  }

  // ── Rooms ─────────────────────────────────────────────────────────────

  Widget _roomsView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_roomsCaps != null) _roomsStatusCard(_roomsCaps!),
        _roomsCreateRow(),
        const SizedBox(height: 12),
        if (_roomsLoading)
          const Center(child: CircularProgressIndicator())
        else if (_rooms.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(child: Text(context.sharedL10n.ng_bots_no_rooms)),
          ),
        for (final room in _rooms)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              key: Key('bots-rooms-tile-${room.roomId}'),
              leading: room.disbanded
                  ? const Icon(Icons.block)
                  : RoomMedallion(
                      key: Key('bots-rooms-medallion-${room.roomId}'),
                      members: room.members,
                      roster: _roster,
                      avatarOf: _avatarOf,
                      localPantheon: _localPantheon,
                      customImage: _roomImages[room.roomId],
                      size: 40,
                      semanticLabel: room.name,
                    ),
              title: Text(room.name),
              subtitle: Text(
                [
                  context.sharedL10n.ng_bots_member_count(room.members.length),
                  if (room.disbanded) context.sharedL10n.ng_bots_room_disbanded,
                  if (room.adopted) context.sharedL10n.ng_bots_room_adopted,
                ].join(' · '),
              ),
              trailing: PopupMenuButton<String>(
                key: Key('bots-rooms-tile-menu-${room.roomId}'),
                tooltip: context.sharedL10n.ng_room_options(room.name),
                onSelected: (action) {
                  if (action == 'settings') {
                    unawaited(_openRoomSettings(room));
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    key: Key('bots-rooms-tile-settings-${room.roomId}'),
                    value: 'settings',
                    child: Text(context.sharedL10n.ng_room_settings),
                  ),
                ],
              ),
              onTap: () => _openRoom(room),
              onLongPress: () => unawaited(_openRoomSettings(room)),
            ),
          ),
      ],
    );
  }

  Widget _roomsStatusCard(RoomCapabilities caps) {
    final driver = caps.driver;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(driver ? Icons.hub : Icons.desktop_windows_outlined),
        title: Text(
          driver
              ? context.sharedL10n.ng_bots_rooms_gateway
              : context.sharedL10n.ng_bots_rooms_desktop,
        ),
        subtitle: Text(
          driver
              ? context.sharedL10n.ng_bots_rooms_gateway_body(
                  caps.methods.join(', '),
                )
              : (caps.persistentProcess
                    ? context.sharedL10n.ng_bots_rooms_no_seat
                    : context.sharedL10n.ng_bots_rooms_fallback),
        ),
        trailing: Text(
          'v${caps.protocolVersion}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }

  Widget _roomsCreateRow() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _roster.isEmpty ? null : () => _openCreateRoomSheet(),
            child: Text(context.sharedL10n.ng_bots_create_room),
          ),
        ),
        IconButton(
          tooltip: context.sharedL10n.ng_bots_refresh_rooms,
          icon: const Icon(Icons.refresh),
          onPressed: () {
            final target = _target;
            if (target != null) unawaited(_loadRooms(target, force: true));
          },
        ),
      ],
    );
  }

  void _openCreateRoomSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateRoomSheet(
        roster: _roster,
        capabilities: _roomsCaps,
        avatarOf: _avatarOf,
        localPantheon: _localPantheon,
        pickAvatarImage: widget.pickAvatarImage,
        homeConnection: widget.connection,
        peerConnectionsLoader: _loadPeerConnections,
        openPeerSession: widget.openPeerSession,
        onCreate: _createRoom,
      ),
    );
  }

  Future<String?> _createRoom(CreateRoomDraft draft) async {
    final l10n = context.sharedL10n;
    final target = _target;
    if (target == null || !_owns(target)) {
      return l10n.ng_bots_room_refused(WorkspaceFailure.stale.name);
    }
    RoomSummary created;
    var unjoinedPeers = const <UnjoinedPeerFailure>[];
    try {
      if (draft.peerBots.isNotEmpty) {
        final coordinator = CrossMachineRoomCoordinator(
          homeConnection: widget.connection,
          openPeerSession: widget.openPeerSession,
        );
        final res = await coordinator.createRoomWithPeers(
          homeTarget: target,
          name: draft.name,
          localMembers: draft.members,
          peerBots: draft.peerBots,
          intent: _peerCreateIntent,
        );
        created = res.room;
        unjoinedPeers = res.unjoined;
      } else {
        created = await target.roomCreate(
          roomId: draft.roomId,
          name: draft.name,
          members: draft.members,
        );
      }
    } on RoomRefusal catch (e) {
      if (!_owns(target)) return null;
      return e.message;
    } on WorkspaceException catch (e) {
      if (!_owns(target)) return null;
      return l10n.ng_bots_room_refused(e.reason.name);
    } catch (e) {
      if (!_owns(target)) return null;
      return l10n.ng_bots_room_failed('$e');
    }
    if (!_owns(target)) return null;

    final customDataUrl = draft.customImageDataUrl;
    if (customDataUrl != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await RoomImageStore.save(
          prefs,
          widget.connection.id,
          created.roomId,
          customDataUrl,
        );
      } catch (_) {
        // The room is already created on the server; local image save failure
        // should not lose it.
      }
      if (!_owns(target)) return null;
    }

    String? contextError;
    if (draft.hasContext && (_roomsCaps?.supports('groups.context') ?? false)) {
      try {
        await target.roomContext(
          created.roomId,
          eventId: const Uuid().v4(),
          purpose: draft.purpose.trim(),
          notes: draft.notes.trim(),
          routing: draft.routing,
          leadMemberId: draft.routing == 'lead' ? draft.leadMemberId : '',
        );
      } on RoomRefusal catch (e) {
        if (!_owns(target)) return null;
        contextError = e.message;
      } on WorkspaceException catch (e) {
        if (!_owns(target)) return null;
        contextError = l10n.ng_bots_room_refused(e.reason.name);
      } catch (e) {
        if (!_owns(target)) return null;
        contextError = '$e';
      }
      if (!_owns(target)) return null;
    }

    unawaited(_loadRooms(target, quiet: true));
    final unjoinedBanner = unjoinedPeers.isEmpty
        ? null
        : l10n.ng_h1xm_peer_created_unjoined(
            unjoinedPeers.map((u) => u.member.title).join(', '),
          );
    final banner = [
      ?unjoinedBanner,
      if (contextError != null)
        l10n.ng_room_context_create_failed(contextError),
    ].join(' ');
    if (banner.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_owns(target)) return;
        _openRoom(created, initialBanner: banner);
      });
    } else {
      _toast(l10n.ng_bots_room_created);
    }
    return null;
  }

  Future<void> _openRoomSettings(RoomSummary room) async {
    final target = _target;
    final result = await Navigator.of(context).push<RoomSettingsResult>(
      MaterialPageRoute<RoomSettingsResult>(
        builder: (_) => RoomSettingsScreen(
          owner: widget.owner,
          route: widget.route,
          connection: widget.connection,
          room: room,
          initialCapabilities: _roomsCaps,
          roster: _roster,
          avatars: _avatars,
          localPantheon: _localPantheon,
          pickAvatarImage: widget.pickAvatarImage,
        ),
      ),
    );
    if (!mounted) return;
    if (result?.disbanded == true) {
      _toast(context.sharedL10n.ng_room_disbanded);
    }
    if (target != null && _owns(target)) {
      unawaited(_loadRooms(target, quiet: true));
    }
    unawaited(_loadRoomImages());
  }

  void _openRoom(RoomSummary room, {String? initialBanner}) {
    if (widget.onOpenRoom != null) {
      widget.onOpenRoom!(room, initialBanner: initialBanner);
      return;
    }
    final target = _target;
    unawaited(
      openBotRoom(
        context: context,
        owner: widget.owner,
        route: widget.route,
        connection: widget.connection,
        room: room,
        roster: _roster,
        avatars: _avatars,
        localPantheon: _localPantheon,
        pickAvatarImage: widget.pickAvatarImage,
        peerConnectionsLoader: _loadPeerConnections,
        openPeerSession: widget.openPeerSession,
        initialBanner: initialBanner,
      ).then((disbanded) {
        if (!mounted) return;
        if (disbanded == true) {
          _toast(context.sharedL10n.ng_room_disbanded);
        }
        if (target != null && _owns(target)) {
          unawaited(_loadRooms(target, quiet: true));
        }
        unawaited(_loadRoomImages());
      }),
    );
  }

  // ── Screen (Bot Desktop) ────────────────────────────────────────────────

  Widget _screenView(bool isNarrow) {
    final profiles = _roster.map((p) => p.name).toList();
    final selected = _screenProfile;
    final status = _display;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: profiles.contains(selected) ? selected : null,
          items: [
            for (final n in profiles)
              DropdownMenuItem(
                value: n,
                child: Text(n, overflow: TextOverflow.ellipsis),
              ),
          ],
          decoration: InputDecoration(
            labelText: context.sharedL10n.ng_bots_bot,
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (n) {
            if (n == null || n == _screenProfile) return;
            _cancelThumbnail();
            setState(() {
              _screenProfile = n;
              _display = null;
              _thumbnail = null;
              _showThumbnail(null);
              _thumbnailSuppressed = false;
            });
            final target = _target;
            if (target != null) unawaited(_loadScreen(target));
          },
        ),
        const SizedBox(height: 12),
        if (status == null && !_screenBusy)
          Card(
            child: ListTile(
              title: Text(context.sharedL10n.ng_bots_screen_unavailable),
              subtitle: Text(
                context.sharedL10n.ng_bots_screen_unavailable_body,
              ),
            ),
          ),
        if (status != null) _displayCard(status),
        if (_install case final install? when install.bot == selected)
          _installCard(install),
        if (status != null) _screenControls(status),
        if (status?.running == true) _thumbnailCard(),
        const SizedBox(height: 12),
        Text(
          context.sharedL10n.ng_bots_take_over_note,
          style: TextStyle(fontSize: 12, color: HermesTokens.of(context).muted),
        ),
      ],
    );
  }

  Widget _displayCard(DisplayStatus status) {
    final unsupported = !status.supported;
    final installed = status.installed;
    final blocked = status.blocker;
    final imageSwitch = status.imageSwitch;
    return Card(
      child: ListTile(
        leading: Icon(
          unsupported
              ? Icons.block_outlined
              : installed
              ? (status.running
                    ? Icons.desktop_windows
                    : Icons.desktop_windows_outlined)
              : Icons.download_outlined,
        ),
        title: Text(
          !unsupported
              ? installed
                    ? status.running
                          ? context.sharedL10n.ng_running
                          : context.sharedL10n.ng_stopped
                    : context.sharedL10n.ng_bots_not_installed
              : context.sharedL10n.ng_bots_unsupported_host,
        ),
        subtitle: Text(
          [
            if (installed)
              '${status.geometry} · ${_displayPlacementLabel(context.sharedL10n, status.placement)}',
            if (status.pid != null)
              context.sharedL10n.ng_bots_pid('${status.pid}'),
            if (status.missing.isNotEmpty)
              context.sharedL10n.ng_bots_missing(status.missing.join(', ')),
            if (blocked != null) context.sharedL10n.ng_bots_blocked(blocked),
            if (!unsupported && !installed && status.missing.isEmpty)
              context.sharedL10n.ng_bots_no_switch,
            if (imageSwitch != null)
              context.sharedL10n.ng_bots_switch_image(
                '${imageSwitch['current_image'] ?? '?'}',
                '${imageSwitch['target_image'] ?? '?'}',
              ),
            if (status.running)
              status.lease.isAgent
                  ? context.sharedL10n.ng_bots_bot_in_control
                  : context.sharedL10n.ng_bots_person_in_control,
          ].join(' · '),
        ),
      ),
    );
  }

  Widget _installCard(_BotInstall install) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('bots-install-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              install.running
                  ? context.sharedL10n.ng_bots_installing
                  : context.sharedL10n.ng_bots_install_unfinished,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (install.running)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (install.lines.isNotEmpty)
              Container(
                key: const Key('bots-install-log'),
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(maxHeight: 180),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  reverse: true,
                  child: SelectableText(
                    install.lines.join('\n'),
                    style: const TextStyle(
                      fontFamily: 'GeistMono',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            if (install.error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  key: const Key('bots-install-error'),
                  style: TextStyle(color: scheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _screenControls(DisplayStatus status) {
    final unsupported = !status.supported;
    final installed = status.installed;
    final running = status.running;
    final humanHeld = !status.lease.isAgent;
    final installing = _install?.running == true;
    final imageSwitchPending = status.imageSwitch != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!unsupported && !installed)
              OutlinedButton.icon(
                onPressed: _screenBusy || installing ? null : _startInstalling,
                icon: const Icon(Icons.download_outlined),
                label: Text(context.sharedL10n.ng_bots_install),
              ),
            if (!unsupported && installed && !running)
              FilledButton.icon(
                onPressed: _screenBusy ? null : _startScreen,
                icon: const Icon(Icons.play_arrow_outlined),
                label: Text(context.sharedL10n.ng_bots_start),
              ),
            if (!unsupported && installed && running)
              FilledButton.icon(
                onPressed: _screenBusy ? null : () => _stopScreen(),
                icon: const Icon(Icons.stop_circle_outlined),
                label: Text(context.sharedL10n.ng_stop),
              ),
            if (!unsupported && installed && running)
              OutlinedButton.icon(
                key: const Key('bots-take-over'),
                onPressed: _screenBusy || _session != null
                    ? null
                    : _takeOverScreen,
                icon: const Icon(Icons.visibility_outlined),
                label: Text(context.sharedL10n.ng_bots_take_over),
              ),
            if (!unsupported && running && humanHeld && _session == null)
              OutlinedButton.icon(
                key: const Key('bots-force-hand-back'),
                onPressed: _screenBusy ? null : _forceHandBack,
                icon: const Icon(Icons.visibility_off_outlined),
                label: Text(context.sharedL10n.ng_bots_hand_back),
              ),
            if (imageSwitchPending && !_screenBusy) ...[
              FilledButton.icon(
                onPressed: _screenBusy ? null : _switchSandboxImage,
                icon: const Icon(Icons.sync_alt_outlined),
                label: Text(context.sharedL10n.ng_bots_adopt_image),
              ),
              OutlinedButton.icon(
                onPressed: _screenBusy ? null : _keepCurrentImage,
                icon: const Icon(Icons.close),
                label: Text(context.sharedL10n.ng_bots_keep_image),
              ),
            ],
            if (status.missing.isNotEmpty && !unsupported)
              Tooltip(
                message: context.sharedL10n.ng_bots_missing_pieces(
                  status.missing.join(', '),
                ),
                child: TextButton(
                  onPressed: _screenBusy || installing
                      ? null
                      : _startInstalling,
                  child: Text(context.sharedL10n.ng_bots_install_missing),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumbnailCard() {
    final thumbnail = _thumbnail;
    final scheme = Theme.of(context).colorScheme;
    final unavailable = Container(
      height: 96,
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Text(
        context.sharedL10n.ng_bots_thumbnail_unavailable,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.sharedL10n.ng_bots_thumbnail_title,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            if (_thumbnailImage case final image?)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  // The last frame stays up while the next one decodes.
                  child: Image(
                    key: const Key('bots-thumbnail-image'),
                    image: image,
                    gaplessPlayback: true,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => unavailable,
                  ),
                ),
              )
            else if (thumbnail?.dataUrl != null)
              unavailable
            else if (_thumbnailSuppressed)
              Text(context.sharedL10n.ng_bots_thumbnail_suppressed)
            else
              Text(context.sharedL10n.ng_bots_thumbnail_pending),
          ],
        ),
      ),
    );
  }

  // ── Routines ───────────────────────────────────────────────────────────

  Widget _routinesView(bool isNarrow) {
    final profiles = _roster.map((p) => p.name).toList();
    final selected = _routinesProfile;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: profiles.contains(selected) ? selected : null,
          items: [
            for (final n in profiles)
              DropdownMenuItem(
                value: n,
                child: Text(n, overflow: TextOverflow.ellipsis),
              ),
          ],
          decoration: InputDecoration(
            labelText: context.sharedL10n.ng_bots_bot,
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (n) {
            if (n == null || n == _routinesProfile) return;
            setState(() {
              _routinesProfile = n;
              _routines = const [];
              _routinesScope = null;
              _routinesLoading = false;
            });
            final target = _target;
            if (target != null) unawaited(_loadRoutines(target));
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                _routinesScope ??
                    context.sharedL10n.ng_bots_routines_of(selected ?? '—'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: context.sharedL10n.refresh,
              icon: const Icon(Icons.refresh),
              onPressed: () {
                final target = _target;
                if (target != null) unawaited(_loadRoutines(target));
              },
            ),
            IconButton(
              tooltip: context.sharedL10n.ng_bots_add_routine,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: _routinesLoading ? null : () => _openRoutineDialog(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_routinesLoading)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_routines.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(child: Text(context.sharedL10n.ng_bots_no_routines)),
          ),
        for (final job in _routines) _routineTile(job),
        const SizedBox(height: 16),
        Text(
          context.sharedL10n.ng_bots_routines_note,
          style: TextStyle(fontSize: 12, color: HermesTokens.of(context).muted),
        ),
      ],
    );
  }

  Widget _routineTile(RoutineJob job) {
    final tagged = RoutineJob.splitTags(job.name);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          job.enabled ? Icons.schedule : Icons.pause_circle_outline,
        ),
        title: Text(
          tagged.title.isNotEmpty ? tagged.title : job.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            job.schedule,
            if (job.enabled)
              context.sharedL10n.ng_bots_routine_enabled
            else
              context.sharedL10n.ng_bots_routine_paused,
            ?job.repeat,
            if (job.state.isNotEmpty) job.state,
            if (job.lastStatus.isNotEmpty)
              context.sharedL10n.ng_bots_routine_last(job.lastStatus),
            if (job.nextRunAt != null)
              context.sharedL10n.ng_bots_routine_next(job.nextRunAt!),
            if (job.lastError != null && job.lastError!.isNotEmpty)
              context.sharedL10n.ng_bots_routine_error(job.lastError!),
          ].where((s) => s.isNotEmpty).join(' · '),
        ),
        trailing: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            if (!job.enabled)
              IconButton(
                tooltip: context.sharedL10n.ng_resume,
                icon: const Icon(Icons.play_arrow_outlined),
                onPressed: () => _routineAction('resume', job),
              )
            else
              IconButton(
                tooltip: context.sharedL10n.ng_pause,
                icon: const Icon(Icons.pause_outlined),
                onPressed: () => _routineAction('pause', job),
              ),
            IconButton(
              tooltip: context.sharedL10n.ng_remove,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _routineAction('remove', job),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _routineAction(String action, RoutineJob job) async {
    final l10n = context.sharedL10n;
    final target = _target;
    final profile = _routinesProfile;
    if (target == null || profile == null) return;
    if (action == 'remove') {
      final title = RoutineJob.splitTags(job.name).title;
      final confirmed = await _confirm(
        title: l10n.ng_bots_remove_routine_title(
          title.isEmpty ? job.name : title,
        ),
        message: l10n.ng_bots_remove_routine_body(profile),
        confirmLabel: l10n.ng_remove,
      );
      if (!confirmed || !_ownsRoutines(target, profile)) return;
    }
    setState(() => _routinesLoading = true);
    try {
      switch (action) {
        case 'pause':
          await target.botRoutinePause(profile, job.jobId);
        case 'resume':
          await target.botRoutineResume(profile, job.jobId);
        case 'remove':
          await target.botRoutineRemove(profile, job.jobId);
      }
      if (!_ownsRoutines(target, profile)) return;
      await _loadRoutines(target);
    } catch (e) {
      if (_ownsRoutines(target, profile)) {
        setState(() => _routinesLoading = false);
        final verb = switch (action) {
          'pause' => l10n.ng_pause,
          'resume' => l10n.ng_resume,
          _ => l10n.ng_remove,
        };
        _toast(l10n.ng_bots_routine_action_failed(verb, '$e'));
      }
    }
  }

  void _openRoutineDialog() {
    final profile = _routinesProfile;
    if (profile == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => _RoutineDialog(
        onAdd: (draft) async {
          final l10n = context.sharedL10n;
          final target = _target;
          if (target == null) return l10n.ng_bots_not_connected;
          try {
            await target.botRoutineAdd(
              profile: profile,
              title: draft.title,
              schedule: draft.schedule,
              instruction: draft.instruction,
              repeat: draft.repeat,
              continuity: draft.continuity,
              deliverToBotChat: draft.deliverToBotChat,
            );
          } on WorkspaceException catch (e) {
            return l10n.ng_bots_add_failed(e.reason.name);
          } catch (e) {
            return l10n.ng_bots_add_failed('$e');
          }
          if (!_ownsRoutines(target, profile)) return null;
          _toast(l10n.ng_bots_routine_added);
          unawaited(_loadRoutines(target));
          return null;
        },
      ),
    );
  }
}

String _displayPlacementLabel(AppLocalizations l10n, String placement) =>
    switch (placement) {
      'gateway' => l10n.ng_gateway_2,
      _ => placement,
    };

extension on DisplayStatus {
  DisplayStatus copyWith({DisplayLease? lease}) => DisplayStatus(
    profile: profile,
    supported: supported,
    installed: installed,
    missing: missing,
    running: running,
    pid: pid,
    geometry: geometry,
    placement: placement,
    blocker: blocker,
    memoryAvailableMb: memoryAvailableMb,
    memoryLimitMb: memoryLimitMb,
    imageSwitch: imageSwitch,
    lease: lease ?? this.lease,
    profileKey: profileKey,
  );
}

/// The one section-name dialog (New section and Rename). It owns its
/// controller, so the field outlives the closing animation.
class _SectionNameDialog extends StatefulWidget {
  const _SectionNameDialog({
    required this.title,
    required this.ok,
    required this.initial,
  });

  final String title;
  final String ok;
  final String initial;

  @override
  State<_SectionNameDialog> createState() => _SectionNameDialogState();
}

class _SectionNameDialogState extends State<_SectionNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    return AlertDialog(
      key: const Key('bots-section-dialog'),
      scrollable: true,
      title: Text(widget.title),
      content: TextField(
        key: const Key('bots-section-name'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.ng_bots_section_name,
          hintText: l10n.ng_bots_section_name_hint,
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          key: const Key('bots-section-cancel'),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('bots-section-ok'),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.ok),
        ),
      ],
    );
  }
}

class _RosterDetailSheet extends StatelessWidget {
  const _RosterDetailSheet({
    required this.bot,
    required this.face,
    required this.avatarLine,
    required this.facts,
    required this.onChangeAvatar,
    required this.onEditProfile,
    required this.onOpenChat,
    required this.onOpenRoutines,
    required this.onOpenScreen,
    required this.onOpenCrossGatewayRelay,
  });

  final BotRosterProfile bot;
  final Widget face;
  final String? avatarLine;
  final List<(String, String)> facts;
  final VoidCallback onChangeAvatar;
  final VoidCallback onEditProfile;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenRoutines;
  final VoidCallback onOpenScreen;
  final VoidCallback onOpenCrossGatewayRelay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final last = bot.lastSessionPreview;
    // Scrolls: at 2.0x text the sheet is taller than a phone.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Stack(
          children: [
            AgentOverview(
              face: face,
              name: bot.title,
              avatarLine: avatarLine,
              changeAvatarLabel: l10n.ng_pantheon_change,
              onChangeAvatar: onChangeAvatar,
              description: bot.description,
              factsTitle: l10n.ng_agents_details,
              facts: facts,
              children: [
                if (last != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    l10n.ng_bots_last_session(last),
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(l10n.ng_bots_open_chat),
                  onPressed: onOpenChat,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('bots-edit-profile'),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(l10n.ng_bots_edit_profile),
                      onPressed: onEditProfile,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text(l10n.ng_bots_tab_routines),
                      onPressed: onOpenRoutines,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.desktop_windows_outlined),
                      label: Text(l10n.ng_bots_desktop),
                      onPressed: onOpenScreen,
                    ),
                    OutlinedButton.icon(
                      key: const Key('bots-cross-gateway-relay'),
                      icon: const Icon(Icons.hub_outlined),
                      label: Text(l10n.ng_h1xm_bots_relay_action),
                      onPressed: onOpenCrossGatewayRelay,
                    ),
                  ],
                ),
              ],
            ),
            PositionedDirectional(
              top: -8,
              end: -12,
              child: IconButton(
                tooltip: l10n.close,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One package install on a bot's gateway host, as far as this screen has
/// followed it.
class _BotInstall {
  _BotInstall(this.bot);

  /// Output lines kept on screen.
  static const keep = 200;

  final String bot;
  final lines = <String>[];
  bool running = true;
  String? error;
}

/// Asks for the sudo password of a Bot Desktop install. Pops with the text
/// (null on Cancel) and clears its own copy; nothing else keeps it.
class _SudoPasswordDialog extends StatefulWidget {
  const _SudoPasswordDialog({required this.bot});
  final String bot;

  @override
  State<_SudoPasswordDialog> createState() => _SudoPasswordDialogState();
}

class _SudoPasswordDialogState extends State<_SudoPasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password
      ..clear()
      ..dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_password.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('bots-sudo-dialog'),
      scrollable: true,
      title: Text(context.sharedL10n.ng_bots_sudo_title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.sharedL10n.ng_bots_sudo_body(widget.bot)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('bots-sudo-password'),
            controller: _password,
            autofocus: true,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_bots_sudo_password,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('bots-sudo-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.sharedL10n.cancel),
        ),
        FilledButton(
          key: const Key('bots-sudo-submit'),
          onPressed: _submit,
          child: Text(context.sharedL10n.ng_continue),
        ),
      ],
    );
  }
}

/// What the New routine form sends: `cron.manage add` for one bot.
class _RoutineDraft {
  const _RoutineDraft({
    required this.title,
    required this.instruction,
    required this.schedule,
    required this.repeat,
    required this.continuity,
    required this.deliverToBotChat,
  });

  final String title;
  final String instruction;

  /// A Hermes schedule: a cron expression or `every <n><m|h|d>`.
  final String schedule;

  /// Run count after which the routine stops; null keeps it running.
  final int? repeat;
  final bool continuity;
  final bool deliverToBotChat;
}

enum _RoutineScheduleKind { cron, interval }

class _RoutineDialog extends StatefulWidget {
  const _RoutineDialog({required this.onAdd});

  /// Creates the routine; returns the error to show, or null on success.
  final Future<String?> Function(_RoutineDraft draft) onAdd;

  @override
  State<_RoutineDialog> createState() => _RoutineDialogState();
}

class _RoutineDialogState extends State<_RoutineDialog> {
  final _titleInput = TextEditingController();
  final _instructionInput = TextEditingController();
  final _cronInput = TextEditingController(text: '0 9 * * *');
  final _intervalInput = TextEditingController(text: '1');
  // Blank on purpose: 'Repeat' is a run COUNT on the gateway, so a default
  // of 1 would retire a daily routine after its first run.
  final _repeatInput = TextEditingController();
  _RoutineScheduleKind _kind = _RoutineScheduleKind.cron;
  String _intervalUnit = 'h';
  bool _continuity = false;
  bool _deliverToBotChat = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The Add button follows what is typed.
    for (final input in _inputs) {
      input.addListener(_onInput);
    }
  }

  List<TextEditingController> get _inputs => [
    _titleInput,
    _instructionInput,
    _cronInput,
    _intervalInput,
    _repeatInput,
  ];

  void _onInput() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final input in _inputs) {
      input.dispose();
    }
    super.dispose();
  }

  String get _schedule {
    if (_kind == _RoutineScheduleKind.cron) return _cronInput.text.trim();
    final every = int.tryParse(_intervalInput.text.trim()) ?? 0;
    return every < 1 ? '' : 'every $every$_intervalUnit';
  }

  bool get _canAdd =>
      !_busy &&
      _titleInput.text.trim().isNotEmpty &&
      _instructionInput.text.trim().isNotEmpty &&
      _schedule.isNotEmpty;

  Future<void> _submit() async {
    if (!_canAdd) return;
    final limit = int.tryParse(_repeatInput.text.trim());
    final draft = _RoutineDraft(
      title: _titleInput.text.trim(),
      instruction: _instructionInput.text.trim(),
      schedule: _schedule,
      repeat: limit != null && limit > 0 ? limit : null,
      continuity: _continuity,
      deliverToBotChat: _deliverToBotChat,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onAdd(draft);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(context.sharedL10n.ng_bots_new_routine),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('bots-routine-title'),
            controller: _titleInput,
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_bots_routine_title,
              border: OutlineInputBorder(),
            ),
            autofocus: true,
          ),
          gap,
          TextField(
            key: const Key('bots-routine-instruction'),
            controller: _instructionInput,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_bots_routine_instruction,
              border: OutlineInputBorder(),
            ),
          ),
          gap,
          DropdownButtonFormField<_RoutineScheduleKind>(
            key: Key('bots-routine-schedule-kind'),
            isExpanded: true,
            initialValue: _kind,
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_schedule,
              border: OutlineInputBorder(),
            ),
            items: [
              DropdownMenuItem(
                value: _RoutineScheduleKind.cron,
                child: Text(
                  context.sharedL10n.ng_bots_cron,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: _RoutineScheduleKind.interval,
                child: Text(
                  context.sharedL10n.ng_bots_interval,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            onChanged: _busy
                ? null
                : (kind) => setState(() => _kind = kind ?? _kind),
          ),
          gap,
          if (_kind == _RoutineScheduleKind.cron)
            TextField(
              key: const Key('bots-routine-cron'),
              controller: _cronInput,
              decoration: InputDecoration(
                labelText: context.sharedL10n.ng_bots_cron,
                helperText: context.sharedL10n.ng_bots_cron_help,
                helperMaxLines: 3,
                border: OutlineInputBorder(),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('bots-routine-interval'),
                    controller: _intervalInput,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(
                      labelText: context.sharedL10n.ng_bots_every,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    key: Key('bots-routine-interval-unit'),
                    isExpanded: true,
                    initialValue: _intervalUnit,
                    decoration: InputDecoration(border: OutlineInputBorder()),
                    items: [
                      DropdownMenuItem(
                        value: 'm',
                        child: Text(
                          context.sharedL10n.ng_bots_unit_minutes,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'h',
                        child: Text(
                          context.sharedL10n.ng_bots_unit_hours,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'd',
                        child: Text(
                          context.sharedL10n.ng_bots_unit_days,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: _busy
                        ? null
                        : (unit) => setState(() => _intervalUnit = unit ?? 'h'),
                  ),
                ),
              ],
            ),
          gap,
          TextField(
            key: const Key('bots-routine-repeat'),
            controller: _repeatInput,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_bots_stop_after,
              hintText: '∞',
              helperText: context.sharedL10n.ng_bots_stop_after_help,
              helperMaxLines: 3,
              border: OutlineInputBorder(),
            ),
          ),
          gap,
          DropdownButtonFormField<bool>(
            key: Key('bots-routine-deliver'),
            isExpanded: true,
            initialValue: _deliverToBotChat,
            decoration: InputDecoration(
              labelText: context.sharedL10n.ng_bots_send_results,
              border: OutlineInputBorder(),
            ),
            items: [
              DropdownMenuItem(
                value: false,
                child: Text(
                  context.sharedL10n.ng_bots_run_history,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: true,
                child: Text(
                  context.sharedL10n.ng_bots_bot_chat,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _deliverToBotChat = value ?? false),
          ),
          CheckboxListTile(
            key: const Key('bots-routine-continuity'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.sharedL10n.ng_bots_continuity),
            value: _continuity,
            onChanged: _busy
                ? null
                : (value) => setState(() => _continuity = value ?? false),
          ),
          if (_error case final error?)
            Text(
              error,
              key: const Key('bots-routine-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.sharedL10n.cancel),
        ),
        FilledButton(
          key: const Key('bots-routine-add'),
          onPressed: _canAdd ? _submit : null,
          child: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.sharedL10n.add),
        ),
      ],
    );
  }
}

/// Builds a [BotChatPage] for [bot] on its own profile for [storedId] with
/// [title]. Shared by [BotsScreen] and the sessions sidebar so the canonical
/// chat and arbitrary agent sessions use identical presentation and profile
/// scoping.
BotChatPage buildBotChatPage({
  required SavedConnection connection,
  required BotRosterProfile bot,
  required String storedId,
  required String title,
  required String subtitle,
  required Widget Function(double size) faceAt,
  bool embedded = false,
  NextGenGateway Function(SavedConnection connection)? gatewayFactory,
}) => BotChatPage(
  key: embedded ? ValueKey('pane-${bot.name}-$storedId') : null,
  connection: connection,
  storedId: storedId,
  title: title,
  profile: bot.name,
  name: bot.title,
  subtitle: subtitle,
  face: faceAt(34),
  faceAt: faceAt,
  status: (_) => ListenableBuilder(
    listenable: NgAgentActivityFeed.boardForConnection(connection),
    builder: (_, _) => AgentActivityLabel(
      activity: botActivityOf(
        bot,
        board: NgAgentActivityFeed.boardForConnection(connection),
      ),
    ),
  ),
  embedded: embedded,
  gatewayFactory: gatewayFactory,
);

/// Resolves [bot]'s canonical "Bot Chat" through [resolveTarget] (never
/// minting a duplicate on probe failure) and opens its [BotChatPage].
/// Returns true when the page was opened and closed normally.
Future<bool> openBotCanonicalChat({
  required BuildContext context,
  required Future<WorkspaceTarget> Function() resolveTarget,
  required bool Function(WorkspaceTarget target) stillCurrent,
  required SavedConnection connection,
  required BotRosterProfile bot,
  required String subtitle,
  required Widget Function(double size) faceAt,
  Future<void> Function(BuildContext context, BotChatPage page)? openPage,
  NextGenGateway Function(SavedConnection connection)? gatewayFactory,
  void Function(String message)? onError,
}) async {
  final l10n = context.sharedL10n;
  try {
    final target = await resolveTarget();
    final chat = await target.resolveCanonicalChat(bot.name);
    if (!context.mounted || !stillCurrent(target)) return false;
    final page = buildBotChatPage(
      connection: connection,
      bot: bot,
      storedId: chat.sessionId,
      title: botCanonicalChatTitle,
      subtitle: subtitle,
      faceAt: faceAt,
      gatewayFactory: gatewayFactory,
    );
    if (openPage != null) {
      await openPage(context, page);
    } else {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page));
    }
    return true;
  } on WorkspaceException catch (e) {
    if (context.mounted) {
      onError?.call(l10n.ng_bots_chat_open_failed(e.reason.name));
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      onError?.call(l10n.ng_bots_chat_open_failed('$e'));
    }
    return false;
  }
}

/// Opens a specific [session] owned by [bot] in [BotChatPage] with the
/// connection's `gatewayProfile` set to [bot.name].
Future<void> openBotSession({
  required BuildContext context,
  required SavedConnection connection,
  required BotRosterProfile bot,
  required BotRosterSession session,
  required String subtitle,
  required Widget Function(double size) faceAt,
  Future<void> Function(BuildContext context, BotChatPage page)? openPage,
  NextGenGateway Function(SavedConnection connection)? gatewayFactory,
}) async {
  final page = buildBotChatPage(
    connection: connection,
    bot: bot,
    storedId: session.id,
    title: session.displayTitle,
    subtitle: subtitle,
    faceAt: faceAt,
    gatewayFactory: gatewayFactory,
  );
  if (openPage != null) {
    await openPage(context, page);
  } else {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

/// Opens a multi-bot [room] in [BotRoomScreen]. Resolves to `true` when the
/// room was disbanded from its settings screen.
Future<bool?> openBotRoom({
  required BuildContext context,
  required RemoteWorkspaceOwner owner,
  required WorkspaceRoute route,
  required SavedConnection connection,
  required RoomSummary room,
  List<BotRosterProfile> roster = const [],
  Map<String, String> avatars = const {},
  Map<String, PantheonLook> localPantheon = const {},
  Future<String?> Function()? pickAvatarImage,
  PeerConnectionsLoader? peerConnectionsLoader,
  PeerGatewaySessionOpener? openPeerSession,
  String? initialBanner,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute<bool>(
    builder: (_) => BotRoomScreen(
      owner: owner,
      route: route,
      connection: connection,
      room: room,
      roster: roster,
      avatars: avatars,
      localPantheon: localPantheon,
      pickAvatarImage: pickAvatarImage,
      peerConnectionsLoader: peerConnectionsLoader,
      openPeerSession: openPeerSession,
      initialBanner: initialBanner,
    ),
  ),
);

/// Pushed page hosting a bot's canonical Bot Chat, on the bot's own profile.
class BotChatPage extends StatefulWidget {
  const BotChatPage({
    super.key,
    required this.connection,
    required this.storedId,
    required this.title,
    required this.profile,
    this.gatewayFactory,
    this.name,
    this.subtitle = '',
    this.face,
    this.faceAt,
    this.status,
    this.embedded = false,
    this.reportActivity = true,
  });

  /// The agent as the roster shows it: its name, what it is, and its face.
  final String? name;
  final String subtitle;
  final Widget? face;

  /// The agent's avatar at any size, for the chat's bar and its greeting.
  final Widget Function(double size)? faceAt;

  /// The agent's live status in words, for the chat's bar.
  final Widget Function(BuildContext context)? status;

  /// True beside the roster on a wide screen: no page chrome, only the
  /// chat's own header.
  final bool embedded;

  /// Whether this page represents the bot's own canonical chat.
  final bool reportActivity;

  /// The connection the roster was read on.
  final SavedConnection connection;
  final String storedId;
  final String title;

  /// The bot: the profile that owns [storedId].
  final String profile;

  /// Builds the NextGen chat's gateway. Tests record what it is given.
  @visibleForTesting
  final NextGenGateway Function(SavedConnection connection)? gatewayFactory;

  /// The same gateway and account, on the bot's own profile. A bot's chat is
  /// a session in the bot's profile: read, resumed and sent to there, as
  /// Desktop opens it (`requestForBot`), not on whatever profile the saved
  /// connection selects. An unsaved copy; the saved connection is untouched.
  SavedConnection get chatConnection => profile.trim().isEmpty
      ? connection
      : connection.copyWith(gatewayProfile: profile.trim());

  @override
  State<BotChatPage> createState() => _BotChatPageState();
}

class _BotChatPageState extends State<BotChatPage> {
  NextGenGateway? _gateway;
  NgChatController? _chat;
  NgScope? _nextGen;
  bool _resolved = false;
  bool _loading = true;
  String? _failure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _resolved = true;
    _nextGen = context.getInheritedWidgetOfExactType<NgScope>();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final gateway = (widget.gatewayFactory ?? NextGenGateway.new)(
        widget.chatConnection,
      );
      _gateway = gateway;
      final chat = NgChatController(
        gateway,
        sessionId: widget.storedId,
        title: widget.title,
        dispatchInlineBotMentions: false,
      );
      _chat = chat;
      chat.addListener(_reportActivity);
      await chat.open();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = '$e';
      });
    }
  }

  AgentActivityBoard? _reportedActivityBoard;

  /// Tells the Agents screen what this agent's chat is doing.
  void _reportActivity() {
    if (!widget.reportActivity) return;
    final chat = _chat;
    if (chat == null || !chat.draftOwnerCurrent) return;
    _reportedActivityBoard = NgAgentActivityFeed.boardForConnection(
      widget.connection,
    );
    _reportedActivityBoard!.reportSource(
      widget.profile,
      source: this,
      running: chat.running,
      waiting: chat.hasOpenRequest,
      failed: chat.lastTurnFailed,
    );
  }

  @override
  void dispose() {
    _chat?.removeListener(_reportActivity);
    if (widget.reportActivity) {
      _reportedActivityBoard?.closeSource(widget.profile, source: this);
    }
    _chat?.dispose();
    _gateway?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nextGen = _nextGen;
    final chat = _chat;
    final gateway = _gateway;
    final face = widget.face;
    final Widget title = face == null
        ? Text(
            widget.profile.trim().isEmpty
                ? widget.title
                : '${widget.title} · ${widget.profile}',
          )
        : BotChatHeader(
            face: face,
            name: widget.name ?? widget.profile,
            subtitle: widget.subtitle,
            pin: widget.title,
          );
    final faceAt = widget.faceAt;
    final agent = faceAt == null
        ? null
        : NgChatAgent(
            name: widget.name ?? widget.profile,
            subtitle: widget.subtitle,
            face: faceAt,
            status: widget.status,
            showBack: !widget.embedded,
          );
    final ready =
        !_loading && _failure == null && chat != null && gateway != null;
    final Widget body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _failure != null || chat == null || gateway == null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.sharedL10n.ng_bots_chat_open_failed('$_failure'),
                textAlign: TextAlign.center,
              ),
            ),
          )
        : nextGen == null
        ? Column(
            children: [
              LiveTeammateWaitsBanner(
                owner: gateway.workspace,
                profile: widget.profile,
              ),
              Expanded(
                child: NgChatView(
                  key: ObjectKey(chat),
                  chat: chat,
                  agent: agent,
                ),
              ),
            ],
          )
        // The chat view reads its gateway from the scope: give it the
        // bot's, so nothing in it reaches the connection's own profile.
        : NgScope(
            connManager: nextGen.connManager,
            gateway: gateway,
            connections: nextGen.connections,
            switchTo: nextGen.switchTo,
            addGateway: nextGen.addGateway,
            signOut: nextGen.signOut,
            reload: nextGen.reload,
            signInAgain: nextGen.signInAgain,
            child: Column(
              children: [
                LiveTeammateWaitsBanner(
                  owner: gateway.workspace,
                  profile: widget.profile,
                ),
                Expanded(
                  child: NgChatView(
                    key: ObjectKey(chat),
                    chat: chat,
                    agent: agent,
                  ),
                ),
              ],
            ),
          );
    // The chat's own bar shows the agent: no second header above it.
    if (ready && agent != null) return body;
    if (widget.embedded) {
      final c = NgColors.of(context);
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.stroke)),
            ),
            child: title,
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: title),
      body: body,
    );
  }
}

/// The same authoritative room content either owns a standalone route or
/// lives inside the main shell. Embedded mode must not introduce a second
/// Scaffold, drawer, keyboard inset, or navigation stack.
class _BotRoomLayout extends StatelessWidget {
  const _BotRoomLayout({
    required this.embedded,
    required this.appBar,
    required this.body,
  });
  final bool embedded;
  final PreferredSizeWidget appBar;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    if (!embedded) return Scaffold(appBar: appBar, body: body);
    return Column(
      children: [
        SizedBox(
          height:
              MediaQuery.paddingOf(context).top + appBar.preferredSize.height,
          child: appBar,
        ),
        Expanded(child: body),
      ],
    );
  }
}

/// Room view: members, driver status, send form, history.
class BotRoomScreen extends StatefulWidget {
  const BotRoomScreen({
    super.key,
    required this.owner,
    required this.route,
    required this.connection,
    required this.room,
    this.roster = const [],
    this.avatars = const {},
    this.localPantheon = const {},
    this.pickAvatarImage,
    this.pickRoomAttachment,
    this.saveRoomAttachment,
    this.peerConnectionsLoader,
    this.openPeerSession,
    this.initialBanner,
    this.openWorkingSession,
    this.kanbanSource,
    this.roomFilesClient,
    this.onOpenChats,
    this.onDisbanded,
  });

  /// When hosted in the main pane, render chrome without another Scaffold.
  final VoidCallback? onOpenChats;
  final VoidCallback? onDisbanded;

  final RemoteWorkspaceOwner owner;
  final WorkspaceRoute route;
  final SavedConnection connection;
  final RoomSummary room;
  final List<BotRosterProfile> roster;
  final Map<String, String> avatars;
  final Map<String, PantheonLook> localPantheon;
  final Future<String?> Function()? pickAvatarImage;
  @visibleForTesting
  final Future<PickedRoomAttachment?> Function()? pickRoomAttachment;
  @visibleForTesting
  final Future<String?> Function({
    required String filename,
    required Uint8List bytes,
  })?
  saveRoomAttachment;
  @visibleForTesting
  final PeerConnectionsLoader? peerConnectionsLoader;
  @visibleForTesting
  final PeerGatewaySessionOpener? openPeerSession;
  final String? initialBanner;
  @visibleForTesting
  final Future<void> Function(BuildContext context, BotChatPage page)?
  openWorkingSession;
  @visibleForTesting
  final ChatKanbanSource? Function()? kanbanSource;
  @visibleForTesting
  final RemoteFilesDataSource Function({
    required String profile,
    required Set<String> allowedKanbanProfiles,
    required bool Function() isCurrent,
  })?
  roomFilesClient;

  @override
  State<BotRoomScreen> createState() => _BotRoomScreenState();
}

class _BotRoomScreenState extends State<BotRoomScreen>
    with WidgetsBindingObserver {
  WorkspacePane? _pane;
  WorkspaceTarget? _target;
  Object? _account;
  void Function()? _unwatchGroups;
  final _groupsBroadcasts = BroadcastIdDeduper();
  LiveChangeRefresher? _roomRefresher;
  bool _appActive = true;

  bool _hideIdle = false;
  RoomSummary _room = RoomSummary(roomId: '', name: '');
  RoomDriverStatus? _driver;
  RoomKanbanReferences _roomTaskReferences = const RoomKanbanReferences();
  ChatKanbanDockController? _roomKanban;
  Object? _roomNavigation;
  int _roomStateVersion = 0;
  RoomContext? _context;
  RoomCapabilities? _caps;
  List<RoomLogEvent> _log = const [];
  List<BotRosterProfile> _roster = const [];
  Map<String, String> _avatars = const {};
  Map<String, PantheonLook> _localPantheon = const {};
  Uint8List? _customImage;
  String? _banner;
  bool _loading = true;
  String? _error;

  final _messageInput = SlashCommandHighlightController();
  final _messageFocus = FocusNode();
  final _conversationScroll = ScrollController();
  final _roomDetailsController = ExpansibleController();
  Timer? _conversationPoll;
  DateTime? _lastRoomObservation;
  bool _roomObservationFailed = false;
  bool get _roomObservationFresh =>
      _appActive &&
      !_roomObservationFailed &&
      _lastRoomObservation != null &&
      DateTime.now().difference(_lastRoomObservation!) <=
          const Duration(seconds: 12);
  int _conversationRequest = 0;
  bool _workingAgentsExpanded = false;
  final _workingAgentsScroll = ScrollController(keepScrollOffset: false);
  bool _activeTasksExpanded = false;
  final _activeTasksScroll = ScrollController(keepScrollOffset: false);
  bool _historyHasOlder = false;
  bool _historyHasNewer = false;
  bool _loadingOlder = false;
  bool _historyBeginningReached = false;
  bool _followConversation = true;
  String? _sendEventId;
  String? _sendPayloadKey;
  RoomSendFailurePresentation? _sendFailure;
  bool _sendUnknown = false;
  bool _sendNeedsRecheck = false;
  bool _sending = false;
  bool _acting = false;
  bool _uploading = false;
  bool _downloading = false;
  List<RoomAttachment> _stagedAttachments = const [];
  String? _actionError;
  final Map<String, String> _peerErrors = {};
  RoomMigrationRecord? _migrationRecord;
  MigrationReplacementReadiness? _migrationReadiness;
  MigrationOriginalCheck? _migrationOriginalCheck;
  String? _migrationOriginalCheckError;
  String? _migrationActionError;
  RoomMigrationRecord? _outgoingMigrationRecord;
  ValueNotifier<bool> _mediaOwnerValidity = ValueNotifier<bool>(true);

  void _invalidateMediaOwner({bool recreate = false}) {
    final previous = _mediaOwnerValidity;
    previous.value = false;
    if (recreate) {
      _mediaOwnerValidity = ValueNotifier<bool>(true);
    }
    previous.dispose();
  }

  RoomMessageMediaContext _mediaContextFor(
    RoomLogEvent ev,
    RoomConversationPresentation presentation,
  ) {
    final owner = widget.owner;
    final connection = widget.connection;
    final roomId = widget.room.roomId;
    final account = _account;
    final validity = _mediaOwnerValidity;
    final target = _target;
    final dashboardBaseUrl = owner.expectedBaseUrl;
    final connectionOrigin = DashboardClient.baseUrlForConnection(connection);
    final originMatches =
        dashboardBaseUrl.isNotEmpty && connectionOrigin == dashboardBaseUrl;
    final sender = presentation.senderFor(ev);
    final member = sender.member;
    final isLocalMember =
        ev.kind == 'message.member' &&
        sender.isVerifiedLocalMember &&
        member != null &&
        member.profile.isNotEmpty &&
        ev.actorConnectionId.isEmpty &&
        (ev.actorProfile.isEmpty || ev.actorProfile == member.profile);
    final isLocalOriginEvent =
        ev.actorConnectionId.isEmpty && member?.isPeer != true;
    final defaultKanbanProfile = owner.profile?.isNotEmpty == true
        ? owner.profile!
        : (connection.gatewayProfile?.isNotEmpty == true
              ? connection.gatewayProfile!
              : 'default');
    final allowedKanbanProfiles = <String>{
      defaultKanbanProfile,
      if (isLocalMember) member.profile,
    };

    bool current() =>
        mounted &&
        validity.value &&
        identical(owner, widget.owner) &&
        roomId == widget.room.roomId &&
        ConnectionMutationBarrier.isCurrent(owner.connectionId, account) &&
        (target == null || _owns(target));

    RemoteFilesDataSource openClient(String profile) {
      if (!current()) {
        throw const WorkspaceException(WorkspaceFailure.stale);
      }
      final override = widget.roomFilesClient;
      if (override != null) {
        return override(
          profile: profile,
          allowedKanbanProfiles: allowedKanbanProfiles,
          isCurrent: current,
        );
      }
      return RemoteFilesClient.fromConnection(
        connection,
        profile: profile,
        maxDownloadBytes: maxAttachmentDownloadBytes,
        isCurrent: current,
        allowedKanbanProfiles: allowedKanbanProfiles,
      );
    }

    final memberFilesClient = originMatches && isLocalMember
        ? () => openClient(member.profile)
        : null;
    final kanbanFilesClient = originMatches && isLocalOriginEvent
        ? () => openClient(defaultKanbanProfile)
        : null;

    return RoomMessageMediaContext(
      sourceIdentity: (
        owner,
        connection.id,
        roomId,
        ev.eventId,
        sender.role,
        member?.memberId,
        member?.profile,
        validity,
      ),
      dashboardBaseUrl: originMatches ? dashboardBaseUrl : '',
      memberFilesClient: memberFilesClient,
      kanbanFilesClient: kanbanFilesClient,
      kanbanDefaultProfile: defaultKanbanProfile,
      allowedKanbanProfiles: allowedKanbanProfiles,
      ownerValidity: validity,
      isOwnerCurrent: current,
      unavailableReason: memberFilesClient == null
          ? context.sharedL10n.ng_room_media_unavailable_origin
          : null,
    );
  }

  Future<List<SavedConnection>> _loadPeerConnections() async {
    final override = widget.peerConnectionsLoader;
    if (override != null) return override();
    final manager = mounted ? NgScope.maybeOf(context)?.connManager : null;
    if (manager == null) return const [];
    return loadEligiblePeerConnections(manager, widget.connection);
  }

  bool _jumpingLatest = false;

  Future<void> _jumpToLatest() async {
    final target = _target;
    if (_jumpingLatest || !_appActive || target == null || !_owns(target)) {
      return;
    }
    final request = ++_conversationRequest;
    final owner = widget.owner;
    final roomId = widget.room.roomId;
    final account = _account;
    bool current() =>
        mounted &&
        _appActive &&
        request == _conversationRequest &&
        identical(owner, widget.owner) &&
        roomId == widget.room.roomId &&
        identical(account, _account) &&
        _owns(target);
    setState(() {
      _jumpingLatest = true;
      _loadingOlder = false;
    });
    try {
      // A fresh bounded tail, not the bottom of a potentially old window.
      final log = await readRoomConversation(
        read: (since, limit) =>
            target.roomLog(roomId, sinceSeq: since, limit: limit),
        isCurrent: current,
      );
      if (!current()) return;
      setState(() {
        _takeConversationLog(log);
        _historyBeginningReached = _log.isNotEmpty && _log.first.seq <= 1;
        _historyHasOlder = _log.isNotEmpty && !_historyBeginningReached;
        _historyHasNewer = log.hasMore;
        _followConversation = true;
      });
      _explicitLatestLayoutRequest = request;
      _followLatest();
    } catch (_) {
      if (!current()) return;
      setState(() {
        _actionError = context.sharedL10n.ng_bots_room_load_failed(
          context.sharedL10n.ng_bots_room_unknown,
        );
      });
    } finally {
      if (current()) setState(() => _jumpingLatest = false);
    }
  }

  int? _followingLayoutRequest;
  int? _explicitLatestLayoutRequest;

  void _followLatest() {
    final target = _target;
    final request = _conversationRequest;
    _followingLayoutRequest = request;
    void settle(int remaining, double? previousExtent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_appActive ||
            target == null ||
            !_owns(target) ||
            request != _conversationRequest ||
            !_followConversation ||
            !_conversationScroll.hasClients) {
          if (_followingLayoutRequest == request) {
            _followingLayoutRequest = null;
          }
          if (_explicitLatestLayoutRequest == request) {
            _explicitLatestLayoutRequest = null;
          }
          return;
        }
        final position = _conversationScroll.position;
        final extent = position.maxScrollExtent;
        _conversationScroll.jumpTo(extent);
        // Sliver estimates change as a distant tail is laid out. Recheck after
        // layout, rather than treating the first estimated extent as the end.
        if (remaining > 0 &&
            (previousExtent != extent || position.extentAfter > 0)) {
          settle(remaining - 1, extent);
          WidgetsBinding.instance.scheduleFrame();
        } else {
          _followingLayoutRequest = null;
          if (_explicitLatestLayoutRequest == request) {
            _explicitLatestLayoutRequest = null;
          }
        }
      });
    }

    settle(12, null);
  }

  Future<void> _loadOlder() async {
    final target = _target;
    if (_jumpingLatest ||
        !_appActive ||
        _loadingOlder ||
        _log.isEmpty ||
        target == null ||
        !_owns(target)) {
      return;
    }
    final request = ++_conversationRequest;
    final first = _log.first.seq;
    final oldExtent = _conversationScroll.hasClients
        ? _conversationScroll.position.maxScrollExtent
        : 0.0;
    final oldOffset = _conversationScroll.hasClients
        ? _conversationScroll.offset
        : 0.0;
    setState(() {
      _loadingOlder = true;
      _followConversation = false;
    });
    try {
      final page = await target.roomLog(
        widget.room.roomId,
        sinceSeq: first > 61 ? first - 61 : 0,
        limit: 60,
      );
      if (!_owns(target) || request != _conversationRequest) return;
      final older = page.events.where((event) => event.seq < first).toList();
      final merged = {
        for (final event in [...older, ..._log]) event.seq: event,
      };
      final events = merged.values.toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
      setState(() {
        _log = events;
        _historyBeginningReached = older.isEmpty || events.first.seq <= 1;
        _historyHasOlder = !_historyBeginningReached;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            request != _conversationRequest ||
            !_conversationScroll.hasClients) {
          return;
        }
        final pos = _conversationScroll.position;
        _conversationScroll.jumpTo(
          (oldOffset + pos.maxScrollExtent - oldExtent).clamp(
            pos.minScrollExtent,
            pos.maxScrollExtent,
          ),
        );
      });
    } catch (_) {
      if (_owns(target) && request == _conversationRequest) {
        setState(
          () => _actionError = context.sharedL10n.ng_bots_room_load_failed(
            context.sharedL10n.ng_bots_room_unknown,
          ),
        );
      }
    } finally {
      if (_owns(target) && request == _conversationRequest) {
        setState(() => _loadingOlder = false);
      }
    }
  }

  Future<void> _rejoinPeer(RoomMember member, String status) async {
    if (_acting || _sending) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l = context.sharedL10n;
    final peers = await _loadPeerConnections();
    if (!mounted || !_owns(target)) return;
    final chosen = await showSelectPeerGatewayDialog(
      context,
      member: member,
      peerConnections: peers,
    );
    if (chosen == null || !mounted || !_owns(target)) return;
    if (!chosen.isSnapshotCurrent) {
      setState(() {
        _peerErrors[member.memberId] = l.ng_h1xm_peer_changed_refresh;
      });
      return;
    }
    final confirmed = await showPeerGrantConfirmationDialog(
      context,
      homeLabel: widget.connection.label,
      targets: ['@${member.handle} (${chosen.label})'],
    );
    if (!confirmed || !mounted || !_owns(target)) return;
    if (!chosen.isSnapshotCurrent) {
      setState(() {
        _peerErrors[member.memberId] = l.ng_h1xm_peer_changed_refresh;
      });
      return;
    }

    setState(() {
      _acting = true;
      _actionError = null;
      _peerErrors.remove(member.memberId);
    });
    try {
      final coordinator = CrossMachineRoomCoordinator(
        homeConnection: widget.connection,
        openPeerSession: widget.openPeerSession,
      );
      await coordinator.seatPeerMember(
        homeTarget: target,
        room: _room,
        member: member,
        peerConnection: chosen,
        alreadyJoined: status != 'missing',
      );
      if (!mounted || !_owns(target)) return;
      _showSnack(l.ng_h1xm_peer_rejoin_success(member.title));
      await _load();
    } on PeerJoinException catch (e) {
      if (!mounted) return;
      setState(() {
        _peerErrors[member.memberId] = l.ng_h1xm_peer_rejoin_failed(
          member.title,
          peerSetupGuidanceText(l, e.reason),
        );
      });
    } on RoomRefusal catch (e) {
      if (!mounted) return;
      setState(() {
        _peerErrors[member.memberId] = l.ng_h1xm_peer_rejoin_failed(
          member.title,
          e.message,
        );
      });
    } on WorkspaceException catch (e) {
      if (!mounted) return;
      setState(() {
        _peerErrors[member.memberId] =
            e.reason == WorkspaceFailure.stale && !chosen.isSnapshotCurrent
            ? l.ng_h1xm_peer_changed_refresh
            : l.ng_h1xm_peer_rejoin_failed(member.title, e.reason.name);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _peerErrors[member.memberId] = l.ng_h1xm_peer_rejoin_failed(
          member.title,
          '$e',
        );
      });
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _confirmAndStartWithoutPeer(RoomMember member) async {
    if (_acting || _sending) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('room-peer-without-confirm-dialog'),
        title: Text(l.ng_h1xm_peer_start_without_confirm_title(member.title)),
        content: Text(l.ng_h1xm_peer_start_without_confirm_body),
        actions: [
          TextButton(
            key: const Key('room-peer-without-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('room-peer-without-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: c.danger,
              foregroundColor: c.onAccent,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.ng_h1xm_peer_start_without_confirm_button),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_owns(target)) return;

    setState(() {
      _acting = true;
      _actionError = null;
    });
    try {
      final coordinator = CrossMachineRoomCoordinator(
        homeConnection: widget.connection,
        openPeerSession: widget.openPeerSession,
      );
      final res = await coordinator.startAgainWithoutPeer(
        homeTarget: target,
        room: _room,
        removedMemberId: member.memberId,
        peerConnectionsByInstallation: const {},
      );
      if (!mounted || !_owns(target)) return;
      final bannerParts = <String>[
        if (res.unjoined.isNotEmpty)
          l.ng_h1xm_peer_created_unjoined(
            res.unjoined.map((u) => u.member.title).join(', '),
          ),
        if (!res.originalDisbanded) l.ng_h1xm_peer_start_without_kept,
      ];
      final nextBanner = bannerParts.isEmpty ? null : bannerParts.join(' ');
      if (mounted) setState(() => _acting = false);
      unawaited(
        Navigator.of(context).pushReplacement<bool, void>(
          MaterialPageRoute<bool>(
            builder: (_) => BotRoomScreen(
              owner: widget.owner,
              route: widget.route,
              connection: widget.connection,
              room: res.replacementRoom,
              roster: _roster,
              avatars: _avatars,
              localPantheon: _localPantheon,
              pickAvatarImage: widget.pickAvatarImage,
              pickRoomAttachment: widget.pickRoomAttachment,
              saveRoomAttachment: widget.saveRoomAttachment,
              peerConnectionsLoader: widget.peerConnectionsLoader,
              openPeerSession: widget.openPeerSession,
              initialBanner: nextBanner,
            ),
          ),
        ),
      );
    } on RoomMigrationStorageException {
      if (mounted) {
        setState(() => _actionError = l.ng_h1mg_room_migration_storage_failed);
      }
    } on RoomMigrationCredentialIdentityException {
      if (mounted) {
        setState(
          () => _actionError = l.ng_h1mg_room_migration_identity_unavailable,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = l.ng_h1mg_room_action_failed('$e'));
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _recheckMigration() async {
    if (_acting || _sending) return;
    setState(() => _migrationActionError = null);
    await _load();
  }

  Future<void> _confirmAndFinishMigration() async {
    if (_acting || _sending) return;
    final target = _target;
    final record = _migrationRecord;
    if (target == null || !_owns(target) || record == null) return;
    final l = context.sharedL10n;
    final replacementName = _room.name.isNotEmpty ? _room.name : _room.roomId;
    final confirmed = await showFinishMigrationConfirmationDialog(
      context,
      originalRoomName: record.originalRoomName,
      replacementRoomName: replacementName,
    );
    if (!confirmed || !mounted || !_owns(target)) return;

    setState(() {
      _acting = true;
      _migrationActionError = null;
      _actionError = null;
    });
    try {
      final coordinator = CrossMachineRoomCoordinator(
        homeConnection: widget.connection,
        openPeerSession: widget.openPeerSession,
      );
      final res = await coordinator.completeRoomMigration(
        homeTarget: target,
        record: record,
      );
      if (!mounted) return;
      if (!_owns(target) ||
          res.status == MigrationCompletionStatus.abortedOwnerChanged) {
        setState(() {
          _migrationActionError = l.ng_h1mg_room_migration_owner_switched;
        });
        return;
      }
      switch (res.status) {
        case MigrationCompletionStatus.completed:
        case MigrationCompletionStatus.completedIdempotently:
          setState(() {
            _banner = null;
            _migrationActionError = null;
          });
          _showSnack(
            l.ng_h1mg_room_migration_completed_banner(record.originalRoomName),
          );
          await _load();
        case MigrationCompletionStatus.abortedReplacementDisbanded:
          setState(() {
            _migrationReadiness = res.readiness;
            _migrationActionError =
                l.ng_h1mg_room_migration_replacement_disbanded;
          });
          await _load();
        case MigrationCompletionStatus.abortedReplacementNotReady:
          final missing = res.readiness?.missingMembers ?? const [];
          final unready = res.readiness?.unreadyPeers ?? const [];
          setState(() {
            _migrationReadiness = res.readiness;
            _migrationActionError = missing.isNotEmpty
                ? l.ng_h1mg_room_migration_missing_members(
                    missing.map((m) => m.displayLabel).join(', '),
                  )
                : l.ng_h1mg_room_migration_waiting_peers(
                    unready.map((u) => u.peer.displayLabel).join(', '),
                  );
          });
          await _load();
        case MigrationCompletionStatus.abortedOriginalAlreadyDisbanded:
          setState(() {
            _migrationOriginalCheck = res.originalCheck;
            _migrationActionError = l
                .ng_h1mg_room_migration_source_already_disbanded(
                  record.originalRoomName,
                );
          });
          await _load();
        case MigrationCompletionStatus.abortedOriginalDrifted:
          setState(() {
            _migrationOriginalCheck = res.originalCheck;
            _migrationActionError = l.ng_h1mg_room_migration_source_drifted(
              record.originalRoomName,
              migrationDriftSummaryText(
                l,
                res.originalCheck?.driftReasons ?? const {},
              ),
            );
          });
          await _load();
        case MigrationCompletionStatus.abortedOwnerChanged:
          setState(() {
            _migrationActionError = l.ng_h1mg_room_migration_owner_switched;
          });
        case MigrationCompletionStatus.abortedPersistenceFailed:
          setState(() {
            _migrationActionError = l.ng_h1mg_room_migration_storage_failed;
          });
          await _load();
        case MigrationCompletionStatus.refused:
          final reason = res.error is RoomRefusal
              ? (res.error as RoomRefusal).message
              : (res.reasonCode ?? '${res.error}');
          setState(() {
            _migrationActionError = l.ng_h1mg_room_migration_disband_refused(
              record.originalRoomName,
              reason,
            );
          });
          await _load();
        case MigrationCompletionStatus.uncertain:
          setState(() {
            _migrationActionError = res.error is RoomMigrationStorageException
                ? l.ng_h1mg_room_migration_storage_failed
                : l.ng_h1mg_room_migration_uncertain_disband(
                    record.originalRoomName,
                  );
          });
          await _load();
      }
    } on RoomMigrationStorageException {
      if (mounted) {
        setState(() {
          _migrationActionError = l.ng_h1mg_room_migration_storage_failed;
        });
      }
    } on RoomMigrationCredentialIdentityException {
      if (mounted) {
        setState(() {
          _migrationActionError = l.ng_h1mg_room_migration_identity_unavailable;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _migrationActionError = l.ng_h1mg_room_migration_uncertain_disband(
            record.originalRoomName,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _openMigrationRoom(RoomSummary room) async {
    if (_acting || _sending) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BotRoomScreen(
          owner: widget.owner,
          route: widget.route,
          connection: widget.connection,
          room: room,
          roster: _roster,
          avatars: _avatars,
          localPantheon: _localPantheon,
          pickAvatarImage: widget.pickAvatarImage,
          pickRoomAttachment: widget.pickRoomAttachment,
          saveRoomAttachment: widget.saveRoomAttachment,
          peerConnectionsLoader: widget.peerConnectionsLoader,
          openPeerSession: widget.openPeerSession,
        ),
      ),
    );
    if (!mounted || !_owns(target)) return;
    await _load();
  }

  Future<void> _openOriginalMigrationRoom() async {
    final record = _migrationRecord;
    if (record == null) return;
    final room =
        _migrationOriginalCheck?.room ??
        RoomSummary(
          roomId: record.originalRoomId,
          name: record.originalRoomName,
          authorityGatewayId: record.originalAuthorityGatewayId,
          authorityEpoch: record.originalAuthorityEpoch,
          revision: record.originalRevision,
        );
    await _openMigrationRoom(room);
  }

  Future<void> _openOutgoingReplacementRoom() async {
    final record = _outgoingMigrationRecord;
    if (record == null) return;
    await _openMigrationRoom(
      RoomSummary(
        roomId: record.replacementRoomId,
        name: record.replacementRoomName,
      ),
    );
  }

  Future<void> _abandonMigration() async {
    if (_acting || _sending) return;
    final target = _target;
    final record = _migrationRecord;
    if (target == null || !_owns(target) || record == null) return;
    final needsConfirm =
        _migrationOriginalCheck?.isAlreadyDisbanded != true &&
        _migrationReadiness?.replacementDisbanded != true;
    if (needsConfirm) {
      final confirmed = await showAbandonMigrationConfirmationDialog(
        context,
        originalRoomName: record.originalRoomName,
      );
      if (!confirmed || !mounted || !_owns(target)) return;
    }
    setState(() {
      _acting = true;
      _migrationActionError = null;
    });
    try {
      final coordinator = CrossMachineRoomCoordinator(
        homeConnection: widget.connection,
        openPeerSession: widget.openPeerSession,
      );
      await coordinator.abandonRoomMigration(
        homeTarget: target,
        record: record,
      );
      if (!mounted || !_owns(target)) return;
      await _load();
    } on RoomMigrationStorageException {
      if (mounted) {
        setState(
          () => _migrationActionError =
              context.sharedL10n.ng_h1mg_room_migration_storage_failed,
        );
      }
    } on RoomMigrationCredentialIdentityException {
      if (mounted) {
        setState(
          () => _migrationActionError =
              context.sharedL10n.ng_h1mg_room_migration_identity_unavailable,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _actionError = context.sharedL10n.ng_h1mg_room_action_failed(
            '$e',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  void _resetRoomKanban() {
    _roomNavigation = null;
    _roomStateVersion++;
    _roomTaskReferences = const RoomKanbanReferences();
    _roomKanban?.dispose();
    final owner = widget.owner;
    final roomId = widget.room.roomId;
    final account = _account;
    final factory = widget.kanbanSource;
    _roomKanban = ChatKanbanDockController(
      connectionId: widget.connection.id,
      profile: owner.profile,
      onlyLinkedCards: true,
      openSource: factory ?? () => WorkspaceChatKanbanSource(owner),
      online: () =>
          mounted &&
          _appActive &&
          identical(owner, widget.owner) &&
          roomId == widget.room.roomId &&
          ConnectionMutationBarrier.isCurrent(owner.connectionId, account),
    );
  }

  void _syncRoomKanban() {
    final allowed =
        _caps?.features.contains(RoomObservationFeatures.kanban) == true &&
        _roomTaskReferences.status == RoomKanbanReferenceStatus.ready;
    _roomKanban?.replaceLinkedCards([
      if (allowed)
        for (final reference in _roomTaskReferences.cards)
          ChatKanbanSeed(
            board: reference.board,
            taskId: reference.taskId,
            linked: true,
          ),
    ]);
  }

  Object _authorityOf(RoomSummary room) => (
    room.authorityGatewayId,
    room.authorityEpoch,
    room.revision,
    room.disbanded,
  );

  void _takeRoomObservation(RoomReadResult state) {
    if (_authorityOf(_room) != _authorityOf(state.room)) {
      _invalidateRoomDetails();
      _caps = null;
    }
    _room = state.room;
    _driver = state.driverStatus;
    _roomTaskReferences = state.kanbanReferences;
    _lastRoomObservation = DateTime.now();
    _roomObservationFailed = false;
    _syncRoomKanban();
  }

  RoomMemberSessionReference? _workingReference(RoomMember member) =>
      _roomObservationFresh && _target != null && _owns(_target!)
      ? currentRoomMemberSession(
          room: _room,
          driver: _driver,
          capabilities: _caps,
          member: member,
        )
      : null;

  RoomMemberSessionReference? _workingTaskReference(
    RoomMember member,
    RoomMemberSessionReference reference,
  ) => _roomObservationFresh && _target != null && _owns(_target!)
      ? currentRoomMemberTaskSession(
          room: _room,
          driver: _driver,
          capabilities: _caps,
          member: member,
          reference: reference,
        )
      : null;

  ({RoomMember member, RoomMemberSessionReference reference})?
  _workingKanbanSession(ChatKanbanCard card) =>
      _roomObservationFresh && _target != null && _owns(_target!)
      ? currentRoomKanbanTaskSession(
          room: _room,
          driver: _driver,
          capabilities: _caps,
          references: _roomTaskReferences,
          board: card.board,
          taskId: card.id,
          status: card.status,
          confirmed: card.confirmed,
          archived: card.archived,
          assignee: card.assignee,
        )
      : null;

  RoomMember? _kanbanCardOwnerMember(
    ChatKanbanCard card, {
    required RoomSummary room,
    required RoomDriverStatus? driver,
    required RoomCapabilities? capabilities,
    required RoomKanbanReferences references,
  }) {
    final resolved = currentRoomKanbanTaskSession(
      room: room,
      driver: driver,
      capabilities: capabilities,
      references: references,
      board: card.board,
      taskId: card.id,
      status: card.status,
      confirmed: card.confirmed,
      archived: card.archived,
      assignee: card.assignee,
    );
    if (resolved != null) return resolved.member;
    final assignee = card.assignee;
    if (assignee == null || assignee.isEmpty) return null;
    final localMatches = room.members
        .where((m) => !m.isPeer && m.profile == assignee)
        .toList();
    return localMatches.length == 1 ? localMatches.single : null;
  }

  bool _roomTasksCurrent(WorkspaceTarget target, RoomSummary room) =>
      _appActive &&
      _owns(target) &&
      _room.roomId == room.roomId &&
      _room.authorityEpoch == room.authorityEpoch &&
      _room.authorityGatewayId == room.authorityGatewayId &&
      !_room.disbanded;

  /// Header button for the group's tasks; the badge counts blocked tasks.
  Widget _roomTasksButton(RoomSummary room, WorkspaceTarget target) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final dock = _roomKanban;
    Widget button(int blocked) => IconButton(
      key: const Key('room-tasks-open'),
      // As narrow as the menu it replaced: the header has no spare width on
      // a small phone at large text.
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      tooltip: blocked > 0
          ? '${l.room_tasks_open} · ${l.ng_room_tasks_blocked(blocked)}'
          : l.room_tasks_open,
      icon: Badge(
        key: const Key('room-tasks-badge'),
        isLabelVisible: blocked > 0,
        backgroundColor: c.danger,
        textColor: c.onAccent,
        label: Text('$blocked'),
        child: Icon(Icons.checklist, color: blocked > 0 ? c.danger : null),
      ),
      onPressed: () => unawaited(_openRoomTasks(room, target)),
    );
    if (dock == null) return button(0);
    return ListenableBuilder(
      listenable: dock,
      builder: (context, _) => button(
        dock.cards
            .where(
              (card) =>
                  card.confirmed &&
                  !card.archived &&
                  isRoomBlockedKanbanStatus(card.status),
            )
            .length,
      ),
    );
  }

  Future<void> _openRoomTasks(RoomSummary room, WorkspaceTarget target) async {
    if (!_roomTasksCurrent(target, room)) return;
    _dismissComposerKeyboard();
    final dock = _roomKanban;
    await showRoomTasksSheet(
      context,
      target: target,
      current: () => _roomTasksCurrent(target, room),
      room: room,
      changes: dock,
      face: (context, member, size) => RoomConversationPresentation(
        room: _room,
        driver: _driver,
        events: const [],
        roster: _roster,
        avatars: {
          for (final bot in _roster)
            if (_avatarOf(bot) != null) bot.name: _avatarOf(bot)!,
        },
        looks: _localPantheon,
        fresh: _roomObservationFresh,
      ).face(context, member, size: size),
      onChanged: () {
        if (mounted && identical(dock, _roomKanban)) {
          unawaited(dock?.refresh());
        }
      },
      onOpenBoard: (board, taskId) {
        if (!mounted || dock == null || !identical(dock, _roomKanban)) return;
        for (final card in dock.cards) {
          if (card.board == board && card.id == taskId) {
            unawaited(_openRoomKanban(card));
            return;
          }
        }
        // The dock pauses under a popup, so a task linked since may not be
        // in it yet. _openRoomKanban still requires the room's own link.
        unawaited(
          _openRoomKanban(
            ChatKanbanCard(
              id: taskId,
              board: board,
              title: '',
              status: '',
              assignee: null,
              archived: false,
              linked: true,
              confirmed: false,
            ),
          ),
        );
      },
      // Built against the room as the popup last read it: the dialog checks
      // the revision itself on every step, against that same copy.
      actions: (liveRoom) => [
        GroupTaskActions(
          connectionId: widget.connection.id,
          room: liveRoom,
          resolveTarget: () async => target,
          isCurrent: (t) =>
              identical(t, target) && _roomTasksCurrent(target, room),
        ),
      ],
    );
  }

  void _dismissComposerKeyboard() {
    _messageFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }

  Future<void> _openWorkingReference({
    required RoomMember member,
    required RoomMemberSessionReference shown,
    required bool Function(RoomReadResult state, RoomCapabilities caps)
    confirmState,
    required bool Function() confirmLive,
  }) async {
    final target = _target;
    if (_roomNavigation != null ||
        target == null ||
        !_owns(target) ||
        !confirmLive()) {
      return;
    }
    final token = _roomNavigation = Object();
    final owner = widget.owner;
    final connection = widget.connection;
    final roomId = widget.room.roomId;
    final authority = (_room.authorityGatewayId, _room.authorityEpoch);
    bool current() =>
        mounted &&
        _appActive &&
        identical(_roomNavigation, token) &&
        identical(owner, widget.owner) &&
        identical(connection, widget.connection) &&
        roomId == widget.room.roomId &&
        _owns(target);
    try {
      var capabilities = await target.roomCapabilities(roomId: roomId);
      if (!current()) return;
      setState(() {
        _caps = capabilities;
        _syncRoomKanban();
      });
      Future<bool> confirm({bool refreshCapabilities = false}) async {
        if (refreshCapabilities) {
          capabilities = await target.roomCapabilities(roomId: roomId);
          if (!current()) return false;
          setState(() {
            _caps = capabilities;
            _syncRoomKanban();
          });
          if (!capabilities.features.contains(
            RoomObservationFeatures.navigation,
          )) {
            return false;
          }
        }
        final version = ++_roomStateVersion;
        final state = await target.roomState(roomId);
        if (!current() || version != _roomStateVersion) return false;
        setState(() => _takeRoomObservation(state));
        return (state.room.authorityGatewayId, state.room.authorityEpoch) ==
                authority &&
            confirmState(state, capabilities);
      }

      if (!capabilities.features.contains(RoomObservationFeatures.navigation) ||
          !await confirm()) {
        if (mounted && current()) {
          _showSnack(context.sharedL10n.ng_group_workspace_chat_unavailable);
        }
        return;
      }
      final receipt = await target.resumeRoomMemberSession(shown);
      if (!current() ||
          !await confirm(refreshCapabilities: true) ||
          !current()) {
        return;
      }
      if (!mounted) return;
      if (!current() || !confirmLive()) {
        return;
      }
      final presentation = RoomConversationPresentation(
        room: _room,
        driver: _driver,
        events: _log,
        roster: _roster,
        avatars: const {},
        looks: _localPantheon,
        fresh: _roomObservationFresh,
        authoritativeObservation: capabilities.features.contains(
          RoomObservationFeatures.discussion,
        ),
      );
      final face = presentation.face(context, member, size: 36);
      final page = BotChatPage(
        connection: connection,
        profile: receipt.profile,
        storedId: receipt.sessionId,
        title: receipt.title.isEmpty ? member.title : receipt.title,
        name: member.title,
        reportActivity: false,
        face: face,
        faceAt: (size) => SizedBox.square(
          dimension: size,
          child: FittedBox(child: face),
        ),
      );
      final open = widget.openWorkingSession;
      if (open != null) {
        await open(context, page);
      } else {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => page));
      }
    } catch (_) {
      if (mounted && current()) {
        _showSnack(context.sharedL10n.ng_group_workspace_chat_unavailable);
      }
    } finally {
      if (mounted && identical(_roomNavigation, token)) {
        setState(() => _roomNavigation = null);
        _roomRefresher?.notify();
      }
    }
  }

  Future<void> _openWorkingMember(
    RoomMember member,
    RoomMemberSessionReference shown,
  ) => _openWorkingReference(
    member: member,
    shown: shown,
    confirmState: (state, capabilities) =>
        currentRoomMemberSession(
          room: state.room,
          driver: state.driverStatus,
          capabilities: capabilities,
          member: member,
        )?.identity ==
        shown.identity,
    confirmLive: () => _workingReference(member)?.identity == shown.identity,
  );

  Future<void> _openWorkingMemberTask(
    RoomMember member,
    RoomMemberSessionReference shown,
  ) => _openWorkingReference(
    member: member,
    shown: shown,
    confirmState: (state, capabilities) =>
        currentRoomMemberTaskSession(
          room: state.room,
          driver: state.driverStatus,
          capabilities: capabilities,
          member: member,
          reference: shown,
        )?.identity ==
        shown.identity,
    confirmLive: () =>
        _workingTaskReference(member, shown)?.identity == shown.identity,
  );

  Future<void> _openWorkingKanbanTask(
    ChatKanbanCard card,
    RoomMember member,
    RoomMemberSessionReference shown,
  ) {
    final dock = _roomKanban;
    ChatKanbanCard? latestCard() {
      if (dock == null || !identical(dock, _roomKanban)) return null;
      for (final item in dock.cards) {
        if (item.board == card.board && item.id == card.id) return item;
      }
      return null;
    }

    return _openWorkingReference(
      member: member,
      shown: shown,
      confirmState: (state, capabilities) {
        final live = latestCard();
        if (live == null) return false;
        final resolved = currentRoomKanbanTaskSession(
          room: state.room,
          driver: state.driverStatus,
          capabilities: capabilities,
          references: state.kanbanReferences,
          board: live.board,
          taskId: live.id,
          status: live.status,
          confirmed: live.confirmed,
          archived: live.archived,
          assignee: live.assignee,
        );
        return resolved?.member.memberId == member.memberId &&
            resolved?.reference.identity == shown.identity;
      },
      confirmLive: () {
        final live = latestCard();
        if (live == null) return false;
        final resolved = _workingKanbanSession(live);
        return resolved?.member.memberId == member.memberId &&
            resolved?.reference.identity == shown.identity;
      },
    );
  }

  Future<void> _openRoomKanban([ChatKanbanCard? card]) async {
    final dock = _roomKanban;
    final owner = widget.owner;
    final roomId = widget.room.roomId;
    final account = _account;
    if (dock == null) return;
    bool current() =>
        mounted &&
        identical(dock, _roomKanban) &&
        identical(owner, widget.owner) &&
        roomId == widget.room.roomId &&
        ConnectionMutationBarrier.isCurrent(widget.connection.id, account) &&
        _caps?.features.contains(RoomObservationFeatures.kanban) == true &&
        _roomTaskReferences.status == RoomKanbanReferenceStatus.ready &&
        (card == null ||
            _roomTaskReferences.cards.any(
              (reference) =>
                  reference.board == card.board && reference.taskId == card.id,
            ));
    if (!current()) return;
    await openChatKanban(
      context,
      dock: dock,
      owner: owner,
      connection: widget.connection,
      card: card,
      isCurrent: current,
      explain: _showSnack,
    );
  }

  void _bindRoomRefresher() {
    _roomRefresher?.dispose();
    _roomRefresher = LiveChangeRefresher(
      refresh: _load,
      isVisible: () =>
          !_sending &&
          !_acting &&
          isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: _appActive,
          ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appActive =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _room = widget.room;
    _roster = widget.roster;
    _avatars = widget.avatars;
    _localPantheon = widget.localPantheon;
    _banner = widget.initialBanner;
    _account = ConnectionMutationBarrier.capture(widget.route.connectionId);
    ConnectionMutationBarrier.addListener(_onAccountChanged);
    RoomImageStore.revision.addListener(_onRoomImagesChanged);
    _resetRoomKanban();
    _bindRoomRefresher();
    _conversationScroll.addListener(() {
      if (_conversationScroll.hasClients) {
        if (_followingLayoutRequest == _conversationRequest &&
            !_conversationScroll.position.isScrollingNotifier.value) {
          return;
        }
        final follow = _conversationScroll.position.extentAfter < 100;
        if (follow != _followConversation) {
          setState(() => _followConversation = follow);
        }
      }
    });
    _conversationPoll = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_appActive) return;
      if (_lastRoomObservation != null && !_roomObservationFresh) {
        setState(() {});
      }
      // Poll independently of transcript changes and push-event availability:
      // a quiet turn, absent groups.changed or socket replay must not stop reads.
      if (!_loadingOlder) _roomRefresher?.notify();
    });
    unawaited(_loadDeviceState());
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant BotRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.owner != widget.owner ||
        oldWidget.route != widget.route ||
        oldWidget.connection != widget.connection ||
        oldWidget.room.roomId != widget.room.roomId) {
      _invalidateRoomReads();
      _acceptedMessages.clear();
      _unwatchGroups?.call();
      _unwatchGroups = null;
      _pane?.close();
      _pane = null;
      _target = null;
      _account = ConnectionMutationBarrier.capture(widget.route.connectionId);
      _room = widget.room;
      _driver = null;
      _context = null;
      _roster = widget.roster;
      _avatars = widget.avatars;
      _localPantheon = widget.localPantheon;
      _lastRoomObservation = null;
      _roomObservationFailed = false;
      _workingAgentsExpanded = false;
      _activeTasksExpanded = false;
      _groupsBroadcasts.clear();
      _conversationRequest++;
      _log = const [];
      _historyBeginningReached = false;
      _historyHasOlder = false;
      _historyHasNewer = false;
      _jumpingLatest = false;
      _loadingOlder = false;
      _followConversation = true;
      _caps = null;
      _sending = false;
      _sendEventId = null;
      _sendPayloadKey = null;
      _sendFailure = null;
      _sendUnknown = false;
      _sendNeedsRecheck = false;
      _messageInput.clear();
      _stagedAttachments = const [];
      _loading = true;
      _error = null;
      _actionError = null;
      _peerErrors.clear();
      _migrationRecord = null;
      _migrationReadiness = null;
      _migrationOriginalCheck = null;
      _migrationOriginalCheckError = null;
      _migrationActionError = null;
      _outgoingMigrationRecord = null;
      _invalidateMediaOwner(recreate: true);
      _resetRoomKanban();
      unawaited(_loadDeviceState());
      unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) {
      _invalidateRoomReads();
      _conversationRequest++;
      _jumpingLatest = false;
      _loadingOlder = false;
      _roomObservationFailed = true;
      _roomRefresher?.dispose();
      _roomRefresher = null;
    } else {
      // Do not let a pre-background read hold the refresh scheduler until its
      // socket timeout. Its response is fenced; the new scheduler can observe.
      _bindRoomRefresher();
      _roomRefresher?.notify();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unwatchGroups?.call();
    _unwatchGroups = null;
    _roomRefresher?.dispose();
    RoomImageStore.revision.removeListener(_onRoomImagesChanged);
    ConnectionMutationBarrier.removeListener(_onAccountChanged);
    _conversationPoll?.cancel();
    _invalidateRoomReads();
    _roomNavigation = null;
    _roomStateVersion++;
    _roomKanban?.dispose();
    _roomKanban = null;
    _invalidateMediaOwner();
    _conversationScroll.dispose();
    _workingAgentsScroll.dispose();
    _activeTasksScroll.dispose();
    _roomDetailsController.dispose();
    _conversationRequest++;
    _messageInput.dispose();
    _messageFocus.dispose();
    _pane?.close();
    super.dispose();
  }

  void _onRoomImagesChanged() {
    unawaited(_loadDeviceState());
  }

  Future<void> _loadDeviceState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final img = RoomImageStore.readBytes(
        prefs,
        widget.connection.id,
        _room.roomId,
      );
      final looks = _localPantheon.isNotEmpty
          ? _localPantheon
          : readLocalPantheonLooks(prefs, widget.connection.id);
      if (!mounted) return;
      setState(() {
        _customImage = img;
        _localPantheon = looks;
        _hideIdle =
            prefs.getBool(GroupConversationOptions.hideIdlePreferenceKey) ??
            false;
      });
    } on Exception {
      // Device prefs unavailable: stay on default member faces.
    }
  }

  void _onAccountChanged() {
    if (ConnectionMutationBarrier.isCurrent(
      widget.route.connectionId,
      _account,
    )) {
      return;
    }
    _invalidateRoomReads();
    _acceptedMessages.clear();
    _pane?.invalidate();
    _target = null;
    _conversationRequest++;
    _jumpingLatest = false;
    _lastRoomObservation = null;
    _roomObservationFailed = true;
    _driver = null;
    _roomNavigation = null;
    _roomStateVersion++;
    _roomTaskReferences = const RoomKanbanReferences();
    _roomKanban?.dispose();
    _roomKanban = null;
    _mediaOwnerValidity.value = false;
    if (mounted) {
      setState(() {
        _loading = false;
        _migrationRecord = null;
        _migrationReadiness = null;
        _migrationOriginalCheck = null;
        _migrationOriginalCheckError = null;
        _migrationActionError = null;
        _outgoingMigrationRecord = null;
        _error = context.sharedL10n.ng_bots_account_changed_refresh;
      });
    }
  }

  bool _owns(WorkspaceTarget target) =>
      mounted &&
      identical(target, _target) &&
      target.isCurrent &&
      ConnectionMutationBarrier.isCurrent(widget.route.connectionId, _account);

  Future<WorkspaceTarget> _bound() async {
    final existing = _target;
    if (existing != null && existing.isCurrent) return existing;
    _invalidateRoomDetails();
    _caps = null;
    _driver = null;
    _roomNavigation = null;
    _roomTaskReferences = const RoomKanbanReferences();
    _syncRoomKanban();
    _unwatchGroups?.call();
    _unwatchGroups = null;
    _pane?.close();
    final pane = _pane = widget.owner.pane();
    final bound = await pane.bind(widget.route);
    if (!mounted || !identical(pane, _pane)) return bound;
    _target = bound;
    final roomId = widget.room.roomId;
    _unwatchGroups = bound.liveEventWatcher?.call(const {'groups.changed'}, (
      event,
    ) {
      if (!_owns(bound) || roomId != widget.room.roomId || !_appActive) return;
      if (!_groupsBroadcasts.accept(event.data['broadcast_id'])) return;
      if (!matchesGroupsChanged(event.data, roomId: _room.roomId)) return;
      _roomRefresher?.notify();
    });
    return bound;
  }

  Future<void>? _roomLoad;
  bool _roomLoadQueued = false;
  Object? _roomDetailsLoad;
  int _roomReadEpoch = 0;
  final Map<String, RoomLogEvent> _acceptedMessages = {};
  bool _roomCapabilitiesPending = true;

  void _invalidateRoomDetails() {
    _roomReadEpoch++;
    _roomDetailsLoad = null;
    _roomCapabilitiesPending = true;
  }

  void _invalidateRoomReads() {
    _invalidateRoomDetails();
    _roomLoad = null;
    _roomLoadQueued = false;
  }

  void _takeConversationLog(RoomLog log) {
    _log = log.events;
    for (final event in log.events) {
      _acceptedMessages.remove(event.eventId);
    }
    _historyHasOlder =
        !_historyBeginningReached && _log.isNotEmpty && _log.first.seq > 1;
    _historyHasNewer = log.hasMore;
  }

  // First-open, explicit Refresh, post-send and scheduled reads share a flight.
  // Keep one trailing demand rather than invalidating a useful slow response.
  Future<void> _load() {
    final active = _roomLoad;
    if (active != null) {
      _roomLoadQueued = true;
      return active;
    }
    late final Future<void> flight;
    flight = _loadConversation().whenComplete(() {
      if (!identical(_roomLoad, flight)) return;
      _roomLoad = null;
      if (_roomLoadQueued) {
        _roomLoadQueued = false;
        _roomRefresher?.notify();
      }
    });
    _roomLoad = flight;
    return flight;
  }

  Future<void> _loadConversation() async {
    if (_jumpingLatest ||
        _explicitLatestLayoutRequest == _conversationRequest ||
        _loadingOlder ||
        !mounted ||
        !_appActive) {
      return;
    }
    final request = ++_conversationRequest;
    final owner = widget.owner;
    final roomId = widget.room.roomId;
    final account = _account;
    int? stateVersion;
    bool current() =>
        mounted &&
        _appActive &&
        request == _conversationRequest &&
        (stateVersion == null || stateVersion == _roomStateVersion) &&
        identical(owner, widget.owner) &&
        roomId == widget.room.roomId &&
        ConnectionMutationBarrier.isCurrent(widget.route.connectionId, account);
    var observedState = false;
    final follow = _followConversation;
    try {
      final target = await _bound();
      if (!current() || !_owns(target)) return;
      stateVersion = ++_roomStateVersion;
      final state = await target.roomState(
        widget.room.roomId,
        includeDisbanded: widget.room.disbanded,
      );
      if (!current() || !_owns(target)) return;
      observedState = true;
      setState(() => _takeRoomObservation(state));
      final log = await readRoomConversation(
        read: (since, limit) =>
            target.roomLog(widget.room.roomId, sinceSeq: since, limit: limit),
        isCurrent: () => current() && _owns(target),
        previous: _log,
      );
      if (!current() || !_owns(target)) return;
      setState(() {
        _context = state.context;
        _takeConversationLog(log);
        _loading = false;
        _error = null;
      });
      if (follow) _followLatest();
      // Optional roster/capability/migration reads must never hold the spinner
      // or the three-second conversation poll behind their socket timeouts.
      _loadRoomDetails(target, state);
    } catch (e) {
      if (!current()) return;
      setState(() {
        if (!observedState) _roomObservationFailed = true;
        _loading = false;
        _error = context.sharedL10n.ng_bots_room_load_failed(
          context.sharedL10n.ng_bots_room_unknown,
        );
      });
    }
  }

  void _loadRoomDetails(WorkspaceTarget target, RoomReadResult state) {
    if (_roomDetailsLoad != null) return;
    final token = _roomDetailsLoad = Object();
    final epoch = _roomReadEpoch;
    bool current() => _owns(target) && _appActive && epoch == _roomReadEpoch;
    unawaited(() async {
      try {
        RoomCapabilities? caps = _caps;
        try {
          caps = await target.roomCapabilities(roomId: widget.room.roomId);
        } catch (_) {
          // Optional here; settings screen reloads capabilities too.
        }
        if (!current() || !_owns(target)) return;
        setState(() {
          _caps = caps;
          _roomCapabilitiesPending = false;
          _syncRoomKanban();
        });
        var roster = _roster;
        if (roster.isEmpty) {
          try {
            final fetched = await target.botRoster(includeSessions: false);
            if (_owns(target)) roster = fetched.profiles;
          } catch (_) {
            // Optional: unknown members fall back to default god medallion.
          }
        }
        if (!current() || !_owns(target)) return;
        final coordinator = CrossMachineRoomCoordinator(
          homeConnection: widget.connection,
          openPeerSession: widget.openPeerSession,
        );
        RoomMigrationRecord? migrationRecord;
        String? migrationLoadError;
        try {
          migrationRecord = await coordinator.loadMigrationForReplacementRoom(
            homeTarget: target,
            replacementRoomId: state.room.roomId,
          );
        } on RoomMigrationStorageException {
          if (mounted) {
            migrationLoadError =
                context.sharedL10n.ng_h1mg_room_migration_storage_failed;
          }
        } on RoomMigrationCredentialIdentityException {
          if (mounted) {
            migrationLoadError =
                context.sharedL10n.ng_h1mg_room_migration_identity_unavailable;
          }
        }
        if (!current() || !_owns(target)) return;
        MigrationReplacementReadiness? migrationReadiness;
        MigrationOriginalCheck? migrationOriginalCheck;
        String? migrationOriginalError;
        String? completedMigrationBanner;
        if (migrationRecord != null) {
          final loadedMigration = migrationRecord;
          migrationReadiness = evaluateReplacementReadiness(
            loadedMigration,
            state,
          );
          try {
            final reconciled = await coordinator.reconcileMigrationOnLoad(
              homeTarget: target,
              replacementState: state,
              record: loadedMigration,
            );
            if (!current() || !_owns(target)) return;
            if (reconciled.reconciledCompleted) {
              if (mounted) {
                completedMigrationBanner = context.sharedL10n
                    .ng_h1mg_room_migration_completed_banner(
                      loadedMigration.originalRoomName,
                    );
              }
              migrationRecord = null;
              migrationReadiness = null;
              migrationOriginalCheck = null;
            } else {
              migrationRecord = reconciled.record ?? loadedMigration;
              migrationOriginalCheck = reconciled.originalCheck;
            }
          } on RoomMigrationStorageException {
            if (!current() || !_owns(target)) return;
            if (mounted) {
              migrationOriginalError =
                  context.sharedL10n.ng_h1mg_room_migration_storage_failed;
            }
          } on RoomMigrationCredentialIdentityException {
            if (!current() || !_owns(target)) return;
            if (mounted) {
              migrationOriginalError = context
                  .sharedL10n
                  .ng_h1mg_room_migration_identity_unavailable;
            }
          } on WorkspaceException catch (e) {
            if (!current() || !_owns(target)) return;
            if (mounted) {
              migrationOriginalError = context.sharedL10n
                  .ng_h1mg_room_migration_original_probe_failed(
                    loadedMigration.originalRoomName,
                    e.reason.name,
                  );
            }
          } catch (e) {
            if (!current() || !_owns(target)) return;
            if (mounted) {
              migrationOriginalError = context.sharedL10n
                  .ng_h1mg_room_migration_original_probe_failed(
                    loadedMigration.originalRoomName,
                    '$e',
                  );
            }
          }
        }
        RoomMigrationRecord? outgoingMigration;
        if (migrationRecord == null && migrationLoadError == null) {
          try {
            outgoingMigration = await coordinator.loadMigrationForOriginalRoom(
              homeTarget: target,
              originalRoomId: state.room.roomId,
            );
          } on RoomMigrationStorageException {
            if (mounted) {
              migrationLoadError =
                  context.sharedL10n.ng_h1mg_room_migration_storage_failed;
            }
          } on RoomMigrationCredentialIdentityException {
            if (mounted) {
              migrationLoadError = context
                  .sharedL10n
                  .ng_h1mg_room_migration_identity_unavailable;
            }
          }
          if (!current() || !_owns(target)) return;
        }
        if (!current() || !_owns(target)) return;
        setState(() {
          _roster = roster;
          _migrationRecord = migrationRecord;
          _migrationReadiness = migrationReadiness;
          _migrationOriginalCheck = migrationOriginalCheck;
          _migrationOriginalCheckError = migrationOriginalError;
          _outgoingMigrationRecord = outgoingMigration;
          if (migrationLoadError != null) {
            _actionError = migrationLoadError;
          }
          if (completedMigrationBanner != null) {
            _banner = completedMigrationBanner;
            _migrationActionError = null;
          } else if (migrationRecord == null) {
            _migrationActionError = null;
          }
        });
        unawaited(_loadAvatars(target, roster));
      } catch (_) {
        // Detail failures do not invalidate a successfully read conversation.
      } finally {
        if (identical(_roomDetailsLoad, token)) _roomDetailsLoad = null;
      }
    }());
  }

  Future<void> _loadAvatars(
    WorkspaceTarget target,
    List<BotRosterProfile> roster,
  ) async {
    for (final bot in roster) {
      if (!bot.hasAvatar || _avatars.containsKey(bot.name)) continue;
      if (!_owns(target)) return;
      try {
        final image = await target.botProfileAvatarUrl(bot.name);
        if (!_owns(target)) return;
        if (image != null) {
          setState(() => _avatars = {..._avatars, bot.name: image});
        }
      } on WorkspaceException catch (e) {
        if (!_owns(target) || e.reason == WorkspaceFailure.unsupported) return;
      }
    }
  }

  Uint8List? _avatarOf(BotRosterProfile bot) =>
      bot.hasAvatar ? DisplayThumbnail.decode(_avatars[bot.name]) : null;

  Future<void> _openSettings() async {
    final result = await Navigator.of(context).push<RoomSettingsResult>(
      MaterialPageRoute<RoomSettingsResult>(
        builder: (_) => RoomSettingsScreen(
          owner: widget.owner,
          route: widget.route,
          connection: widget.connection,
          room: _room,
          initialCapabilities: _caps,
          initialContext: _context,
          roster: _roster,
          avatars: _avatars,
          localPantheon: _localPantheon,
          pickAvatarImage: widget.pickAvatarImage,
        ),
      ),
    );
    if (!mounted) return;
    if (result?.disbanded == true) {
      if (widget.onDisbanded != null) {
        widget.onDisbanded!();
        return;
      }
      Navigator.of(context).pop(true);
      return;
    }
    if (result != null) {
      setState(() {
        _room = result.room;
        if (result.context != null) _context = result.context;
      });
    }
    unawaited(_loadDeviceState());
    unawaited(_load());
  }

  bool get _hasPendingApproval => _driver?.hasPendingApproval == true;

  bool get _canUploadAttachment =>
      !_room.disbanded && _caps?.supports('groups.attachment.upload') == true;

  bool get _canDownloadAttachment =>
      _caps?.supports('groups.attachment.download') == true;

  bool get _canApprove => _caps?.supports('groups.approve') == true;

  bool get _canDenyApproval => _caps?.supports('groups.approve') == true;

  bool get _canRetry => _caps?.supports('groups.retry') == true;

  bool get _canDiscard => _caps?.supports('groups.discard') == true;

  bool get _canContinue =>
      !_room.disbanded &&
      _driver?.maxContinues != null &&
      _caps?.supports('groups.continue') == true;

  String _memberDisplayName(String memberId) {
    for (final m in _room.members) {
      if (m.memberId == memberId) {
        return m.title;
      }
    }
    return memberId;
  }

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _attachFile() async {
    if (_uploading ||
        _sending ||
        _sendUnknown ||
        _acting ||
        !_canUploadAttachment) {
      return;
    }
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l = context.sharedL10n;
    if (_stagedAttachments.length >= roomMaxAttachmentsPerMessage) {
      _showSnack(l.ng_h1mg_room_attachment_limit_reached);
      return;
    }
    setState(() {
      _uploading = true;
      _actionError = null;
    });
    try {
      final picker = widget.pickRoomAttachment ?? pickRoomAttachmentFile;
      final picked = await picker();
      if (!mounted || !_owns(target)) return;
      if (picked == null) {
        setState(() => _uploading = false);
        return;
      }
      if (picked.bytes.length > roomMaxAttachmentBytes) {
        setState(() {
          _uploading = false;
          _actionError = l.ng_h1mg_room_attachment_too_large;
        });
        return;
      }
      final uploaded = await target.roomAttachmentUpload(
        _room.roomId,
        uploadId: const Uuid().v4(),
        kind: roomAttachmentKindForMime(picked.mime),
        name: picked.name,
        mime: picked.mime,
        bytes: picked.bytes,
      );
      if (!mounted || !_owns(target)) return;
      setState(() {
        _stagedAttachments = [..._stagedAttachments, uploaded];
        _uploading = false;
      });
    } on RoomAttachmentTooLargeException {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _actionError = l.ng_h1mg_room_attachment_too_large;
      });
    } on RoomRefusal catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _actionError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _actionError = l.ng_h1mg_room_attachment_upload_failed;
      });
    }
  }

  Future<void> _downloadAttachment(RoomAttachment item) async {
    final eventId = item.eventId;
    if (_downloading || !_canDownloadAttachment || eventId == null) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l = context.sharedL10n;
    setState(() {
      _downloading = true;
      _actionError = null;
    });
    try {
      final downloaded = await target.roomAttachmentDownload(
        _room.roomId,
        eventId: eventId,
        attachmentId: item.attachmentId,
      );
      if (!mounted || !_owns(target)) return;
      final savedPath = widget.saveRoomAttachment != null
          ? await widget.saveRoomAttachment!(
              filename: downloaded.attachment.name,
              bytes: downloaded.bytes,
            )
          : await saveProfileFile(
              title: l.ng_h1mg_room_attachment_download(
                downloaded.attachment.name,
              ),
              filename: downloaded.attachment.name,
              bytes: downloaded.bytes,
              check: () {
                if (!_owns(target)) {
                  throw const WorkspaceException(WorkspaceFailure.stale);
                }
              },
            );
      if (!mounted) return;
      setState(() => _downloading = false);
      if (savedPath != null) {
        _showSnack(l.ng_h1mg_room_attachment_saved(downloaded.attachment.name));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _actionError = l.ng_h1mg_room_attachment_download_failed;
      });
    }
  }

  Future<void> _runRoomAction(
    Future<void> Function(WorkspaceTarget) work,
  ) async {
    if (_acting || _sending) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final l = context.sharedL10n;
    setState(() {
      _acting = true;
      _actionError = null;
    });
    try {
      await work(target);
      if (!mounted || !_owns(target)) return;
      await _load();
    } on RoomRefusal catch (e) {
      if (mounted) setState(() => _actionError = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = l.ng_h1mg_room_action_failed('$e'));
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _resolveApproval(RoomPendingAction action, String choice) async {
    final reqId = action.requestId;
    if (reqId == null || reqId.isEmpty) return;
    if (choice == 'once' && !action.approvalPreview.reviewable) return;
    await _runRoomAction(
      (target) => target.roomApprove(
        _room.roomId,
        memberId: action.memberId,
        taskId: action.taskId,
        executionGeneration: action.executionGeneration,
        choice: choice,
        requestId: reqId,
      ),
    );
  }

  Future<void> _retryAction(RoomPendingAction action) => _runRoomAction(
    (target) => target.roomRetry(
      _room.roomId,
      taskId: action.taskId,
      memberId: action.memberId,
      executionGeneration: action.executionGeneration,
    ),
  );

  Future<void> _confirmAndDiscard(RoomPendingAction action) async {
    if (_acting || _sending) return;
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final label = _memberDisplayName(action.memberId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('room-discard-dialog'),
        title: Text(l.ng_h1mg_room_discard_confirm_title),
        content: Text(l.ng_h1mg_room_discard_confirm_body(label)),
        actions: [
          TextButton(
            key: const Key('room-discard-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('room-discard-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: c.danger,
              foregroundColor: c.onAccent,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.ng_h1mg_room_discard_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runRoomAction(
      (target) => target.roomDiscard(
        _room.roomId,
        memberId: action.memberId,
        taskId: action.taskId,
        executionGeneration: action.executionGeneration,
      ),
    );
  }

  Future<void> _continueDiscussion(String discussionEventId) => _runRoomAction(
    (target) =>
        target.roomContinue(_room.roomId, discussionEventId: discussionEventId),
  );

  bool get _sendCapabilityBlocked =>
      _roomCapabilitiesPending ||
      (_caps != null && (!_caps!.driver || !_caps!.supports('groups.send')));

  Future<void> _recheckSend() async {
    final target = _target;
    if (target == null || !_owns(target) || _sending) return;
    final joined = _roomLoad != null;
    await _load(); // Read only. Absence from a log page never proves non-admission.
    if (!_owns(target)) return;
    // A recheck must observe a physical read started after the gesture, not
    // merely join a response that was already in flight before it.
    if (joined) await _load();
    if (!_owns(target)) return;
    setState(() => _sendNeedsRecheck = false);
  }

  Future<void> _send() async {
    if (_sending ||
        _acting ||
        _uploading ||
        _room.disbanded ||
        _hasPendingApproval ||
        _sendCapabilityBlocked ||
        _sendNeedsRecheck) {
      return;
    }
    final text = _messageInput.text.trim();
    if (text.isEmpty && _stagedAttachments.isEmpty) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    final roomId = widget.room.roomId;
    final payload = <String, dynamic>{
      'text': text,
      if (_stagedAttachments.isNotEmpty)
        'attachments': [for (final a in _stagedAttachments) a.toSendManifest()],
    };
    final payloadKey = jsonEncode(payload);
    if (_sendPayloadKey != payloadKey) {
      // An unknown intent is locked in the UI until its exact receipt is recovered.
      if (_sendUnknown) return;
      _sendEventId = const Uuid().v4();
      _sendPayloadKey = payloadKey;
    }
    final eventId = _sendEventId!;
    final focusLease = ComposerSendFocusLease(_messageFocus);
    bool current() =>
        _owns(target) &&
        widget.room.roomId == roomId &&
        _sendEventId == eventId;
    setState(() {
      _sending = true;
      _sendFailure = null;
    });
    try {
      await target.roomSend(roomId, payload, eventId: eventId);
      if (!current()) return;
      // This is receipt-confirmed presentation, NOT a synthetic durable log
      // row. Keep it outside cursor/paging/activity authority until the exact
      // event ID appears in canonical history. Never infer a sequence number.
      _acceptedMessages[eventId] = RoomLogEvent(
        seq: 0,
        eventId: eventId,
        kind: 'message.user',
        actorKind: 'user',
        payload: {...payload, 'thread_id': eventId},
      );
      // Also compare content, protecting programmatic edits while a reply is held.
      if (_messageInput.text.trim() == text &&
          jsonEncode(<String, dynamic>{
                'text': text,
                if (_stagedAttachments.isNotEmpty)
                  'attachments': [
                    for (final a in _stagedAttachments) a.toSendManifest(),
                  ],
              }) ==
              payloadKey) {
        focusLease.accepted(isCurrent: current);
        _messageInput.clear();
        _stagedAttachments = const [];
      }
      setState(() {
        _sendUnknown = false;
        _sendEventId = null;
        _sendPayloadKey = null;
        _sending = false;
      });
      _followConversation = true;
      final refresh = _load();
      // Schedule after _load has allocated its request generation, so the
      // receipt-confirmed bubble is visible even while that read is held.
      _followLatest();
      await refresh;
    } catch (e) {
      if (!current()) return;
      final refusal = e is RoomRefusal ? e : null;
      final knownNotAdmitted = refusal?.admitted == false;
      setState(() {
        _sendUnknown = !knownNotAdmitted;
        _sendNeedsRecheck = refusal != null;
        _sendFailure = RoomSendFailurePresentation(
          code: refusal?.code,
          reason: refusal?.reasonCode,
          admitted: refusal?.admitted,
        );
      });
    } finally {
      if (current()) setState(() => _sending = false);
    }
  }

  Future<void> _stop() async {
    if (_acting || _room.disbanded) return;
    final target = _target;
    if (target == null || !_owns(target)) return;
    setState(() {
      _acting = true;
      _actionError = null;
    });
    try {
      await target.roomStop(widget.room.roomId, cancelId: const Uuid().v4());
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (mounted) {
        _showSnack(context.sharedL10n.ng_bots_stop_failed('$e'));
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final driver = _driver;
    final c = NgColors.of(context);
    final l = context.sharedL10n;
    final pendingActions =
        driver?.pendingActions ?? const <RoomPendingAction>[];
    final pauses = driver?.maxContinues != null
        ? pausedRoomDiscussions(_log, driver!.maxContinues!)
        : const <int, PausedRoomDiscussion>{};
    final sendBlocked =
        _sending ||
        _acting ||
        _uploading ||
        room.disbanded ||
        _hasPendingApproval ||
        _sendCapabilityBlocked ||
        _sendNeedsRecheck ||
        _error != null;
    final presentation = RoomConversationPresentation(
      room: room,
      driver: driver,
      events: _log,
      roster: _roster,
      avatars: {
        for (final bot in _roster)
          if (_avatarOf(bot) != null) bot.name: _avatarOf(bot)!,
      },
      looks: _localPantheon,
      fresh: _roomObservationFresh,
      authoritativeObservation:
          _caps?.features.contains(RoomObservationFeatures.discussion) == true,
    );
    final feedback = RoomExecutionFeedback(
      presentation: presentation,
      observedAt: _lastRoomObservation,
      observationFailed: _roomObservationFailed,
      foreground: _appActive,
    );
    final feedbackPause = feedback.pauseEvent;
    final feedbackTarget = _target;
    final feedbackRequest = _conversationRequest;
    final feedbackOwner = widget.owner;
    bool ownsFeedback() =>
        mounted &&
        identical(widget.owner, feedbackOwner) &&
        widget.room.roomId == room.roomId &&
        feedbackRequest == _conversationRequest &&
        feedbackTarget != null &&
        _owns(feedbackTarget);
    final displayedCapabilities = _caps;
    final displayedReferences = _roomTaskReferences;
    RoomMemberSessionReference? displayedReference(RoomMember member) =>
        currentRoomMemberSession(
          room: room,
          driver: driver,
          capabilities: displayedCapabilities,
          member: member,
        );
    bool canOpenDisplayedMember(RoomMember member) {
      final shown = displayedReference(member);
      return mounted &&
          identical(widget.owner, feedbackOwner) &&
          widget.room.roomId == room.roomId &&
          identical(_target, feedbackTarget) &&
          shown != null &&
          _workingReference(member)?.identity == shown.identity;
    }

    bool canOpenDisplayedMemberTask(
      RoomMember member,
      RoomMemberSessionReference reference,
    ) {
      final shown = currentRoomMemberTaskSession(
        room: room,
        driver: driver,
        capabilities: displayedCapabilities,
        member: member,
        reference: reference,
      );
      return mounted &&
          identical(widget.owner, feedbackOwner) &&
          widget.room.roomId == room.roomId &&
          identical(_target, feedbackTarget) &&
          shown != null &&
          _workingTaskReference(member, shown)?.identity == shown.identity;
    }

    ({RoomMember member, RoomMemberSessionReference reference})?
    displayedKanbanSession(ChatKanbanCard card) => currentRoomKanbanTaskSession(
      room: room,
      driver: driver,
      capabilities: displayedCapabilities,
      references: displayedReferences,
      board: card.board,
      taskId: card.id,
      status: card.status,
      confirmed: card.confirmed,
      archived: card.archived,
      assignee: card.assignee,
    );

    bool canOpenDisplayedKanbanTask(ChatKanbanCard card) {
      final shown = displayedKanbanSession(card);
      final live = _workingKanbanSession(card);
      return mounted &&
          identical(widget.owner, feedbackOwner) &&
          widget.room.roomId == room.roomId &&
          identical(_target, feedbackTarget) &&
          shown != null &&
          live != null &&
          live.member.memberId == shown.member.memberId &&
          live.reference.identity == shown.reference.identity;
    }

    final acceptedEvents = _acceptedMessages.values
        .where(
          (accepted) => !_log.any((event) => event.eventId == accepted.eventId),
        )
        .toList();
    final visibleEvents = <RoomLogEvent>[..._log, ...acceptedEvents]
        .where((event) => !_hideIdle || !isGroupIdleEvent(event))
        .where(
          (ev) =>
              ev.kind == 'message.user' ||
              ev.kind == 'message.member' ||
              ev.kind.startsWith('turn.') ||
              ev.isBoundedActivity ||
              ev.isContinued ||
              ev.kind == 'authority.lost' ||
              ev.kind == 'authority.claimed',
        )
        .toList();
    Widget loadNewer() => TextButton.icon(
      key: const Key('room-load-newer'),
      onPressed: _load,
      icon: const Icon(Icons.arrow_downward),
      label: Text(l.load_more),
    );
    return _BotRoomLayout(
      embedded: widget.onOpenChats != null,
      appBar: AppBar(
        titleSpacing: widget.onOpenChats == null ? null : 8,
        leadingWidth: widget.onOpenChats == null ? null : 48,
        automaticallyImplyLeading: widget.onOpenChats == null,
        leading: widget.onOpenChats == null
            ? null
            : IconButton(
                key: const Key('room-open-chats'),
                tooltip: l.ng_chats,
                icon: const Icon(Icons.menu),
                onPressed: widget.onOpenChats,
              ),
        title: Row(
          children: [
            RoomMedallion(
              key: const Key('room-header-medallion'),
              members: room.members,
              roster: _roster,
              avatarOf: _avatarOf,
              localPantheon: _localPantheon,
              customImage: _customImage,
              size: 34,
              semanticLabel: room.name,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                room.name.isNotEmpty ? room.name : room.roomId,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (feedbackTarget != null && !room.disbanded)
            _roomTasksButton(room, feedbackTarget),
          IconButton(
            key: const Key('room-conversation-info'),
            tooltip: l.ng_bots_members,
            icon: const Icon(Icons.people_outline),
            onPressed: () {
              _followConversation = false;
              if (_conversationScroll.hasClients) _conversationScroll.jumpTo(0);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _roomDetailsController.expand();
              });
            },
          ),
          IconButton(
            key: const Key('room-settings-button'),
            tooltip: l.ng_room_settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => unawaited(_openSettings()),
          ),
          if (MediaQuery.sizeOf(context).width >=
              (widget.onOpenChats == null ? 360 : 600))
            IconButton(
              tooltip: l.refresh,
              icon: const Icon(Icons.refresh),
              onPressed: () => unawaited(_load()),
            ),
          IconButton(
            tooltip: l.ng_bots_stop_room,
            icon: const Icon(Icons.stop_circle_outlined),
            onPressed: room.disbanded || _acting ? null : _stop,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  Expanded(
                    child: RoomTranscriptOverlay(
                      key: const Key('room-transcript-overlay'),
                      transcript: ListView(
                        key: const Key('room-conversation-list'),
                        controller: _conversationScroll,
                        padding: EdgeInsets.fromLTRB(
                          12,
                          8,
                          12,
                          (!_followConversation ||
                                  _historyHasNewer ||
                                  _jumpingLatest)
                              ? 80
                              : 12,
                        ),
                        children: [
                          if (_banner != null) ...[
                            Container(
                              key: const Key('room-initial-banner'),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.dangerSoft,
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                border: Border.all(
                                  color: c.danger.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _banner!,
                                      style: NgType.bodySmall.copyWith(
                                        color: c.danger,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: l.close,
                                    icon: Icon(
                                      Icons.close,
                                      size: 18,
                                      color: c.danger,
                                    ),
                                    onPressed: () =>
                                        setState(() => _banner = null),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (room.disbanded) ...[
                            Container(
                              key: const Key('room-disbanded-banner'),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                border: Border.all(color: c.stroke),
                              ),
                              child: Text(
                                l.ng_h1mg_room_disbanded_notice,
                                style: NgType.bodySmall.copyWith(
                                  color: c.text2,
                                ),
                              ),
                            ),
                          ],
                          if (_actionError != null) ...[
                            Container(
                              key: const Key('room-action-error'),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.dangerSoft,
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                              ),
                              child: Text(
                                _actionError!,
                                style: NgType.bodySmall.copyWith(
                                  color: c.danger,
                                ),
                              ),
                            ),
                          ],
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                _error!,
                                style: NgType.caption.copyWith(color: c.danger),
                              ),
                            ),
                          ExpansionTile(
                            key: const Key('room-conversation-details'),
                            controller: _roomDetailsController,
                            title: Text(l.ng_room_settings),
                            onExpansionChanged: (expanded) {
                              if (expanded) _followConversation = false;
                            },
                            initiallyExpanded:
                                _migrationRecord != null ||
                                _outgoingMigrationRecord != null ||
                                room.members.any((m) => m.isPeer),
                            children: [
                              GroupConversationOptions(
                                connection: widget.connection,
                                roomId: room.roomId,
                                onHideIdle: (value) {
                                  if (mounted && value != _hideIdle) {
                                    setState(() => _hideIdle = value);
                                  }
                                },
                              ),
                              _roomHeaderCard(room, driver),
                              const SizedBox(height: 12),
                              _membersCard(room, driver),
                              if (_migrationRecord != null) ...[
                                const SizedBox(height: 12),
                                RoomMigrationStatusCard(
                                  record: _migrationRecord!,
                                  readiness: _migrationReadiness,
                                  originalCheck: _migrationOriginalCheck,
                                  originalCheckError:
                                      _migrationOriginalCheckError,
                                  actionError: _migrationActionError,
                                  canDisband:
                                      _caps?.supports('groups.disband') == true,
                                  busy: _acting || _sending,
                                  onFinishMigration: () =>
                                      unawaited(_confirmAndFinishMigration()),
                                  onRecheckStatus: () =>
                                      unawaited(_recheckMigration()),
                                  onOpenOriginalRoom: () =>
                                      unawaited(_openOriginalMigrationRoom()),
                                  onAbandonMigration: () =>
                                      unawaited(_abandonMigration()),
                                ),
                              ] else if (_outgoingMigrationRecord != null) ...[
                                const SizedBox(height: 12),
                                OutgoingRoomMigrationBanner(
                                  record: _outgoingMigrationRecord!,
                                  busy: _acting || _sending,
                                  onOpenReplacement: () =>
                                      unawaited(_openOutgoingReplacementRoom()),
                                ),
                              ],
                              if (!room.disbanded &&
                                  _caps?.supports('groups.peer.register') ==
                                      true &&
                                  room.members.any((m) => m.isPeer)) ...[
                                const SizedBox(height: 12),
                                RoomPeerJoinSection(
                                  peerViews: peerMemberStates(
                                    room.members,
                                    driver?.peerRoutes ?? const [],
                                  ),
                                  peerErrors: _peerErrors,
                                  busy: _acting || _sending,
                                  canStartWithout:
                                      room.members.length > roomMinMembers &&
                                      _caps?.supports('groups.create') ==
                                          true &&
                                      _caps?.supports('groups.disband') == true,
                                  onRejoin: (member, status) =>
                                      unawaited(_rejoinPeer(member, status)),
                                  onStartWithout: (member) => unawaited(
                                    _confirmAndStartWithoutPeer(member),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              _contextCard(),
                            ],
                          ),
                          if (_historyHasOlder)
                            Center(
                              child: TextButton.icon(
                                key: const Key('room-load-older'),
                                onPressed: _loadingOlder ? null : _loadOlder,
                                icon: const Icon(Icons.history),
                                label: Text(l.load_more),
                              ),
                            ),
                          if (visibleEvents.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                l.ng_bots_room_hint,
                                textAlign: TextAlign.center,
                                style: NgType.bodySmall.copyWith(
                                  color: c.text3,
                                ),
                              ),
                            ),
                          for (final ev in visibleEvents) ...[
                            // Keep the missing-history boundary BEFORE the
                            // receipt-confirmed tail, not after it: these rows
                            // must never look adjacent to an older window.
                            if (_historyHasNewer &&
                                acceptedEvents.isNotEmpty &&
                                identical(ev, acceptedEvents.first))
                              loadNewer(),
                            if (ev.isBoundedActivity &&
                                pauses.containsKey(ev.seq))
                              RoomPausedDiscussionCard(
                                seq: ev.seq,
                                paused: pauses[ev.seq]!,
                                canContinue: _canContinue,
                                busy: _acting || _sending,
                                onContinue: () => unawaited(
                                  _continueDiscussion(ev.discussionEventId),
                                ),
                                onStop: () => unawaited(_stop()),
                              )
                            else if (ev.isContinued)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text(
                                  l.ng_h1mg_room_continued_notice,
                                  key: Key('room-continued-${ev.seq}'),
                                ),
                              )
                            else
                              RoomConversationEvent(
                                event: ev,
                                presentation: presentation,
                                mediaContext: _mediaContextFor(
                                  ev,
                                  presentation,
                                ),
                              ),
                            if (ev.attachments.isNotEmpty)
                              RoomAttachmentStrip(
                                attachments: ev.attachments,
                                busy: _downloading,
                                canDownload:
                                    !_acceptedMessages.containsKey(
                                      ev.eventId,
                                    ) &&
                                    _canDownloadAttachment,
                                onDownload: (item) =>
                                    unawaited(_downloadAttachment(item)),
                              ),
                          ],
                          if (_historyHasNewer && acceptedEvents.isEmpty)
                            loadNewer(),
                          if (pendingActions.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              l.ng_h1mg_room_pending_actions_title,
                              key: const Key('room-pending-actions-header'),
                              style: NgType.label.copyWith(color: c.text2),
                            ),
                            const SizedBox(height: 8),
                            for (final action in pendingActions)
                              RoomPendingActionCard(
                                action: action,
                                memberLabel: _memberDisplayName(
                                  action.memberId,
                                ),
                                busy: _acting || _sending,
                                canApprove: _canApprove,
                                canDeny: _canDenyApproval,
                                canRetry: _canRetry,
                                canDiscard: _canDiscard,
                                onApprove: () =>
                                    unawaited(_resolveApproval(action, 'once')),
                                onDeny: () =>
                                    unawaited(_resolveApproval(action, 'deny')),
                                onRetry: () => unawaited(_retryAction(action)),
                                onDiscard: () =>
                                    unawaited(_confirmAndDiscard(action)),
                                onRefresh: () => unawaited(_load()),
                              ),
                          ],
                          if (driver?.lastError != null)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                l.ng_room_execution_problem,
                                style: NgType.bodySmall.copyWith(
                                  color: c.danger,
                                ),
                              ),
                            ),
                        ],
                      ),
                      overlay: Offstage(
                        offstage:
                            _followConversation &&
                            !_historyHasNewer &&
                            !_jumpingLatest,
                        child: Center(
                          child: FilledButton.icon(
                            key: const Key('room-jump-to-latest'),
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: c.onAccent,
                              elevation: 3,
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: _jumpingLatest || !_appActive
                                ? null
                                : _jumpToLatest,
                            icon: _jumpingLatest
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.arrow_downward, size: 18),
                            label: Text(
                              l.release_core_transcript_reader_jump_to_latest,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final availableBottom =
                          (constraints.maxHeight -
                                  MediaQuery.paddingOf(context).bottom -
                                  10)
                              .clamp(0.0, double.infinity)
                              .toDouble();
                      final surfaceMaxHeight = (availableBottom * 0.65)
                          .floorToDouble();
                      final remainingAfterActions = (surfaceMaxHeight - 64.0)
                          .clamp(0.0, surfaceMaxHeight);
                      final anyPanelExpanded =
                          _workingAgentsExpanded || _activeTasksExpanded;
                      final composerCap = anyPanelExpanded
                          ? (remainingAfterActions * 0.30).clamp(0.0, 120.0)
                          : (remainingAfterActions * 0.48).clamp(0.0, 180.0);
                      final kanbanCap = anyPanelExpanded
                          ? (remainingAfterActions * 0.22).clamp(0.0, 56.0)
                          : (remainingAfterActions * 0.50).clamp(0.0, 240.0);
                      final activeStripCap = (remainingAfterActions * 0.28)
                          .clamp(0.0, 56.0);
                      final kanbanSupported =
                          _caps?.features.contains(
                            RoomObservationFeatures.kanban,
                          ) ==
                          true;
                      final dock = _roomKanban;
                      final activeTasksBar = kanbanSupported && dock != null
                          ? RoomActiveTasksBar(
                              dock: dock,
                              references: _roomTaskReferences,
                              supported: kanbanSupported,
                              presentation: presentation,
                              expanded: _activeTasksExpanded,
                              scrollController: _activeTasksScroll,
                              onToggle: () {
                                final opening = !_activeTasksExpanded;
                                if (opening) _dismissComposerKeyboard();
                                setState(() {
                                  _activeTasksExpanded = opening;
                                  if (opening) _workingAgentsExpanded = false;
                                });
                                if (opening) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted &&
                                        _activeTasksScroll.hasClients) {
                                      _activeTasksScroll.jumpTo(0);
                                    }
                                  });
                                }
                              },
                              resolveOwnerMember: (card) =>
                                  _kanbanCardOwnerMember(
                                    card,
                                    room: room,
                                    driver: driver,
                                    capabilities: displayedCapabilities,
                                    references: displayedReferences,
                                  ),
                              canOpenTaskSession: canOpenDisplayedKanbanTask,
                              onOpenTaskSession: (card) {
                                final shown = displayedKanbanSession(card);
                                if (shown != null &&
                                    canOpenDisplayedKanbanTask(card)) {
                                  unawaited(
                                    _openWorkingKanbanTask(
                                      card,
                                      shown.member,
                                      shown.reference,
                                    ),
                                  );
                                }
                              },
                            )
                          : null;
                      final composerScroll = SingleChildScrollView(
                        key: const Key('room-pinned-composer'),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_hasPendingApproval) ...[
                              const SizedBox(height: 6),
                              Text(
                                l.ng_h1mg_room_approval_blocks_send,
                                key: const Key('room-approval-blocks-send'),
                                style: NgType.caption.copyWith(
                                  color: c.warning,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            if (_sendFailure != null ||
                                (!_roomCapabilitiesPending &&
                                    _sendCapabilityBlocked)) ...[
                              Text(
                                _sendFailure?.localize(l) ??
                                    localizedRoomSendExplanation(
                                      l,
                                      _caps!.supports('groups.send')
                                          ? 4123
                                          : -32601,
                                      null,
                                    ),
                                key: const Key('room-send-error'),
                                style: NgType.bodySmall.copyWith(
                                  color: c.danger,
                                ),
                              ),
                              TextButton(
                                key: const Key('room-send-recheck'),
                                onPressed: _sending ? null : _recheckSend,
                                child: Text(l.refresh),
                              ),
                            ],
                            SendOnEnter(
                              // Desktop: Enter sends, as in ordinary chats.
                              canSend: () =>
                                  _messageInput.text.trim().isNotEmpty ||
                                  _stagedAttachments.isNotEmpty,
                              onSend: () => unawaited(_send()),
                              child: RoomMentionInput(
                                key: ValueKey((
                                  widget.owner,
                                  widget.route,
                                  widget.connection,
                                  room.roomId,
                                )),
                                controller: _messageInput,
                                focusNode: _messageFocus,
                                enabled:
                                    !room.disbanded && !_hasPendingApproval,
                                readOnly: _sending || _sendUnknown,
                                canMention: !sendBlocked && !_sendUnknown,
                                isCurrent: () =>
                                    _target != null && _owns(_target!),
                                presentation: presentation,
                                pickerHeight: (constraints.maxHeight * .2)
                                    .clamp(48.0, 180.0),
                              ),
                            ),
                            if (_uploading) ...[
                              const SizedBox(height: 8),
                              Text(
                                l.ng_h1mg_room_uploading_attachment,
                                style: NgType.caption.copyWith(color: c.text2),
                              ),
                            ],
                            if (_stagedAttachments.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              RoomAttachmentStrip(
                                attachments: _stagedAttachments,
                                busy: _sending || _uploading || _sendUnknown,
                                onRemove: (item) => setState(() {
                                  _stagedAttachments = [
                                    for (final a in _stagedAttachments)
                                      if (a.attachmentId != item.attachmentId)
                                        a,
                                  ];
                                }),
                              ),
                            ],
                          ],
                        ),
                      );
                      return NgComposerSurface(
                        child: SafeArea(
                          top: false,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              // Reserve a real history viewport even with the
                              // keyboard, expanded panels and Latest control.
                              maxHeight: surfaceMaxHeight,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (activeTasksBar != null)
                                  if (_activeTasksExpanded)
                                    Flexible(
                                      fit: FlexFit.loose,
                                      child: activeTasksBar,
                                    )
                                  else
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: activeStripCap,
                                      ),
                                      child: activeTasksBar,
                                    ),
                                if (kanbanSupported && dock != null)
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxHeight: kanbanCap,
                                    ),
                                    child: TickerMode(
                                      enabled: _appActive,
                                      child: RoomKanbanDock(
                                        dock: dock,
                                        references: _roomTaskReferences,
                                        supported: kanbanSupported,
                                        available: constraints.maxHeight,
                                        onOpenCard: (card) =>
                                            unawaited(_openRoomKanban(card)),
                                        onShowAll: () =>
                                            unawaited(_openRoomKanban()),
                                      ),
                                    ),
                                  ),
                                if (_workingAgentsExpanded)
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: Scrollbar(
                                      controller: _workingAgentsScroll,
                                      thumbVisibility: true,
                                      child: SingleChildScrollView(
                                        key: const Key(
                                          'room-working-agents-scroll',
                                        ),
                                        controller: _workingAgentsScroll,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: RoomWorkingAgentsPanel(
                                          presentation: presentation,
                                          feedback: feedback,
                                          taskDock: kanbanSupported
                                              ? const SizedBox.shrink()
                                              : null,
                                          canOpenMember: canOpenDisplayedMember,
                                          onOpenMember: (member) {
                                            final shown = displayedReference(
                                              member,
                                            );
                                            if (shown != null &&
                                                canOpenDisplayedMember(
                                                  member,
                                                )) {
                                              unawaited(
                                                _openWorkingMember(
                                                  member,
                                                  shown,
                                                ),
                                              );
                                            }
                                          },
                                          canOpenMemberTask:
                                              canOpenDisplayedMemberTask,
                                          onOpenMemberTask:
                                              (member, reference) {
                                                if (canOpenDisplayedMemberTask(
                                                  member,
                                                  reference,
                                                )) {
                                                  unawaited(
                                                    _openWorkingMemberTask(
                                                      member,
                                                      reference,
                                                    ),
                                                  );
                                                }
                                              },
                                          onContinue:
                                              feedback.fresh &&
                                                  feedbackPause != null &&
                                                  pauses[feedbackPause.seq]
                                                          ?.actionable ==
                                                      true &&
                                                  _canContinue &&
                                                  !_acting &&
                                                  !_sending
                                              ? () {
                                                  if (!ownsFeedback()) return;
                                                  unawaited(
                                                    _continueDiscussion(
                                                      feedbackPause
                                                          .discussionEventId,
                                                    ),
                                                  );
                                                }
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (anyPanelExpanded)
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxHeight: composerCap,
                                    ),
                                    child: composerScroll,
                                  )
                                else
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: composerScroll,
                                  ),
                                Padding(
                                  key: const Key('room-composer-actions'),
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      NgComposerAttachButton(
                                        key: const Key('room-attach-button'),
                                        label: l.ng_h1mg_room_attach_file,
                                        onPressed:
                                            !_canUploadAttachment ||
                                                sendBlocked ||
                                                _sendUnknown
                                            ? null
                                            : () => unawaited(_attachFile()),
                                      ),
                                      Expanded(
                                        child: RoomWorkingAgentsButton(
                                          presentation: presentation,
                                          feedback: feedback,
                                          expanded: _workingAgentsExpanded,
                                          onPressed: () {
                                            final opening =
                                                !_workingAgentsExpanded;
                                            if (opening) {
                                              _dismissComposerKeyboard();
                                            }
                                            setState(() {
                                              _workingAgentsExpanded = opening;
                                              if (opening) {
                                                _activeTasksExpanded = false;
                                              }
                                            });
                                            if (opening) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                    if (mounted &&
                                                        _workingAgentsScroll
                                                            .hasClients) {
                                                      _workingAgentsScroll
                                                          .jumpTo(0);
                                                    }
                                                  });
                                            }
                                          },
                                        ),
                                      ),
                                      NgComposerSendButton(
                                        key: const Key('room-send-button'),
                                        label: _sendEventId == null
                                            ? l.send
                                            : l.retry,
                                        onPressed: sendBlocked ? null : _send,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Widget _roomHeaderCard(RoomSummary room, RoomDriverStatus? driver) {
    final status = driver == null
        ? context.sharedL10n.ng_bots_room_unknown
        : driver.running
        ? (driver.blocked
              ? context.sharedL10n.ng_bots_room_blocked
              : (driver.working
                    ? context.sharedL10n.ng_bots_room_working
                    : context.sharedL10n.ng_bots_room_running))
        : context.sharedL10n.ng_bots_room_idle;
    return Card(
      child: ListTile(
        leading: RoomMedallion(
          key: const Key('room-details-medallion'),
          members: room.members,
          roster: _roster,
          avatarOf: _avatarOf,
          localPantheon: _localPantheon,
          customImage: _customImage,
          size: 48,
          semanticLabel: room.name,
        ),
        title: Text(
          '${room.name} — $status',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            context.sharedL10n.ng_bots_revision('${room.revision}'),
            if (room.members.any((m) => m.isPeer) &&
                room.authorityGatewayId.isNotEmpty)
              context.sharedL10n.ng_h1xm_room_authority_line(
                room.authorityGatewayId,
                '${room.authorityEpoch}',
              ),
            if (driver != null && driver.counts.isNotEmpty)
              driver.counts.entries
                  .map((e) => '${e.key}: ${e.value}')
                  .join(', '),

            if (room.disbanded) context.sharedL10n.ng_bots_room_disbanded,
          ].join(' · '),
        ),
      ),
    );
  }

  Widget _membersCard(RoomSummary room, RoomDriverStatus? driver) {
    final l = context.sharedL10n;
    final peerStatuses = <String, String>{
      for (final view in peerMemberStates(
        room.members,
        driver?.peerRoutes ?? const [],
      ))
        view.member.memberId: view.status,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.ng_bots_members,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in room.members)
                  Chip(
                    key: Key('room-member-chip-view-${m.memberId}'),
                    avatar: Icon(
                      m.isPeer ? Icons.hub_outlined : Icons.person,
                      size: 16,
                    ),
                    label: Text(
                      m.isPeer
                          ? '${m.handle.isNotEmpty ? '@${m.handle}' : m.title} · ${peerStatusBadgeText(l, peerStatuses[m.memberId] ?? 'missing')}'
                          : (m.handle.isNotEmpty ? '@${m.handle}' : m.title),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _contextCard() {
    final roomContext = _context;
    if (roomContext == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.sharedL10n.ng_bots_room_context,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (roomContext.purpose.isNotEmpty)
              Text(context.sharedL10n.ng_bots_purpose(roomContext.purpose)),
            if (roomContext.notes.isNotEmpty)
              Text(context.sharedL10n.ng_bots_notes(roomContext.notes)),
            Text(
              '${context.sharedL10n.ng_bots_routing(roomContext.routing)}${roomContext.leadMemberId.isNotEmpty ? ' · ${context.sharedL10n.ng_bots_lead(roomContext.leadMemberId)}' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
