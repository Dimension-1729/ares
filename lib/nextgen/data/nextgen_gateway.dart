// One signed-in gateway for NextGen: its REST client and one authenticated
// `/api/ws` JSON-RPC connection kept alive with a fresh single-use ticket per
// attempt, exponential backoff, and terminal states for an expired sign-in or
// a Host/Origin guard rejection.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/capabilities/capability_admin.dart';
import '../../core/services/connection_manager.dart';
import '../../core/services/dashboard_api_client.dart';
import '../../core/services/desktop_gateway_client.dart';
import '../../core/services/desktop_local_runtime/desktop_local_runtime_config.dart';
import '../../core/services/hermes_sign_in.dart';
import '../../core/services/notification_prefs.dart';
import '../../core/services/preview_peer.dart';
import '../../core/services/remote_files_client.dart';
import '../../core/services/remote_workspace.dart';
import '../../core/services/chat_presentation_state.dart';
import '../../core/services/connection_mutation_barrier.dart';
import '../../core/services/gateway_handshake.dart';
import '../../core/services/gateway_audio_stream.dart';
import '../../core/services/gateway_wake_word.dart';
import '../../core/services/gpt_live_conversation.dart';
import '../../core/services/live_change_refresher.dart';
import '../../core/services/voice_live_mode.dart';
import '../../core/services/ws_client.dart';
import '../nextgen_l10n.dart';
import 'nextgen_projects.dart';
import '../../core/services/system_sleep_gate.dart';
import '../../core/services/tailnet_runtime.dart';

enum NgConnectionPhase {
  idle,
  connecting,
  connected,
  reconnecting,
  sessionExpired,
  failed,
}

@immutable
class NgConnectionState {
  final NgConnectionPhase phase;
  final int attempt;
  final DateTime? retryAt;
  final String? reason;
  const NgConnectionState(
    this.phase, {
    this.attempt = 0,
    this.retryAt,
    this.reason,
  });

  bool get isConnected => phase == NgConnectionPhase.connected;

  String get label => switch (phase) {
    NgConnectionPhase.idle => ngL.ng_offline,
    NgConnectionPhase.connecting => ngL.ng_connecting,
    NgConnectionPhase.connected => ngL.ng_connected,
    NgConnectionPhase.reconnecting => ngL.ng_reconnecting,
    NgConnectionPhase.sessionExpired => ngL.ng_signed_out,
    NgConnectionPhase.failed => ngL.ng_connection_failed,
  };
}

/// Minimal lifecycle contract for live NextGen chat controllers owned or
/// parked by a [NextGenGateway], avoiding a circular import with
/// `chat_controller.dart`.
abstract interface class NgTrackedChat {
  String? get storedId;
  String get draftKey;
  bool get running;
  bool get hasOpenRequest;
  void dispose();
}

/// Optional activity owned by a chat but executed on dedicated profile
/// gateways. Retention must not mistake a finished main model for an idle chat.
abstract interface class NgOwnedWorkProvider {
  bool get hasOwnedRunningWork;
  bool get hasOwnedOpenRequest;
}

/// Optional replay cursor hook implemented by live chats so [NextGenGateway]
/// can fold their watermarks into one `client.hello` round trip on reconnect.
abstract interface class NgReplayCursorProvider {
  HelloReplayCursor? get helloReplayCursor;
}

/// A server→client request (approval, clarify, sudo, secret…) routed to the
/// chat whose runtime session it names.
class NgServerRequest {
  final GatewayServerRequest raw;
  final String? sessionId;
  NgServerRequest(this.raw) : sessionId = raw.params['session_id']?.toString();

  String get id => raw.id;
  String get method => raw.method;
  Map<String, dynamic> get params => raw.params;
}

class NextGenGateway extends ChangeNotifier {
  NextGenGateway(
    this.connection, {
    DashboardClient? dashboard,
    bool? desktopLocalTokenWs,
  }) : _desktopLocalTokenWs =
           desktopLocalTokenWs ?? isDesktopLocalRuntimeEnabled,
       url = GatewayUrl.parse(
         connection.singleLoginUrl ??
             DesktopGatewayClient.normalizedGatewayBaseUrl(connection),
       ),
       dashboard = dashboard ?? DashboardClient.fromConnection(connection) {
    // NextGen reads chats from the dashboard for every connection, so stored
    // ids always match the ones its `/api/ws` socket resumes.
    api = DashboardApiClient.withDashboard(this.dashboard, profile: profile);
    _draftAccount = ConnectionMutationBarrier.capture(connection.id);
    writes = DashboardSessionWrites(this.dashboard, profile: profile);
    workspace = RemoteWorkspaceOwner(
      connectionId: connection.id,
      expectedBaseUrl: DesktopGatewayClient.normalizedGatewayBaseUrl(
        connection,
      ),
      profile: profile,
      dashboard: this.dashboard,
      connect: connected,
      ownsSocket: (ws) => !_disposed && identical(ws, _ws) && ws.isConnected,
    );
    SystemSleepGate.instance.addListener(_onSystemSleep);
  }

  final bool _desktopLocalTokenWs;

  /// The socket was stopped because the computer slept or the session
  /// locked; it restarts when [SystemSleepGate] clears. Open chats resume
  /// through [reconnected]; nothing is sent again.
  bool _pausedForSleep = false;

  void _onSystemSleep() {
    if (_disposed) return;
    if (SystemSleepGate.instance.value) {
      if (!_running) return;
      stop();
      _pausedForSleep = true;
      return;
    }
    if (!_pausedForSleep) return;
    _pausedForSleep = false;
    _attempt = 0;
    start();
  }

  late final RemoteWorkspaceOwner workspace;
  late final draftPresentation = ChatPresentationRegistry.forConnection(
    connection,
  );
  late final Object? _draftAccount;
  bool get draftAccountCurrent =>
      !_disposed &&
      ConnectionMutationBarrier.isCurrent(connection.id, _draftAccount);

  /// Browsers and attachment cards close their own clients, never the live gateway.
  RemoteFilesClient createFilesClient({
    String? sessionId,
    int? maxDownloadBytes,
  }) => RemoteFilesClient.fromConnection(
    connection,
    profile: profile,
    sessionId: sessionId,
    maxDownloadBytes: maxDownloadBytes,
  );

  NgProjects? _projects;
  GatewayWakeWordController? _wakeWord;
  VoiceLiveModeController? _voiceLiveMode;
  GatewayAudioTransport? _audioTransport;

  NgProjects projects(SharedPreferences preferences) =>
      _projects ??= NgProjects(this, preferences);

  /// Gateway-backed wake-word controller scoped to this connection/profile.
  GatewayWakeWordController get wakeWord =>
      _wakeWord ??= GatewayWakeWordController(
        transport: GatewayWakeTransport.fromNextGen(this),
      );

  @visibleForTesting
  set debugWakeWord(GatewayWakeWordController? controller) {
    _wakeWord?.dispose();
    _wakeWord = controller;
  }

  /// Gateway-backed GPT-Live / Chained mode controller for this profile.
  VoiceLiveModeController get voiceLiveMode =>
      _voiceLiveMode ??= VoiceLiveModeController.fromNextGen(this);

  @visibleForTesting
  set debugVoiceLiveMode(VoiceLiveModeController? controller) {
    _voiceLiveMode?.dispose();
    _voiceLiveMode = controller;
  }

  /// Streaming audio transport reusing this gateway's dashboard and auth.
  GatewayAudioTransport get audioTransport =>
      _audioTransport ??= GatewayAudioTransport.fromNextGen(
        this,
        desktopLocalTokenWs: _desktopLocalTokenWs,
      );

  @visibleForTesting
  set debugAudioTransport(GatewayAudioTransport? transport) {
    _audioTransport?.dispose();
    _audioTransport = transport;
  }

  GptLiveTransport createGptLiveTransport() =>
      GptLiveGatewayTransport.fromDashboard(dashboard, profile: profile);

  final SavedConnection connection;
  final GatewayUrl url;
  final DashboardClient dashboard;

  /// Session/history REST surface (dashboard-backed for single sign-in).
  /// Assignable so tests can serve history pages.
  late DashboardApiClient api;
  late final DashboardSessionWrites writes;

  String? get profile {
    final p = connection.gatewayProfile?.trim();
    return p == null || p.isEmpty ? null : p;
  }

  NgConnectionState _state = const NgConnectionState(NgConnectionPhase.idle);
  NgConnectionState get state => _state;

  WsClient? _ws;
  WsClient? get socket => _ws;
  Map<String, dynamic>? readyFrame;
  bool get sessionAuthority =>
      WsClient.readyFrameHasSessionAuthority(readyFrame);
  bool get resumedHandshake =>
      WsClient.readyFrameHasResumedHandshake(readyFrame);
  bool get changeEventsAvailable =>
      WsClient.readyFrameHasChangeEvents(readyFrame);
  String? get skinEtag =>
      _ws?.skinEtag ?? WsClient.readyFrameSkinEtag(readyFrame);
  ClientCapabilities? get clientCapabilities => _ws?.clientCapabilities;
  RuntimeDescription? get runtimeDescription => _ws?.runtimeDescription;
  GatewayCapabilities? get gatewayCapabilities => _ws?.gatewayCapabilities;
  Set<String> get canonicalCapabilities =>
      _ws?.canonicalCapabilities ?? const <String>{};
  bool hasCanonicalCapability(String capability) =>
      _ws?.hasCanonicalCapability(capability) ?? false;
  bool get supportsPluginRpc => _ws?.supportsPluginRpc ?? false;
  bool get supportsSessionListCursor => _ws?.supportsSessionListCursor ?? false;
  bool get supportsClientActivity => _ws?.supportsClientActivity ?? false;
  bool get perSessionExclusiveSubmit => _ws?.perSessionExclusiveSubmit ?? false;
  bool get supportsClarifyBatch => _ws?.supportsClarifyBatch ?? false;
  bool get supportsProjectSessionsPaging =>
      _ws?.supportsProjectSessionsPaging ?? false;
  bool get isApprovalReceivedUnsupported =>
      _ws?.isApprovalReceivedUnsupported ?? false;
  bool get isRequestAnswerUnsupported =>
      _ws?.isRequestAnswerUnsupported ?? false;
  bool get canAttachFileNow => !_disposed && (_ws?.isConnected == true);

  @visibleForTesting
  Duration helloTimeout = WsClient.defaultHelloTimeout;

  /// Sends `approval.received` once an approval card is actually rendered on
  /// screen (`prompt_voice.py:328`), starting the server's timeout clock.
  Future<bool> acknowledgeApprovalReceived({
    required String sessionId,
    required String requestId,
  }) async {
    final ws = _ws;
    if (_disposed || ws == null || !ws.isConnected) return false;
    return ws.acknowledgeApprovalReceived(
      sessionId: sessionId,
      requestId: requestId,
    );
  }

  /// Answers an open server→client request whose original live frame this
  /// client missed (`request.answer`, `prompt_voice.py:301`). Settles local
  /// open-request bookkeeping when the server answers `ok` or `expired`.
  Future<OpenRequestAnswerStatus> answerOpenRequest({
    required String id,
    required Map<String, dynamic> result,
    bool Function()? maySend,
  }) async {
    final ws = _ws;
    if (_disposed || ws == null || !ws.isConnected) {
      return OpenRequestAnswerStatus.unsupported;
    }
    try {
      final status = await ws.answerOpenRequest(
        id: id,
        result: result,
        maySend: maySend,
      );
      if (!_disposed &&
          (status == OpenRequestAnswerStatus.ok ||
              status == OpenRequestAnswerStatus.expired)) {
        resolveRequest(id);
      }
      return status;
    } catch (_) {
      return OpenRequestAnswerStatus.unsupported;
    }
  }

  /// Surfaces an open server→client request whose live frame this client never
  /// received (for example from a snapshot or `approval.pending`), wiring its
  /// response through `request.answer`. Never clobbers an already-open live
  /// request carrying the same [id].
  bool surfaceMissedOpenRequest({
    required String id,
    required String method,
    Map<String, dynamic> params = const <String, dynamic>{},
  }) {
    final requestId = id.trim();
    if (_disposed ||
        requestId.isEmpty ||
        !answerableMethods.contains(method) ||
        openRequests.containsKey(requestId)) {
      return false;
    }
    final request = GatewayServerRequest.synthetic(
      id: requestId,
      method: method,
      params: Map<String, dynamic>.from(params),
      respondGuarded: (result, maySend) {
        final ws = _ws;
        if (_disposed ||
            ws == null ||
            !ws.isConnected ||
            ws.isRequestAnswerUnsupported ||
            !maySend()) {
          return false;
        }
        unawaited(
          answerOpenRequest(id: requestId, result: result, maySend: maySend),
        );
        return true;
      },
      respond: (result) {
        final ws = _ws;
        if (_disposed ||
            ws == null ||
            !ws.isConnected ||
            ws.isRequestAnswerUnsupported) {
          return false;
        }
        unawaited(answerOpenRequest(id: requestId, result: result));
        return true;
      },
    );
    final wrapped = NgServerRequest(request);
    _dropped.remove(requestId);
    openRequests[requestId] = wrapped;
    if (!_requests.isClosed) _requests.add(wrapped);
    if (!_disposed) {
      notifyListeners();
      noteChatActivityChanged();
    }
    return true;
  }

  /// Reads canonical authority capabilities via `runtime.describe`, notifying
  /// listeners once resolved. Returns `null` cleanly on older gateways.
  Future<RuntimeDescription?> describeRuntime() async {
    final ws = _ws;
    if (ws == null || !ws.isConnected) return null;
    final previous = ws.runtimeDescription;
    final description = await ws.describeRuntime();
    if (!_disposed && description != null && description != previous) {
      notifyListeners();
    }
    return description;
  }

  /// Reads build-level gateway capabilities via `gateway.capabilities`,
  /// notifying listeners once resolved. Returns `null` cleanly on older
  /// gateways.
  Future<GatewayCapabilities?> fetchGatewayCapabilities() async {
    final ws = _ws;
    if (ws == null || !ws.isConnected) return null;
    final previous = ws.gatewayCapabilities;
    final caps = await ws.fetchGatewayCapabilities();
    if (!_disposed && caps != null && caps != previous) {
      notifyListeners();
    }
    return caps;
  }

  /// Per-session replay windows delivered by the latest folded `client.hello`
  /// handshake, consumed once per session by `_catchUp` and bounded to
  /// [kMaxHelloSessions].
  final Map<String, SessionReplaySnapshot> _foldedReplays = {};

  /// Consumes and returns the folded `client.hello` replay window for
  /// [sessionId], or null when none was folded (older gateway, fallback, or
  /// already consumed).
  SessionReplaySnapshot? takeFoldedReplay(String sessionId) =>
      _foldedReplays.remove(sessionId);

  @visibleForTesting
  int get foldedReplayCount => _foldedReplays.length;

  /// Records a folded `client.hello` replay batch, capping the per-session map
  /// at [kMaxHelloSessions] so an oversized server answer cannot grow it
  /// unboundedly.
  void _storeFoldedReplays(List<SessionReplaySnapshot> snapshots) {
    _foldedReplays.clear();
    for (final snap in snapshots) {
      if (_foldedReplays.length >= kMaxHelloSessions &&
          !_foldedReplays.containsKey(snap.sessionId)) {
        break;
      }
      _foldedReplays[snap.sessionId] = snap;
    }
  }

  ClientHelloRequest _buildHelloRequest() {
    final cursors = <HelloReplayCursor>[];
    final seen = <String>{};
    for (final chat in _trackedChats.whereType<NgReplayCursorProvider>()) {
      final cursor = chat.helloReplayCursor;
      if (cursor == null || !seen.add(cursor.sessionId)) continue;
      cursors.add(cursor);
    }
    String? procEpoch;
    final params = readyFrame?['params'];
    final payload = params is Map ? params['payload'] : null;
    if (payload is Map && payload['replay_epoch'] is String) {
      procEpoch = payload['replay_epoch'] as String;
    }
    return ClientHelloRequest(
      serverRequests: true,
      replayEpoch: procEpoch,
      cursors: cursors,
    );
  }

  final _events = StreamController<StreamEvent>.broadcast();
  final _requests = StreamController<NgServerRequest>.broadcast();
  final _reconnected = StreamController<void>.broadcast();
  final _withdrawn = StreamController<String>.broadcast();

  /// Every server event on the current socket.
  Stream<StreamEvent> get events => _events.stream;

  /// Server→client requests on the current socket.
  Stream<NgServerRequest> get serverRequests => _requests.stream;

  /// Fires after each successful (re)connection, so open chats can resume.
  Stream<void> get reconnected => _reconnected.stream;

  /// Requests not yet answered, by id, so a chat opened later still sees them.
  final Map<String, NgServerRequest> openRequests = {};

  /// Open `preview.read` / `preview.act` requests on the current socket. Kept
  /// separate from [openRequests] so automatic browser bridges never trigger
  /// `needsYou` badges or push notifications.
  final Map<String, GatewayServerRequest> _openPreviewRequests = {};
  final List<
    bool Function(GatewayServerRequest request, {required bool fallbackOnly})
  >
  _previewHandlers = [];

  /// Whether this Hermes can show its browser (the `ares_browser_view`
  /// plugin over a reachable browser). Null until asked.
  bool? hostBrowserAvailable;
  Future<bool>? _hostBrowserProbe;
  DateTime? _hostBrowserProbedAt;

  /// How long a "no" stands before the server is asked again.
  static const hostBrowserRetry = Duration(seconds: 60);

  @visibleForTesting
  Future<bool> Function()? debugHostBrowserProbe;

  /// Asks once whether the host browser can be shown; a "no" is asked again
  /// only after [hostBrowserRetry]. Never throws.
  Future<bool> probeHostBrowser() {
    if (hostBrowserAvailable == true) return Future.value(true);
    final running = _hostBrowserProbe;
    if (running != null) return running;
    final last = _hostBrowserProbedAt;
    if (hostBrowserAvailable == false &&
        last != null &&
        DateTime.now().difference(last) < hostBrowserRetry) {
      return Future.value(false);
    }
    Future<bool> ask() async {
      try {
        final probe = debugHostBrowserProbe;
        if (probe != null) return await probe();
        final status = await dashboard.hostBrowserStatus(
          check: () {
            if (_disposed) throw StateError('closed');
          },
        );
        return status.ready;
      } catch (_) {
        return false;
      }
    }

    return _hostBrowserProbe = ask().then((ok) {
      _hostBrowserProbe = null;
      _hostBrowserProbedAt = DateTime.now();
      if (!_disposed) hostBrowserAvailable = ok;
      return ok;
    });
  }

  /// Registers a chat's handler for `preview.read` / `preview.act` requests.
  /// Returns an idempotent unregister function.
  void Function() registerPreviewRequestHandler(
    bool Function(GatewayServerRequest request, {required bool fallbackOnly})
    handler,
  ) {
    _previewHandlers.add(handler);
    return () => _previewHandlers.remove(handler);
  }

  /// True while the exact [request] instance is still open on the current
  /// socket (not cancelled, settled, or dropped).
  bool isPreviewRequestOpen(GatewayServerRequest request) =>
      !_disposed && identical(_openPreviewRequests[request.id], request);

  /// Marks a preview request settled on the current socket.
  void forgetPreviewRequest(String id) {
    _openPreviewRequests.remove(id);
  }

  /// Dispatches a `preview.read` / `preview.act` request to the owning chat's
  /// Agent Browser handler.
  bool acceptPreviewRequest(
    GatewayServerRequest request, {
    required bool fallbackOnly,
  }) {
    if (_disposed) return false;
    _openPreviewRequests[request.id] = request;
    for (final handler in List.of(_previewHandlers)) {
      try {
        if (handler(request, fallbackOnly: fallbackOnly)) return true;
      } catch (_) {}
    }
    if (identical(_openPreviewRequests[request.id], request)) {
      _openPreviewRequests.remove(request.id);
    }
    return false;
  }

  /// Exercises the full `preview.read` / `preview.act` dispatch order (open
  /// Agent Browser → synchronous [PreviewPeers] reader → disabled/unsupported
  /// fallback → `-32601`) without needing a live WebSocket.
  @visibleForTesting
  bool debugPreviewRequest(
    GatewayServerRequest request, {
    PreviewPeers? readerPeers,
  }) {
    if (acceptPreviewRequest(request, fallbackOnly: false)) return true;
    final readerAnswer = readerPeers?.answer(
      request.method,
      request.params,
      replayed: request.replayed,
    );
    if (readerAnswer != null) {
      request.respond(readerAnswer);
      return true;
    }
    if (readerPeers?.shares(request.params['session_id']) != true &&
        acceptPreviewRequest(request, fallbackOnly: true)) {
      return true;
    }
    request.fail(-32601, 'No shared preview for this operation');
    return false;
  }

  /// Live session id → stored session id, for every chat opened on this
  /// socket, so the sidebar can tell which stored chats are waiting on you.
  final Map<String, String> _storedByRuntime = {};

  void bindRuntime(String runtimeId, String storedId) {
    if (_storedByRuntime[runtimeId] == storedId) return;
    _storedByRuntime[runtimeId] = storedId;
    if (!_disposed) notifyListeners();
  }

  /// The stored session behind live session [runtimeId], when known.
  String? storedIdFor(String runtimeId) => _storedByRuntime[runtimeId];

  /// Stored ids of chats blocked on an approval, question or secret.
  Set<String> get needsYou => {
    for (final r in openRequests.values)
      if (r.sessionId != null) _storedByRuntime[r.sessionId!] ?? r.sessionId!,
  };

  /// Requests a dropped socket took with it, by id → live session id. A
  /// dropped connection is no answer: the server may still wait on each, so
  /// its notification stays up until a redelivery confirms it, or a
  /// `request.cancel` or an authoritative read settles it.
  final Map<String, String> _dropped = {};
  static const _maxDropped = 64;

  /// The socket is gone: its requests can no longer be answered on it.
  void _forgetSocket() {
    _ws = null;
    _foldedReplays.clear();
    _rememberDropped();
    openRequests.clear();
    _openPreviewRequests.clear();
    _storedByRuntime.clear();
  }

  /// Drops the socket as a lost connection does (tests only).
  @visibleForTesting
  void debugDropSocket() {
    _forgetSocket();
    if (!_disposed) notifyListeners();
  }

  void _rememberDropped() {
    for (final entry in openRequests.entries) {
      final sid = entry.value.sessionId;
      if (sid != null) _dropped[entry.key] = sid;
    }
    while (_dropped.length > _maxDropped) {
      _dropped.remove(_dropped.keys.first);
    }
  }

  /// Whether [id] may still be waiting for an answer: open on this socket,
  /// or open on a dropped one and not settled since.
  bool awaitsAnswer(String id) =>
      openRequests.containsKey(id) || _dropped.containsKey(id);

  /// Live chat controllers bound to this gateway (active or parked).
  final Set<NgTrackedChat> _trackedChats = {};
  final LinkedHashMap<String, NgTrackedChat> _parkedChats = LinkedHashMap();
  NgTrackedChat? _parkedActiveChat;
  final List<VoidCallback> _activityListeners = [];

  /// True while [NextGenHome] retains this gateway in the background after the
  /// user switched to another server profile with active work still running.
  bool retainedInBackground = false;

  /// Callback installed by [NextGenHome] while this gateway is parked so a
  /// retained chat finishing out of view still triggers background alerts and
  /// settlement bookkeeping without a mounted [NgMainPage].
  void Function(NgTrackedChat chat)? onParkedTurnFinished;

  /// Deduplication state shared between the mounted [NgMainPage] and a parked
  /// background watcher so switching profiles never duplicates or strands
  /// notifications.
  final Map<
    String,
    ({
      HermesNotificationKind kind,
      String? sessionId,
      String connectionId,
      String? profile,
    })
  >
  postedNotificationRequests = {};
  final LinkedHashSet<String> notifiedRequestIds = LinkedHashSet();
  static const maxNotifiedRequestIds = 256;
  final Set<String> postedReplySessionIds = {};

  bool rememberNotifiedRequest(String id) {
    if (!notifiedRequestIds.add(id)) return false;
    while (notifiedRequestIds.length > maxNotifiedRequestIds) {
      notifiedRequestIds.remove(notifiedRequestIds.first);
    }
    return true;
  }

  Iterable<NgTrackedChat> get trackedChats => List.of(_trackedChats);

  bool get isDisposed => _disposed;

  bool get hasRunningChat => _trackedChats.any(
    (c) =>
        c.running ||
        (c is NgOwnedWorkProvider &&
            (c as NgOwnedWorkProvider).hasOwnedRunningWork),
  );

  bool get hasOpenWork =>
      hasRunningChat ||
      openRequests.isNotEmpty ||
      _trackedChats.any(
        (c) =>
            c.hasOpenRequest ||
            (c is NgOwnedWorkProvider &&
                (c as NgOwnedWorkProvider).hasOwnedOpenRequest),
      );

  void addActivityListener(VoidCallback listener) =>
      _activityListeners.add(listener);

  void removeActivityListener(VoidCallback listener) =>
      _activityListeners.remove(listener);

  void registerChat(NgTrackedChat chat) {
    if (_disposed) return;
    _trackedChats.add(chat);
    noteChatActivityChanged();
  }

  void unregisterChat(NgTrackedChat chat) {
    _trackedChats.remove(chat);
    if (identical(_parkedActiveChat, chat)) _parkedActiveChat = null;
    _parkedChats.removeWhere((_, value) => identical(value, chat));
    noteChatActivityChanged();
  }

  void noteChatActivityChanged() {
    if (_disposed) return;
    for (final listener in List.of(_activityListeners)) {
      listener();
    }
  }

  /// Transfers live chat controllers from an unmounting [NgMainPage] so a
  /// retained background gateway keeps receiving wire events and approvals.
  void parkChats({
    NgTrackedChat? active,
    required Map<String, NgTrackedChat> cached,
  }) {
    if (_disposed) return;
    _parkedActiveChat = active;
    _parkedChats
      ..clear()
      ..addAll(cached);
    final activeId = active?.storedId;
    if (active != null && activeId != null && activeId.isNotEmpty) {
      _parkedChats[activeId] = active;
    }
  }

  /// Hands back parked chat controllers when [NgMainPage] remounts on this
  /// retained gateway.
  ({NgTrackedChat? active, Map<String, NgTrackedChat> cached})
  takeParkedChats() {
    final active = _parkedActiveChat;
    final cached = Map<String, NgTrackedChat>.of(_parkedChats);
    _parkedActiveChat = null;
    _parkedChats.clear();
    return (active: active, cached: cached);
  }

  /// Canonical clarify prompts whose answer RPC is still in flight, and the
  /// subset the server settled (deadline `request.cancel`) before the RPC
  /// came back. A late RPC error for a settled prompt must not re-present:
  /// the question is closed, and re-presenting it would produce a card no
  /// answer can dismiss. Every entry is consumed by its RPC's completion
  /// (the call carries its own timeout), so both sets stay bounded by the
  /// number of in-flight answers.
  final _clarifyInFlight = <String>{};
  final _clarifySettled = <String>{};

  /// Marks [id] answered (or cancelled) and tells listeners.
  void resolveRequest(String id) {
    _openPreviewRequests.remove(id);
    // The answer path retires the request synchronously when it dispatches
    // the RPC, so a settle that finds the id already gone while its answer
    // RPC is in flight is the server's: tombstone it.
    if (_clarifyInFlight.contains(id) &&
        !openRequests.containsKey(id) &&
        !_dropped.containsKey(id)) {
      _clarifySettled.add(id);
    }
    final open = openRequests.remove(id) != null;
    final dropped = _dropped.remove(id) != null;
    if (!open && !dropped) return;
    if (!_withdrawn.isClosed) _withdrawn.add(id);
    if (open && !_disposed) {
      notifyListeners();
      noteChatActivityChanged();
    }
  }

  /// Ids of requests answered, withdrawn by the server, or found settled by
  /// an authoritative read: a chat showing one takes its card down.
  Stream<String> get withdrawnRequests => _withdrawn.stream;

  /// Ids of the cached requests (open, or taken by a dropped socket) that
  /// belong to any of [sessionIds] (runtime or stored ids). Capture this
  /// before an authoritative read so a request that arrives while the read is
  /// in flight is never mistaken for settled.
  Set<String> openRequestIdsFor(Iterable<String?> sessionIds) {
    final ids = sessionIds.whereType<String>().toSet();
    if (ids.isEmpty) return const {};
    return {
      for (final entry in openRequests.entries)
        if (_belongsTo(entry.value.sessionId, ids)) entry.key,
      for (final entry in _dropped.entries)
        if (_belongsTo(entry.value, ids)) entry.key,
    };
  }

  bool _belongsTo(String? sid, Set<String> sessionIds) {
    if (sid == null) return false;
    return sessionIds.contains(sid) ||
        sessionIds.contains(_storedByRuntime[sid]);
  }

  /// Applies the server's authoritative `open_requests` for one session (a
  /// `session.resume` or `session.events.since` reply): every request in
  /// [known] (cached when the read started) that the server no longer lists
  /// was settled — answered on another device, timed out or withdrawn — and
  /// is dropped; the listed ones are (re)delivered. A reply without the list
  /// ([open] not a List) says nothing and changes nothing. Never answers
  /// anything.
  ///
  /// [listsPrompts] is false for a canonical `session.events.since` reply:
  /// its list holds the owner's server requests only, never the questions
  /// and approvals it publishes as events (those come back in a
  /// `session.resume` snapshot's `prompts`). A prompt missing from it is
  /// still open, and is left alone; its own `*.settled` event takes it down.
  void reconcileOpenRequests(
    Object? open, {
    required Set<String> known,
    bool listsPrompts = true,
  }) {
    if (open is! List) return;
    final socket = this.socket;
    _dropUnlisted(open, {
      for (final id in known)
        if (listsPrompts || socket == null || !socket.holdsCanonicalPrompt(id))
          id,
    });
    // Skip entries already open on this live socket (for example already
    // delivered by `client.hello`'s top-level `open_requests` or a live frame).
    final fresh = [
      for (final raw in open)
        if (raw is Map &&
            raw['id'] is String &&
            !openRequests.containsKey(raw['id']))
          raw,
    ];
    if (fresh.isNotEmpty) socket?.deliverOpenRequests(fresh);
  }

  void _dropUnlisted(Object? open, Set<String> known) {
    if (open is! List) return;
    final listed = {
      for (final raw in open)
        if (raw is Map && raw['id'] is String) raw['id'] as String,
    };
    for (final id in known) {
      if (!listed.contains(id)) resolveRequest(id);
    }
  }

  /// Re-reads which cached requests the server still has open and drops the
  /// rest. Needed for the legacy sidecar gateway only: when another client
  /// answers, it settles the request without telling the other viewers
  /// (`tui_gateway/server_requests.py` sends `request.cancel` only for a
  /// timeout or withdrawal). A session-authority gateway always withdraws a
  /// settled request with `request.cancel reason: resolved` to every attached
  /// viewer, and its `session.events.since` moves this connection's replay
  /// cursor, so it is not probed. A failed read leaves the cache as it is.
  Future<void> revalidateOpenRequests({Set<String>? sessions}) async {
    if (_disposed || sessionAuthority) return;
    final bySession = <String, Set<String>>{};
    void add(String id, String? sid) {
      if (sid == null || (sessions != null && !sessions.contains(sid))) return;
      bySession.putIfAbsent(sid, () => <String>{}).add(id);
    }

    for (final entry in openRequests.entries) {
      add(entry.key, entry.value.sessionId);
    }
    for (final entry in _dropped.entries) {
      add(entry.key, entry.value);
    }
    await Future.wait([
      for (final entry in bySession.entries)
        _revalidateSession(entry.key, entry.value),
    ]);
  }

  /// Larger than any event seq, so the read carries `open_requests` and no
  /// replayed events.
  static const _probeLastSeen = 9007199254740991;

  Future<void> _revalidateSession(String sessionId, Set<String> known) async {
    final inFlight = _probing[sessionId];
    if (inFlight != null) return inFlight;
    final probe = () async {
      try {
        final reply = await call('session.events.since', {
          'session_id': sessionId,
          'last_seen': _probeLastSeen,
        }, timeout: const Duration(seconds: 10));
        if (_disposed) return;
        final open = reply['open_requests'];
        _dropUnlisted(open, known);
        if (open is List) {
          // A dropped socket's request the server still waits on is
          // answerable again on this one.
          final restore = [
            for (final raw in open)
              if (raw is Map && _dropped.containsKey(raw['id'])) raw,
          ];
          if (restore.isNotEmpty) socket?.deliverOpenRequests(restore);
        }
      } catch (_) {
        // Unknown: keep what the socket delivered.
      }
    }();
    _probing[sessionId] = probe;
    try {
      await probe;
    } finally {
      if (identical(_probing[sessionId], probe)) _probing.remove(sessionId);
    }
  }

  final Map<String, Future<void>> _probing = {};
  final Map<String, Timer> _activityProbes = {};

  /// Every server event on the socket, before chats see it. A withdrawal is
  /// applied here for every session — not only the one whose chat is open —
  /// so the needs-you highlight and notifications follow it. On the legacy
  /// gateway, activity in a session parked on a request (the agent carried
  /// on: someone answered elsewhere) re-reads that session's open requests.
  void _onSocketEvent(StreamEvent event) {
    if (event.type == 'request.cancel') {
      final id =
          (event.data['id'] ??
                  event.data['request_id'] ??
                  event.data['prompt_id'])
              ?.toString();
      if (id != null && id.isNotEmpty) resolveRequest(id);
    } else if (event.type == 'approval.cancelled') {
      _handleApprovalCancelled(event);
    } else if (event.type == 'session.reclaimed') {
      _handleSessionReclaimed(event);
    } else if (event.type == 'clarify.request') {
      // A session-authority gateway publishes one `clarify.request` event per
      // question (prompt_id, execution_generation, question, choices,
      // multi_select) when the submitter didn't declare `clarify_batch`.
      // Surface it through the same request path the JSON-RPC shape uses.
      _surfaceCanonicalClarify(event);
      if (!_events.isClosed) _events.add(event);
      return;
    } else {
      _scheduleActivityProbe(event.sessionId);
    }
    if (!_events.isClosed) _events.add(event);
  }

  /// Drops pending approval cards named by an `approval.cancelled` broadcast
  /// (`hermes-agent/tui_gateway/contracts/events.py:605-622`), matching
  /// Desktop's `lifecycle.ts:172-195`: named `request_ids` clear only those
  /// matching ids (sparing any newer approval on the same session); an empty
  /// list clears every pending approval for that session.
  void _handleApprovalCancelled(StreamEvent event) {
    final cancelled = ApprovalCancelledEvent.fromEvent(event);
    if (cancelled == null) return;
    final targetSessions = <String>{
      if (cancelled.sessionId.isNotEmpty) cancelled.sessionId,
      if (cancelled.storedSessionId.isNotEmpty) cancelled.storedSessionId,
    };
    if (targetSessions.isEmpty) return;
    final ids = cancelled.requestIds.toSet();
    final toResolve = <String>[];
    for (final entry in openRequests.entries) {
      final req = entry.value;
      if (req.method != 'approval') continue;
      if (!_belongsTo(req.sessionId, targetSessions)) continue;
      final queueId = req.params['request_id']?.toString().trim();
      if (ids.isEmpty ||
          ids.contains(entry.key) ||
          (queueId != null && ids.contains(queueId))) {
        toResolve.add(entry.key);
      }
    }
    for (final entry in _dropped.entries) {
      if (!_belongsTo(entry.value, targetSessions)) continue;
      if (ids.isEmpty || ids.contains(entry.key)) {
        toResolve.add(entry.key);
      }
    }
    for (final id in toResolve) {
      resolveRequest(id);
    }
  }

  /// Clears cached runtime bindings and parked prompts for a reclaimed live
  /// session (`session.reclaimed`, `events.py:594-602`), matching Desktop's
  /// `lifecycle.ts:197-239`.
  void _handleSessionReclaimed(StreamEvent event) {
    final reclaimed = SessionReclaimedEvent.fromEvent(event);
    if (reclaimed == null || reclaimed.sessionId.isEmpty) return;
    final runtimeId = reclaimed.sessionId;
    _foldedReplays.remove(runtimeId);
    final toResolve = <String>[
      for (final entry in openRequests.entries)
        if (entry.value.sessionId == runtimeId) entry.key,
      for (final entry in _dropped.entries)
        if (entry.value == runtimeId) entry.key,
    ];
    for (final id in toResolve) {
      resolveRequest(id);
    }
    final removedBinding = _storedByRuntime.remove(runtimeId) != null;
    if (removedBinding && !_disposed) {
      notifyListeners();
    }
  }

  /// Builds and delivers a [NgServerRequest] for a canonical `clarify.request`
  /// event; false when the event carries no usable identity.
  bool _surfaceCanonicalClarify(StreamEvent event) =>
      _presentCanonicalClarify(event.data);

  /// Surfaces one canonical clarify question. Also re-presents a question
  /// whose answer RPC failed, so a refused send returns the card to the user
  /// instead of silently dropping their answer.
  bool _presentCanonicalClarify(Map<String, dynamic> p) {
    if (_disposed) return false;
    final id =
        p['prompt_id']?.toString().trim() ??
        p['request_id']?.toString().trim() ??
        p['id']?.toString().trim() ??
        '';
    if (id.isEmpty) return false;
    if (openRequests.containsKey(id)) return false;
    if (_events.isClosed) return false;
    // One a dropped socket took is redelivered here: still open (#531).
    _dropped.remove(id);
    final request = GatewayServerRequest.synthetic(
      id: id,
      method: 'clarify',
      params: Map<String, dynamic>.from(p),
      respond: (result) => _respondCanonicalClarify(id, result, p),
      respondGuarded: (result, maySend) =>
          _respondCanonicalClarify(id, result, p, maySend: maySend),
    );
    final wrapped = NgServerRequest(request);
    openRequests[id] = wrapped;
    if (!_requests.isClosed) _requests.add(wrapped);
    if (!_disposed) {
      notifyListeners();
      noteChatActivityChanged();
    }
    return true;
  }

  /// Sends a canonical clarify answer through the socket. The legacy peer-request
  /// path responds via a JSON-RPC server response; a canonical event is answered
  /// via the `clarify.respond` RPC (one prompt per event, flat question shape).
  /// A refused RPC re-presents the question: claiming delivery while the answer
  /// never reached the gateway would drop it silently and leave the agent
  /// waiting out its own deadline.
  bool _respondCanonicalClarify(
    String id,
    Map<String, dynamic> result,
    Map<String, dynamic> question, {
    bool Function()? maySend,
  }) {
    final socket = this.socket;
    if (socket == null || !socket.isConnected) return false;
    // A stock batch (`questions[]`) is answered per question with its qid;
    // reading only `answer` sent one empty reply for the whole batch (#531).
    final answers = result['answers'];
    final List<({String? questionId, String answer})> replies =
        answers is Map && answers.isNotEmpty
        ? [
            for (final entry in answers.entries)
              (
                questionId: entry.key.toString(),
                answer: entry.value?.toString() ?? '',
              ),
          ]
        : [(questionId: null, answer: result['answer']?.toString() ?? '')];
    _clarifyInFlight.add(id);
    // The same guarded `clarify.respond` frame WsClient.respondToClarify
    // sends, through the gateway's guarded call so a refusal is seen.
    unawaited(
      Future.wait([
        for (final reply in replies)
          callGuarded('clarify.respond', {
            'request_id': id,
            'answer': reply.answer,
            'question_id': ?reply.questionId,
          }, maySend: maySend),
      ]).then<void>(
        (_) {
          _clarifyInFlight.remove(id);
          _clarifySettled.remove(id);
        },
        onError: (_, _) {
          _clarifyInFlight.remove(id);
          // A prompt the server settled while the answer was in flight stays
          // settled; anything else returns to the user for a retry.
          if (_clarifySettled.remove(id)) return;
          _presentCanonicalClarify(question);
        },
      ),
    );
    return true;
  }

  void _scheduleActivityProbe(String? sessionId) {
    if (sessionId == null || _disposed || sessionAuthority) return;
    if (_activityProbes.containsKey(sessionId)) return;
    if (!openRequests.values.any((r) => r.sessionId == sessionId) &&
        !_dropped.containsValue(sessionId)) {
      return;
    }
    _activityProbes[sessionId] = Timer(const Duration(seconds: 1), () {
      _activityProbes.remove(sessionId);
      unawaited(revalidateOpenRequests(sessions: {sessionId}));
    });
  }

  bool _running = false;
  bool _disposed = false;
  int _attempt = 0;
  int _ticketRejections = 0;
  Completer<void>? _wake;
  final _connectionWaits = <Completer<WsClient>>{};
  DateTime? _connectedAt;

  static const _backoff = [1, 2, 4, 8, 16, 30];
  static const answerableMethods = {
    'approval',
    'setup_beat',
    'clarify',
    'sudo',
    'secret',
    'vault.unlock_prompt',
    'vault.code',
    'vault.save_login',
    // Client-executed tools (phone use): answered by PhoneToolRequestBroker
    // through the owning chat; only sent to clients that declared them.
    'client.tool',
  };

  void _set(NgConnectionState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Starts keeping the socket alive. Safe to call repeatedly. While the
  /// computer sleeps or the session is locked it waits for the wake.
  void start() {
    if (_running || _disposed || _localRuntimeRecovery) return;
    if (SystemSleepGate.instance.value) {
      _pausedForSleep = true;
      return;
    }
    _running = true;
    unawaited(_loop());
  }

  /// Set by the app root for the on-device account. A user Retry must first
  /// verify (and if needed restart) the local runtime: redialing the dead
  /// loopback port of a runtime Android stopped/froze can never recover.
  void Function()? onLocalRuntimeRetry;

  /// User-initiated Retry (connection banner). Remote accounts, and local
  /// ones without a recovery owner, keep plain transport [retry].
  void requestRetry() {
    final hook = onLocalRuntimeRetry;
    if (!_disposed && connection.isLocalDevice && hook != null) {
      hook();
      return;
    }
    retry();
  }

  bool _localRuntimeRecovery = false;

  /// True while the app root is restarting the on-device runtime for this
  /// gateway; the socket loop is parked and does not redial.
  bool get localRuntimeRecovering => _localRuntimeRecovery;

  /// Parks the socket loop while the local runtime is (re)started, showing
  /// [status]. Waiters fail exactly as on a dropped connection; nothing that
  /// was in flight is resent.
  void beginLocalRuntimeRecovery(String status) {
    if (_disposed || !connection.isLocalDevice) return;
    _localRuntimeRecovery = true;
    stop();
    _set(NgConnectionState(NgConnectionPhase.connecting, reason: status));
  }

  /// Ends [beginLocalRuntimeRecovery]: reconnects to the same verified
  /// endpoint, or shows [failure] with Retry available.
  void endLocalRuntimeRecovery({String? failure}) {
    if (!_localRuntimeRecovery || _disposed) return;
    _localRuntimeRecovery = false;
    if (failure != null) {
      _fail(failure);
      return;
    }
    _attempt = 0;
    _ticketRejections = 0;
    start();
  }

  /// Skips the current backoff wait, or restarts after a failure.
  void retry() {
    if (!_running) {
      _attempt = 0;
      _ticketRejections = 0;
      start();
      return;
    }
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  Future<String?> _mintTicket() async {
    final res = await dashboard.apiRequest('POST', 'auth/ws-ticket');
    if (res.statusCode == 401) {
      _set(const NgConnectionState(NgConnectionPhase.sessionExpired));
      _running = false;
      return null;
    }
    if (res.statusCode == 429) {
      throw _Retry(ngL.ng_rate_limited_by_gateway);
    }
    if (res.statusCode != 200) {
      throw _Retry(
        ngL.ng_couldn_t_open_the_chat_connection(dashboardErrorMessage(res)),
      );
    }
    final data = jsonDecode(res.body);
    final ticket = data is Map ? data['ticket'] : null;
    if (ticket is! String || ticket.isEmpty) {
      throw _Retry(ngL.ng_the_gateway_returned_no_websocket_ticket);
    }
    return ticket;
  }

  Future<void> _loop() async {
    while (_running && !_disposed) {
      _attempt++;
      _set(NgConnectionState(NgConnectionPhase.connecting, attempt: _attempt));
      WsClient? client;
      try {
        // A remote deployment-token connection (and desktop's managed
        // loopback `hermes serve`, which runs without a gated auth session)
        // authenticates `/api/ws` with its session token. Android's embedded
        // mobile ASGI wrapper mints single-use subprotocol tickets over
        // `POST /api/auth/ws-ticket` (no query-string token).
        final deploymentToken = dashboard.deploymentToken;
        final useSubprotocolTicket =
            deploymentToken == null ||
            (connection.isLocalDevice && !_desktopLocalTokenWs);
        String? ticket;
        if (useSubprotocolTicket) {
          try {
            ticket = await _mintTicket();
          } on DashboardHttpException catch (e) {
            if (e.statusCode == 401) {
              _set(const NgConnectionState(NgConnectionPhase.sessionExpired));
              _running = false;
              return;
            }
            rethrow;
          }
          if (ticket == null) return;
        }
        if (!_running || _disposed) return;
        // Same transport as [dashboard]: an embedded-Tailscale connection
        // dials `/api/ws` through its node, never the system network (#409).
        final tls = TailnetRuntime.factoryForConnection(connection);
        client = !useSubprotocolTicket
            ? WsClient(
                dashboard.baseUrl,
                token: deploymentToken,
                profile: profile,
                clientCertificate: connection.clientCertificate,
                customHeaders: connection.customHeaders,
                tlsClientFactory: tls,
                helloTimeout: helloTimeout,
              )
            : WsClient(
                dashboard.baseUrl,
                ticket: ticket,
                profile: profile,
                clientCertificate: connection.clientCertificate,
                customHeaders: connection.customHeaders,
                tlsClientFactory: tls,
                helloTimeout: helloTimeout,
                ticketInSubprotocol: true,
              );
        final closed = Completer<void>();
        client.onStreamEvent = _onSocketEvent;
        client.onServerRequest = acceptServerRequest;
        client.onAgentBrowserRequest = acceptPreviewRequest;
        client.buildHelloRequest = _buildHelloRequest;
        client.onHelloResult = (handshake) {
          _storeFoldedReplays(handshake.perSessionReplay);
          if (!_disposed) notifyListeners();
        };
        client.onHelloUnsupported = () {
          _foldedReplays.clear();
        };
        client.onConnectionClosed = () {
          if (!closed.isCompleted) closed.complete();
        };
        await client.connect();
        final ready = await client.waitForGatewayReady();
        if (!_running || _disposed) {
          client.close();
          return;
        }
        readyFrame = ready;
        if (client.resumedHandshake) {
          // Wait for `client.hello` (and any `client.capabilities` fallback on
          // refusal or timeout) BEFORE publishing `_ws` or firing `_reconnected`
          // so no caller sends a request ahead of capability declaration.
          await client.handshakeCompleted;
          if (!_running || _disposed || !client.isConnected) {
            client.close();
            return;
          }
        }
        _ws = client;
        if (client.resumedHandshake) {
          unawaited(describeRuntime());
          unawaited(fetchGatewayCapabilities());
        }
        _connectedAt = DateTime.now();
        _ticketRejections = 0;
        _set(const NgConnectionState(NgConnectionPhase.connected));
        if (!_reconnected.isClosed) _reconnected.add(null);
        // Requests the last socket took with it: ask which are still open.
        if (_dropped.isNotEmpty) {
          unawaited(revalidateOpenRequests(sessions: {..._dropped.values}));
        }
        await closed.future;
        _forgetSocket();
        if (!_running || _disposed) return;
        final held =
            _connectedAt != null &&
            DateTime.now().difference(_connectedAt!) >
                const Duration(seconds: 30);
        if (held) _attempt = 0;
        await _backoffWait(ngL.ng_connection_lost);
      } on _Retry catch (e) {
        client?.close();
        if (!_running || _disposed) return;
        await _backoffWait(e.message);
      } catch (e) {
        client?.close();
        _ws = null;
        if (!_running || _disposed) return;
        final message = e.toString();
        final status = RegExp(
          r"(?:status code:? |HTTP |')(\d{3})",
        ).firstMatch(message)?.group(1);
        if (status == '404') {
          _fail(ngL.ng_this_dashboard_has_no_chat_endpoint_2);
          return;
        }
        if (status == '403' || message.contains('4403')) {
          if (++_ticketRejections > 2) {
            _fail(ngL.ng_the_gateway_refused_the_chat_connection_2);
            return;
          }
        }
        if (message.contains('4401')) {
          if (++_ticketRejections > 2) {
            _set(const NgConnectionState(NgConnectionPhase.sessionExpired));
            _running = false;
            return;
          }
        }
        await _backoffWait(_short(message));
      }
    }
  }

  void _fail(String reason) {
    _running = false;
    _set(NgConnectionState(NgConnectionPhase.failed, reason: reason));
  }

  static String _short(String message) {
    final clean = message
        .replaceFirst('Exception: ', '')
        .replaceFirst(RegExp(r'^JsonRpcError\([^)]*\): '), '');
    return clean.length > 160 ? '${clean.substring(0, 160)}…' : clean;
  }

  Future<void> _backoffWait(String reason) async {
    if (!_running || _disposed) return;
    final seconds = _backoff[(_attempt - 1).clamp(0, _backoff.length - 1)];
    final retryAt = DateTime.now().add(Duration(seconds: seconds));
    _set(
      NgConnectionState(
        NgConnectionPhase.reconnecting,
        attempt: _attempt,
        retryAt: retryAt,
        reason: reason,
      ),
    );
    final wake = _wake = Completer<void>();
    final timer = Timer(Duration(seconds: seconds), () {
      if (!wake.isCompleted) wake.complete();
    });
    try {
      await wake.future;
    } finally {
      timer.cancel();
    }
  }

  /// Builds an owner- and barrier-fenced [CapabilityAdmin] bound to this
  /// gateway's immutable [connection] and [profile] snapshot.
  CapabilityAdmin capabilityAdmin({CapabilityMaySend? maySend}) {
    final capturedConnection = connection;
    final capturedProfile = profile;
    final capturedEpoch = _draftAccount;
    bool gate() =>
        !_disposed &&
        identical(connection, capturedConnection) &&
        profile == capturedProfile &&
        ConnectionMutationBarrier.isCurrent(
          capturedConnection.id,
          capturedEpoch,
        ) &&
        (maySend == null || maySend());

    return CapabilityAdmin.fromDashboard(
      dashboard,
      profile: capturedProfile,
      maySend: gate,
      guardedRpc: (method, params, {CapabilityMaySend? maySend}) async {
        bool rpcGate() => gate() && (maySend == null || maySend());
        if (!rpcGate()) throw const CapabilityException.superseded();
        await connected();
        if (!rpcGate()) {
          throw const CapabilityException.superseded();
        }
        return callGuarded(
          method,
          params,
          timeout: method == 'plugins.manage'
              ? const Duration(seconds: 120)
              : const Duration(seconds: 45),
          maySend: rpcGate,
        );
      },
    );
  }

  /// Sends one JSON-RPC call on the live socket and returns its `result`.
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) => _callDirect(method, params, timeout: timeout);

  /// Sends one JSON-RPC call while enforcing [maySend] immediately before
  /// physical socket write (including after any resume handshake await).
  Future<Map<String, dynamic>> callGuarded(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    bool Function()? maySend,
  }) async {
    if (maySend != null && !maySend()) {
      throw const CapabilityException.superseded();
    }
    if (_ws != null) {
      return _callDirect(method, params, timeout: timeout, maySend: maySend);
    }
    // Preserve compatibility with test subclasses that override `call`.
    return call(method, params, timeout: timeout);
  }

  Future<Map<String, dynamic>> _callDirect(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    bool Function()? maySend,
  }) async {
    if (maySend != null && !maySend()) {
      throw const CapabilityException.superseded();
    }
    final ws = _ws;
    if (ws == null || !ws.isConnected) {
      throw StateError(ngL.ng_release_gateway_not_connected);
    }
    final response = await ws.sendGuarded(
      method,
      params,
      timeout: timeout,
      maySend: maySend,
    );
    final error = response['error'];
    if (error != null) {
      throw JsonRpcError.fromGateway(
        method,
        error is Map ? error : const {},
        fallbackMessage: ngL.ng_the_gateway_refused(method),
      );
    }
    final result = response['result'];
    return result is Map<String, dynamic>
        ? result
        : result is Map
        ? Map<String, dynamic>.from(result)
        : <String, dynamic>{};
  }

  /// Waits until connected (or gives up after [timeout]).
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final ws = _ws;
    if (ws != null && ws.isConnected) return ws;
    start();
    retry();
    if (_disposed) {
      throw StateError(ngL.ng_the_gateway_connection_dropped_try_again);
    }
    final done = Completer<WsClient>();
    _connectionWaits.add(done);
    void check() {
      final current = _ws;
      if (current != null && current.isConnected && !done.isCompleted) {
        done.complete(current);
      } else if ((_state.phase == NgConnectionPhase.sessionExpired ||
              _state.phase == NgConnectionPhase.failed) &&
          !done.isCompleted) {
        done.completeError(StateError(_state.reason ?? _state.label));
      }
    }

    addListener(check);
    check();
    try {
      return await done.future.timeout(timeout);
    } on TimeoutException {
      throw StateError(_state.reason ?? ngL.ng_release_gateway_unreachable);
    } finally {
      _connectionWaits.remove(done);
      removeListener(check);
    }
  }

  void forgetRequest(String id) => resolveRequest(id);

  /// Takes a request the socket delivered (live or replayed); false when this
  /// client cannot answer its method.
  @visibleForTesting
  bool acceptServerRequest(GatewayServerRequest request) {
    if (!answerableMethods.contains(request.method)) return false;
    final wrapped = NgServerRequest(request);
    _dropped.remove(request.id); // still open: redelivered on this socket
    openRequests[request.id] = wrapped;
    if (!_requests.isClosed) _requests.add(wrapped);
    if (!_disposed) {
      notifyListeners();
      noteChatActivityChanged();
    }
    return true;
  }

  /// Feeds a server event as if it arrived on the socket.
  @visibleForTesting
  void debugEmit(StreamEvent event) => _onSocketEvent(event);

  /// Feeds a server request as if it arrived on the socket.
  @visibleForTesting
  void debugRequest(GatewayServerRequest request) {
    final wrapped = NgServerRequest(request);
    _dropped.remove(request.id);
    openRequests[request.id] = wrapped;
    _requests.add(wrapped);
    notifyListeners();
    noteChatActivityChanged();
  }

  void stop() {
    // An explicit stop also cancels a wake-up restart.
    _pausedForSleep = false;
    _running = false;
    for (final pending in _connectionWaits.toList()) {
      if (!pending.isCompleted) {
        pending.completeError(
          StateError(ngL.ng_the_gateway_connection_dropped_try_again),
        );
      }
    }
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
    _ws?.close();
    _ws = null;
    _foldedReplays.clear();
    _set(const NgConnectionState(NgConnectionPhase.idle));
  }

  @override
  void dispose() {
    retainedInBackground = false;
    _activityListeners.clear();
    final parked = <NgTrackedChat>{?_parkedActiveChat, ..._parkedChats.values};
    _parkedActiveChat = null;
    _parkedChats.clear();
    for (final chat in parked) {
      chat.dispose();
    }
    _trackedChats.clear();
    _wakeWord?.dispose();
    _wakeWord = null;
    _voiceLiveMode?.dispose();
    _voiceLiveMode = null;
    _audioTransport?.dispose();
    _audioTransport = null;
    SystemSleepGate.instance.removeListener(_onSystemSleep);
    // Retained host shells are closed through the dashboard; keep it open
    // until those close requests settle.
    final releasing = workspace.close();
    draftPresentation.close();
    _projects?.close();
    stop();
    _disposed = true;
    _openPreviewRequests.clear();
    _previewHandlers.clear();
    for (final timer in _activityProbes.values) {
      timer.cancel();
    }
    _activityProbes.clear();
    _events.close();
    _requests.close();
    _reconnected.close();
    _withdrawn.close();
    if (releasing == null) {
      api.close();
      dashboard.close();
    } else {
      unawaited(
        releasing.whenComplete(() {
          api.close();
          dashboard.close();
        }),
      );
    }
    super.dispose();
  }
}

class _Retry implements Exception {
  final String message;
  const _Retry(this.message);
}
