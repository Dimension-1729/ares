// The NextGen chat: Kyllene's transcript (markdown replies with collapsible
// thinking and tool rows), status line, inline approval/question panel and the
// pill composer (model chip, dictation, send/stop, steer or queue while busy).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../core/bots/agent_activity.dart';
import '../../core/bots/bot_face_builder.dart';
import '../../core/services/remote_workspace.dart' show botDesktopDisplayName;
import '../../core/workspace/terminal_chat_link.dart';
import '../../core/services/hermes_deeplink.dart' show appendComposerPrefill;
import '../../core/services/connection_manager.dart';
import '../../core/services/voice_locale.dart';
import '../../core/services/remote_workspace.dart'
    show RemoteWorkspaceOwner, WorkspaceBusyQueue;

import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/agent_browser/agent_browser_annotate_models.dart';
import '../../core/agent_browser/agent_browser_platform.dart';
import '../../core/parked_automotive.dart';
import '../../core/models/attachment_draft.dart';
import '../../core/preview/chat_preview.dart';
import '../../core/render/render_scope.dart';
import '../../core/capabilities/capability_admin.dart';
import '../../core/render/catalog_install.dart';
import '../../core/render/rich_transcript.dart';
import '../../core/render/setup_beat.dart';
import '../../core/screens/workspace_workers_screen.dart';
import '../../core/screens/gateway_queue_screen.dart';
import '../../core/screens/kanban_board_screen.dart';
import '../../core/widgets/kanban_dock.dart';
import '../../core/screens/bots_screen.dart';
import '../../core/services/remote_files_client.dart';
import '../../core/services/legal_links.dart';
import '../../core/utils/delivered_files.dart';
import '../../core/utils/media_tags.dart';
import '../../core/widgets/chat_presence.dart';
import '../../core/widgets/desktop_shortcuts.dart';
import '../../core/widgets/draft_thumbnail_provider.dart';
import '../../core/widgets/transcript_reader.dart';
import '../../core/widgets/transcript_body.dart';
import '../../core/services/chat_presentation_state.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/composer_prompt_recall.dart';
import '../../core/widgets/rewind_dialogs.dart';
import '../../core/composer/composer_commands.dart';
import '../../core/composer/composer_drag.dart';
import '../../core/composer/composer_intake.dart';
import '../../core/composer/os_intake.dart';
import '../../core/services/ws_client.dart' show JsonRpcError;
import '../data/queue_command.dart';
import '../../core/composer/context_status.dart';
import '../../core/composer/reference_completion.dart';
import '../../core/composer/session_mentions.dart';
import '../../core/bots/mention_directory.dart';
import '../../core/composer/agent_mentions.dart';
import '../../core/composer/failure_recovery.dart';
import '../../core/composer/user_question.dart';
import '../../core/widgets/agent_mention_popup.dart';
import 'agent_mention_text.dart';
import '../../core/widgets/composer_context_status.dart';
import 'status_clock.dart';
import '../../core/widgets/composer_drop_surface.dart';
import '../../core/widgets/composer_reference_assist.dart';
import '../../core/widgets/failure_recovery_card.dart';
import '../../core/widgets/prompt_snippet_sheet.dart';
import '../../core/widgets/resume_session_picker.dart';
import '../../core/widgets/orphan_draft_recovery.dart';
import '../../core/widgets/markdown_code_block.dart';
import '../../core/widgets/markdown_link_handler.dart';
import '../../core/widgets/media_artifact_card.dart';
import '../../core/widgets/attachment_audio_preview.dart';
import '../../core/utils/audio_file_references.dart';
import '../../core/presentation/companion_draft.dart';
import '../../core/presentation/petdex.dart';
import '../../core/presentation/presentation_chrome.dart';
import '../../core/presentation/presentation_scope.dart';
import '../../core/presentation/radio.dart' show showAresRadioSheet;
import '../../core/presentation/message_reactions.dart';
import '../../core/presentation/reading_controls.dart';
import '../../core/presentation/transcript_reading.dart';
import '../../core/widgets/session_files_view.dart';
import '../../core/widgets/session_history_page.dart';
import '../../core/widgets/git_review_pane.dart';
import '../../core/models/turn_changed_files.dart';
import '../../core/controllers/voice_composer_controller.dart';
import '../../core/services/android_voice_composer_adapter.dart';
import '../../core/services/streaming_stt_voice_adapter.dart';
import '../../core/services/auto_speak_replies.dart';
import '../../core/services/client_direct_voice.dart';
import '../../core/services/client_direct_voice_speaker.dart';
import '../../core/services/in_memory_audio_player.dart';
import '../../core/services/streaming_tts_speaker.dart';
import '../../core/services/connection_mutation_barrier.dart';
import '../../core/services/gateway_wake_word.dart';
import '../../core/services/gpt_live_conversation.dart';
import '../../core/services/image_picker_recovery_guard.dart';
import '../../core/services/verbose_mode_preference.dart';
import '../../core/services/voice_live_engine.dart';
import '../../core/services/voice_live_mode.dart';
import '../../core/services/wake_voice_request.dart';
import '../../core/utils/voice_stop_word.dart';
import '../../core/widgets/barge_in_indicator.dart';
import '../../core/widgets/gateway_wake_controls.dart';
import '../../core/widgets/voice_composer_controls.dart';
import '../../core/widgets/voice_live_controls.dart';
import '../../core/services/attachment_controller.dart' show attachmentMimeType;
import '../../core/services/attachment_draft_service.dart';
import '../../core/services/composer_draft_store.dart';
import '../../core/services/shortcuts_store.dart';
import '../../core/widgets/client_held_queue_bar.dart';
import '../../core/widgets/keyboard_room.dart';
import '../../core/widgets/prepared_image_recovery.dart';
import '../../core/services/live_change_refresher.dart';
import '../../core/services/voice_composer_adapter.dart';
import '../data/chat_controller.dart';
import '../chat_toolbar_selection.dart';
import '../icon_scale.dart';
import 'gateway_label.dart' show ngSavedGatewayLabel;
import '../data/nextgen_gateway.dart';
import '../data/read_aloud.dart';
import 'read_aloud_segment_caption.dart';
import '../data/reply_segments.dart';
import '../data/sidebar_agents.dart';
import '../data/session_links.dart';
import '../data/silent_reply.dart';
import '../data/agent_activity_feed.dart';
import '../data/slash_catalog.dart';
import '../data/slash_exec.dart';
import '../theme/nextgen_theme.dart';
import 'composer_inline_refs.dart';
import 'shared_chat_bridge_setup.dart';
import 'model_sheet.dart';
import 'provider_logos.dart';
import '../data/model_capabilities.dart';
import 'nextgen_scope.dart';
import 'session_link_open.dart';
import 'project_greeting.dart';
import 'session_dock.dart';
import 'composer_primitives.dart';
import 'markdown_runs.dart';
import 'markdown_prose.dart';
export 'markdown_runs.dart';
import 'sessions_sidebar.dart';
import 'slash_command_info.dart';
import 'brand.dart';
import 'slash_suggestions.dart';
import 'agent_browser_pane.dart';
import 'gateway_html_preview_pane.dart';
import 'sticky_prompt_header.dart';
import '../nextgen_preferences.dart';
import 'timeline_scrubber.dart';
import 'transcript_follow.dart';
import 'transcript_history_banner.dart';
import 'transcript_selection_to_composer.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';
import 'generation_speed_scope.dart';
import '../../core/services/android_share_intent_service.dart';
import '../../core/desktop/screen_capture.dart';

part 'inline_bot_turn_view.dart';
part 'reply_bubbles_view.dart';

/// The agent a chat belongs to (Agents menu): its avatar and name stand in
/// for the chat title, and greet an empty chat.
@immutable
class NgChatAgent {
  const NgChatAgent({
    required this.name,
    required this.face,
    this.subtitle = '',
    this.showBack = false,
    this.status,
  });

  final String name;

  /// The agent's live status beside its name in the bar (empty when idle).
  final Widget Function(BuildContext context)? status;

  /// What the agent is, under its name in an empty chat.
  final String subtitle;

  /// The agent's avatar at [size] logical pixels.
  final Widget Function(double size) face;

  /// A back button in the bar (the chat is its own pushed page).
  final bool showBack;
}

// The dialog, not the originating view's Future, owns this registration.
// Navigator teardown can dispose a route without resolving showDialog's Future.
class _ErrorDetailsLifetime extends StatefulWidget {
  const _ErrorDetailsLifetime({required this.child, required this.onDispose});
  final Widget child;
  final VoidCallback onDispose;
  @override
  State<_ErrorDetailsLifetime> createState() => _ErrorDetailsLifetimeState();
}

class _ErrorDetailsLifetimeState extends State<_ErrorDetailsLifetime> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class NgChatView extends StatefulWidget {
  const NgChatView({
    super.key,
    required this.chat,
    this.agent,
    this.onOpenSidebar,
    this.onClose,
    this.sessions,
    this.sidebarAgents,
    this.loadSessions,
    this.onNewChat,
    this.onOpenSessionId,
    this.onResume,
    this.onOpenCommandPalette,
    this.readAloudFactory,
    this.wakeController,
    this.voiceModeController,
    this.voiceLiveEngineFactory,
    this.voiceComposerAdapter,
    this.fallbackVoiceComposerAdapter,
    this.pcmMicSource,
    this.streamingAudioSink,
    this.screenCapture,
    this.clarifyImagePicker,
    this.initialSharedPayload,
  });

  /// One-shot share intake, owned by this freshly opened draft.
  final AndroidSharePayload? initialSharedPayload;

  /// Test hook: overrides the image picker inside the clarify panel.
  @visibleForTesting
  final Future<List<XFile>> Function({required bool camera})?
  clarifyImagePicker;

  final NgChatController chat;

  /// Set for an agent's chat: the bar and empty chat show the agent.
  final NgChatAgent? agent;
  final VoidCallback? onOpenSidebar;
  final VoidCallback? onClose;

  /// The sidebar's list, for a dot on its button while other chats are unread.
  final NgSessionsModel? sessions;

  /// Already-loaded cross-agent sessions from `profiles.list`, read-only for
  /// `@session:` mentions without dialing a new RPC.
  final NgSidebarAgentsModel? sidebarAgents;

  /// The connection's chats for `/resume`, read when the picker opens, for a
  /// view with no sidebar list of its own (a parallel pane, a pop-out).
  final Future<List<Session>> Function()? loadSessions;
  final VoidCallback? onNewChat;
  final void Function(String sessionId, {String? title})? onOpenSessionId;
  final void Function(String id, String title)? onResume;
  final VoidCallback? onOpenCommandPalette;

  /// Test hook: supplies the read-aloud controller (e.g. a fake speaker).
  @visibleForTesting
  final NgReadAloud Function()? readAloudFactory;

  /// Test hook: overrides `chat.gateway.wakeWord`.
  @visibleForTesting
  final GatewayWakeWordController? wakeController;

  /// Test hook: overrides `chat.gateway.voiceLiveMode`.
  @visibleForTesting
  final VoiceLiveModeController? voiceModeController;

  /// Test hook: overrides the per-chat [VoiceLiveEngine].
  @visibleForTesting
  final VoiceLiveEngine Function(GptLiveTransport transport)?
  voiceLiveEngineFactory;

  /// Test hook: overrides the per-chat manual dictation adapter.
  @visibleForTesting
  final VoiceComposerAdapter? voiceComposerAdapter;

  /// Test hook: overrides the fallback dictation adapter behind streaming STT.
  @visibleForTesting
  final VoiceComposerAdapter? fallbackVoiceComposerAdapter;

  /// Test hook: overrides the PCM microphone source used by streaming STT.
  @visibleForTesting
  final PcmMicSource? pcmMicSource;

  /// Test hook: overrides the in-memory audio sink used by streaming TTS.
  @visibleForTesting
  final InMemoryAudioSegmentSink? streamingAudioSink;

  /// Desktop screen capture; tests pass a fake-channel controller.
  final ScreenCaptureController? screenCapture;

  @override
  State<NgChatView> createState() => _NgChatViewState();
}

class _NgChatViewState extends State<NgChatView>
    with WidgetsBindingObserver, TerminalComposerAttachment<NgChatView> {
  final _queueSubmissionIds = NgQueueSubmissionIds();
  bool _companionLeftDuringTurn = false;
  bool _companionUnread = false;
  bool _toolbarPetFolded = false;
  bool _toolbarRadioFolded = false;

  @override
  SavedConnection get terminalConnection => chat.gateway.connection;
  @override
  String? get terminalSession => chat.storedId;
  @override
  RemoteWorkspaceOwner get terminalOwner => chat.gateway.workspace;
  @override
  TextEditingController get terminalComposer => _input;

  /// A fresh files client per card: cards close theirs when done, so they
  /// must not share the gateway's own dashboard connection.
  RemoteFilesDataSource _filesClient() {
    return NgScope.of(context).gateway.createFilesClient(
      sessionId: chat.storedId,
      maxDownloadBytes: maxAttachmentDownloadBytes,
    );
  }

  Future<WidgetHtmlSource?> _readWidgetHtml(String path) async {
    if (!mounted) return null;
    final client = _filesClient();
    try {
      final preview = await client.readText(path);
      if (preview.binary) return null;
      return WidgetHtmlSource(preview.text, truncated: preview.truncated);
    } catch (_) {
      return null;
    } finally {
      if (client is RemoteFilesClient) client.close();
    }
  }

  Future<T> _withGenuiDashboard<T>(
    Future<T> Function(DashboardClient client, void Function() check) read,
  ) {
    final owner = chat;
    void check() {
      if (!mounted || !identical(owner, widget.chat)) {
        throw StateError('Chat changed');
      }
    }

    return read(owner.gateway.dashboard, check);
  }

  Future<Map<String, dynamic>> _readGenuiBoard(String id) =>
      _withGenuiDashboard(
        (client, check) => client.readGenUiBoard(id, check: check),
      );

  Future<String> _readGenuiMarkdown(String id) => _withGenuiDashboard(
    (client, check) => client.readGenUiBoardMarkdown(id, check: check),
  );

  /// Installs a failed catalog plugin again after its operation settled,
  /// through the capabilities install of the chat's own connection and
  /// profile (not the active one, which may be another connection) into the
  /// row's own target profile, as Desktop's retrySettled does through the
  /// owner of the request's session.
  Future<CatalogRetryResult> _retryCatalogRow(CatalogRow row) async {
    final gateway = chat.gateway;
    final admin = CapabilityAdmin.fromDashboard(
      gateway.dashboard,
      profile: gateway.profile,
      // The chat's own socket: a settled card belongs to a live chat.
      rpc: (method, params) =>
          gateway.call(method, params, timeout: const Duration(minutes: 3)),
    );
    final mutation = await admin.installCatalogPlugin(
      row.name,
      profile: row.targetProfile,
      force: row.approvedForce,
      enable: row.approvedEnable,
      ref: row.approvedRef,
    );
    return CatalogRetryResult(
      ok: mutation.ok,
      message:
          mutation.message ??
          (mutation.lines.isEmpty ? null : mutation.lines.join('\n')),
    );
  }

  /// A widget may continue only an idle chat, as in Classic: a running
  /// turn, dictation, an attachment being prepared or a stale owner
  /// refuses it rather than steering or queueing a hidden prompt.
  Future<void> _deliverWidgetIntent(String prompt) async {
    if (!mounted ||
        chat.running ||
        _listening ||
        _preparing ||
        !chat.draftOwnerCurrent) {
      throw StateError('undelivered');
    }
    final accepted = await chat.send(prompt, hidden: true);
    if (!accepted) throw StateError('undelivered');
  }

  static const _breakdownPollInterval = Duration(seconds: 5);
  static const _maxBreakdownPollErrors = 3;

  final _input = NgComposerController();
  final _transcriptSelection = TranscriptSelectionController();
  bool _showSessionFiles = false;
  final _promptRecall = ComposerPromptRecall();
  StatusBarLayout _status = StatusBarLayout.defaults();
  ContextReading? _breakdown;
  bool _breakdownLoading = false;
  bool _breakdownInFlight = false;
  bool _breakdownRefreshPending = false;
  int _breakdownGeneration = 0;
  int _breakdownActiveRequest = 0;
  int _breakdownConsecutiveErrors = 0;
  Timer? _breakdownPollTimer;
  String? _lastBreakdownRuntimeId;
  int _contextReadingSeq = 0;
  int _usageContextSeq = 0;
  int _breakdownContextSeq = 0;
  NgUsage? _lastObservedUsage;
  late ComposerDraftWriter _draftWriter;
  String _lastText = '';
  bool _hydrating = false;
  Timer? _checkpoint;

  void _openDraft() {
    _draftWriter = chat.gateway.draftPresentation
        .chatFor(chat.draftKey)
        .openWriter(
          deviceLocal: chat.isNew,
          onBindingChanged: () => unawaited(_restoreDraft()),
        );
    unawaited(_restoreDraft());
  }

  /// Puts a `hermes://` link's prefill after whatever the composer holds or
  /// the draft store has (an unsent draft is never replaced). Reads the
  /// draft first so a restore that has not landed yet is not lost.
  Future<void> _applyLinkPrefill(String prefill) async {
    final writer = _draftWriter;
    String? draft;
    try {
      draft = await writer
          .read(requireProvenance: true)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      draft = null;
    }
    if (!mounted || !identical(writer, _draftWriter)) return;
    final current = _input.text;
    final base = current.trim().isNotEmpty ? current : (draft ?? '');
    final text = appendComposerPrefill(base, prefill);
    if (text == current) return;
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _restoreDraft() async {
    final writer = _draftWriter;
    final revision = writer.revision;
    final text = await writer.read(requireProvenance: true);
    if (!mounted ||
        !writer.isCurrent ||
        !chat.draftOwnerCurrent ||
        text == null ||
        revision != writer.revision ||
        _input.text.isNotEmpty) {
      return;
    }
    if (text.isEmpty) {
      await _continueNewChatDraft(writer, revision);
      return;
    }
    _hydrating = true;
    try {
      _input.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } finally {
      _hydrating = false;
    }
  }

  /// A new chat continues what was typed into the last never-sent chat, so
  /// leaving a new chat for another one and coming back loses nothing.
  Future<void> _continueNewChatDraft(
    ComposerDraftWriter writer,
    (int, int) revision,
  ) async {
    if (!chat.isNew || chat.items.isNotEmpty) return;
    final handle = writer.draftHandle..newChat = true;
    final carried = await ComposerDraftStore.newChatDraftFor(handle);
    if (carried == null ||
        !mounted ||
        !writer.isCurrent ||
        !chat.draftOwnerCurrent ||
        !chat.isNew ||
        _listening ||
        _preparing ||
        _drafts.isNotEmpty ||
        revision != writer.revision ||
        _input.text.isNotEmpty) {
      return;
    }
    // Set as an edit, not a restore: the text is now this chat's own draft.
    _input.value = TextEditingValue(
      text: carried.text,
      selection: TextSelection.collapsed(offset: carried.text.length),
    );
    await writer.flush();
    await ComposerDraftStore.dropNewChatDraft(
      handle,
      source: carried.source,
      text: carried.text,
    );
  }

  void _onDraftEdit() {
    _promptRecall.editorChanged();
    final paste = _pendingPaste;
    _pendingPaste = null;
    if (paste != null && !_hydrating && _input.text.contains(paste.text)) {
      // The pasted text is committed now; intake may replace it safely.
      unawaited(_consumePaste(paste));
    }
    final text = _input.text;
    if (_voiceComposerBound &&
        !_voiceComposer.listening &&
        _voiceComposer.paused &&
        text.trim().isEmpty) {
      _voiceComposer.clearPaused();
    }
    if (text == _lastText) return;
    _lastText = text;
    if (_hydrating || !chat.draftOwnerCurrent) return;
    _draftWriter.draftHandle.newChat = chat.isNew && chat.items.isEmpty;
    _draftWriter.edit(text);
    _checkpoint?.cancel();
    _checkpoint = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_draftWriter.flush()),
    );
  }

  bool _openGit = false;
  String? _gitFocus;

  /// The composer's command catalogue: it decides both the highlight and
  /// whether a sent `/command` runs on the gateway.
  final _slashCatalog = NgSlashCatalog();

  /// Whether the `/` suggestions box is showing (it keeps the command info
  /// card away).
  bool _suggestionsOpen = false;
  bool _appBackgrounded = false;
  final _focus = FocusNode();
  final _reader = GlobalKey<TranscriptReaderState>();
  final _scroll = ScrollController();
  final _follow = NgTranscriptFollow();
  bool _activeReplySilent = false;
  int _latestGeneration = 0;
  static const _jumpToBottomDuration = Duration(milliseconds: 250);
  static const _jumpToBottomCurve = Curves.decelerate;
  static const _maxSmoothJumpViewports = 3.0;
  bool _scrollingToBottom = false;
  int _bottomScrollToken = 0;

  /// Files picked for the next message.
  final List<AttachmentDraft> _drafts = [];
  final _preview = PreviewSlot();
  final _composerRevision = ValueNotifier<int>(0);
  void _bumpComposerRevision() {
    _composerRevision.value++;
  }

  Object? _imageRestoreRevision() =>
      mounted &&
          !_preparing &&
          !_listening &&
          !chat.running &&
          _drafts.isEmpty &&
          _input.text.isEmpty &&
          chat.imageTarget != null
      ? (
          chat,
          chat.imageTarget!.key,
          _composerRevision.value,
          _draftWriter.revision,
        )
      : null;
  bool _preparing = false;
  final _imagePicker = ImagePicker();
  bool _chatPrefsLoaded = false;
  final Map<String, bool> _reasoningExpansions = {};
  final Map<String, bool> _toolsGroupExpansions = {};
  final Map<String, bool> _toolRowExpansions = {};
  final Map<String, ValueNotifier<int>> _itemExpansionRevisions = {};
  final ValueNotifier<int> _activeReplyRevision = ValueNotifier<int>(0);
  String? _activeReplyKey;

  void _onChatDisplayPrefChanged() {
    if (mounted) setState(() {});
  }

  ValueNotifier<int> _expansionNotifierFor(String itemKey) =>
      _itemExpansionRevisions.putIfAbsent(itemKey, () => ValueNotifier<int>(0));

  void _pinItemExpansion(
    String itemKey,
    Map<String, bool> map,
    String mapKey,
    bool value,
  ) {
    map[mapKey] = value;
    final notifier = _itemExpansionRevisions[itemKey];
    if (notifier != null) {
      notifier.value++;
    } else if (mounted) {
      setState(() {});
    }
  }

  void _pinExpansion(Map<String, bool> map, String key, bool value) {
    setState(() => map[key] = value);
  }

  late final VoiceComposerController _voiceComposer;
  bool _voiceComposerBound = false;
  bool _startingDictation = false;
  bool _wasDictating = false;
  bool _streamingDictation = false;
  int _dictationIntent = 0;
  bool get _listening => _voiceComposerBound && _voiceComposer.listening;

  VoiceLiveEngine? _liveEngine;
  VoiceLiveModeController? _boundVoiceMode;
  Timer? _liveReplyTimer;
  String? _liveDelegationId;
  int _livePriorItemCount = 0;
  bool _liveTurnObserved = false;
  DateTime? _liveSubmittedAt;

  /// Counts live-voice teardowns, so a start that was cancelled by one is
  /// told apart from a start the host refused.
  int _liveTeardowns = 0;

  /// One read-aloud engine for this transcript: the reading reply's action
  /// row shows Stop, and starting another reply stops the current one.
  late final NgReadAloud _readAloud;

  NgChatController get chat => widget.chat;

  // The gateway's voice controllers, read once per gateway. A view can
  // outlive its gateway by a frame (a connection switch disposes it first):
  // it keeps the controllers it bound, which are inert once disposed, and
  // never builds a fresh one on the disposed gateway.
  NextGenGateway? _voiceGateway;
  GatewayWakeWordController? _gatewayWake;
  VoiceLiveModeController? _gatewayVoiceMode;

  NextGenGateway _currentVoiceGateway() {
    final gateway = chat.gateway;
    if (!identical(gateway, _voiceGateway)) {
      _voiceGateway = gateway;
      _gatewayWake = null;
      _gatewayVoiceMode = null;
    }
    return gateway;
  }

  GatewayWakeWordController get _wake {
    if (widget.wakeController case final controller?) return controller;
    final gateway = _currentVoiceGateway();
    return _gatewayWake ??= gateway.wakeWord;
  }

  VoiceLiveModeController get _voiceMode {
    if (widget.voiceModeController case final controller?) return controller;
    final gateway = _currentVoiceGateway();
    return _gatewayVoiceMode ??= gateway.voiceLiveMode;
  }

  void _bindWake() {
    _wake.bindSessionId(chat.storedId ?? chat.runtimeId);
    _wake.onWakeDetected = _onWakeDetected;
    _syncWakeVoicePause();
  }

  void _syncWakeVoicePause() {
    // A stopped session keeps the capture device until the vendor answers
    // its goodbye (or the 15 s fallback): wake resumes only once it is free.
    _wake.setPausedForVoice(
      _listening ||
          _startingDictation ||
          (_voiceComposerBound &&
              (_voiceComposer.starting || _voiceComposer.releasing)) ||
          _readAloud.readingKey != null ||
          (_liveEngine?.active ?? false) ||
          (_liveEngine?.holdsMicrophone ?? false),
    );
  }

  /// As Desktop's `wake.detected` handling (app/contrib/wiring.tsx): a phrase
  /// enrolled by another profile is answered in THAT profile's chat, and a
  /// fresh session is a new view. Either way the voice starts on the new
  /// view once it is showing, never in the chat that merely heard it.
  void _onWakeDetected(WakeDetectedEvent event) {
    if (!mounted) return;
    final gateway = chat.gateway;
    final target = event.profile;
    if (target != null &&
        wakeProfileKey(target) != wakeProfileKey(gateway.profile)) {
      _routeWakeToProfile(target, freshSession: event.startNewSession);
      return;
    }
    if (event.startNewSession && !chat.isNew && widget.onNewChat != null) {
      WakeVoiceRequest.request(
        connectionId: gateway.connection.id,
        profile: gateway.profile,
        freshSession: true,
      );
      widget.onNewChat!();
      // The fresh chat is another view; it takes the request once it shows.
      // Should the shell keep this view instead, nothing starts here and
      // wake goes back to listening.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncWakeVoicePause();
      });
      return;
    }
    _startWakeVoice();
  }

  /// Hands a wake phrase of another profile to the saved gateway that
  /// reaches it on the same machine. With none saved, nothing starts.
  void _routeWakeToProfile(String profile, {required bool freshSession}) {
    final scope = context.getInheritedWidgetOfExactType<NgScope>();
    final match = scope == null
        ? null
        : wakeConnectionForProfile(
            scope.connections,
            from: chat.gateway.connection,
            profile: profile,
          );
    if (scope == null ||
        match == null ||
        ConnectionMutationBarrier.isPending(match.id)) {
      ngToast(context, ngL.wake_word_other_profile(profile.trim()));
      // Nothing took the microphone: wake listens again.
      _syncWakeVoicePause();
      return;
    }
    WakeVoiceRequest.request(
      connectionId: match.id,
      profile: match.gatewayProfile,
      freshSession: freshSession,
    );
    unawaited(
      scope.switchTo(match.id).catchError((Object _) {
        WakeVoiceRequest.clear();
      }),
    );
  }

  /// Takes a wake request routed to this view's owner: after a profile
  /// switch or a new chat, the view that now shows the chat starts voice.
  void _maybeTakeWakeVoice() {
    if (!mounted) return;
    final gateway = chat.gateway;
    final pending = WakeVoiceRequest.pendingFor(
      connectionId: gateway.connection.id,
      profile: gateway.profile,
    );
    if (pending == null) return;
    if (ModalRoute.isCurrentOf(context) == false) return;
    if (pending.freshSession && !chat.isNew) {
      // The gateway opened on an existing chat: ask for the fresh one; its
      // view takes the request.
      final openNew = widget.onNewChat;
      if (openNew != null) {
        openNew();
        return;
      }
    }
    if (!WakeVoiceRequest.take(
      connectionId: gateway.connection.id,
      profile: gateway.profile,
      isNewChat: chat.isNew || widget.onNewChat == null,
    )) {
      return;
    }
    _startWakeVoice();
  }

  void _startWakeVoice() {
    if (!mounted) return;
    if (_liveEngine?.active == true) return;
    // A view that has only just mounted does not know the host's voice mode
    // yet; the conversation start reads it first and then picks the engine.
    if (!_voiceMode.hasStatus || _voiceMode.effectiveMode == 'gpt-live') {
      unawaited(_startVoiceConversation());
      return;
    }
    if (!_listening) {
      unawaited(_toggleDictation());
    }
  }

  List<SessionMentionCandidate> _sessionMentionCandidates() {
    final agents = widget.sidebarAgents?.agentSessions ?? const [];
    return collectSessionMentionCandidates(
      currentSessions: widget.sessions?.sessions ?? const [],
      currentProfile: chat.gateway.profile,
      agentSessions: [
        for (final entry in agents) (bot: entry.bot, session: entry.session),
      ],
    );
  }

  String? _resolveSessionLabel(String wireValue) =>
      resolveSessionMentionLabel(wireValue, _sessionMentionCandidates());

  void _addSelectionToComposer(String selection) {
    if (!insertQuotedSelectionIntoComposer(_input, selection)) return;
    _focus.requestFocus();
  }

  @override
  void initState() {
    super.initState();
    _input.sessionLabelResolver = _resolveSessionLabel;
    WidgetsBinding.instance.addObserver(this);
    verboseModeEnabled.addListener(_onChatDisplayPrefChanged);
    nextGenHistoryLinePosition.addListener(_onChatDisplayPrefChanged);
    nextGenReplyStartInView.addListener(_onChatDisplayPrefChanged);
    CompanionDraft.pending.addListener(_applyCompanionDraft);
    _openDraft();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_recoverLostPicks());
    });
    _voiceComposer = VoiceComposerController(
      textController: _input,
      adapter:
          widget.voiceComposerAdapter ??
          StreamingSttVoiceComposerAdapter(
            fallback:
                widget.fallbackVoiceComposerAdapter ??
                createVoiceComposerAdapter(),
            transportProvider: () => chat.gateway.audioTransport,
            pcmSource: widget.pcmMicSource ?? const RecordPcmMicSource(),
            onStreamingChanged: (active) {
              if (!mounted ||
                  !_voiceComposerBound ||
                  _streamingDictation == active) {
                return;
              }
              setState(() => _streamingDictation = active);
            },
          ),
    )..addListener(_onVoiceComposerChanged);
    _voiceComposerBound = true;
    _input.addListener(_onDraftEdit);
    // Validated deep-link prefill: one-shot, never sent — it only populates
    // the composer, which the user still edits before anything is sent. It
    // goes after the chat's unsent draft, never over it.
    final initial = chat.consumeInitialText();
    if (initial != null) unawaited(_applyLinkPrefill(initial));
    final shared = widget.initialSharedPayload;
    if (shared != null && shared.files.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_receiveSharedFiles(shared));
      });
    }
    chat.addListener(_onChat);
    _wasRunning = chat.running;
    _lastBreakdownRuntimeId = chat.runtimeId;
    _observeChatUsage();
    // Opening a chat never reads the reply already at its bottom; one that
    // completes while the chat is open (even a turn running now) is read.
    _autoReadTurnSeen = chat.running;
    _markBottomReplySpoken();
    unawaited(
      loadStatusLayout().then((layout) {
        if (!mounted) return;
        setState(() => _status = layout);
        unawaited(_loadBreakdown());
      }),
    );
    _syncBreakdownPolling();
    final gateway = chat.gateway;
    final scopeKey = '${gateway.connection.id}::${gateway.profile ?? ''}';
    _readAloud =
        (widget.readAloudFactory ??
        () {
          return NgReadAloud(
            directSpeakerFactory: (fallback) => ClientDirectVoiceReplySpeaker(
              store: VoiceClientRuntime.storeFor(
                gateway.connection,
                connectionId: gateway.connection.id,
                profile: gateway.profile,
              ),
              scopeKey: scopeKey,
              fallback: GatewayStreamingTtsSpeaker(
                transportProvider: () => chat.gateway.audioTransport,
                fallback: fallback,
                sink: widget.streamingAudioSink,
              ),
              ownsFallback: true,
            ),
          );
        })();
    _readAloud.addListener(_onReadAloud);
    autoSpeakRepliesEnabled.addListener(_onAutoSpeakChanged);
    _syncTtsLease();
    _bindWake();
    _readAloud.onUnavailable = () {
      if (mounted) {
        ngToast(context, ngL.read_aloud_is_unavailable_on_this_device);
      }
    };
    _readAloud.onDirectVoiceError = (message) {
      if (mounted) {
        ngToast(context, message);
      }
    };
    _input.addListener(_bumpComposerRevision);
    _scroll.addListener(() {
      if (_scroll.hasClients &&
          _scroll.position.userScrollDirection != ScrollDirection.idle) {
        _autoPages = 0;
      }
      _maybeLoadOlder();
    });
    _bindLiveEngine();
    chat.agentBrowser.setViewMounted(true);
    chat.agentBrowser.addListener(_onAgentBrowserChanged);
    chat.gatewayHtmlPreview.addListener(_onGatewayHtmlPreviewChanged);
    // A wake word routed here (a fresh chat, or this profile after a
    // switch) starts its voice once this view is showing.
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTakeWakeVoice());
  }

  void _onAgentBrowserChanged() {
    if (!mounted) return;
    if (chat.agentBrowser.isOpen && _preview.visible) {
      setState(_preview.hide);
    }
  }

  void _onGatewayHtmlPreviewChanged() {
    if (!mounted) return;
    if (chat.gatewayHtmlPreview.isOpen && _preview.visible) {
      setState(_preview.hide);
    }
  }

  Future<void> _openAgentBrowserManually() async {
    final platform = AgentBrowserPlatform.instance;
    if (!platform.isSupportedPlatform) {
      if (mounted) {
        ngToast(
          context,
          platform.isLinux
              ? ngL.ng_agent_browser_not_available_linux
              : ngL.ng_agent_browser_title,
        );
      }
      return;
    }
    if (!AgentBrowserPlatform.enabledNotifier.value) {
      final enable = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ngL.ng_agent_browser_enable_prompt_title),
          content: Text(ngL.ng_agent_browser_settings_desc),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(ngL.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(ngL.ng_agent_browser_enable_and_open),
            ),
          ],
        ),
      );
      if (enable != true || !mounted) return;
      await platform.setEnabled(true);
    }
    if (!mounted) return;
    setState(() {
      _preview.hide();
      chat.gatewayHtmlPreview.close();
      chat.agentBrowser.openEmptyForUser();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_chatPrefsLoaded) {
      _chatPrefsLoaded = true;
      final scope = context.getInheritedWidgetOfExactType<NgScope>();
      if (scope != null &&
          scope.prefs.containsKey(VerboseModePreferenceStore.storageKey)) {
        VerboseModePreferenceStore.read(scope.prefs);
      }
    }
    final isCurrent = ModalRoute.isCurrentOf(context) != false;
    chat.agentBrowser.setViewMounted(isCurrent);
    // ModalRoute makes this depend on visibility. As Classic's _revokeVoice:
    // once another route covers the chat (a pushed page, a sheet, a dialog,
    // a menu), it may not keep a live microphone behind it.
    if (!isCurrent) {
      _teardownLiveVoice('routeChanged');
      _cancelDictation();
      unawaited(_readAloud.stop());
    }
  }

  @override
  void didUpdateWidget(covariant NgChatView old) {
    super.didUpdateWidget(old);
    if (old.chat != chat) {
      _composerSending = false;
      _composerAttempt = null;
      _latestGeneration++;
      _scrollingToBottom = false;
      _bottomScrollToken++;
      _follow.reset();
      _transcriptSelection.clear();
      _reasoningExpansions.clear();
      _toolsGroupExpansions.clear();
      _toolRowExpansions.clear();
      _activeReplyKey = null;
      final previousExpansionNotifiers = _itemExpansionRevisions.values
          .toList();
      _itemExpansionRevisions.clear();
      // Old row listeners detach during this rebuild. Dispose afterwards,
      // without retaining any notifier across a different chat owner.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final notifier in previousExpansionNotifiers) {
          notifier.dispose();
        }
      });
      _showSessionFiles = false;
      _preview.close();
      _composerRevision.value++;
      // Staged drafts belong to the chat they were staged in. The intake
      // queue already drops a draft whose chat was swapped out from under
      // it (see _queueDraft); the same holds once a draft is staged: the
      // swap drops every one of them, restored or freshly staged, so the
      // next send can never upload the old chat's files into the new one.
      final staged = List.of(_drafts);
      if (staged.isNotEmpty) {
        _drafts.clear();
        _input.clear();
        unawaited(old.chat.attachmentService.removeAll(staged));
      }
      old.chat.removeListener(_onChat);
      old.chat.agentBrowser.removeListener(_onAgentBrowserChanged);
      old.chat.gatewayHtmlPreview.removeListener(_onGatewayHtmlPreviewChanged);
      old.chat.agentBrowser.setViewMounted(false);
      unawaited(old.chat.agentBrowser.stopAnnotate());
      _checkpoint?.cancel();
      unawaited(_draftWriter.close());
      _hydrating = true;
      _input.clear();
      _hydrating = false;
      if (_appBackgrounded) {
        releaseMobileFocusOnBackground(context, node: _focus);
      }
      _promptRecall.editorChanged();
      _openDraft();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_recoverLostPicks());
      });
      chat.addListener(_onChat);
      chat.agentBrowser.addListener(_onAgentBrowserChanged);
      chat.gatewayHtmlPreview.addListener(_onGatewayHtmlPreviewChanged);
      chat.agentBrowser.setViewMounted(true);
      _breakdownPollTimer?.cancel();
      _breakdownPollTimer = null;
      _breakdownGeneration++;
      _breakdownActiveRequest++;
      _breakdownInFlight = false;
      _breakdownRefreshPending = false;
      _breakdownConsecutiveErrors = 0;
      _breakdown = null;
      _breakdownLoading = false;
      _wasRunning = chat.running;
      _lastBreakdownRuntimeId = chat.runtimeId;
      _contextReadingSeq = 0;
      _usageContextSeq = 0;
      _breakdownContextSeq = 0;
      _lastObservedUsage = null;
      _observeChatUsage();
      unawaited(
        Future<void>.microtask(() {
          if (!mounted) return;
          unawaited(_loadBreakdown());
          _syncBreakdownPolling();
        }),
      );
      // A reply being read belongs to the chat we left.
      unawaited(_readAloud.stop());
      // Switching to a chat never reads the reply already at its bottom.
      _autoReadServed.clear();
      _autoStreamAttempted.clear();
      _autoStreamKey = null;
      _autoStreamCursor = 0;
      _autoReadTurnSeen = chat.running;
      _markBottomReplySpoken();
      _bindWake();
      _cancelDictation();
      _disposeLiveEngine();
      _bindLiveEngine();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeTakeWakeVoice(),
      );
    } else {
      if (old.wakeController != widget.wakeController) {
        _bindWake();
      }
      if (old.voiceModeController != widget.voiceModeController ||
          old.voiceLiveEngineFactory != widget.voiceLiveEngineFactory) {
        _disposeLiveEngine();
        _bindLiveEngine();
      }
    }
  }

  void _bindLiveEngine() {
    _disposeLiveEngine();
    final mode = _voiceMode;
    _boundVoiceMode = mode;
    mode.addListener(_onLiveEngineChanged);
    if (widget.voiceModeController != null || chat.gateway.state.isConnected) {
      unawaited(mode.refresh());
    }
    final transport = mode.transport;
    final engine =
        widget.voiceLiveEngineFactory?.call(transport) ??
        VoiceLiveEngine(
          transport: transport,
          connectionId: chat.gateway.connection.id,
        );
    engine.onDelegation = _onLiveDelegation;
    engine.onError = (message) {
      if (!mounted) return;
      ngToast(context, message);
    };
    engine.onClosed = (reason) {
      if (!mounted) return;
      // The session ended under us (connection lost, closed by the service):
      // drop the turn it was feeding and say why.
      _stopLiveReplyFeed();
      _syncWakeVoicePause();
      setState(() {});
      final notice = voiceLiveEndedNotice(context, reason);
      if (notice != null) ngToast(context, notice);
    };
    engine.onStopWord = () {
      if (!mounted) return;
      _syncWakeVoicePause();
      setState(() {});
    };
    engine.addListener(_onLiveEngineChanged);
    _liveEngine = engine;
  }

  void _disposeLiveEngine() {
    _stopLiveReplyFeed();
    _boundVoiceMode?.removeListener(_onLiveEngineChanged);
    _boundVoiceMode = null;
    final engine = _liveEngine;
    _liveEngine = null;
    if (engine != null) {
      engine.removeListener(_onLiveEngineChanged);
      engine.dispose();
    }
  }

  void _startLiveReplyFeed() {
    _liveReplyTimer?.cancel();
    _liveReplyTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      _feedNextGenLiveReply();
    });
  }

  void _stopLiveReplyFeed() {
    _liveReplyTimer?.cancel();
    _liveReplyTimer = null;
    _liveDelegationId = null;
    _livePriorItemCount = 0;
    _liveTurnObserved = false;
    _liveSubmittedAt = null;
  }

  void _feedNextGenLiveReply() {
    final engine = _liveEngine;
    final delegationId = _liveDelegationId;
    if (engine == null || !engine.active || delegationId == null) return;

    final start = _livePriorItemCount.clamp(0, chat.items.length);
    final parts = <String>[];
    String? runningTool;
    for (var i = start; i < chat.items.length; i++) {
      final item = chat.items[i];
      if (item is! NgAssistantItem) continue;
      if (!item.isEmpty && !ngSilentReplyText(item)) {
        parts.add(item.text.trim());
        _autoReadServed.add(item.key);
      }
      if (chat.running) {
        for (final tool in item.tools.reversed) {
          if (tool.running && tool.name.trim().isNotEmpty) {
            runningTool = tool.name.trim();
            break;
          }
        }
      }
    }
    final turnReply = parts.where((p) => p.isNotEmpty).join('\n\n');

    if (chat.running) {
      _liveTurnObserved = true;
      if (runningTool != null) {
        engine.think(
          context.sharedL10n.release_chat_live_working(runningTool),
          delegationId: delegationId,
        );
      }
      if (turnReply.isNotEmpty) {
        engine.speak(turnReply, delegationId: delegationId);
      }
      return;
    }

    if (turnReply.isNotEmpty) {
      _liveTurnObserved = true;
      engine.speak(turnReply, delegationId: delegationId, flush: true);
      _stopLiveReplyFeed();
      engine.settle();
      return;
    }

    final submittedAt = _liveSubmittedAt;
    final graceExpired =
        submittedAt != null &&
        DateTime.now().difference(submittedAt) > const Duration(seconds: 15);
    if (_liveTurnObserved || graceExpired) {
      if (engine.spokenCursor == 0) {
        engine.think(
          context.sharedL10n.release_chat_live_finished_without_spoken_result,
          delegationId: delegationId,
        );
      }
      _stopLiveReplyFeed();
      engine.settle();
    }
  }

  /// Ends the live session at once, with no wait for the vendor: this chat is
  /// in the background, hidden or covered, so it may not keep a microphone.
  /// The engine stays bound; Start opens a new session when the chat is back.
  void _teardownLiveVoice(String reason) {
    _liveTeardowns++;
    _stopLiveReplyFeed();
    final engine = _liveEngine;
    if (engine == null || !engine.engaged) return;
    unawaited(engine.stopNow(reason));
  }

  void _onLiveEngineChanged() {
    if (!mounted) return;
    _syncWakeVoicePause();
    setState(() {});
  }

  List<Map<String, dynamic>> _seedLiveHistory() {
    final turns = <({String role, String text})>[];
    for (final item in chat.items) {
      if (item is NgUserItem && item.failure == null) {
        final text = (item.sentText ?? item.text).trim();
        if (text.isNotEmpty) turns.add((role: 'user', text: text));
      } else if (item is NgAssistantItem && !item.isEmpty) {
        final text = item.text.trim();
        if (text.isNotEmpty) turns.add((role: 'assistant', text: text));
      }
    }
    return toLiveHistory(turns);
  }

  Future<void> _startVoiceConversation() async {
    if (isParkedAutomotive) return;
    final mode = _voiceMode;
    // One status read per start: a read made here to choose the engine is
    // handed to it; with a cached status the engine reads a fresh one.
    GptLiveStatus? fresh;
    if (!mode.hasStatus) {
      fresh = await mode.refresh();
    }
    if (!mounted) return;
    if (mode.selectedMode == 'gpt-live') {
      // A background teardown nulls the engine; rebind on demand so the
      // start button still opens a live conversation after app resume.
      if (_liveEngine == null) _bindLiveEngine();
      final engine = _liveEngine;
      if (mode.liveAvailable && engine != null) {
        _cancelDictation();
        await _wake.pauseForVoice();
        if (!mounted) return;
        final teardowns = _liveTeardowns;
        final started = await engine.start(
          history: _seedLiveHistory(),
          status: fresh,
        );
        if (started && mounted) {
          _syncWakeVoicePause();
          setState(() {});
          return;
        }
        if (!mounted) return;
        // Cancelled by a teardown (background, hidden or covered chat), not
        // refused by the host: no fallback, and no other microphone path.
        if (teardowns != _liveTeardowns || !identical(engine, _liveEngine)) {
          _syncWakeVoicePause();
          return;
        }
      }
      final reason =
          mode.unavailableReason ??
          engine?.reason ??
          ngL.voice_engine_live_needs_key;
      ngToast(context, ngL.voice_engine_fallback_chained(reason));
    }
    if (!_listening) {
      await _toggleDictation();
    }
  }

  Future<void> _stopLiveVoice() async {
    _stopLiveReplyFeed();
    final engine = _liveEngine;
    if (engine == null) return;
    await engine.stop();
    if (!mounted) return;
    _syncWakeVoicePause();
    setState(() {});
  }

  void _toggleLiveMute() {
    final engine = _liveEngine;
    if (engine == null || !engine.active) return;
    engine.setMuted(!engine.muted);
  }

  void _interruptLiveVoice() {
    if (chat.running) {
      unawaited(chat.stop());
    }
    _liveEngine?.stopTurn();
  }

  void _onLiveDelegation(String id, Map<String, String> prompt) {
    final engine = _liveEngine;
    if (engine == null || !engine.active) return;
    final utterance = (prompt['prompt'] ?? '').trim();
    final voiceContext = (prompt['context'] ?? '').trim();
    if (utterance.isEmpty) return;
    if (isVoiceStopCommand(utterance)) {
      unawaited(_stopLiveVoice());
      return;
    }
    // Capture owner identity BEFORE any await so a late event for a switched,
    // closed or re-scoped chat never lands in another session.
    final ownerChat = chat;
    final ownerEngine = engine;
    final ownerEpoch = engine.startEpoch;
    final ownerConnectionId = ownerChat.gateway.connection.id;
    final ownerProfile = ownerChat.gateway.profile;
    final ownerAccountEpoch = ConnectionMutationBarrier.capture(
      ownerConnectionId,
    );

    bool stillOwned() =>
        mounted &&
        identical(chat, ownerChat) &&
        identical(_liveEngine, ownerEngine) &&
        ownerEngine.active &&
        ownerEngine.startEpoch == ownerEpoch &&
        ownerChat.gateway.connection.id == ownerConnectionId &&
        ownerChat.gateway.profile == ownerProfile &&
        ConnectionMutationBarrier.isCurrent(
          ownerConnectionId,
          ownerAccountEpoch,
        );

    unawaited(
      _submitNextGenLiveDelegation(
        delegationId: id,
        utterance: utterance,
        voiceContext: voiceContext,
        ownerChat: ownerChat,
        ownerEngine: ownerEngine,
        stillOwned: stillOwned,
      ),
    );
  }

  Future<void> _submitNextGenLiveDelegation({
    required String delegationId,
    required String utterance,
    required String voiceContext,
    required NgChatController ownerChat,
    required VoiceLiveEngine ownerEngine,
    required bool Function() stillOwned,
  }) async {
    if (!stillOwned()) return;
    final l10n = context.sharedL10n;
    if (ownerChat.running) {
      try {
        await ownerChat.stop(parkLocalQueue: false);
      } catch (_) {}
      for (var i = 0; i < 30 && stillOwned() && ownerChat.running; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
    if (!stillOwned()) return;
    _liveDelegationId = delegationId;
    _livePriorItemCount = ownerChat.items.length;
    _liveTurnObserved = false;
    _liveSubmittedAt = DateTime.now();
    _startLiveReplyFeed();
    var sent = false;
    try {
      sent = await ownerChat.send(
        utterance,
        promptParams: <String, Object>{
          'surface': 'voice-live',
          if (voiceContext.isNotEmpty) 'voice_context': voiceContext,
        },
      );
    } catch (_) {
      sent = false;
    }
    if (!sent && stillOwned() && _liveDelegationId == delegationId) {
      _stopLiveReplyFeed();
      ownerEngine.speak(
        l10n.release_chat_live_request_unreachable,
        delegationId: delegationId,
        flush: true,
      );
      ownerEngine.settle();
    } else if (stillOwned()) {
      _feedNextGenLiveReply();
    }
  }

  void _onReadAloud() {
    if (!mounted) return;
    // Classic settles dictation before reading a reply aloud; do not let
    // the mic keep listening to the engine's own playback.
    if (_readAloud.readingKey != null) {
      if (_voiceComposer.listening ||
          _voiceComposer.starting ||
          _startingDictation) {
        _dictationIntent++;
        if (_voiceComposer.listening) {
          unawaited(_voiceComposer.stop());
        } else if (_voiceComposer.starting) {
          unawaited(_voiceComposer.cancel());
        }
      } else if (_voiceComposer.paused) {
        _voiceComposer.clearPaused();
      }
    }
    _syncWakeVoicePause();
    setState(() {});
  }

  void _onChat() {
    if (!mounted) return;
    final deltaKey = chat.streamingDeltaOnlyItemKey;
    // A reply leaving (or entering) its `[SILENT]` prefix adds or removes
    // its row, which the delta-only path below cannot do (#540).
    final tail = chat.items.lastOrNull;
    final silentRow = tail != null && ngIsSilentReplyItem(tail);
    final silentChanged = silentRow != _activeReplySilent;
    _activeReplySilent = silentRow;
    if (deltaKey != null &&
        deltaKey == _activeReplyKey &&
        !silentChanged &&
        _wasRunning == chat.running &&
        _lastBreakdownRuntimeId == chat.runtimeId &&
        !_companionLeftDuringTurn) {
      _feedNextGenLiveReply();
      _maybeAutoReadReply();
      _activeReplyRevision.value++;
      return;
    }
    _wake.bindSessionId(chat.storedId ?? chat.runtimeId);
    // A link for this already-open chat (main page offers it here).
    final offered = chat.consumeInitialText();
    if (offered != null) unawaited(_applyLinkPrefill(offered));
    if (_companionLeftDuringTurn && !chat.running) {
      _companionLeftDuringTurn = false;
      _companionUnread = true;
    }
    // A retry or history reload can remove the reply being read; do not
    // keep speaking a row that no longer has a Stop affordance.
    final reading = _readAloud.readingKey;
    if (reading != null && !chat.items.any((item) => item.key == reading)) {
      unawaited(_readAloud.stop());
    }
    _feedNextGenLiveReply();
    _maybeAutoReadReply();
    _observeChatUsage();
    // Each finished turn changes the context: read the breakdown again.
    final started = !_wasRunning && chat.running;
    final ended = _wasRunning && !chat.running;
    _wasRunning = chat.running;
    final runtimeId = chat.runtimeId;
    final runtimeBound =
        runtimeId != null && runtimeId != _lastBreakdownRuntimeId;
    if (runtimeId != _lastBreakdownRuntimeId) {
      _lastBreakdownRuntimeId = runtimeId;
    }
    if (started) {
      _breakdownConsecutiveErrors = 0;
      _syncBreakdownPolling();
    } else if (ended) {
      _breakdownPollTimer?.cancel();
      _breakdownPollTimer = null;
      unawaited(_loadBreakdown(refreshAfterInFlight: true));
    } else if (chat.running && runtimeBound) {
      _syncBreakdownPolling();
    }
    if (runtimeBound && !ended) {
      unawaited(_loadBreakdown());
    }
    setState(() {});
  }

  /// Replies auto-read has dealt with: read once, or already at the bottom
  /// when the chat was opened or switched to. Item keys restart in every
  /// chat controller, so a switch starts a fresh set.
  final Set<String> _autoReadServed = <String>{};
  final Set<String> _autoStreamAttempted = <String>{};
  String? _autoStreamKey;
  int _autoStreamCursor = 0;
  bool _ttsLeaseHeld = false;

  void _onAutoSpeakChanged() {
    if (!mounted) return;
    _syncTtsLease();
  }

  void _syncTtsLease() {
    if (isParkedAutomotive) return;
    final want = autoSpeakRepliesEnabled.value;
    if (want == _ttsLeaseHeld) return;
    _ttsLeaseHeld = want;
    unawaited(
      chat.gateway.audioTransport.setTtsLease(
        lease: 'ares:read-aloud',
        active: want,
      ),
    );
  }

  Future<void> _startAutoSpeakStream(String key) async {
    final started = await _readAloud.beginStream(key);
    if (!mounted || !started) return;
    NgAssistantItem? item;
    for (final candidate in chat.items.reversed) {
      if (candidate is NgAssistantItem && candidate.key == key) {
        item = candidate;
        break;
      }
    }
    if (item == null || item.text.isEmpty) {
      unawaited(_readAloud.stop());
      return;
    }
    _autoStreamKey = key;
    _autoStreamCursor = item.text.length;
    _readAloud.appendStream(key, item.text);
    if (!chat.running) {
      _autoStreamKey = null;
      _autoStreamCursor = 0;
      _autoReadTurnSeen = false;
      _autoReadServed.add(key);
      _readAloud.finishStream(key, fallbackText: item.text.trim());
    }
  }

  /// A turn of this chat was seen running while it was open. Only the reply
  /// that ends such a turn is read: as Desktop (use-auto-speak-replies), a
  /// reply that was already there (opening the chat, switching to it, a
  /// history reload) is marked spoken, never read.
  bool _autoReadTurnSeen = false;

  /// Marks the reply now at the bottom as spoken, without reading it.
  void _markBottomReplySpoken() {
    final last = chat.items.isEmpty ? null : chat.items.last;
    if (last is NgAssistantItem) _autoReadServed.add(last.key);
  }

  /// Auto-reads the reply that completes a turn while this chat is open,
  /// once. When the gateway supports `/api/audio/speak-stream`, feeds text
  /// deltas incrementally while the reply streams so speech overlaps
  /// generation; otherwise reads once the reply finishes.
  void _maybeAutoReadReply() {
    if (chat.running) {
      _autoReadTurnSeen = true;
      if (!autoSpeakRepliesEnabled.value || _liveEngine?.active == true) {
        return;
      }
      if (chat.items.isEmpty) return;
      final last = chat.items.last;
      if (last is! NgAssistantItem || last.isEmpty) return;
      // `[SILENT]` (or a streaming prefix of it) is never spoken (#540).
      if (ngSilentReplyText(last)) return;
      if (_autoReadServed.contains(last.key)) return;
      final text = last.text;
      if (_autoStreamKey != last.key) {
        if (_autoStreamAttempted.contains(last.key)) return;
        _autoStreamAttempted.add(last.key);
        unawaited(_startAutoSpeakStream(last.key));
      } else if (text.length > _autoStreamCursor) {
        final delta = text.substring(_autoStreamCursor);
        _autoStreamCursor = text.length;
        _readAloud.appendStream(last.key, delta);
      }
      return;
    }
    if (chat.items.isEmpty) {
      _autoStreamKey = null;
      _autoStreamCursor = 0;
      return;
    }
    final last = chat.items.last;
    if (last is! NgAssistantItem || last.isEmpty || ngSilentReplyText(last)) {
      if (last is NgAssistantItem && ngSilentReplyText(last)) {
        _autoReadTurnSeen = false;
        _autoReadServed.add(last.key);
      }
      _autoStreamKey = null;
      _autoStreamCursor = 0;
      return;
    }
    if (_autoStreamKey == last.key) {
      if (last.text.length > _autoStreamCursor) {
        _readAloud.appendStream(
          last.key,
          last.text.substring(_autoStreamCursor),
        );
      }
      _autoStreamKey = null;
      _autoStreamCursor = 0;
      _autoReadTurnSeen = false;
      _autoReadServed.add(last.key);
      _readAloud.finishStream(last.key, fallbackText: last.text.trim());
      return;
    }
    // If a stream open is still in flight for this reply, let it finish and
    // either flush or fall back once open completes.
    if (_readAloud.isStreaming && _readAloud.readingKey == last.key) {
      return;
    }
    _autoStreamKey = null;
    _autoStreamCursor = 0;
    final completedHere = _autoReadTurnSeen;
    _autoReadTurnSeen = false;
    if (!completedHere) {
      _autoReadServed.add(last.key);
      return;
    }
    if (_liveEngine?.active == true) return;
    if (!autoSpeakRepliesEnabled.value) return;
    if (_autoReadServed.contains(last.key)) return;
    _autoReadServed.add(last.key);
    final text = last.text.trim();
    if (text.isEmpty) return;
    unawaited(_readAloud.read(last.key, text));
  }

  bool _wasRunning = false;

  /// Applies and keeps the person's status bar choice.
  void _setStatus(StatusBarLayout layout) {
    final turnedOn =
        !_status.visible('context-usage') && layout.visible('context-usage');
    setState(() => _status = layout);
    unawaited(saveStatusLayout(layout));
    if (turnedOn) unawaited(_loadBreakdown());
  }

  Future<void> _openStatusSheet() => showComposerStatusSheet(
    context: context,
    layout: _status,
    usage: _usageReading,
    breakdown: _breakdown,
    runningSinceMs: _runningSinceMs,
    sessionSinceMs: null,
    onLayout: _setStatus,
  );

  UsageReading get _usageReading => UsageReading(
    cacheHitPct: chat.usage?.cacheHitPct,
    avgTps: chat.usage?.avgTps,
    contextUsed: chat.usage?.contextUsed,
    contextMax: chat.usage?.contextMax,
    contextPercent: chat.usage?.contextPercent,
    estimated: chat.usage?.contextEstimated ?? false,
    compressions: chat.usage?.compressions,
  );

  void _observeChatUsage() {
    final current = chat.usage;
    if (identical(current, _lastObservedUsage)) return;
    _lastObservedUsage = current;
    if (contextUsagePercent(_usageReading) != null) {
      _usageContextSeq = ++_contextReadingSeq;
    }
  }

  Object _breakdownScope(NgChatController owner) =>
      owner.gateway.socket ?? owner.gateway;

  void _syncBreakdownPolling() {
    final owner = chat;
    if (!mounted ||
        _appBackgrounded ||
        !owner.running ||
        owner.runtimeId == null ||
        isContextBreakdownUnsupported(_breakdownScope(owner)) ||
        _breakdownConsecutiveErrors >= _maxBreakdownPollErrors) {
      _breakdownPollTimer?.cancel();
      _breakdownPollTimer = null;
      return;
    }
    _breakdownPollTimer ??= Timer.periodic(_breakdownPollInterval, (_) {
      final current = chat;
      if (!mounted ||
          _appBackgrounded ||
          !current.running ||
          current.runtimeId == null ||
          isContextBreakdownUnsupported(_breakdownScope(current)) ||
          _breakdownConsecutiveErrors >= _maxBreakdownPollErrors) {
        _breakdownPollTimer?.cancel();
        _breakdownPollTimer = null;
        return;
      }
      unawaited(_loadBreakdown(fromPoll: true));
    });
  }

  int? get _runningSinceMs => chat.running && chat.turnStartedAt != null
      ? chat.turnStartedAt!.millisecondsSinceEpoch
      : null;

  /// The transcript is reversed, so its top is the scroll's far end: fetch
  /// the page before when the reader gets near it.
  void _maybeLoadOlder({bool auto = false}) {
    if (!_scroll.hasClients || !chat.hasOlder || chat.loadingOlder) return;
    if (_scroll.position.extentAfter >= 800) return;
    if (auto) {
      // Pages of tool rows can add little to show: fetch a few on our own
      // to fill the screen, then wait for the reader to scroll.
      if (_autoPages >= 3) return;
      _autoPages++;
    }
    unawaited(chat.loadOlder());
  }

  /// Older pages fetched since the reader last scrolled.
  int _autoPages = 0;

  /// The agents `@` can tag on this chat's gateway (one per gateway).
  BotMentionDirectory? _mentions;
  NextGenGateway? _mentionsGateway;

  /// Roster names last painted into message tags. Activity ticks do not change it.
  String _mentionSignature = '';

  void _onMentionDirectory() {
    final directory = _mentions;
    if (directory == null || !mounted) return;
    final next = directory.rosterSignature;
    if (next == _mentionSignature) return;
    setState(() => _mentionSignature = next);
  }

  bool _isAgentMention(String handle) =>
      _mentions?.botForHandle(handle) != null;

  void _openAgentMention(String handle) {
    final directory = _mentions;
    final bot = directory?.botForHandle(handle);
    if (directory == null || bot == null || !mounted) return;
    showAgentMentionCard(
      context,
      title: bot.title,
      handle: bot.insert,
      subtitle: bot.subtitle,
      face: buildBotFace(
        bot.profile,
        48,
        picture: bot.picture,
        localPantheon: {bot.name: bot.pantheon},
        activityBoard: directory.board,
      ),
      live: directory.board,
      statusText: (ctx) =>
          agentMentionStatus(ctx, bot.activity(directory.board)).text,
      statusColor: (ctx) =>
          agentMentionStatus(ctx, bot.activity(directory.board)).color,
    );
  }

  BotMentionDirectory _mentionDirectory(NgChatController owner) {
    final gateway = owner.gateway;
    final existing = _mentions;
    if (existing != null && identical(_mentionsGateway, gateway)) {
      return existing;
    }
    if (existing != null) {
      existing.removeListener(_onMentionDirectory);
      // The composer may still be listening this frame: let it move first.
      WidgetsBinding.instance.addPostFrameCallback((_) => existing.dispose());
    }
    _mentionsGateway = gateway;
    final profile = gateway.connection.gatewayProfile?.trim();
    final created = BotMentionDirectory(
      call: (method, params) =>
          gateway.call(method, params, timeout: const Duration(seconds: 10)),
      connectionId: gateway.connection.id,
      board: NgAgentActivityFeed.boardForConnection(gateway.connection),
      // An agent's own chat does not offer the agent itself.
      exclude: profile == null || profile.isEmpty ? null : profile,
    );
    created.addListener(_onMentionDirectory);
    _mentions = created;
    _mentionSignature = created.rosterSignature;
    unawaited(created.refresh());
    return created;
  }

  @override
  void dispose() {
    _mentions?.removeListener(_onMentionDirectory);
    _mentions?.dispose();
    if (identical(_wake.onWakeDetected, _onWakeDetected)) {
      _wake.onWakeDetected = null;
    }
    _wake.setPausedForVoice(false);
    WidgetsBinding.instance.removeObserver(this);
    verboseModeEnabled.removeListener(_onChatDisplayPrefChanged);
    nextGenHistoryLinePosition.removeListener(_onChatDisplayPrefChanged);
    nextGenReplyStartInView.removeListener(_onChatDisplayPrefChanged);
    CompanionDraft.pending.removeListener(_applyCompanionDraft);
    chat.removeListener(_onChat);
    chat.agentBrowser.removeListener(_onAgentBrowserChanged);
    chat.gatewayHtmlPreview.removeListener(_onGatewayHtmlPreviewChanged);
    chat.agentBrowser.setViewMounted(false);
    _checkpoint?.cancel();
    unawaited(_draftWriter.close());
    autoSpeakRepliesEnabled.removeListener(_onAutoSpeakChanged);
    if (_ttsLeaseHeld) {
      _ttsLeaseHeld = false;
      unawaited(
        chat.gateway.audioTransport.setTtsLease(
          lease: 'ares:read-aloud',
          active: false,
        ),
      );
    }
    _readAloud.removeListener(_onReadAloud);
    _readAloud.dispose();
    _breakdownPollTimer?.cancel();
    _breakdownPollTimer = null;
    _composerRevision.dispose();
    _activeReplyRevision.dispose();
    for (final notifier in _itemExpansionRevisions.values) {
      notifier.dispose();
    }
    _itemExpansionRevisions.clear();
    _dictationIntent++;
    _voiceComposerBound = false;
    _voiceComposer
      ..removeListener(_onVoiceComposerChanged)
      ..dispose();
    _input.dispose();
    _slashCatalog.dispose();
    _focus.dispose();
    _scroll.dispose();
    _follow.dispose();
    _disposeLiveEngine();
    // Unsent picks only live in the app cache.
    if (_drafts.isNotEmpty) {
      unawaited(chat.attachmentService.removeAll(List.of(_drafts)));
    }
    super.dispose();
  }

  void _applyCompanionDraft() {
    if (!mounted) return;
    CompanionDraft.applyTo(_input);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _wake.setAppForeground(state == AppLifecycleState.resumed);
    final backgrounded =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    final wasBackgrounded = _appBackgrounded;
    if (backgrounded) {
      _appBackgrounded = true;
    } else if (state == AppLifecycleState.resumed) {
      _appBackgrounded = false;
    }
    chat.agentBrowser.setAppForeground(!_appBackgrounded);
    if (_appBackgrounded) {
      _syncBreakdownPolling();
    } else if (state == AppLifecycleState.resumed && wasBackgrounded) {
      // Refresh even if the turn finished while away. Queue behind an older
      // in-flight read rather than accepting it as the resumed snapshot.
      _breakdownConsecutiveErrors = 0;
      unawaited(_loadBreakdown(refreshAfterInFlight: true));
      _syncBreakdownPolling();
    }
    if (state != AppLifecycleState.resumed) {
      _checkpoint?.cancel();
      unawaited(_draftWriter.flush());
    }
    if (backgrounded) {
      // Deliberately release soft-keyboard focus once when entering actual
      // background (not transient `inactive`), preserving draft text and
      // selection so mobile platforms do not retain zombie focus without an IME.
      if (mounted && !wasBackgrounded) {
        releaseMobileFocusOnBackground(context, node: _focus);
      }
      // The live session is tied to the foreground screen: close the peer
      // and stop the tracks on a real background. `inactive` alone is not
      // one: the OS microphone prompt on first use puts the app there while
      // the session it is granting is still starting.
      _teardownLiveVoice('background');
      _cancelDictation();
      unawaited(_readAloud.stop());
      if (chat.running) _companionLeftDuringTurn = true;
    } else if (state == AppLifecycleState.resumed &&
        _companionLeftDuringTurn &&
        !chat.running &&
        mounted) {
      setState(() {
        _companionLeftDuringTurn = false;
        _companionUnread = true;
      });
    }
  }

  int get _slotsLeft => maxRemoteAttachmentDrafts - _drafts.length;

  Future<void> _receiveSharedFiles(AndroidSharePayload payload) async {
    final owner = chat;
    setState(() => _preparing = true);
    final errors = <String>[];
    try {
      for (final file in payload.files) {
        if (!mounted || !identical(owner, chat)) break;
        final error = await _queueDraft(
          owner: owner,
          () => file.isImage
              ? owner.attachmentService.prepareImage(
                  sourcePath: file.path,
                  displayName: file.name,
                  existingDrafts: List.of(_drafts),
                  mode: AttachmentDraftMode.remoteGateway,
                  maxTotalBytes: maxNextGenAttachmentDraftBytes,
                )
              : owner.attachmentService.prepareGenericFile(
                  sourcePath: file.path,
                  displayName: file.name,
                  mediaType: file.mediaType,
                  existingDrafts: List.of(_drafts),
                  maxFileBytes: maxNextGenAttachmentBytes,
                  maxTotalBytes: maxNextGenAttachmentDraftBytes,
                ),
        );
        if (error != null) errors.add(error);
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    if (mounted && errors.isNotEmpty) ngToast(context, errors.join('\n'));
  }

  Future<void> _attach() async {
    // The chat this intake starts in owns its drafts (see [_queueDraft]).
    final owner = chat;
    final offerCapture = await screenCaptureOffered(widget.screenCapture);
    if (!mounted) return;
    _composerRevision.value++;
    final c = NgColors.of(context);
    final choice = await showNgSheet<String>(
      context,
      // Scrolls: at large text on a small phone the rows outgrow the sheet.
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: c.text2),
                title: Text(ngL.ng_photos),
                onTap: () => Navigator.pop(context, 'photos'),
              ),
              ListTile(
                leading: Icon(Icons.photo_camera_outlined, color: c.text2),
                title: Text(ngL.ng_camera),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: Icon(Icons.attach_file, color: c.text2),
                title: Text(ngL.ng_files),
                onTap: () => Navigator.pop(context, 'files'),
              ),
              if (offerCapture)
                ListTile(
                  key: const Key('ng-attach-capture-screen'),
                  leading: Icon(
                    Icons.screenshot_monitor_outlined,
                    color: c.text2,
                  ),
                  title: Text(ngL.capture_screen_action),
                  subtitle: Text(ngL.capture_screen_help),
                  onTap: () => Navigator.pop(context, 'screen'),
                ),
              ListTile(
                leading: Icon(Icons.notes_outlined, color: c.text2),
                title: Text(context.sharedL10n.composer_snippets),
                onTap: () => Navigator.pop(context, 'snippets'),
              ),
              ListTile(
                key: const ValueKey('ng-composer-status'),
                leading: Icon(Icons.tune, color: c.text2),
                title: Text(context.sharedL10n.composer_status),
                onTap: () => Navigator.pop(context, 'status'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'snippets') {
      await showPromptSnippets(context: context, editor: _input);
      return;
    }
    if (choice == 'status') {
      await _openStatusSheet();
      return;
    }
    if (choice == 'screen') {
      await _captureScreen();
      return;
    }
    if (_slotsLeft <= 0) {
      ngToast(
        context,
        ngL.ng_you_can_attach_up_to_files(maxRemoteAttachmentDrafts),
      );
      return;
    }
    setState(() => _preparing = true);
    final errors = <String>[];
    try {
      switch (choice) {
        case 'photos' || 'camera':
          // Marked for this chat, so a pick that Android loses to an
          // activity recreation comes back here (and only here).
          final images = await ImagePickerRecoveryGuard.pickForComposer(
            owner: _pickerOwner(owner),
            pick: () async => choice == 'camera'
                ? [
                    ?await _imagePicker.pickImage(
                      source: ImageSource.camera,
                      imageQuality: 75,
                      maxWidth: 1600,
                      maxHeight: 1600,
                    ),
                  ]
                : await _imagePicker.pickMultiImage(
                    imageQuality: 75,
                    maxWidth: 1600,
                    maxHeight: 1600,
                  ),
          );
          for (final image in images) {
            final error = await _queueDraft(
              owner: owner,
              () => owner.attachmentService.prepareImage(
                sourcePath: image.path,
                displayName: image.name,
                existingDrafts: List.of(_drafts),
                mode: AttachmentDraftMode.remoteGateway,
                maxTotalBytes: maxNextGenAttachmentDraftBytes,
              ),
            );
            if (error != null) errors.add(error);
            if (_slotsLeft <= 0 || !mounted) break;
          }
        case 'files':
          final result = await FilePicker.pickFiles(
            type: FileType.any,
            allowMultiple: true,
            withData: false,
          );
          for (final file in result?.files ?? const <PlatformFile>[]) {
            final path = file.path;
            if (path == null) {
              errors.add(ngL.ng_couldn_t_read(file.name));
              continue;
            }
            final error = await _queueDraft(
              owner: owner,
              () => owner.attachmentService.prepareGenericFile(
                sourcePath: path,
                displayName: file.name,
                mediaType:
                    attachmentMimeType((file.extension ?? '').toLowerCase()) ??
                    'application/octet-stream',
                existingDrafts: List.of(_drafts),
                // Kyllene's limit: files past the inline size stream to the
                // gateway's upload, which takes up to 100 MB each.
                maxFileBytes: maxNextGenAttachmentBytes,
                maxTotalBytes: maxNextGenAttachmentDraftBytes,
              ),
            );
            if (error != null) errors.add(error);
            if (_slotsLeft <= 0 || !mounted) break;
          }
      }
    } catch (e) {
      errors.add(ngL.ng_couldn_t_prepare_that_file(e));
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    if (errors.isNotEmpty && mounted) ngToast(context, errors.first);
  }

  /// The chat a composer photo pick belongs to: connection, profile and the
  /// controller's stable draft key. A new chat's generated local key prevents
  /// its lost photos from being consumed by a different new chat, and the key
  /// stays stable when the first send binds a stored session.
  static String _pickerOwner(NgChatController owner) => jsonEncode([
    owner.gateway.connection.id,
    owner.gateway.profile,
    owner.draftKey,
  ]);

  /// Android can destroy the activity while the photo picker or camera is
  /// open; the picked photos then wait in image_picker's lost-data cache.
  /// They come back through the normal draft preparation, only into the
  /// chat that opened the picker, and never as a clarification answer.
  /// Recovered photos are added to the drafts; text is never touched.
  Future<void> _recoverLostPicks() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final owner = chat;
    final List<XFile>? images;
    try {
      images = await ImagePickerRecoveryGuard.recoverComposerFor(
        _pickerOwner(owner),
        _imagePicker.retrieveLostData,
      );
    } catch (_) {
      return;
    }
    if (images == null || images.isEmpty) return;
    if (!mounted || !identical(owner, chat) || !owner.draftOwnerCurrent) {
      return;
    }
    setState(() => _preparing = true);
    final errors = <String>[];
    try {
      for (final image in images) {
        if (_slotsLeft <= 0) break;
        final error = await _queueDraft(
          owner: owner,
          () => owner.attachmentService.prepareImage(
            sourcePath: image.path,
            displayName: image.name,
            existingDrafts: List.of(_drafts),
            mode: AttachmentDraftMode.remoteGateway,
            maxTotalBytes: maxNextGenAttachmentDraftBytes,
          ),
        );
        if (error != null) errors.add(error);
        if (!mounted || !identical(owner, chat)) break;
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    if (errors.isNotEmpty && mounted) ngToast(context, errors.first);
  }

  /// Adds a screen capture as an image draft. Never sends.
  Future<void> _captureScreen() async {
    if (_slotsLeft <= 0) {
      ngToast(
        context,
        ngL.ng_you_can_attach_up_to_files(maxRemoteAttachmentDrafts),
      );
      return;
    }
    final owner = chat;
    await captureScreenIntoDraft(
      context,
      controller: widget.screenCapture,
      attach: (png, name) async {
        if (!mounted) return;
        setState(() => _preparing = true);
        try {
          final draft = await owner.attachmentService.prepareImage(
            sourcePath: png.path,
            displayName: name,
            existingDrafts: _drafts,
            mode: AttachmentDraftMode.remoteGateway,
            maxTotalBytes: maxNextGenAttachmentDraftBytes,
          );
          if (!mounted) return;
          if (!identical(owner, chat)) {
            // The host swapped the chat while the capture was in flight.
            // The draft belongs to the chat that asked for the capture:
            // it is dropped, never staged in the other chat — the same
            // invariant _queueDraft holds for file intake.
            unawaited(owner.attachmentService.removeAll([draft]));
            return;
          }
          setState(() => _drafts.add(draft));
        } on AttachmentDraftException catch (e) {
          if (mounted) ngToast(context, e.message);
        } finally {
          if (mounted) setState(() => _preparing = false);
        }
      },
    );
  }

  Future<void> _removeDraft(AttachmentDraft draft) async {
    setState(() => _drafts.remove(draft));
    await chat.attachmentService.removeCachedFile(draft);
  }

  /// Set while a sent `/command` waits to learn whether the gateway runs it,
  /// so a second tap cannot run it twice.
  bool _decidingCommand = false;

  bool _composerSending = false;
  ({
    NgChatController chat,
    String text,
    List<AttachmentDraft> drafts,
    String id,
  })?
  _composerAttempt;

  Future<void> _sendComposerPrompt(
    String text, {
    bool withAttachments = false,
  }) async {
    final source = chat;
    final writer = _draftWriter;
    final value = _input.value;
    final stored = source.storedId;
    final drafts = List.of(_drafts);
    final sent = withAttachments ? drafts : const <AttachmentDraft>[];
    final lease = ComposerSendFocusLease(_focus);
    final previous = _composerAttempt;
    final submission =
        previous != null &&
            identical(previous.chat, source) &&
            previous.text == text &&
            listEquals(previous.drafts, drafts)
        ? previous.id
        : const Uuid().v4();
    final attempt = (chat: source, text: text, drafts: drafts, id: submission);
    _composerAttempt = attempt;
    _composerSending = true;
    // Hand the message off at once: the composer empties (the cleared
    // draft persists through the writer's own edit path) and the
    // controller adds the pending row before its first wait, so neither
    // waits on session binding, uploads or the gateway's receipt.
    _input.clear();
    if (withAttachments && _drafts.isNotEmpty) setState(_drafts.clear);
    _checkpoint?.cancel();
    unawaited(writer.flush());
    final cleared = writer.revision;
    bool untouched() =>
        mounted &&
        identical(source, chat) &&
        identical(writer, _draftWriter) &&
        source.draftOwnerCurrent &&
        writer.isCurrent &&
        writer.revision == cleared &&
        _input.text.isEmpty &&
        _drafts.isEmpty;
    try {
      final accepted = await source.send(
        text,
        submissionId: submission,
        attachments: sent,
        composerImageText: withAttachments ? value.text : null,
      );
      if (accepted) {
        if (identical(_composerAttempt, attempt)) _composerAttempt = null;
        lease.accepted(isCurrent: untouched);
        return;
      }
      // A refusal gives the words (and files) back, but only to the very
      // composer they left, and only while nobody has typed, cleared or
      // picked anything since. A new chat may bind its session meanwhile.
      if (!untouched() || (stored != null && stored != source.storedId)) {
        return;
      }
      // Prepared images whose journal took them are recovered from that
      // journal (Recover image draft); restoring them here as well would
      // offer the same files twice, and their cached copies are gone.
      final journaled = withAttachments && _journaled(source, drafts);
      if (!journaled && sent.isNotEmpty) setState(() => _drafts.addAll(sent));
      if (!journaled) _input.value = value;
    } finally {
      if (mounted && identical(source, chat)) _composerSending = false;
    }
  }

  /// Whether the failed row for [drafts] handed them to the prepared-image
  /// journal, which then owns their recovery.
  bool _journaled(NgChatController source, List<AttachmentDraft> drafts) {
    for (final item in source.items.reversed) {
      if (item is! NgUserItem || item.attachments.length != drafts.length) {
        continue;
      }
      var same = true;
      for (var i = 0; i < drafts.length; i++) {
        if (item.attachments[i].id != drafts[i].id) same = false;
      }
      if (same) return item.recoverInComposer;
    }
    return false;
  }

  Future<void> _send() async {
    if (_composerSending) return;
    if (_decidingCommand ||
        _listening ||
        _startingDictation ||
        (_voiceComposerBound && _voiceComposer.starting)) {
      return;
    }
    if (_voiceComposerBound) _voiceComposer.clearPaused();
    final l10n = context.sharedL10n;
    final text = _input.text.trim();
    if (text.isEmpty && _drafts.isEmpty) {
      // Empty Enter delivers the client-held head. While idle it drains;
      // while a turn is running it is send-now (unpark, then interrupt).
      // Nothing queued does not stop the turn — Stop and Esc do that.
      if (!_listening &&
          chat.queued.isNotEmpty &&
          chat.draftOwnerCurrent &&
          _draftWriter.isCurrent) {
        if (chat.running) {
          await chat.sendQueuedNow(chat.queued.first);
        } else {
          chat.setLocalQueuePaused(false);
        }
      }
      return;
    }
    // A command runs at once, mid-turn too; with files it is a prompt.
    final command = _drafts.isEmpty ? NgSlashLine.parse(text) : null;
    if (command != null) {
      if (await _runCommand(command, text)) return;
      // Not a command the gateway runs: it goes out as a prompt, exactly as
      // before, provided the draft is still the one that was decided on.
      if (!mounted || _input.text.trim() != text) return;
    }
    // A message sent while a setup card waits closes the card with
    // {wrote_instead}; the backend ends the card's turn, so the message
    // waits for that turn to end and runs as the next one, never a steer
    // (Desktop's yieldParkedCardsToMessage).
    if (chat.yieldSetupBeatToMessage() &&
        chat.running &&
        _drafts.isEmpty &&
        text.isNotEmpty) {
      _input.clear();
      chat.enqueue(text);
      return;
    }
    if (_drafts.isNotEmpty) {
      // The whole draft against the limits, as Classic checks it before an
      // upload: a refused draft keeps its text and files.
      try {
        chat.attachmentService.validateRemoteDrafts(
          _drafts,
          maxFileBytes: maxNextGenAttachmentBytes,
          maxTotalBytes: maxNextGenAttachmentDraftBytes,
        );
      } on AttachmentDraftException catch (error) {
        ngToast(context, error.message);
        return;
      }
      if (!chat.running) {
        _follow.startReply(_scroll);
        await _sendComposerPrompt(text, withAttachments: true);
        return;
      }
    }
    if (text.isEmpty && _drafts.isEmpty) return;
    if (chat.running) {
      final source = chat;
      final writer = _draftWriter, revision = writer.revision;
      final stored = source.storedId;
      final rawText = _input.text;
      final drafts = List<AttachmentDraft>.of(_drafts);
      final choice = await _busyChoice(allowSteer: drafts.isEmpty);
      if (!mounted ||
          choice == null ||
          source != chat ||
          writer != _draftWriter ||
          writer.revision != revision ||
          stored != source.storedId ||
          !listEquals(_drafts, drafts) ||
          !source.draftOwnerCurrent) {
        return;
      }
      if (choice == 'queue' &&
          source.gateway.sessionAuthority &&
          drafts.isEmpty) {
        if (stored == null) {
          ngToast(context, l10n.ng_release_chat_gateway_queue_requirements);
          return;
        }
        _openGatewayQueue(source, stored);
        return;
      }
      _input.clear();
      if (drafts.isNotEmpty) setState(_drafts.clear);
      final imageText = drafts.isNotEmpty ? rawText : null;
      switch (choice) {
        case 'steer':
          _follow.startReply(_scroll);
          await chat.steer(text);
        case 'queue':
          chat.enqueue(
            text,
            attachments: drafts,
            composerImageText: imageText,
          );
        case 'stop':
          _follow.startReply(_scroll);
          await chat.stopAndSend(
            text,
            attachments: drafts,
            composerImageText: imageText,
          );
      }
      return;
    }
    _follow.startReply(_scroll);
    await _sendComposerPrompt(text);
  }

  /// `/resume`, `/btw`, `/background` and `/handoff`, run the way Desktop
  /// runs them. False when [command] is none of these, or the gateway has
  /// no dedicated method (the ordinary command path then runs it).
  Future<bool> _runDedicated(NgSlashLine command, String text) async {
    final kind = dedicatedSlash(command.name);
    if (kind == null) return false;
    if (kind == DedicatedSlash.resume) {
      await _resume(command.arg.trim(), text);
      return true;
    }
    final owner = chat;
    _input.clear();
    final writer = _draftWriter, cleared = writer.revision;
    final result = await owner.runDedicated(command);
    if (!mounted || !identical(owner, widget.chat)) return true;
    if (result == null) {
      // No dedicated method on this gateway: the ordinary path runs it,
      // provided nobody typed meanwhile.
      if (writer == _draftWriter &&
          writer.revision == cleared &&
          _input.text.isEmpty) {
        _setComposer(text);
        return false;
      }
      return true;
    }
    final session = result.handoffSession;
    if (session != null) {
      unawaited(_watchHandoff(owner, result.card, session, command.arg.trim()));
    }
    return true;
  }

  /// Desktop's resume picker. Cancelling it gives back the typed command.
  Future<void> _resume(String query, String text) async {
    _input.clear();
    final writer = _draftWriter, cleared = writer.revision;
    final loadSessions = widget.loadSessions;
    final picked = await showResumePicker(
      context: context,
      initialQuery: query,
      listAvailable: widget.sessions != null || loadSessions != null,
      load: (_) async => [
        for (final row
            in loadSessions != null
                ? await loadSessions()
                : widget.sessions?.sessions ?? const <Session>[])
          ResumeCandidate(id: row.id, title: row.title, preview: row.preview),
      ],
    );
    if (!mounted) return;
    final open = widget.onResume;
    if (picked != null && open != null) {
      open(picked.id, picked.title);
      return;
    }
    if (picked != null) {
      chat.showCommandNotice(context.sharedL10n.composer_resume_unavailable);
    }
    // Cancelled (or nowhere to open it): the typed command comes back,
    // unless the user has typed something else since.
    if (writer == _draftWriter &&
        writer.revision == cleared &&
        _input.text.isEmpty) {
      _setComposer(text);
    }
  }

  Future<void> _watchHandoff(
    NgChatController owner,
    NgCommandItem card,
    String sessionId,
    String platform,
  ) async {
    final l10n = context.sharedL10n;
    final outcome = await watchHandoff(
      rpc: (method, params) => owner.gateway.call(method, params),
      sessionId: sessionId,
      timeoutMessage: l10n.composer_handoff_timeout,
      alive: () => mounted && identical(owner, widget.chat),
    );
    switch (outcome.phase) {
      case HandoffPhase.pending:
        return;
      case HandoffPhase.completed:
        owner.settleHandoff(card, l10n.composer_handoff_done(platform));
      case HandoffPhase.failed:
        owner.settleHandoff(
          card,
          outcome.error.isEmpty ? l10n.composer_handoff_failed : outcome.error,
          failed: true,
        );
      case HandoffPhase.timedOut:
        owner.settleHandoff(card, l10n.composer_handoff_timeout, failed: true);
    }
  }

  /// Compress from the failure card: on the live session (a stored chat
  /// attaches first). A failure is shown, never swallowed.
  Future<void> _compressChat() async {
    final owner = chat;
    final shared = context.sharedL10n;
    final id = await owner.liveSessionId();
    if (!mounted) return;
    if (id == null) {
      ngToast(context, shared.composer_command_needs_session);
      return;
    }
    try {
      await owner.gateway.call('session.compress', {
        'session_id': id,
      }, timeout: const Duration(minutes: 2));
      await owner.reloadTranscript();
    } catch (error) {
      if (!mounted) return;
      owner.showCommandNotice(
        ngL.ng_slash_command_failed(
          error is JsonRpcError ? error.message : error.toString(),
        ),
      );
      return;
    }
    if (!mounted) return;
    owner.showCommandNotice(shared.composer_compress_done);
    await _loadBreakdown(refreshAfterInFlight: true);
  }

  Future<void> _switchToSuggested(ModelSuggestion suggestion) async {
    final provider = suggestion.provider ?? chat.provider;
    if (provider == null || provider.isEmpty) {
      await showNgModelSheet(context, chat);
      return;
    }
    final result = await chat.setModel(
      provider: provider,
      model: suggestion.model,
    );
    if (!mounted) return;
    if (result is NgModelSwitchNeedsConfirmation) {
      final again = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(result.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.sharedL10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.sharedL10n.composer_failure_switch_model),
            ),
          ],
        ),
      );
      if (again != true) return;
      final confirmed = await chat.setModel(
        provider: provider,
        model: suggestion.model,
        confirm: true,
      );
      if (!mounted) return;
      if (confirmed is NgModelSwitchFailed) {
        chat.showCommandNotice(confirmed.message);
        return;
      }
      if (confirmed is NgModelSwitchDone) await _retry();
    } else if (result is NgModelSwitchFailed) {
      chat.showCommandNotice(result.message);
    } else if (result is NgModelSwitchDone) {
      // Desktop's switchAndRetry: the failed turn runs again on the model.
      await _retry();
    }
  }

  void _editFailedPrompt() {
    final last = chat.items.whereType<NgUserItem>().lastOrNull;
    final text = last?.sentText ?? last?.text;
    if (text == null || text.trim().isEmpty) return;
    _setComposer(text);
  }

  Future<void> _loadBreakdown({
    bool refreshAfterInFlight = false,
    bool fromPoll = false,
  }) async {
    if (!mounted) return;
    if (_appBackgrounded) {
      _breakdownRefreshPending = true;
      return;
    }
    final owner = chat;
    final initialScope = _breakdownScope(owner);
    if (isContextBreakdownUnsupported(initialScope)) {
      _breakdownPollTimer?.cancel();
      _breakdownPollTimer = null;
      if (!fromPoll &&
          (_breakdown != ContextReading.empty || _breakdownLoading)) {
        setState(() {
          _breakdown = ContextReading.empty;
          _breakdownLoading = false;
        });
      }
      return;
    }
    // Diagnostics observe an attached session; they must never create/resume
    // one or dial a gateway merely because the composer was mounted.
    if (owner.runtimeId == null) return;
    if (_breakdownInFlight) {
      if (refreshAfterInFlight) _breakdownRefreshPending = true;
      return;
    }
    _breakdownRefreshPending = false;
    final generation = _breakdownGeneration;
    final requestId = ++_breakdownActiveRequest;
    Object? requestScope;
    _breakdownInFlight = true;
    bool stillCurrent() =>
        mounted && generation == _breakdownGeneration && identical(chat, owner);
    try {
      final id = owner.runtimeId;
      if (!stillCurrent()) return;
      if (id == null) {
        if (!fromPoll && _breakdown == null) {
          setState(() => _breakdown = ContextReading.empty);
        }
        return;
      }
      final scope = _breakdownScope(owner);
      if (isContextBreakdownUnsupported(scope)) {
        _breakdownPollTimer?.cancel();
        _breakdownPollTimer = null;
        if (!fromPoll &&
            (_breakdown != ContextReading.empty || _breakdownLoading)) {
          setState(() {
            _breakdown = ContextReading.empty;
            _breakdownLoading = false;
          });
        }
        return;
      }
      final showLoading = _breakdown == null || !_breakdown!.usable;
      if (showLoading && !_breakdownLoading) {
        setState(() => _breakdownLoading = true);
      }
      requestScope = scope;
      final result = await owner.gateway.call('session.context_breakdown', {
        'session_id': id,
      });
      if (!stillCurrent()) return;
      if (!identical(scope, _breakdownScope(owner)) ||
          (owner.runtimeId != null && owner.runtimeId != id)) {
        // The session re-attached or compressed to a newer runtime id while
        // this read was in flight: discard the stale breakdown and re-read.
        _breakdownRefreshPending = true;
        return;
      }
      _breakdownConsecutiveErrors = 0;
      final parsed = parseContextBreakdown(result);
      if (hasBreakdownContextWindow(parsed)) {
        _breakdownContextSeq = ++_contextReadingSeq;
      }
      setState(() {
        _breakdown = parsed;
        _breakdownLoading = false;
      });
    } catch (error) {
      if (!stillCurrent()) return;
      if (requestScope != null &&
          !identical(requestScope, _breakdownScope(owner))) {
        // A response belongs to the socket that issued its request. In
        // particular, an old method-not-found cannot disable a new host.
        _breakdownRefreshPending = true;
        return;
      }
      if (missingRpcMethod(error)) {
        markContextBreakdownUnsupported(requestScope ?? initialScope);
        _breakdownPollTimer?.cancel();
        _breakdownPollTimer = null;
        setState(() {
          _breakdown = ContextReading.empty;
          _breakdownLoading = false;
        });
        return;
      }
      _breakdownConsecutiveErrors++;
      if (_breakdownConsecutiveErrors >= _maxBreakdownPollErrors) {
        _breakdownPollTimer?.cancel();
        _breakdownPollTimer = null;
      }
      setState(() {
        _breakdown ??= ContextReading.empty;
        _breakdownLoading = false;
      });
    } finally {
      if (requestId == _breakdownActiveRequest) {
        _breakdownInFlight = false;
        if (_breakdownRefreshPending &&
            !_appBackgrounded &&
            stillCurrent() &&
            !isContextBreakdownUnsupported(_breakdownScope(owner))) {
          _breakdownRefreshPending = false;
          unawaited(_loadBreakdown());
        } else if (!stillCurrent()) {
          _breakdownRefreshPending = false;
        }
      }
    }
  }

  Future<void> _acceptDrop(ComposerDrag drag) async {
    final owner = chat;
    final plan = classifyDrag(drag);
    final path = plan.path ?? '';
    if (plan.kind == LocalIntake.reference) {
      appendWorkspaceReference(
        _input,
        gatewayContextReference(folder: plan.directory, path: path),
      );
      return;
    }
    if (!File(path).existsSync()) {
      ngToast(context, context.sharedL10n.composer_file_missing);
      return;
    }
    await _stageLocal(plan.kind, path, owner: owner);
  }

  /// The paste the editor's formatter saw, handled once the text is in the
  /// controller (see [_onDraftEdit]): a formatter must not edit the field.
  PastedChunk? _pendingPaste;

  Future<void> _consumePaste(PastedChunk chunk) async {
    final owner = chat;
    final path = clipboardPath(chunk.text);
    var exists = false;
    var directory = false;
    if (path != null) {
      final type = FileSystemEntity.typeSync(path);
      exists = type != FileSystemEntityType.notFound;
      directory = type == FileSystemEntityType.directory;
    }
    final plan = classifyPaste(
      chunk.text,
      pathExists: exists,
      directory: directory,
    );
    // A folder on this device is not a folder on the gateway: the pasted
    // path stays text rather than becoming a gateway @folder: reference.
    if (plan.kind == LocalIntake.leaveText ||
        plan.kind == LocalIntake.reference) {
      return;
    }
    if (plan.kind == LocalIntake.pastedText) {
      final error = await _queueDraft(
        owner: owner,
        () => owner.attachmentService.preparePastedText(
          text: chunk.text,
          existingDrafts: List.of(_drafts),
        ),
        onStaged: () => _removePasted(chunk),
      );
      if (error != null && mounted) ngToast(context, error);
      return;
    }
    final staged = plan.path;
    if (staged == null) return;
    // The path leaves the text only once its draft is staged: a refused
    // file (no slot, too large, unreadable) keeps what was pasted.
    await _stageLocal(
      plan.kind,
      staged,
      owner: owner,
      onStaged: () => _removePasted(chunk),
    );
  }

  /// Takes the paste out where it was pasted (its caret), never an earlier
  /// copy of the same text; edits since the paste stay.
  void _removePasted(PastedChunk chunk) {
    final next = chunk.removeFrom(_input.text);
    if (next != null) _input.value = next;
  }

  /// Stages one local file as an attachment draft: never sent until the
  /// person sends, within the draft count and size limits the Attach button
  /// uses. [onStaged] runs in the frame the draft appears.
  Future<bool> _stageLocal(
    LocalIntake kind,
    String path, {
    required NgChatController owner,
    VoidCallback? onStaged,
  }) async {
    final name = path.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty).last;
    final error = await _queueDraft(
      owner: owner,
      () => kind == LocalIntake.imageFile
          ? owner.attachmentService.prepareImage(
              sourcePath: path,
              displayName: name,
              existingDrafts: List.of(_drafts),
              mode: AttachmentDraftMode.remoteGateway,
              maxTotalBytes: maxNextGenAttachmentDraftBytes,
            )
          : owner.attachmentService.prepareGenericFile(
              sourcePath: path,
              displayName: name,
              mediaType:
                  attachmentMimeType(
                    name.contains('.')
                        ? name.split('.').last.toLowerCase()
                        : '',
                  ) ??
                  'application/octet-stream',
              existingDrafts: List.of(_drafts),
              maxFileBytes: maxNextGenAttachmentBytes,
              maxTotalBytes: maxNextGenAttachmentDraftBytes,
            ),
      onStaged: onStaged,
      unreadable: ngL.ng_couldn_t_read(path),
    );
    if (error == null) return true;
    if (mounted) ngToast(context, error);
    return false;
  }

  /// This composer's intake, one draft at a time (see
  /// [ComposerIntakeQueue]): drops, pastes, keyboard images, the Attach
  /// picker and files-panel drags all stage through it.
  final _intake = ComposerIntakeQueue();

  /// Prepares one draft in the intake queue: the free-slot check and the
  /// prepare see every draft staged before this one, so overlapping intake
  /// never passes [maxRemoteAttachmentDrafts] together. Returns null once
  /// the draft is staged ([onStaged] runs in the same frame), else why not.
  ///
  /// [owner] is the chat the intake started in. If this composer belongs to
  /// another chat by the time the job runs or its prepare finishes (a host
  /// that swaps the chat without remounting the view), the draft is dropped,
  /// never staged in the other chat.
  Future<String?> _queueDraft(
    Future<AttachmentDraft> Function() prepare, {
    required NgChatController owner,
    VoidCallback? onStaged,
    String? unreadable,
  }) => _intake.run(() async {
    if (!mounted || !identical(owner, chat)) return '';
    if (_slotsLeft <= 0) {
      return ngL.ng_you_can_attach_up_to_files(maxRemoteAttachmentDrafts);
    }
    final AttachmentDraft draft;
    try {
      draft = await prepare();
    } on AttachmentDraftException catch (error) {
      return error.message;
    } catch (error) {
      return unreadable ?? ngL.ng_couldn_t_prepare_that_file(error);
    }
    if (!mounted || !identical(owner, chat) || _slotsLeft <= 0) {
      await owner.attachmentService.removeAll([draft]);
      return mounted && identical(owner, chat)
          ? ngL.ng_you_can_attach_up_to_files(maxRemoteAttachmentDrafts)
          : '';
    }
    setState(() => _drafts.add(draft));
    onStaged?.call();
    return null;
  });

  /// Files dropped from the OS: each file becomes a draft; a folder cannot.
  Future<void> _acceptOsFiles(
    List<OsIntakeFile> files, {
    NgChatController? owner,
  }) async {
    final intakeOwner = owner ?? chat;
    for (final file in files) {
      if (!mounted || !identical(intakeOwner, chat)) return;
      if (file.directory) {
        ngToast(context, context.sharedL10n.composer_drop_folder_unsupported);
        continue;
      }
      final kind = looksLikeImagePath(file.path)
          ? LocalIntake.imageFile
          : LocalIntake.genericFile;
      final staged = await withDroppedFileAccess(
        file,
        () => _stageLocal(kind, file.path, owner: intakeOwner),
      );
      if (!staged && _slotsLeft <= 0) return;
    }
  }

  /// Cmd/Ctrl+V with files or an image on the clipboard.
  Future<void> _acceptClipboard(ClipboardAttachment found) async {
    final owner = chat;
    final image = found.image;
    if (image != null) {
      await _acceptImageBytes(image, 'image/png', owner: owner);
      return;
    }
    await _acceptOsFiles(await osIntakeFilesFor(found.files), owner: owner);
  }

  /// A pasted or keyboard-inserted image.
  Future<void> _acceptImageBytes(
    Uint8List bytes,
    String mimeType, {
    NgChatController? owner,
  }) async {
    final intakeOwner = owner ?? chat;
    final String path;
    try {
      path = await stageComposerImageBytes(bytes, mimeType: mimeType);
    } catch (_) {
      if (mounted) {
        ngToast(
          context,
          ngL.ng_couldn_t_prepare_that_file(ngL.ng_release_chat_image),
        );
      }
      return;
    }
    try {
      if (mounted) {
        await _stageLocal(LocalIntake.imageFile, path, owner: intakeOwner);
      }
    } finally {
      // The draft holds its own sanitised copy (or there is no draft).
      await discardStagedComposerImage(path);
    }
  }

  /// Runs a typed `/command`, the way Kyllene does: NextGen's own `/new`,
  /// `/reset`, `/stop` and bare `/model` here, anything the gateway would
  /// run there (see [NgSlashCatalog.runsOnGateway]). Returns false when
  /// [text] is ordinary text to send as a prompt.
  Future<bool> _runCommand(NgSlashLine command, String text) async {
    if (await _runDedicated(command, text)) return true;
    if (!mounted || _input.text.trim() != text) return true;
    switch (command.name) {
      case 'new' || 'reset' || 'clear':
        if (widget.onNewChat == null) {
          ngToast(context, ngL.ng_release_chat_start_new_main_screen);
          return true;
        }
        _input.clear();
        widget.onNewChat!();
        return true;
      case 'stop':
        _input.clear();
        if (chat.running) {
          await chat.stop();
        } else {
          ngToast(context, ngL.ng_slash_command_nothing_running);
        }
        return true;
      case 'steer':
        final arg = command.arg.trim();
        if (!chat.running) {
          ngToast(context, ngL.ng_slash_command_nothing_running);
          return true;
        }
        if (chat.runtimeId == null) {
          ngToast(context, ngL.ng_turn_not_known_yet);
          return true;
        }
        if (arg.isEmpty) {
          ngToast(context, ngL.ng_slash_command_failed('/steer <message>'));
          return true;
        }
        _input.clear();
        _follow.startReply(_scroll);
        await chat.steer(arg);
        return true;
      case 'retry':
        _input.clear();
        await _retry();
        return true;
      case 'queue' || 'q':
        return _runQueueCommand(command);
      case 'compress' || 'compact' when command.arg.isEmpty:
        _input.clear();
        await _compressChat();
        return true;
      case 'history' when command.arg.isEmpty:
      case 'save' when command.arg.isEmpty:
      case 'branch' || 'fork' when command.arg.isEmpty:
      case 'rollback' when command.arg.isEmpty:
      case 'rewind' when command.arg.isEmpty:
        _input.clear();
        _openHistory(chat.storedId);
        return true;
      case 'undo' when chat.gateway.sessionAuthority:
        final arg = command.arg.trim();
        final turnsBack = arg.isEmpty ? 1 : int.tryParse(arg);
        _input.clear();
        if (turnsBack == null || turnsBack < 1) {
          ngToast(context, ngL.ng_h1se_undo_usage);
          return true;
        }
        await _undoLastTurn(turnsBack: turnsBack);
        return true;
      case 'model' when command.arg.isEmpty:
        _input.clear();
        await showNgModelSheet(context, chat);
        return true;
      case 'kanban' when command.arg.isEmpty:
        _input.clear();
        final gateway = chat.gateway;
        final conn = gateway.connection;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => KanbanBoardScreen(
              owner: gateway.workspace,
              route: gateway.workspace.route(),
              connection: conn,
            ),
          ),
        );
        return true;
      case 'bots' when command.arg.isEmpty:
        _input.clear();
        final gateway = chat.gateway;
        final conn = gateway.connection;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BotsScreen(
              owner: gateway.workspace,
              route: gateway.workspace.route(),
              connection: conn,
            ),
          ),
        );
        return true;
      case 'wake':
        final arg = command.arg.trim().toLowerCase();
        _input.clear();
        final sid = chat.storedId ?? chat.runtimeId;
        switch (arg) {
          case '' || 'toggle':
            final ok = await _wake.toggle(sessionId: sid);
            if (!ok && mounted && _wake.state.notice.isNotEmpty) {
              ngToast(context, _wake.state.notice);
            }
          case 'on' || 'start':
            final ok = await _wake.startExplicit(sessionId: sid);
            if (!ok && mounted && _wake.state.notice.isNotEmpty) {
              ngToast(context, _wake.state.notice);
            }
          case 'off' || 'stop':
            await _wake.stopExplicit();
          case 'status':
            final st = await _wake.refreshStatus();
            if (mounted) {
              final status = st.listening
                  ? ngL.ng_wake_status_listening(st.phrase)
                  : ngL.ng_wake_status_off(st.phrase);
              ngToast(
                context,
                st.notice.isNotEmpty
                    ? ngL.ng_rel_chat_wake_status_notice(status, st.notice)
                    : status,
              );
            }
          default:
            await showGatewayWakeSheet(
              context,
              controller: _wake,
              sessionId: sid,
            );
        }
        return true;
    }
    final owner = chat;
    _decidingCommand = true;
    final bool runs;
    try {
      _slashCatalog.scopeTo(owner.gateway, sessionId: owner.runtimeId);
      runs = await _slashCatalog.runsOnGateway(command.name);
    } finally {
      _decidingCommand = false;
    }
    if (!runs) return false;
    // Edited or switched while deciding: run nothing; the new draft stays.
    if (!mounted ||
        !identical(owner, widget.chat) ||
        _input.text.trim() != text) {
      return true;
    }
    _input.clear();
    final outcome = await owner.runCommand(command);
    if (!mounted || !identical(owner, widget.chat)) return true;
    final composerFree = _input.text.trim().isEmpty;
    switch (outcome.result) {
      case NgCommandResult.unsupported:
        // An older gateway without `slash.exec`: nothing ran, so the line is
        // sent as the prompt it always was.
        if (composerFree) {
          _setComposer(text);
          return false;
        }
        if (owner.running) {
          owner.enqueue(text);
        } else {
          await owner.send(text);
        }
      case NgCommandResult.prefill:
        final card = outcome.item;
        if (composerFree) {
          _setComposer(outcome.text);
          if (card != null) owner.settleCommand(card);
        } else if (card != null) {
          // Never write over newer typing: the text stays on the card.
          owner.settleCommand(card, text: outcome.text);
        }
      case _ when outcome.keepsDraft:
        // Nothing ran, or it may not have: never resend, keep the line.
        if (composerFree) _setComposer(text);
      case _:
        break;
    }
    return true;
  }

  /// Queues through the canonical owner, not the device-only follow-up list:
  /// every attached Hermes surface sees the same FIFO and its exact receipt.
  /// Management forms open the existing queue editor; `add` (or an ordinary
  /// argument) admits a prompt with a fresh idempotency identity.
  Future<bool> _runQueueCommand(NgSlashLine command) async {
    final owner = chat;
    final arg = command.arg.trim();
    final management =
        arg.isEmpty ||
        RegExp(
          r'^(?:list|edit|rm|move|clear)(?:\s|$)',
          caseSensitive: false,
        ).hasMatch(arg);
    String? scope;
    String? prompt;
    try {
      await owner.liveSessionId(create: true);
      final stored = owner.storedId;
      if (!mounted || !identical(owner, widget.chat)) return true;
      if (stored == null) {
        throw NgQueueCommandError(ngL.composer_command_needs_session);
      }
      if (management) {
        _input.clear();
        _openGatewayQueue(owner, stored);
        return true;
      }
      final text = arg.replaceFirst(
        RegExp(r'^add\s+', caseSensitive: false),
        '',
      );
      if (text.trim().isEmpty) {
        throw NgQueueCommandError(ngL.ng_slash_queue_usage);
      }
      if (!owner.gateway.sessionAuthority) {
        owner.enqueue(text);
        _input.clear();
        ngToast(context, ngL.ng_sends_it_when_the_turn_finishes);
        return true;
      }
      scope = stored;
      prompt = text;
      // One id per unchanged draft: a retry after a lost reply must reuse the
      // id of the attempt the gateway may already have admitted.
      final submissionId = _queueSubmissionIds.idFor(stored, text);
      final workspace = owner.gateway.workspace;
      final pane = workspace.pane();
      try {
        final target = await pane.bind(
          workspace.route(storedSessionId: stored),
        );
        final queue = await target.busyQueue();
        await queue.enqueue(text, submissionId);
      } finally {
        pane.close();
      }
      _queueSubmissionIds.settle(stored, text);
      if (!mounted || !identical(owner, widget.chat)) return true;
      _input.clear();
      ngToast(context, ngL.ng_sends_it_when_the_turn_finishes);
    } catch (error) {
      final unknown = isQueueDeliveryUnknown(error);
      if (!unknown && scope != null && prompt != null) {
        _queueSubmissionIds.settle(scope, prompt);
      }
      if (!mounted || !identical(owner, widget.chat)) return true;
      ngToast(
        context,
        unknown
            ? ngL.ng_slash_command_delivery_unknown
            : error is NgQueueCommandError
            ? error.message
            : ngL.ng_slash_command_failed(
                error is JsonRpcError ? error.message : error.toString(),
              ),
      );
    }
    return true;
  }

  void _setComposer(String text) {
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _openGatewayQueue(NgChatController source, String stored) {
    final writer = _draftWriter, revision = writer.revision;
    final text = _drafts.isEmpty ? _input.text : '';
    final owner = source.gateway.workspace;
    GatewayQueueScreen.open(
      context,
      owner,
      owner.route(storedSessionId: stored),
      draft: text,
      onAdmitted: (sent) {
        if (mounted &&
            chat == source &&
            writer == _draftWriter &&
            source.draftOwnerCurrent &&
            source.storedId == stored &&
            writer.revision == revision &&
            sent == text &&
            text.isNotEmpty &&
            _drafts.isEmpty) {
          _input.clear();
        }
      },
    );
  }

  Future<String?> _busyChoice({bool allowSteer = true}) {
    final c = NgColors.of(context);
    return showNgSheet<String>(
      context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                ngL.ng_hermes_is_still_working,
                style: NgType.title.copyWith(color: c.text),
              ),
            ),
            if (allowSteer)
              ListTile(
                leading: const Icon(Icons.alt_route),
                title: Text(ngL.ng_steer),
                subtitle: Text(ngL.ng_adds_this_to_the_running_turn),
                onTap: () => Navigator.pop(context, 'steer'),
              ),
            ListTile(
              leading: const Icon(Icons.queue),
              title: Text(ngL.ng_queue),
              subtitle: Text(ngL.ng_sends_it_when_the_turn_finishes),
              onTap: () => Navigator.pop(context, 'queue'),
            ),
            ListTile(
              leading: Icon(Icons.stop_circle_outlined, color: c.danger),
              title: Text(ngL.ng_stop_and_send),
              subtitle: Text(ngL.ng_stops_the_turn_then_sends_this),
              onTap: () => Navigator.pop(context, 'stop'),
            ),
          ],
        ),
      ),
    );
  }

  void _onVoiceComposerChanged() {
    if (!mounted) return;
    final listening = _voiceComposer.listening;
    final status = _voiceComposer.status;
    if (_wasDictating &&
        !listening &&
        !_voiceComposer.paused &&
        status != null &&
        status != 'Dictation ready to edit') {
      ngToast(context, ngL.ng_dictation_stopped(status));
    }
    _wasDictating = listening;
    _syncWakeVoicePause();
    setState(() {});
  }

  void _cancelDictation() {
    _dictationIntent++;
    if (!_voiceComposerBound) return;
    if (_voiceComposer.listening || _voiceComposer.starting) {
      unawaited(_voiceComposer.cancel());
    } else if (_voiceComposer.paused) {
      _voiceComposer.clearPaused();
    }
  }

  Future<void> _toggleDictation() async {
    if (isParkedAutomotive) return;
    if (_voiceComposer.listening) {
      await _voiceComposer.stop();
      return;
    }
    await _startDictation();
  }

  Future<void> _startDictation() async {
    if (isParkedAutomotive ||
        _startingDictation ||
        _voiceComposer.listening ||
        _voiceComposer.starting ||
        _voiceComposer.releasing ||
        _liveEngine?.active == true) {
      return;
    }
    final intent = ++_dictationIntent;
    final owner = chat;
    // Barge-in: starting dictation immediately cuts any spoken reply and
    // cancels server-side TTS streaming.
    if (_readAloud.readingKey != null) {
      unawaited(_readAloud.stop());
    }
    setState(() => _startingDictation = true);
    _syncWakeVoicePause();
    try {
      await _wake.pauseForVoice();
      final prefs = await SharedPreferences.getInstance();
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      final backgrounded =
          lifecycle == AppLifecycleState.paused ||
          lifecycle == AppLifecycleState.hidden ||
          lifecycle == AppLifecycleState.detached;
      if (!mounted ||
          intent != _dictationIntent ||
          !identical(owner, chat) ||
          ModalRoute.isCurrentOf(context) == false ||
          backgrounded) {
        return;
      }
      final started = await _voiceComposer.start(
        localeId: sttLocaleIdFromPreferences(prefs),
      );
      if (!started && mounted && intent == _dictationIntent) {
        final status = _voiceComposer.status;
        ngToast(
          context,
          status == null || status == 'Speech recognition is unavailable'
              ? ngL.ng_speech_recognition_isn_t_available
              : ngL.ng_dictation_stopped(status),
        );
      }
    } finally {
      if (mounted) setState(() => _startingDictation = false);
      _syncWakeVoicePause();
    }
  }

  String _subtitle(NgConnectionState state, DateTime now) {
    if (!state.isConnected) return state.label;
    if (chat.running) {
      final started = chat.turnStartedAt;
      final secs = started == null ? 0 : now.difference(started).inSeconds;
      final step = chat.status?.trim();
      return [
        ngL.ng_working,
        if (step != null && step.isNotEmpty) step,
        if (secs > 0) ngL.ng_release_elapsed_seconds(secs),
      ].join(' · ');
    }
    return chat.model ?? ngL.ng_ready;
  }

  Widget _subtitleLabel(NgConnectionState state, NgColors c) =>
      VisibleStatusClock(
        running:
            state.isConnected && chat.running && chat.turnStartedAt != null,
        builder: (now) => Text(
          _subtitle(state, now),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: NgType.caption.copyWith(
            color: state.isConnected ? c.text3 : c.warning,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final gateway = NgScope.of(context).gateway;
    // Load the roster as soon as the chat is on screen, so tags in messages
    // highlight before anyone types `@` in the composer.
    _mentionDirectory(chat);
    // Render state (embed consent, revisions, video memory) is scoped per
    // connection and chat; presence reports only this chat's own socket.
    return NgGenerationSpeedBoundary(
      chat: chat,
      child: RenderScope(
        connection: renderConnectionKey(chat.gateway.connection),
        chat: chat.storedId ?? 'draft:${identityHashCode(chat)}',
        child: ChatPresence(
          target: () {
            final socket = chat.gateway.socket;
            final runtime = chat.runtimeId;
            return socket != null &&
                    runtime != null &&
                    chat.gateway.storedIdFor(runtime) == chat.storedId
                ? (socket, runtime)
                : null;
          },
          // As the controller names it for the completion cue.
          cueKey: () {
            final id = chat.storedId ?? chat.runtimeId;
            return id == null ? null : '${chat.gateway.connection.id}|$id';
          },
          // A wide chat opens the Kanban board beside itself (the dock's rows).
          child: KanbanPaneHost(child: _buildScoped(c, gateway)),
        ),
      ),
    );
  }

  Future<void> _addAgentBrowserAnnotations(
    List<AnnotatePin> pins,
    String pageUrl,
  ) async {
    final owner = chat;
    if (_preparing || owner.running) {
      throw AttachmentDraftException(
        context.sharedL10n.release_chat_wait_for_composer,
      );
    }
    await stageAgentBrowserAnnotations(
      pins: pins,
      pageUrl: pageUrl,
      service: owner.attachmentService,
      existing: List<AttachmentDraft>.of(_drafts),
      liveExisting: () => _drafts,
      check: () {
        if (!mounted ||
            !identical(owner, chat) ||
            _preparing ||
            owner.running) {
          throw AttachmentDraftException(
            context.sharedL10n.release_chat_wait_for_composer,
          );
        }
      },
      commit: (prompt, crops) {
        if (!mounted ||
            !identical(owner, chat) ||
            _preparing ||
            owner.running) {
          throw AttachmentDraftException(
            context.sharedL10n.release_chat_wait_for_composer,
          );
        }
        // A drop or paste may have staged drafts while the crops prepared.
        if (crops.isNotEmpty) {
          owner.attachmentService.validateRemoteDrafts(
            <AttachmentDraft>[..._drafts, ...crops],
            maxFileBytes: maxNextGenAttachmentBytes,
            maxTotalBytes: maxNextGenAttachmentDraftBytes,
          );
        }
        setState(() {
          _drafts.addAll(crops);
          appendPreviewText(_input, prompt);
        });
        ngToast(context, ngL.ng_h1ba_annotate_added_to_chat);
      },
    );
  }

  Widget _buildScoped(NgColors c, NextGenGateway gateway) {
    return AgentBrowserLayout(
      controller: chat.agentBrowser,
      onAddAnnotationsToChat: _addAgentBrowserAnnotations,
      chat: GatewayHtmlPreviewLayout(
        controller: chat.gatewayHtmlPreview,
        chat: _preview.layout(
          chat: _buildChat(c, gateway),
          storedId: chat.storedId,
          service: chat.attachmentService,
          existing: _drafts,
          update: setState,
          commit: (text, crops) {
            if (_preparing || chat.running) {
              throw AttachmentDraftException(
                context.sharedL10n.release_chat_wait_for_composer,
              );
            }
            // A drop or paste may have staged drafts while the crops prepared.
            chat.attachmentService.validateRemoteDrafts(
              [..._drafts, ...crops],
              maxFileBytes: maxNextGenAttachmentBytes,
              maxTotalBytes: maxNextGenAttachmentDraftBytes,
            );
            setState(() {
              _drafts.addAll(crops);
              appendPreviewText(_input, text);
            });
          },
        ),
      ),
    );
  }

  Widget _buildChat(NgColors c, NextGenGateway gateway) {
    final presentation = PresentationScope.maybeOf(context);
    final selection = NgChatToolbarSelection.forPrefs(
      NgScope.of(context).prefs,
    );
    final view = ListenableBuilder(
      listenable: Listenable.merge([
        gateway,
        selection,
        _wake,
        _voiceMode,
        if (presentation != null) ...[
          presentation.pet,
          presentation.radio,
          presentation.reading,
        ],
      ]),
      builder: (context, _) {
        final state = gateway.state;
        final fileChat = chat;
        final fileId = chat.storedId;
        final fileOwner = identical(fileChat.gateway, gateway)
            ? gateway.workspace
            : null;

        // Measure the pane, not the window: phones and narrow parallel panes
        // get one tools menu so the app bar never overflows.
        return LayoutBuilder(
          builder: (context, box) {
            // LayoutBuilder surrounds Scaffold; AppBar applies SafeArea inside.
            final slot =
                (Theme.of(context).iconButtonTheme.style?.minimumSize
                            ?.resolve({})
                            ?.width ??
                        48)
                    .clamp(48.0, double.infinity);
            final leading =
                widget.onClose != null ||
                widget.agent?.showBack == true ||
                widget.onOpenSidebar != null;
            final base =
                box.maxWidth -
                MediaQuery.paddingOf(context).horizontal -
                (leading ? 56 : 0) -
                (widget.onNewChat != null ? slot : 0) -
                slot -
                8;
            final pet = presentation?.pet.enabled ?? false;
            final radioEnabled = presentation?.radio.enabled ?? false;
            final hearts =
                pet &&
                _companionUnread &&
                (presentation?.reading.celebrationHearts ?? false);
            final chromePet = pet ? 48.0 + (hearts ? 28 : 0) : 0.0;
            final titleRoom = selection.reservedTitleWidth;
            final collapsePet = base < titleRoom + chromePet;
            final foldRadio =
                radioEnabled &&
                (collapsePet ||
                    box.maxWidth < 480 ||
                    base - chromePet - 148 - 2 * slot < titleRoom);
            _toolbarPetFolded = collapsePet;
            _toolbarRadioFolded = foldRadio;
            final chromeWidth = collapsePet
                ? 0.0
                : chromePet + (radioEnabled && !foldRadio ? 148 + 2 * slot : 0);
            final iconBudget = ((base - chromeWidth - titleRoom) / slot)
                .floor()
                .clamp(0, NgChatToolbarAction.ordered.length + 2);
            const agentBrowserToolValue = 'agent-browser';
            const undoToolValue = 'undo';
            bool eligible(String id) => switch (id) {
              NgChatToolbarAction.find => chat.items.isNotEmpty,
              NgChatToolbarAction.files =>
                chat.storedId != null &&
                    identical(chat.gateway, gateway) &&
                    !_showSessionFiles,
              NgChatToolbarAction.wake => _wake.state.offered,
              NgChatToolbarAction.voice => _voiceMode.hasStatus,
              NgChatToolbarAction.palette =>
                widget.onOpenCommandPalette != null,
              NgChatToolbarAction.browser => chat.storedId != null,
              NgChatToolbarAction.queue =>
                chat.storedId != null &&
                    chat.runtimeId != null &&
                    identical(chat.gateway, gateway) &&
                    gateway.sessionAuthority,
              NgChatToolbarAction.workers =>
                chat.storedId != null &&
                    chat.runtimeId != null &&
                    identical(chat.gateway, gateway),
              NgChatToolbarAction.history => true,
              NgChatToolbarAction.usage => chat.usage != null,
              agentBrowserToolValue =>
                !AgentBrowserPlatform.instance.isParkedBuild &&
                    AgentBrowserPlatform.instance.isSupportedPlatform,
              undoToolValue => chat.canUndo,
              _ => false,
            };
            final icons = [
              if (eligible(agentBrowserToolValue)) agentBrowserToolValue,
              if (eligible(undoToolValue)) undoToolValue,
              for (final id in NgChatToolbarAction.ordered)
                if (selection.effective.contains(id) && eligible(id)) id,
            ].take(iconBudget).toSet();
            final menu = [
              if (eligible(agentBrowserToolValue) &&
                  !icons.contains(agentBrowserToolValue))
                agentBrowserToolValue,
              if (eligible(undoToolValue) && !icons.contains(undoToolValue))
                undoToolValue,
              for (final id in NgChatToolbarAction.ordered)
                if (eligible(id) && !icons.contains(id)) id,
            ];
            String label(String id) => switch (id) {
              NgChatToolbarAction.find =>
                context.sharedL10n.release_chat_find_in_transcript,
              NgChatToolbarAction.files =>
                context
                    .sharedL10n
                    .release_core_session_files_view_session_files,
              NgChatToolbarAction.wake => ngL.wake_word_title,
              NgChatToolbarAction.voice => ngL.voice_engine_title,
              NgChatToolbarAction.palette => ngL.palette_open,
              NgChatToolbarAction.browser =>
                context.sharedL10n.release_chat_open_browser_preview,
              NgChatToolbarAction.queue =>
                context
                    .sharedL10n
                    .release_core_gateway_queue_screen_gateway_queue,
              NgChatToolbarAction.workers => ngL.workspace_workers,
              NgChatToolbarAction.history =>
                chat.storedId == null
                    ? ngL.ng_import_claude_or_codex
                    : ngL.ng_session_history,
              agentBrowserToolValue => ngL.ng_agent_browser_open_menu,
              undoToolValue => ngL.ng_h1se_undo_last_turn,
              _ => ngL.ng_usage,
            };
            IconData icon(String id) => switch (id) {
              NgChatToolbarAction.find => Icons.find_in_page_outlined,
              NgChatToolbarAction.files => Icons.account_tree_outlined,
              NgChatToolbarAction.palette => Icons.keyboard_command_key,
              NgChatToolbarAction.browser => Icons.web_asset,
              NgChatToolbarAction.queue => Icons.queue,
              NgChatToolbarAction.workers => Icons.hub_outlined,
              NgChatToolbarAction.history => Icons.manage_history,
              agentBrowserToolValue => Icons.public_rounded,
              undoToolValue => Icons.undo,
              _ => Icons.data_usage,
            };
            Future<void> dispatch(String id) async {
              if (!mounted || !identical(chat, fileChat) || !eligible(id)) {
                return;
              }
              switch (id) {
                case NgChatToolbarAction.find:
                  _reader.currentState?.open();
                case NgChatToolbarAction.files:
                  setState(() => _showSessionFiles = true);
                case NgChatToolbarAction.palette:
                  widget.onOpenCommandPalette?.call();
                case NgChatToolbarAction.browser:
                  final session = chat.storedId;
                  if (session != null) {
                    setState(() {
                      chat.agentBrowser.close();
                      chat.gatewayHtmlPreview.close();
                      _preview.open(chat.gateway.workspace, session);
                    });
                  }
                case agentBrowserToolValue:
                  unawaited(_openAgentBrowserManually());
                case undoToolValue:
                  unawaited(_undoLastTurn());
                case NgChatToolbarAction.queue:
                  final session = chat.storedId;
                  if (session != null) _openGatewayQueue(chat, session);
                case NgChatToolbarAction.workers:
                  final session = chat.storedId;
                  if (session != null) {
                    WorkspaceWorkersScreen.capture(
                      chat.gateway.workspace,
                      ngSavedGatewayLabel(context, chat.gateway.connection),
                      storedSessionId: session,
                    ).open(context);
                  }
                case NgChatToolbarAction.history:
                  _openHistory(chat.storedId);
                case NgChatToolbarAction.usage:
                  _showUsage();
                case NgChatToolbarAction.voice:
                  await showVoiceEngineSheet(
                    context,
                    controller: _voiceMode,
                    disabled: _liveEngine?.active == true,
                  );
                case NgChatToolbarAction.wake:
                  final wasOn =
                      _wake.state.listening ||
                      (_wake.state.enabled && _wake.state.paused);
                  final ok = await _wake.toggle(
                    sessionId: chat.storedId ?? chat.runtimeId,
                  );
                  if (!ok &&
                      !wasOn &&
                      context.mounted &&
                      _wake.state.notice.isNotEmpty) {
                    ngToast(context, _wake.state.notice);
                  }
              }
            }

            return KeyboardInsetGuard(
              child: Scaffold(
                backgroundColor: c.background,
                appBar: AppBar(
                  backgroundColor: c.background,
                  surfaceTintColor: Colors.transparent,
                  automaticallyImplyLeading: false,
                  leading: widget.onClose != null
                      ? CloseButton(onPressed: widget.onClose)
                      : widget.agent?.showBack == true
                      ? const BackButton(key: ValueKey('ng-agent-chat-back'))
                      : widget.onOpenSidebar == null
                      ? null
                      : ListenableBuilder(
                          listenable: widget.sessions == null
                              ? const _NoListenable()
                              : Listenable.merge([widget.sessions, gateway]),
                          builder: (context, _) {
                            final unread = widget.sessions?.unreadCount ?? 0;
                            final dot = switch (widget.sessions?.topAttention) {
                              NgChatAttention.waiting => c.warning,
                              NgChatAttention.finished => c.success,
                              _ => c.accent,
                            };
                            return IconButton(
                              key: const ValueKey('ng-sidebar-button'),
                              tooltip: unread > 0
                                  ? ngL.ng_chats_unread(unread)
                                  : ngL.ng_chats,
                              icon: Badge(
                                isLabelVisible: unread > 0,
                                smallSize: 8,
                                backgroundColor: dot,
                                child: const Icon(Icons.view_sidebar_outlined),
                              ),
                              onPressed: widget.onOpenSidebar,
                            );
                          },
                        ),
                  titleSpacing: 0,
                  title: widget.agent != null
                      ? Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: widget.agent!.showBack ? 0 : 16,
                          ),
                          child: Row(
                            key: const ValueKey('ng-agent-chat-title'),
                            children: [
                              widget.agent!.face(32),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.agent!.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: NgType.heading.copyWith(
                                              color: c.text,
                                            ),
                                          ),
                                        ),
                                        if (widget.agent!.status
                                            case final status?)
                                          status(context),
                                      ],
                                    ),
                                    _subtitleLabel(state, c),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      : GestureDetector(
                          onTap: chat.isNew ? null : _rename,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat.title.isEmpty
                                    ? ngL.ng_new_chat
                                    : chat.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.heading.copyWith(color: c.text),
                              ),
                              _subtitleLabel(state, c),
                            ],
                          ),
                        ),
                  actions: [
                    if (!collapsePet)
                      PresentationChrome(
                        compact: foldRadio,
                        activity: chat.running
                            ? PetActivity.working
                            : _companionUnread
                            ? PetActivity.completed
                            : PetActivity.idle,
                        unread: _companionUnread,
                        onCompose: () {
                          setState(() => _companionUnread = false);
                          _focus.requestFocus();
                        },
                      ),
                    if (icons.contains(agentBrowserToolValue))
                      IconButton(
                        key: const ValueKey('open-agent-browser'),
                        tooltip: label(agentBrowserToolValue),
                        icon: Icon(icon(agentBrowserToolValue)),
                        onPressed: () =>
                            unawaited(dispatch(agentBrowserToolValue)),
                      ),
                    if (icons.contains(undoToolValue))
                      IconButton(
                        key: const ValueKey('ng-chat-undo-btn'),
                        tooltip: label(undoToolValue),
                        icon: Icon(icon(undoToolValue)),
                        onPressed: () => unawaited(dispatch(undoToolValue)),
                      ),
                    for (final id in NgChatToolbarAction.ordered)
                      if (icons.contains(id))
                        switch (id) {
                          NgChatToolbarAction.wake => GatewayWakeToolbarButton(
                            controller: _wake,
                            sessionId: chat.storedId ?? chat.runtimeId,
                            onNotice: (msg) => ngToast(context, msg),
                          ),
                          NgChatToolbarAction.voice => IconButton(
                            key: const ValueKey('voice-engine-toolbar'),
                            tooltip: label(id),
                            icon: const Icon(Icons.graphic_eq),
                            onPressed: () => unawaited(dispatch(id)),
                          ),
                          _ => IconButton(
                            key: id == NgChatToolbarAction.history
                                ? const ValueKey('session-history')
                                : id == NgChatToolbarAction.palette
                                ? const ValueKey('app-command-palette-button')
                                : null,
                            tooltip: label(id),
                            icon: Icon(icon(id)),
                            onPressed: () => unawaited(dispatch(id)),
                          ),
                        },
                    PopupMenuButton<String>(
                      key: const ValueKey('chat-tools-menu'),
                      tooltip: context.sharedL10n.release_chat_more_tools,
                      icon: const Icon(Icons.widgets_outlined),
                      enabled:
                          menu.isNotEmpty ||
                          (pet && collapsePet) ||
                          (radioEnabled && foldRadio),
                      onSelected: (tool) {
                        if (!mounted || !identical(chat, fileChat)) return;
                        if (tool == 'presentation-compose') {
                          if (_toolbarPetFolded &&
                              identical(
                                presentation,
                                PresentationScope.maybeOf(context),
                              ) &&
                              presentation?.pet.enabled == true) {
                            setState(() => _companionUnread = false);
                            _focus.requestFocus();
                          }
                        } else if (tool == radioToolValue) {
                          if (_toolbarRadioFolded &&
                              identical(
                                presentation,
                                PresentationScope.maybeOf(context),
                              ) &&
                              presentation?.radio.enabled == true) {
                            unawaited(
                              showAresRadioSheet(context, presentation!.radio),
                            );
                          }
                        } else {
                          unawaited(
                            dispatch(switch (tool) {
                              wakeWordToolValue => NgChatToolbarAction.wake,
                              voiceEngineToolValue => NgChatToolbarAction.voice,
                              _ => tool,
                            }),
                          );
                        }
                      },
                      itemBuilder: (context) => [
                        for (final id in menu)
                          if (id == NgChatToolbarAction.wake)
                            wakeWordToolItem(context, _wake.state)
                          else if (id == NgChatToolbarAction.voice)
                            voiceEngineToolItem(context, _voiceMode)
                          else
                            PopupMenuItem<String>(
                              key: id == undoToolValue
                                  ? const ValueKey('ng-chat-undo-menu-item')
                                  : null,
                              value: id,
                              child: ListTile(
                                leading: Icon(icon(id)),
                                title: Text(label(id)),
                              ),
                            ),
                        if (pet && collapsePet)
                          PopupMenuItem<String>(
                            value: 'presentation-compose',
                            child: ListTile(
                              leading: const Icon(Icons.edit_outlined),
                              title: Text(
                                context.sharedL10n.appearance_compose,
                              ),
                            ),
                          ),
                        if (radioEnabled && foldRadio) radioToolItem(context),
                      ],
                    ),
                    if (widget.onNewChat != null)
                      IconButton(
                        tooltip: ngL.ng_new_chat,
                        icon: const Icon(Icons.edit_square),
                        onPressed: widget.onNewChat,
                      ),
                  ],
                ),
                body: SessionFilesLayout(
                  files:
                      !_showSessionFiles || fileId == null || fileOwner == null
                      ? null
                      : SessionFilesView(
                          owner: fileOwner,
                          route: fileOwner.route(storedSessionId: fileId),
                          audioFilesClient: _filesClient,
                          startOnGit: _openGit,
                          focusGitFile: _gitFocus,
                          onGitClosed: () => setState(() => _openGit = false),
                          onHandOff: (text) {
                            final current = _input.text.trim();
                            _input.text = current.isEmpty
                                ? text
                                : '$current\n$text';
                            setState(() {
                              _openGit = false;
                              _showSessionFiles = false;
                            });
                          },
                          onClose: () =>
                              setState(() => _showSessionFiles = false),
                          onReference: (ref) {
                            if (chat != fileChat ||
                                chat.storedId != fileId ||
                                !identical(
                                  NgScope.of(context).gateway,
                                  gateway,
                                )) {
                              return;
                            }
                            appendWorkspaceReference(_input, ref);
                            setState(() => _showSessionFiles = false);
                          },
                        ),
                  child: Column(
                    children: [
                      if (!state.isConnected) _connectionBanner(c, gateway),
                      // The body's real height under the connection banner:
                      // Scaffold has already taken the keyboard off it, so
                      // cards above the composer size from it.
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, body) => Column(
                            children: [
                              Expanded(child: _transcript(c)),
                              // Everything under the transcript shares one
                              // strip bounded by the body (which the keyboard
                              // has already shrunk): the cards keep their own
                              // caps and the composer takes what is left, so
                              // it is never pushed under the keyboard.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: ngComposerStripMaxHeight(
                                    body.maxHeight,
                                  ),
                                ),
                                child: _bottomStrip(
                                  c,
                                  state,
                                  gateway,
                                  body.maxHeight,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    // Reactions are kept per stored chat on this connection and profile, on
    // this device; a chat that is not stored yet keeps them with this
    // visit's controller. Never in a map shared by all chats.
    final reactionScope = NgScope.of(context);
    return ReactionScope(
      chat: chat.storedId == null
          ? chat
          : 'nextgen|${reactionScope.connection.id}|'
                '${reactionScope.gateway.profile}|${chat.storedId}',
      preferences: reactionScope.prefs,
      child: TranscriptSelectionShortcutHost(
        controller: _transcriptSelection,
        shortcutsStore: ShortcutsStore(NgScope.of(context).prefs),
        onAddToChat: _addSelectionToComposer,
        child: transcriptShortcuts(_reader, view),
      ),
    );
  }

  /// The dock, the cards and the composer below the transcript. The
  /// composer is flexible within the strip when the strip is bounded.
  Widget _bottomStrip(
    NgColors c,
    NgConnectionState state,
    NextGenGateway gateway,
    double available,
  ) {
    final bounded = available.isFinite;
    final composer = NgSlashCommandInfo(
      chat: chat,
      controller: _input,
      focusNode: _focus,
      catalog: _slashCatalog,
      // Commands run here now, so the card no longer says they are sent as
      // a message.
      showsSentAsMessageNote: false,
      suppressed: _suggestionsOpen,
      child: NgSlashSuggestions(
        // Keep 5.0 argument insertion semantics, with one completion owner.
        appendArgumentSpace: false,
        argumentDebounce: const Duration(milliseconds: 60),
        chat: chat,
        controller: _input,
        focusNode: _focus,
        catalog: _slashCatalog,
        onOpenChanged: (open) {
          if (mounted) setState(() => _suggestionsOpen = open);
        },
        child: _composer(c, state),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NgSessionDock(chat: chat, available: available),
        if (chat.canPickProject && _drafts.isEmpty && !_preparing)
          OrphanDraftRecovery(
            key: ObjectKey(_draftWriter),
            writer: _draftWriter,
            editor: _input,
            lookup: chat.gateway.api.getSession,
            isCurrent: () =>
                chat.draftOwnerCurrent &&
                identical(chat.gateway, gateway) &&
                chat.canPickProject &&
                _drafts.isEmpty &&
                !_preparing &&
                !_listening,
          ),
        if (chat.resumeHydrating) _resumeHydratingBar(c),
        if (chat.error != null) _errorBar(c),
        if (chat.serverQueueHeld) _serverHeldQueueBar(c),
        if (chat.queued.isNotEmpty) _queue(c),
        GatewayWakeListeningBanner(
          controller: _wake,
          available: available,
          sessionId: chat.storedId ?? chat.runtimeId,
        ),
        // Barge-in keeps the microphone on while a reply is read: say so.
        if (_readAloud.bargeInListening)
          BargeInMicLiveIndicator(
            label: ngL.ng_barge_in_mic_live,
            maxHeight: ngAboveComposerMaxHeight(
              context,
              available: available,
              fraction: 0.15,
              withKeyboard: 0.1,
            ),
          ),
        if (chat.catalog case final operation?)
          CatalogInstallCard(
            key: ValueKey(operation.opId),
            operation: operation,
            respond: (answer) => chat.respondCatalog(operation, answer),
            retry: _retryCatalogRow,
            onDismiss: () => chat.dismissCatalog(operation.opId),
          ),
        if (chat.agentBrowserConsentPrompt case final prompt?)
          AgentBrowserConsentCard(
            url: prompt.url,
            onTurnOn: () => unawaited(chat.acceptAgentBrowserConsent()),
            onNotNow: chat.declineAgentBrowserConsent,
          ),
        if (chat.agentBrowserUnsupportedNotice case final notice?)
          AgentBrowserLinuxNoticeCard(
            url: notice.url,
            onDismiss: chat.dismissAgentBrowserUnsupportedNotice,
          ),
        if (MediaQuery.sizeOf(context).width <
            AgentBrowserLayout.wideBreakpoint) ...[
          AgentBrowserChip(controller: chat.agentBrowser),
          GatewayHtmlPreviewChip(controller: chat.gatewayHtmlPreview),
        ],
        // The composer stays below a setup card: a message
        // sent instead of an answer closes the card.
        if (chat.request?.setupBeat case final card?)
          SetupBeatCard(
            key: ValueKey(card.requestId),
            request: card,
            onAnswer: (result) async =>
                chat.sendSetupBeat(card.requestId, result),
          ),
        if (chat.request != null &&
            chat.request!.kind != NgRequestKind.setupBeat)
          _InputPanel(
            chat: chat,
            request: chat.request!,
            available: available,
            clarifyImagePicker: widget.clarifyImagePicker,
          )
        else if (bounded)
          Flexible(child: composer)
        else
          composer,
      ],
    );
  }

  Future<void> _rename() async {
    final title = await ngPromptText(
      context,
      title: ngL.ng_rename_chat,
      initial: chat.title,
    );
    if (!mounted || title == null || title.trim().isEmpty) return;
    try {
      await chat.rename(title);
    } catch (e) {
      if (mounted) ngToast(context, ngL.ng_couldn_t_rename(e));
    }
  }

  void _openHistory(String? storedId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SessionHistoryPage(
          owner: chat.gateway.workspace,
          storedSessionId: storedId,
          onRewound: (text) {
            if (!mounted) return;
            chat.resync();
            // Never write over newer typing: like the session-files hand-off
            // beside it, append to a draft the user already typed instead of
            // silently discarding it.
            final current = _input.text.trim();
            _input.text = current.isEmpty ? text : '$current\n$text';
            _input.selection = TextSelection.collapsed(
              offset: _input.text.length,
            );
          },
          onRestored: () {
            if (mounted) chat.resync();
          },
          onOpenSession: widget.onOpenSessionId == null
              ? null
              : (sessionId, {title}) {
                  unawaited(widget.sessions?.refresh());
                  widget.onOpenSessionId!(sessionId, title: title);
                },
        ),
      ),
    );
  }

  void _showUsage() {
    final u = chat.usage!;
    final c = NgColors.of(context);
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: NgType.label.copyWith(color: c.text2)),
          ),
          Text(v, style: NgType.label.copyWith(color: c.text)),
        ],
      ),
    );
    showNgSheet<void>(
      context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ngL.ng_this_chat,
                style: NgType.title.copyWith(color: c.text),
              ),
              const SizedBox(height: 12),
              row(ngL.ng_input_tokens, ngCompactNumber(u.input)),
              row(ngL.ng_output_tokens, ngCompactNumber(u.output)),
              if (u.reasoning > 0)
                row(ngL.ng_reasoning_tokens, ngCompactNumber(u.reasoning)),
              if (u.cacheRead > 0)
                row(ngL.ng_cache_reads, ngCompactNumber(u.cacheRead)),
              if (u.calls > 0) row(ngL.ng_api_calls, '${u.calls}'),
              if (u.cost != null)
                row(
                  ngL.ng_cost,
                  ngL.ng_rel_chat_cost_amount(u.cost!.toStringAsFixed(4)),
                ),
              if (u.contextUsed != null &&
                  u.contextMax != null &&
                  u.contextMax! > 0) ...[
                row(
                  ngL.ng_context,
                  ngL.ng_rel_chat_context_ratio(
                    ngCompactNumber(u.contextUsed!),
                    ngCompactNumber(u.contextMax!),
                  ),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: (u.contextUsed! / u.contextMax!).clamp(0, 1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _connectionBanner(NgColors c, NextGenGateway gateway) {
    final state = gateway.state;
    final expired = state.phase == NgConnectionPhase.sessionExpired;
    final failed = state.phase == NgConnectionPhase.failed;
    return Container(
      width: double.infinity,
      color: (expired || failed ? c.dangerSoft : c.warningSoft),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              expired
                  ? ngL.ng_your_sign_in_expired
                  : state.reason == null
                  ? state.label
                  : ngL.ng_rel_chat_connection_reason(
                      state.label,
                      state.reason!,
                    ),
              style: NgType.bodySmall.copyWith(color: c.text),
            ),
          ),
          if (expired)
            TextButton(
              onPressed: NgScope.of(context).signInAgain,
              child: Text(ngL.ng_sign_in_2),
            )
          else
            TextButton(
              onPressed: gateway.requestRetry,
              child: Text(ngL.ng_retry),
            ),
        ],
      ),
    );
  }

  /// Retry, the way Desktop retries (see [NgChatController.retryLast]).
  /// When an accepted turn has no durable row to replace, nothing is sent:
  /// the prompt comes back to an empty composer so the person can send it
  /// deliberately, and newer typing is never replaced.
  Future<void> _retry() async {
    _follow.startReply(_scroll);
    final owner = chat;
    final last = owner.items
        .whereType<NgUserItem>()
        .where((item) => !item.steered)
        .lastOrNull;
    final result = await owner.retryLast();
    if (!mounted || !identical(owner, widget.chat)) return;
    if (result != NgRetryResult.notFound) return;
    ngToast(context, context.sharedL10n.composer_retry_not_found);
    final text = last?.sentText ?? last?.text;
    if (text != null && _input.text.trim().isEmpty && _drafts.isEmpty) {
      _setComposer(text);
    }
  }

  /// The cut an edit or restore of [item] makes, or null (with a notice)
  /// when the saved transcript does not hold the turn yet.
  Future<NgRewindTarget?> _rewindTarget(
    NgChatController owner,
    NgUserItem item,
  ) async {
    final target = await owner.rewindTargetFor(item);
    if (!mounted || !identical(owner, widget.chat)) return null;
    if (target == null) {
      ngToast(context, context.sharedL10n.rewind_target_unsaved);
    }
    return target;
  }

  Future<void> _editTurn(NgUserItem item) async {
    final owner = chat;
    final edited = await showDialog<String>(
      context: context,
      builder: (_) => EditTurnDialog(initialText: item.text),
    );
    if (!mounted || edited == null) return;
    final text = edited.trim();
    if (text.isEmpty || text == item.text.trim()) return;
    final target = await _rewindTarget(owner, item);
    if (target == null || !mounted) return;
    if (target.laterTurns &&
        !await showRestoreTurnConfirm(
          context,
          body: context.sharedL10n.edit_turn_later_turns_body,
        )) {
      return;
    }
    if (!mounted || !identical(owner, widget.chat)) return;
    await owner.rewindUserTurn(item: item, text: text, target: target);
  }

  Future<void> _restoreTurn(NgUserItem item) async {
    final owner = chat;
    final target = await _rewindTarget(owner, item);
    if (target == null || !mounted) return;
    if (!await showRestoreTurnConfirm(context)) return;
    if (!mounted || !identical(owner, widget.chat)) return;
    await owner.rewindUserTurn(
      item: item,
      text: item.text.trim(),
      target: target,
    );
  }

  Widget _resumeHydratingBar(NgColors c) => Container(
    key: const ValueKey('ng-resume-hydrating'),
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: c.surface,
      borderRadius: BorderRadius.circular(NgRadii.md),
      border: Border.all(color: c.stroke),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            ngL.ng_h1ev_restoring_history,
            style: NgType.caption.copyWith(color: c.text2),
          ),
        ),
      ],
    ),
  );

  Widget _errorBar(NgColors c) {
    final message = chat.error ?? '';
    final surface = chat.turnFailure;
    final aligned =
        surface != null &&
            (surface.message == null || surface.message == message)
        ? surface
        : null;
    final now = DateTime.now().millisecondsSinceEpoch;
    return Padding(
      key: ValueKey(c.dangerSoft),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: FailureRecoveryCard(
        message: message,
        recovery: presentRecovery(aligned, nowMs: now),
        diagnosticsText: formatErrorDiagnostics(
          errorText: message,
          surface: aligned,
          model: chat.model,
          provider: chat.provider,
        ),
        showDiagnostics: showsDiagnostics(aligned),
        resetsAt: aligned?.resetsAt,
        onDismiss: () => setState(() {
          chat.error = null;
          chat.turnFailure = null;
        }),
        onRetry: () {
          setState(() {
            chat.error = null;
            chat.turnFailure = null;
          });
          unawaited(_retry());
        },
        onCompress: _compressChat,
        onChooseModel: () => showNgModelSheet(context, chat),
        onSwitchTo: _switchToSuggested,
        onNewSession: widget.onNewChat,
        onEdit: _editFailedPrompt,
      ),
    );
  }

  Future<void> _editLocal(NgQueued row) async {
    final source = chat;
    source.beginLocalEdit(row);
    var draft = row.text;
    // The release lives in the dialog's own dispose, not a finally here:
    // Navigator teardown can dispose the route without resolving
    // showDialog's Future, and a lock stranded by that skips this row in
    // every later drain. On a normal pop the Future completes before the
    // route disposes, so the edit lands while the lock is still held.
    unawaited(
      showDialog<String>(
        context: context,
        builder: (context) => _ErrorDetailsLifetime(
          onDispose: () => source.endLocalEdit(row),
          child: AlertDialog(
            title: Text(
              context
                  .sharedL10n
                  .release_core_client_held_queue_bar_edit_unsent_prompt,
            ),
            content: TextFormField(
              initialValue: draft,
              onChanged: (v) => draft = v,
              maxLines: 4,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.sharedL10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, draft),
                child: Text(context.sharedL10n.save),
              ),
            ],
          ),
        ),
      ).then((result) {
        if (mounted && source == chat && result != null) {
          source.editLocalQueue(row, result);
        }
      }),
    );
  }

  NgQueued? _queuedByKey(String id) {
    for (final row in chat.queued) {
      if (row.key == id) return row;
    }
    return null;
  }

  Future<void> _undoLastTurn({int turnsBack = 1}) async {
    final owner = chat;
    final outcome = await owner.undoLastTurn(turnsBack: turnsBack);
    if (!mounted || !identical(owner, widget.chat)) return;
    switch (outcome.status) {
      case NgUndoStatus.undone:
        final prefill = outcome.prefillText?.trim() ?? '';
        if (prefill.isNotEmpty && _input.text.trim().isEmpty) {
          _setComposer(prefill);
        }
        final base = ngL.ng_h1se_undo_done(outcome.removed);
        final hint = outcome.rollbackHint?.trim() ?? '';
        ngToast(context, hint.isEmpty ? base : '$base\n$hint');
      case NgUndoStatus.nothing:
        ngToast(context, ngL.ng_h1se_undo_nothing);
      case NgUndoStatus.busy:
      case NgUndoStatus.failed:
        final msg = outcome.message?.trim() ?? '';
        if (msg.isNotEmpty) ngToast(context, msg);
      case NgUndoStatus.unsupported:
        // Older gateway without session.undo: hide quietly with no error noise.
        break;
    }
  }

  Widget _serverHeldQueueBar(NgColors c) {
    final count = chat.serverQueuedCount;
    final label = count > 0
        ? ngL.ng_h1se_queue_held_count(count)
        : ngL.ng_h1se_queue_held_banner;
    return Padding(
      key: const ValueKey('ng-server-queue-held-bar'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.warningSoft,
          borderRadius: BorderRadius.circular(NgRadii.md),
          border: Border.all(color: c.stroke),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pause_circle_outline, size: 18, color: c.warning),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                ),
              ],
            ),
            TextButton(
              key: const ValueKey('ng-server-queue-resume-btn'),
              onPressed: chat.resumingHeldQueue
                  ? null
                  : () async {
                      final ok = await chat.resumeHeldQueue();
                      if (ok && mounted) {
                        ngToast(context, ngL.ng_h1se_queue_resumed);
                      }
                    },
              child: Text(
                ngL.ng_h1se_queue_resume,
                style: NgType.label.copyWith(color: c.accentText),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _queuedRowLabel(NgQueued row) {
    final base = row.display ?? row.text;
    if (row.attachments.isEmpty) return base;
    final names = row.attachments.map((a) => a.name).join(', ');
    return base.isEmpty ? names : '$base · $names';
  }

  Widget _queue(NgColors _) => ClientHeldQueueBar(
    count: chat.queued.length,
    parked: chat.localQueuePaused,
    rows: [
      for (final row in chat.queued)
        ClientHeldQueueRow(
          id: row.key,
          text: _queuedRowLabel(row),
          canEdit: row.display == null,
        ),
    ],
    onResume: () {
      if (chat.serverQueueHeld) {
        unawaited(chat.resumeHeldQueue());
      }
      chat.setLocalQueuePaused(false);
    },
    onSend: (id) {
      final row = _queuedByKey(id);
      if (row != null) unawaited(chat.sendQueuedNow(row));
    },
    onRemove: (id) {
      final row = _queuedByKey(id);
      if (row != null) chat.unqueue(row);
    },
    onEdit: (id) {
      final row = _queuedByKey(id);
      if (row != null) unawaited(_editLocal(row));
    },
  );

  Widget _transcript(NgColors c) {
    if (chat.loadingHistory && chat.transcriptItems.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (chat.transcriptItems.isEmpty) {
      final brand = chat.isNew && chat.historyError == null;
      final agent = widget.agent;
      if (agent != null && chat.historyError == null) {
        final c = NgColors.of(context);
        return NgGlow(
          child: NgEmpty(
            key: const ValueKey('ng-agent-chat-intro'),
            header: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                agent.face(88),
                const SizedBox(height: 14),
                Text(
                  agent.name,
                  textAlign: TextAlign.center,
                  style: NgType.display.copyWith(color: c.text),
                ),
                if (agent.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    agent.subtitle,
                    textAlign: TextAlign.center,
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                ],
              ],
            ),
            icon: null,
            title: ngL.ng_what_should_we_work_on,
          ),
        );
      }
      return NgGlow(
        child: LayoutBuilder(
          builder: (context, box) {
            final header = brand
                ? ngNewChatBrand(
                    box.maxHeight,
                    textScale: MediaQuery.textScalerOf(context).scale(1),
                  )
                : null;
            NgEmpty empty(String? body) => NgEmpty(
              header: header,
              icon: Icons.auto_awesome,
              title: chat.historyError ?? ngL.ng_what_should_we_work_on,
              titleWidget: chat.canPickProject && chat.historyError == null
                  ? NgProjectGreeting(chat: chat)
                  : null,
              body: body,
            );
            if (chat.historyError != null) return empty(null);
            final scope = NgScope.of(context);
            if (!scope.connection.isLocalDevice) {
              return empty(ngL.ng_ask_hermes_anything_it_can_run);
            }
            // The device account says what the current model can really
            // do, from the server's tool sets and model routes.
            final caps = NgModelCapabilities.of(scope.gateway.dashboard);
            unawaited(caps.load());
            return ListenableBuilder(
              listenable: caps,
              builder: (context, _) =>
                  empty(ngLocalGreeting(caps, chat.provider, chat.model)),
            );
          },
        ),
      );
    }
    final items = chat.transcriptItems;
    final lastUserIndex = items.lastIndexWhere((i) => i is NgUserItem);
    final lead = chat.running ? 1 : 0;
    final older = chat.hasOlder || chat.loadingOlder ? 1 : 0;
    final holdReplyStart = nextGenReplyStartInView.value;
    // The newest reply's first row, held at the top while it streams.
    final replyIndex =
        lastUserIndex >= 0 &&
            lastUserIndex + 1 < items.length &&
            !chat.viewingHistoryWindow
        ? items.length - 1 - (lastUserIndex + 1) + lead
        : null;
    // Stable keys let rows keep their state (open tool rows, thinking) and
    // their place when a reply grows or an earlier page arrives.
    final indexOf = <Object, int>{
      for (var i = 0; i < items.length; i++)
        ValueKey(items[i].key): items.length - 1 - i + lead,
    };
    if (older == 1 && chat.hasOlder && !chat.loadingOlder) {
      // A short first page may not fill the screen to scroll.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeLoadOlder(auto: true);
      });
    }
    final scope = NgScope.of(context);
    final historyPosition = nextGenHistoryLinePosition.value;
    final historyOnLeft = historyPosition == NgHistoryLinePosition.left;
    final showHistoryLine =
        (historyPosition != NgHistoryLinePosition.off &&
            chat.timelinePrompts.length >= ngTimelineScrubberMinPrompts) ||
        chat.viewingHistoryWindow;
    final historySpace = showHistoryLine
        ? ngTimelineScrubberInset(context, onLeft: historyOnLeft) +
              ngTimelineScrubberHitWidth +
              8
        : 14.0;
    return TranscriptReader(
      key: _reader,
      owner: chat,
      scroll: _scroll,
      reverse: true,
      onNavigate: _onTranscriptNavigate,
      onLatest: _jumpToLatest,
      timelineEntries: () => [
        for (final entry in chat.timelinePrompts)
          (loadedId: entry.itemKey, rowId: entry.rowId, preview: entry.preview),
      ],
      timelineTotal: () => chat.timelineTotal,
      hasMoreTimeline: () => chat.hasMoreTimeline,
      onOpenTimeline: chat.storedId == null ? null : () => chat.loadTimeline(),
      onLoadMoreTimeline: () => chat.loadTimeline(more: true),
      onSelectTimelineEntry: (entry) async {
        final key = await chat.jumpToTimelinePrompt(
          NgTimelinePrompt(
            itemKey: entry.loadedId?.toString(),
            rowId: entry.rowId,
            preview: entry.preview,
          ),
        );
        if (key == null && mounted) {
          ngToast(context, context.sharedL10n.ng_h1tt_timeline_jump_failed);
        }
        return key;
      },
      storageKey: chat.storedId == null
          ? null
          : readingPositionKey(
              'nextgen',
              scope.connection.id,
              scope.gateway.profile,
              chat.storedId!,
            ),
      entries: () => [
        for (final (i, item) in items.indexed)
          if (item is NgUserItem ||
              item is NgAssistantItem ||
              item is NgNoticeItem)
            (
              id: item.key,
              index: items.length - 1 - i + lead,
              text: switch (item) {
                NgUserItem() => item.text,
                NgAssistantItem() => item.text,
                NgNoticeItem() => item.text,
                _ => '',
              },
              prompt: item is NgUserItem,
            ),
      ],
      child: Column(
        children: [
          if (chat.viewingHistoryWindow) const NgHistoryWindowBanner(),
          Expanded(
            child: NgStickyPromptOverlay(
              scroll: _scroll,
              items: items,
              running: chat.running,
              onJumpToPrompt: (key) => _reader.currentState?.jumpToEntry(key),
              trailingOverlay: showHistoryLine
                  ? (context, viewportState) => NgTimelineScrubber(
                      entries: chat.timelinePrompts,
                      viewportState: viewportState,
                      loadingRowId: chat.jumpingToRowId,
                      viewingHistoryWindow: chat.viewingHistoryWindow,
                      loadingLatest: chat.loadingHistory,
                      onLeft: historyOnLeft,
                      onJump: (entry) =>
                          unawaited(_jumpToTimelinePrompt(entry)),
                      onJumpToBottom: _jumpToLatest,
                    )
                  : null,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onTranscriptScroll,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NgTranscriptListView(
                      key: const ValueKey('ng-transcript'),
                      controller: _scroll,
                      follow: _follow,
                      holdReplyStart: holdReplyStart,
                      replyIndex: replyIndex,
                      keyAt: (index) {
                        final i = items.length - 1 - (index - lead);
                        return index >= lead && i >= 0 ? items[i].key : null;
                      },
                      indexOfKey: (key) =>
                          key is String ? indexOf[ValueKey<String>(key)] : null,
                      padding: EdgeInsets.fromLTRB(
                        showHistoryLine && historyOnLeft ? historySpace : 14,
                        12,
                        showHistoryLine && !historyOnLeft ? historySpace : 14,
                        12,
                      ),
                      itemCount: items.length + lead + older,
                      findChildIndexCallback: (key) => indexOf[key],
                      itemBuilder: (context, index) {
                        if (chat.running && index == 0) return _statusLine(c);
                        if (older == 1 && index == items.length + lead) {
                          return const Padding(
                            key: ValueKey('ng-loading-older'),
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          );
                        }
                        final i = items.length - 1 - (index - lead);
                        final item = items[i];
                        return KeyedSubtree(
                          key: ValueKey(item.key),
                          child: _row(c, item, i, lastUserIndex),
                        );
                      },
                    ),
                    if (holdReplyStart && !chat.viewingHistoryWindow)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 8,
                        child: Center(
                          child: NgJumpToLatestButton(
                            away: _follow.awayFromLatest,
                            label: context
                                .sharedL10n
                                .release_core_transcript_reader_jump_to_latest,
                            onPressed: () =>
                                _reader.currentState?.jumpToLatest(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onTranscriptNavigate() {
    _latestGeneration++;
    _scrollingToBottom = false;
    _bottomScrollToken++;
    _follow.read();
  }

  bool _onTranscriptScroll(ScrollNotification notification) {
    if (notification.depth == 0 &&
        ((notification is ScrollStartNotification &&
                notification.dragDetails != null) ||
            (notification is ScrollUpdateNotification &&
                notification.dragDetails != null) ||
            (notification is UserScrollNotification &&
                notification.direction != ScrollDirection.idle))) {
      _latestGeneration++;
      _scrollingToBottom = false;
      _bottomScrollToken++;
    }
    return _follow.handleScrollNotification(notification);
  }

  /// Reloads the live tail and pins the viewport to the true last row.
  /// The tail page is anchored on the last prompt, so post-prompt bubbles
  /// can sit below the fold; the jump happens after the rebuilt metrics settle
  /// and does not override navigation or a chat swap inside the reload.
  Future<void> _returnToLatestAndPin() async {
    final owner = chat;
    final generation = ++_latestGeneration;
    await chat.returnToLatest();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted ||
        owner != chat ||
        generation != _latestGeneration ||
        !_follow.following ||
        _reader.currentState?.isNavigating == true) {
      return;
    }
    _follow.pinEnd();
    if (_scroll.hasClients) {
      final position = _scroll.position;
      if (position.hasContentDimensions) {
        _scroll.jumpTo(position.minScrollExtent);
        WidgetsBinding.instance.scheduleFrame();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              owner != chat ||
              generation != _latestGeneration ||
              !_follow.following ||
              !_scroll.hasClients ||
              !_scroll.position.hasContentDimensions) {
            return;
          }
          final settled = _scroll.position;
          if ((settled.pixels - settled.minScrollExtent).abs() > 0.5) {
            _scroll.jumpTo(settled.minScrollExtent);
            WidgetsBinding.instance.scheduleFrame();
          }
        });
      }
    }
  }

  /// Scrolls the transcript to the true bottom (`minScrollExtent` on the
  /// reverse list). Uses a quick smooth deceleration animation (`250ms`) for
  /// nearby distances and falls back to an instant jump for very long jumps
  /// (`> 3` viewports, issue #563). Guarded by [_latestGeneration] so user
  /// drags mid-animation or mid-reload are never fought.
  void _scrollToLatestBottom(int generation) {
    if (!mounted ||
        generation != _latestGeneration ||
        !_follow.following ||
        !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    final target = position.minScrollExtent;
    final distance = (position.pixels - target).abs();
    if (distance <= 0.5) return;

    final viewportHeight = position.viewportDimension;
    final isVeryLongJump =
        viewportHeight > 0 &&
        distance > viewportHeight * _maxSmoothJumpViewports;
    if (isVeryLongJump) {
      _scrollingToBottom = false;
      _bottomScrollToken++;
      _scroll.jumpTo(target);
      return;
    }

    if (_scrollingToBottom) return;
    _scrollingToBottom = true;
    final token = ++_bottomScrollToken;
    unawaited(
      _scroll
          .animateTo(
            target,
            duration: _jumpToBottomDuration,
            curve: _jumpToBottomCurve,
          )
          .whenComplete(() {
            if (_bottomScrollToken == token) {
              _scrollingToBottom = false;
            }
          }),
    );
  }

  /// Returns to the live tail and pins the viewport to the true last row.
  ///
  /// The timeline is prompt-scoped by construction, so "latest" on the
  /// scrubber names the last *prompt* — but the landing must be the newest
  /// message, not the prompt anchor (issue #562/#563). Both the scrubber's
  /// bottom arrow and the timeline dialog route through here so they agree.
  void _jumpToLatest() {
    _reader.currentState?.rememberLatest();
    final generation = ++_latestGeneration;
    _follow.resumeLatest();
    if (chat.viewingHistoryWindow) {
      unawaited(_returnToLatestAndPin());
    } else {
      _scrollToLatestBottom(generation);
    }
  }

  Future<void> _jumpToTimelinePrompt(NgTimelinePrompt entry) async {
    _latestGeneration++;
    _follow.read();
    final generation = _latestGeneration;
    final key = await chat.jumpToTimelinePrompt(entry);
    if (!mounted || generation != _latestGeneration) return;
    if (key == null) {
      ngToast(context, context.sharedL10n.ng_h1tt_timeline_jump_failed);
      return;
    }
    _reader.currentState?.jumpToEntry(key);
  }

  bool _latestAssistant(List<NgItem> items, NgAssistantItem item) {
    final index = items.indexOf(item);
    if (index < 0) return false;
    final lastUser = items.lastIndexWhere((entry) => entry is NgUserItem);
    if (index < lastUser) return false;
    return !items.skip(index + 1).any((entry) => entry is NgAssistantItem);
  }

  Widget _row(NgColors c, NgItem item, int i, int lastUserIndex) {
    final items = chat.transcriptItems;
    final verbose = verboseModeEnabled.value;
    return switch (item) {
      NgInlineBotItem() => _inlineBotRow(c, item),
      NgUserItem() => _UserBubble(
        item: item,
        files: _filesClient,
        filesIdentity: (NgScope.of(context).gateway, chat.storedId),
        isAgentMention: _isAgentMention,
        onAgentMention: _openAgentMention,
        onRetry: i == lastUserIndex && !chat.running && !item.recoverInComposer
            ? () => unawaited(_retry())
            : null,
        onEdit: !item.pending && item.failure == null
            ? () => unawaited(_editTurn(item))
            : null,
        onRestore: !item.pending && item.failure == null
            ? () => unawaited(_restoreTurn(item))
            : null,
        onShowAll:
            item.truncated && item.rowId != null && chat.fullMessageSupported
            ? () => unawaited(chat.fetchFullUserMessage(item))
            : null,
      ),
      NgAssistantItem() => _assistantRow(item, i, items, verbose),
      NgSystemItem() => _SystemCard(item: item, verbose: verbose),
      NgCommandItem() => _CommandCard(item: item),
      NgNoticeItem() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: transcriptBody(
          Text(
            item.time == null
                ? item.text
                : ngL.ng_rel_chat_notice_time(
                    item.text,
                    ngStamp(context, item.time!),
                  ),
            textAlign: TextAlign.center,
            style: NgType.caption.copyWith(
              color: item.error ? c.danger : c.text3,
            ),
          ),
        ),
      ),
    };
  }

  Widget _assistantRow(
    NgAssistantItem item,
    int i,
    List<NgItem> items,
    bool verbose,
  ) {
    if (item.open) {
      _activeReplyKey = item.key;
    } else if (_activeReplyKey == item.key) {
      _activeReplyKey = null;
    }
    Widget block() => _AssistantBlock(
      item: item,
      onOpenSessionId: widget.onOpenSessionId,
      verbose: verbose,
      expansionListenable: _expansionNotifierFor(item.key),
      showThinking: _reasoningExpansions[item.key] ?? verbose,
      isThinkingOpen: () =>
          _reasoningExpansions[item.key] ?? verboseModeEnabled.value,
      onToggleThinking: (next) =>
          _pinItemExpansion(item.key, _reasoningExpansions, item.key, next),
      // A tool batch is one collapsed "Tools" line in every mode: only the
      // reader's own tap opens it, and the pin lasts for this visit only
      // ([_toolsGroupExpansions] is cleared when the chat is left). Verbose
      // still opens each call's own detail once the batch is opened.
      showTools: _toolsGroupExpansions[item.key] ?? false,
      isToolsOpen: () => _toolsGroupExpansions[item.key] ?? false,
      onToggleTools: (next) =>
          _pinItemExpansion(item.key, _toolsGroupExpansions, item.key, next),
      isToolBatchOpen: (batch) =>
          _toolsGroupExpansions['${item.key}:batch:$batch'] ?? false,
      onToggleToolBatch: (batch, next) => _pinItemExpansion(
        item.key,
        _toolsGroupExpansions,
        '${item.key}:batch:$batch',
        next,
      ),
      isToolOpen: (toolId) =>
          _toolRowExpansions['${item.key}:$toolId'] ?? verboseModeEnabled.value,
      toolExpansionListenable: (toolId) =>
          _expansionNotifierFor('${item.key}:$toolId'),
      onToggleTool: (toolId, next) => _pinItemExpansion(
        '${item.key}:$toolId',
        _toolRowExpansions,
        '${item.key}:$toolId',
        next,
      ),
      files: _filesClient,
      filesIdentity: (NgScope.of(context).gateway, chat.storedId),
      last: i == items.length - 1,
      onRetry: i == items.length - 1 && !chat.running
          ? () => unawaited(_retry())
          : null,
      onShowAllAssistant:
          item.truncated &&
              item.truncatedRowId != null &&
              chat.fullMessageSupported
          ? () => unawaited(chat.fetchFullAssistantMessage(item))
          : null,
      onShowAllTool: chat.fullMessageSupported
          ? (tool) => unawaited(chat.fetchFullToolOutput(tool))
          : null,
      readAloud: _readAloud,
      readHtml: _readWidgetHtml,
      readBoard: _readGenuiBoard,
      readBoardMarkdown: _readGenuiMarkdown,
      onIntent: _deliverWidgetIntent,
      isAgentMention: _isAgentMention,
      onAgentMention: _openAgentMention,
      mentionEpoch: _mentionSignature,
    );

    final c = NgColors.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: asksYouHighlightEnabled,
      builder: (context, highlightAsks, _) => asksYouFrame(
        context,
        asks: highlightAsks && messageAsksTheUser(item.text),
        keySuffix: item.key,
        warning: c.warning,
        wash: c.warningSoft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.open)
              ListenableBuilder(
                listenable: _activeReplyRevision,
                builder: (context, _) => block(),
              )
            else
              block(),
            if (!item.open &&
                _latestAssistant(items, item) &&
                chat.storedId != null &&
                identical(chat.gateway, NgScope.of(context).gateway))
              TurnChangedFilesCard(
                files: changedFilesFromToolParts([
                  for (final tool in item.tools)
                    (
                      name: tool.name,
                      args: tool.input,
                      result: tool.output,
                      failed: tool.failed,
                      running: tool.running,
                    ),
                ]),
                onOpen: (file) => setState(() {
                  _showSessionFiles = true;
                  _openGit = true;
                  _gitFocus = file.path;
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusLine(NgColors c) {
    final frame = chat.thinkingFrame ?? chat.status;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 1.8, color: c.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              frame == null || frame.isEmpty
                  ? ngL.ng_working
                  : ngL.ng_working_2(frame),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NgType.bodySmall.copyWith(color: c.text3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer(NgColors c, NgConnectionState state) {
    final modelLabel = [
      chat.model == null ? ngL.ng_default_model : _shortModel(chat.model!),
      if (chat.reasoningEffort != null && chat.reasoningEffort!.isNotEmpty)
        ngRouteEffortLabel(chat.reasoningEffort, chat.reasoningEffortWire),
    ].join(' · ');
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (chat.running && chat.draftOwnerCurrent) {
            unawaited(chat.stop());
          }
        },
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: NgComposerSurface(
            child: LayoutBuilder(
              builder: (context, box) => _composerColumn(
                box.maxHeight,
                extras: [
                  ValueListenableBuilder<int>(
                    valueListenable: _composerRevision,
                    builder: (_, _, _) => _imageRestoreRevision() != null
                        ? PreparedImageRecovery(
                            target: chat.imageTarget!,
                            revision: () => _draftWriter.hasConfirmedEmptyDraft
                                ? _imageRestoreRevision()
                                : null,
                            install: (text, drafts) {
                              setState(() => _drafts.addAll(drafts));
                              _setComposer(text);
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (_drafts.isNotEmpty || _preparing)
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        children: [
                          for (final d in _drafts)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InputChip(
                                avatar: Icon(
                                  d.kind == AttachmentDraftKind.image
                                      ? Icons.image_outlined
                                      : Icons.insert_drive_file_outlined,
                                  size: 16,
                                ),
                                label: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 160,
                                  ),
                                  child: Text(
                                    d.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onDeleted: () => _removeDraft(d),
                              ),
                            ),
                          if (_preparing)
                            const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  for (final draft in _drafts)
                    AttachmentDraftAudioPreview(
                      key: ValueKey(('audio', draft.id)),
                      draft: draft,
                      showName: true,
                      owner: chat,
                    ),
                  // Stacked above the editor: bounded by the keyboard-aware
                  // share and scrolling inside, so the editor stays above the
                  // keyboard. Status lives in the composer menu (no extra row
                  // until an item is on); a narrow pane folds the breakdown.
                  LayoutBuilder(
                    builder: (context, box) => ComposerContextStatus(
                      key: ObjectKey(chat),
                      layout: _status,
                      usage: _usageReading,
                      cacheStatus: chat.promptCacheWarmUntil != null
                          ? PromptCacheStatus(
                              until: chat.promptCacheWarmUntil,
                              turnStartedAt:
                                  chat.running &&
                                      !_status.visible('running-timer')
                                  ? chat.turnStartedAt
                                  : null,
                            )
                          : null,
                      breakdown: _breakdown,
                      breakdownLoading: _breakdownLoading,
                      preferUsageContext:
                          _usageContextSeq > _breakdownContextSeq,
                      runningSinceMs: _runningSinceMs,
                      showMenu: false,
                      compact: box.maxWidth < 480,
                      maxHeight: ngAboveComposerMaxHeight(
                        context,
                        fraction: 0.25,
                        withKeyboard: 0.15,
                      ),
                      onLayout: _setStatus,
                    ),
                  ),
                  ConstrainedBox(
                    // Tall enough for about five rows with the keyboard up.
                    constraints: BoxConstraints(
                      maxHeight: ngAboveComposerMaxHeight(
                        context,
                        fraction: 0.45,
                        withKeyboard: 0.55,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: ComposerReferenceAssist(
                        controller: _input,
                        cacheScope: (chat.gateway, chat.storedId),
                        mentions: _mentionDirectory(chat),
                        sessionMentions: chat.gateway.sessionAuthority
                            ? _sessionMentionCandidates
                            : null,
                        activeSessionId: chat.storedId,
                        activeSessionProfile: chat.gateway.profile,
                        inlineChipsInEditor: true,
                        completePath: (query) async {
                          final owner = chat;
                          final result = await owner.gateway.call(
                            'complete.path',
                            pathCompletionParams(
                              query: query,
                              sessionId: await owner.liveSessionId(),
                            ),
                          );
                          final rows = parseReferenceCompletions(result);
                          return rows.isEmpty
                              ? starterSuggestions(query)
                              : rows;
                        },
                      ),
                    ),
                  ),
                  if (!isParkedAutomotive && _voiceComposer.listening) ...[
                    if (_streamingDictation)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            key: const ValueKey('ng-streaming-stt-badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: NgColors.of(context).accentSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: NgColors.of(context).stroke,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.graphic_eq_rounded,
                                  size: 14,
                                  color: NgColors.of(context).accentText,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    ngL.ng_h1vs_streaming_dictation_live,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NgType.caption.copyWith(
                                      color: NgColors.of(context).accentText,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    VoiceComposerIndicator(
                      controller: _voiceComposer,
                      onStop: () => unawaited(_voiceComposer.stop()),
                      onCancel: () => unawaited(_voiceComposer.cancel()),
                    ),
                  ] else if (!isParkedAutomotive &&
                      _voiceComposer.paused &&
                      _liveEngine?.active != true)
                    VoiceComposerPausedIndicator(
                      enabled:
                          !_startingDictation &&
                          !_voiceComposer.starting &&
                          !_voiceComposer.releasing,
                      onContinue: () => unawaited(_startDictation()),
                      onDismiss: _voiceComposer.clearPaused,
                    ),
                ],
                editor: SendOnEnter(
                  enabled:
                      !_listening &&
                      !_startingDictation &&
                      !_voiceComposer.starting,
                  // Read at the key press: typing does not rebuild this row.
                  canSend: () =>
                      _input.text.trim().isNotEmpty ||
                      _drafts.isNotEmpty ||
                      chat.queued.isNotEmpty,
                  onNavigate: (event) =>
                      !chat.draftOwnerCurrent ||
                          !_draftWriter.isCurrent ||
                          _drafts.isNotEmpty ||
                          _listening
                      ? KeyEventResult.ignored
                      : _promptRecall.handle(
                          event,
                          _input,
                          () => chat.items
                              .whereType<NgUserItem>()
                              .where(
                                (item) => !item.pending && item.failure == null,
                              )
                              .map((item) => item.text),
                        ),
                  onSend: () => unawaited(_send()),
                  child: OsFileDropTarget(
                    onFiles: (files) => unawaited(_acceptOsFiles(files)),
                    child: ClipboardAttachmentPaste(
                      owner: chat,
                      onAttachment: _acceptClipboard,
                      child: ComposerDropSurface(
                        onDrop: (drag) => unawaited(_acceptDrop(drag)),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: ngComposerEditorMaxHeight(box.maxHeight),
                          ),
                          child: ChatPresenceComposer(
                            builder: (_, input) => TextField(
                              key: const ValueKey('ng-composer-field'),
                              onChanged: (_) => input(),
                              controller: _input,
                              contextMenuBuilder:
                                  ClipboardAttachmentPaste.contextMenuBuilder,
                              focusNode: _focus,
                              contentInsertionConfiguration:
                                  composerImageInsertion(_acceptImageBytes),
                              inputFormatters: [
                                InlineRefTextInputFormatter(_input),
                                // Detects a paste only; it is handled after the
                                // text is committed ([_onDraftEdit]), never from
                                // here.
                                TextInputFormatter.withFunction((
                                  oldValue,
                                  newValue,
                                ) {
                                  final selection = oldValue.selection;
                                  if (!selection.isValid) return newValue;
                                  _pendingPaste = PastedChunk.detect(
                                    oldValue.text,
                                    selection.start,
                                    selection.end,
                                    newValue.text,
                                  );
                                  return newValue;
                                }),
                              ],
                              onTap: () {
                                KeyboardInsetGuard.notifyUserKeyboardRequest(
                                  context,
                                );
                                // Android can hide the keyboard with Back while
                                // this node retains focus. Explicitly show it on
                                // every composer tap.
                                _focus.requestFocus();
                                unawaited(
                                  SystemChannels.textInput.invokeMethod<void>(
                                    'TextInput.show',
                                  ),
                                );
                              },
                              minLines: 1,
                              maxLines: 8,
                              textCapitalization: TextCapitalization.sentences,
                              style: NgType.body.copyWith(color: c.text),
                              decoration: ngComposerInputDecoration(
                                context,
                                _listening
                                    ? ngL.ng_listening
                                    : chat.running
                                    ? ngL.ng_steer_or_queue_a_message
                                    : ngL.ng_message_hermes,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                actions: Row(
                  children: [
                    NgComposerAttachButton(
                      label: ngL.ng_attach,
                      onPressed: _preparing ? null : _attach,
                    ),
                    // Preserve live voice's Stop/mute/interrupt touch targets
                    // on narrow phones. Context setup returns when voice stops.
                    if (chat.dispatchInlineBotMentions &&
                        !chat.inlineBotChild &&
                        !(_liveEngine?.active == true &&
                            MediaQuery.sizeOf(context).width < 360))
                      NgSharedBotSetupButton(chat: chat),
                    // The model pill may grow into the row's available width;
                    // its text only truncates when that real limit is reached.
                    // Align keeps shorter names left of the trailing controls.
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: NgGlassPill(
                          key: const ValueKey('ng-model-picker'),
                          onTap: () => showNgModelSheet(context, chat),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: NgProviderLogo(
                                  provider: chat.provider ?? '',
                                  model: chat.model,
                                  size: 12,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  modelLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: NgType.caption.copyWith(
                                    color: c.text,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _composerRevision,
                      builder: (context, _, _) {
                        final hasText = _input.text.trim().isNotEmpty;
                        final hasDrafts = _drafts.isNotEmpty;
                        final canSend =
                            !_composerSending &&
                            !_listening &&
                            !_startingDictation &&
                            !_voiceComposer.starting &&
                            (hasText || hasDrafts);
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_liveEngine case final live?
                                when live.active) ...[
                              VoiceLiveInlineControls(
                                engine: live,
                                compact: MediaQuery.sizeOf(context).width < 480,
                                onToggleMute: _toggleLiveMute,
                                onInterrupt: _interruptLiveVoice,
                                onStop: () => unawaited(_stopLiveVoice()),
                              ),
                              if (hasText || hasDrafts)
                                NgComposerSendButton(
                                  label: ngL.ng_send,
                                  onPressed: canSend ? _send : null,
                                ),
                            ] else ...[
                              if (!isParkedAutomotive)
                                IconButton(
                                  tooltip: _listening
                                      ? ngL.ng_stop_dictation
                                      : ngL.ng_dictate,
                                  icon: Icon(
                                    _listening ? Icons.mic : Icons.mic_none,
                                    color: _listening ? c.accent : c.text2,
                                  ),
                                  onPressed:
                                      _startingDictation ||
                                          (!_listening &&
                                              (_voiceComposer.starting ||
                                                  _voiceComposer.releasing))
                                      ? null
                                      : _toggleDictation,
                                ),
                              if (!isParkedAutomotive &&
                                  _voiceMode.hasStatus &&
                                  !chat.running &&
                                  !hasText &&
                                  !_listening &&
                                  !_voiceComposer.starting &&
                                  !_voiceComposer.releasing)
                                GestureDetector(
                                  onLongPress: () => unawaited(
                                    showVoiceEngineSheet(
                                      context,
                                      controller: _voiceMode,
                                    ),
                                  ),
                                  child: IconButton(
                                    key: const ValueKey('voice-live-start'),
                                    tooltip: ngL.voice_live_start,
                                    icon: Icon(
                                      Icons.graphic_eq,
                                      color:
                                          _voiceMode.effectiveMode == 'gpt-live'
                                          ? c.accent
                                          : c.text2,
                                    ),
                                    onPressed: () =>
                                        unawaited(_startVoiceConversation()),
                                  ),
                                ),
                              if (chat.running && !hasText && !hasDrafts)
                                IconButton.filled(
                                  tooltip: ngL.ng_stop,
                                  style: IconButton.styleFrom(
                                    backgroundColor: c.inverse,
                                    foregroundColor: c.onInverse,
                                    visualDensity: VisualDensity.standard,
                                    tapTargetSize: MaterialTapTargetSize.padded,
                                  ),
                                  icon: const Icon(Icons.stop_rounded),
                                  onPressed: chat.stop,
                                )
                              else
                                NgComposerSendButton(
                                  label: ngL.ng_send,
                                  onPressed: canSend ? _send : null,
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The composer's rows within [maxHeight], the space the strip under the
  /// transcript left it (the keyboard is already off it). The send row
  /// always shows; the editor (bounded by [ngComposerEditorMaxHeight] where
  /// it is built) scrolls inside; the rows above it (chips, status, completions) share
  /// what is left and scroll, the row nearest the editor in view first.
  Widget _composerColumn(
    double maxHeight, {
    required List<Widget> extras,
    required Widget editor,
    required Widget actions,
  }) {
    if (!maxHeight.isFinite) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [...extras, editor, actions],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (extras.isNotEmpty)
          Flexible(
            child: SingleChildScrollView(
              key: const ValueKey('ng-composer-extras'),
              reverse: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: extras),
            ),
          ),
        editor,
        actions,
      ],
    );
  }

  static String _shortModel(String model) {
    final slash = model.lastIndexOf('/');
    return slash >= 0 ? model.substring(slash + 1) : model;
  }
}

/// A background result or runtime notice, collapsed to one line. Tap to
/// read the whole message; long-press copies it.
class _SystemCard extends StatefulWidget {
  const _SystemCard({required this.item, this.verbose = false});

  final NgSystemItem item;
  final bool verbose;

  @override
  State<_SystemCard> createState() => _SystemCardState();
}

class _SystemCardState extends State<_SystemCard> {
  bool? _expandedOverride;

  @override
  void didUpdateWidget(covariant _SystemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.key != widget.item.key) {
      _expandedOverride = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final item = widget.item;
    // Verbose reveals background cards, not their full diagnostic bodies.
    final expanded = _expandedOverride ?? item.expanded;
    final (icon, title) = switch (item.kind) {
      NgSystemKind.task => (Icons.task_alt, ngL.ng_background_task_finished),
      NgSystemKind.process => (
        Icons.terminal,
        ngL.ng_background_process_finished,
      ),
      NgSystemKind.note => (Icons.info_outline, ngL.ng_system_message),
      NgSystemKind.summary => (Icons.summarize_outlined, ngL.ng_summary),
    };
    final tint = item.hasIssues ? c.warning : c.text3;
    final preview = item.preview;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() {
            final next = !expanded;
            item.expanded = next;
            _expandedOverride = next;
          }),
          onLongPress: () {
            Clipboard.setData(ClipboardData(text: item.body));
            ngToast(context, ngL.ng_copied);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: tint),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.label.copyWith(color: c.text2),
                      ),
                    ),
                    if (item.time != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          ngStamp(context, item.time!),
                          style: NgType.caption.copyWith(color: c.textMuted),
                        ),
                      ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: c.text3,
                    ),
                  ],
                ),
                if (!expanded && preview.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 24, right: 8),
                    child: Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ),
                ],
                if (expanded) ...[
                  const SizedBox(height: 8),
                  TranscriptSelectableText(
                    ngCapShown(item.body),
                    style: NgType.caption.copyWith(
                      color: c.text2,
                      fontFamily: NgType.mono,
                      height: 1.45,
                    ),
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

/// A `/command` run on the gateway: the command, then its output (or why it
/// failed). Open when it arrives; tap folds it, long-press copies the output.
class _CommandCard extends StatefulWidget {
  const _CommandCard({required this.item});

  final NgCommandItem item;

  @override
  State<_CommandCard> createState() => _CommandCardState();
}

class _CommandCardState extends State<_CommandCard> {
  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final item = widget.item;
    final output = item.output;
    final hasOutput = output.isNotEmpty;
    final tint = item.failed ? c.danger : c.text3;
    final bodyStyle = NgType.caption.copyWith(
      color: item.failed ? c.danger : c.text2,
      fontFamily: NgType.mono,
      height: 1.45,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        container: true,
        label: ngL.ng_slash_command_output,
        child: Material(
          key: const ValueKey('ng-command-card'),
          color: c.surface2,
          borderRadius: BorderRadius.circular(NgRadii.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: hasOutput
                ? () => setState(() => item.expanded = !item.expanded)
                : null,
            onLongPress: hasOutput
                ? () {
                    Clipboard.setData(ClipboardData(text: output));
                    ngToast(context, ngL.ng_copied);
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        item.failed ? Icons.error_outline : Icons.terminal,
                        size: 16,
                        color: tint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.command,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.label.copyWith(
                            color: c.text2,
                            fontFamily: NgType.mono,
                          ),
                        ),
                      ),
                      if (item.running)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: c.accent,
                              semanticsLabel: ngL.ng_slash_command_running,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            ngStamp(context, item.time),
                            style: NgType.caption.copyWith(color: c.textMuted),
                          ),
                        ),
                      if (hasOutput)
                        Icon(
                          item.expanded ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: c.text3,
                        ),
                    ],
                  ),
                  if (hasOutput && item.expanded) ...[
                    const SizedBox(height: 8),
                    TranscriptSelectableText(
                      ngCapShown(output),
                      style: bodyStyle,
                    ),
                  ] else if (hasOutput) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 24, right: 8),
                      child: Text(
                        output,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: bodyStyle,
                      ),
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
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({
    required this.item,
    required this.files,
    required this.filesIdentity,
    this.onRetry,
    this.onEdit,
    this.onRestore,
    this.onShowAll,
    this.isAgentMention,
    this.onAgentMention,
  });
  final NgUserItem item;
  final RemoteFilesDataSource Function() files;
  final Object filesIdentity;
  final bool Function(String handle)? isAgentMention;
  final void Function(String handle)? onAgentMention;
  final VoidCallback? onRetry;
  final VoidCallback? onEdit;
  final VoidCallback? onRestore;
  final VoidCallback? onShowAll;

  Widget _userMessageText(BuildContext context, String text, TextStyle? style) {
    final known = isAgentMention;
    final open = onAgentMention;
    if (known == null || open == null) {
      return TranscriptSelectableText(text, style: style);
    }
    final mentions = [
      for (final token in agentMentionTokens(text))
        if (known(token.handle)) token,
    ];
    if (mentions.isEmpty) {
      return TranscriptSelectableText(text, style: style);
    }
    return AgentMentionSelectable(
      text,
      style: style,
      mentions: mentions,
      onTap: open,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return transcriptDirection(
      context,
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4, left: 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (item.steered)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, right: 4),
                child: Text(
                  ngL.ng_steered,
                  style: NgType.caption.copyWith(color: c.text3),
                ),
              ),
            if (item.text.isNotEmpty)
              GestureDetector(
                onLongPress: () {
                  Clipboard.setData(ClipboardData(text: item.text));
                  ngToast(context, ngL.ng_copied);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: userBubbleFill(context, c.userBubble),
                    borderRadius: BorderRadius.circular(NgRadii.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      transcriptBody(
                        _userMessageText(
                          context,
                          item.fullLoaded ? item.text : ngCapShown(item.text),
                          chatTypeface(
                            context,
                            NgType.body.copyWith(
                              color: c.onUserBubble.withValues(
                                alpha: item.pending ? 0.6 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (onShowAll != null)
                        NgShowAllButton(
                          onShowAll: onShowAll!,
                          contentBytes: item.contentBytes,
                          loading: item.loadingFull,
                          error: item.fullLoadError,
                          onBubble: true,
                        ),
                    ],
                  ),
                ),
              ),
            if (item.attachments.isEmpty && item.files.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    for (final f in item.files)
                      NgPill(f, icon: Icons.attach_file),
                  ],
                ),
              ),
            if (item.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    for (final a in item.attachments)
                      NgPill(
                        a.uploadProgress == null
                            ? a.name
                            : ngL.ng_rel_chat_attachment_progress(
                                a.name,
                                ngL.ng_uploading_percent(
                                  (a.uploadProgress! * 100).round(),
                                ),
                              ),
                        icon: a.status == AttachmentDraftStatus.failed
                            ? Icons.error_outline
                            : a.kind == AttachmentDraftKind.image
                            ? Icons.image_outlined
                            : Icons.attach_file,
                        tone: a.status == AttachmentDraftStatus.failed
                            ? NgTone.danger
                            : NgTone.neutral,
                      ),
                  ],
                ),
              ),
            for (final ref in {
              for (final ref in audioPromptFileRefs(
                item.fileReferenceText ?? item.text,
              ))
                ref.path: ref,
              for (final attachment in item.attachments)
                for (final ref in audioPromptFileRefs(attachment.refText ?? ''))
                  ref.path: ref,
            }.values)
              MediaArtifactCard(
                key: ValueKey((filesIdentity, ref.path)),
                ref: ref,
                filesClient: files,
                sourceIdentity: filesIdentity,
              ),
            // One footer line: the history actions sit to the left of the
            // time, not stacked underneath it. A narrow screen or large text
            // wraps the line, and the time stays last.
            if (onEdit != null ||
                onRestore != null ||
                (item.time != null && !item.pending))
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 4),
                child: Wrap(
                  key: const ValueKey('ng-user-footer'),
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    if (onEdit != null)
                      TextButton(
                        key: const Key('ng-user-edit'),
                        onPressed: onEdit,
                        child: Text(ngL.ng_edit_and_resend),
                      ),
                    if (onRestore != null)
                      TextButton(
                        key: const Key('ng-user-restore'),
                        onPressed: onRestore,
                        child: Text(ngL.ng_restore_turn_confirm),
                      ),
                    if (item.time != null && !item.pending)
                      Text(
                        ngStamp(context, item.time!),
                        key: const ValueKey('ng-user-time'),
                        style: NgType.caption.copyWith(color: c.textMuted),
                      ),
                  ],
                ),
              ),
            if (item.failure != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        ngL.ng_not_sent(item.failure ?? ''),
                        style: NgType.caption.copyWith(color: c.danger),
                      ),
                    ),
                    if (onRetry != null)
                      TextButton(onPressed: onRetry, child: Text(ngL.ng_retry)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Characters of a prompt or system body shown inline; long-press copy
/// still takes the whole text.
const ngShownChars = 20000;

String ngCapShown(String text) => text.length <= ngShownChars
    ? text
    : '${text.substring(0, ngShownChars)}\n…';

class _AssistantBlock extends StatefulWidget {
  const _AssistantBlock({
    super.key,
    required this.item,
    this.onOpenSessionId,
    required this.last,
    required this.files,
    required this.filesIdentity,
    required this.readAloud,
    this.verbose = false,
    this.expansionListenable,
    required this.showThinking,
    this.isThinkingOpen,
    required this.onToggleThinking,
    required this.showTools,
    this.isToolsOpen,
    required this.onToggleTools,
    this.isToolBatchOpen,
    this.onToggleToolBatch,
    required this.isToolOpen,
    this.toolExpansionListenable,
    required this.onToggleTool,
    this.readHtml,
    this.readBoard,
    this.readBoardMarkdown,
    this.onIntent,
    this.onRetry,
    this.onShowAllAssistant,
    this.onShowAllTool,
    this.isAgentMention,
    this.onAgentMention,
    this.mentionEpoch = '',
  });
  final bool verbose;
  final Listenable? expansionListenable;
  final bool showThinking;
  final bool Function()? isThinkingOpen;
  final ValueChanged<bool> onToggleThinking;
  final bool showTools;
  final bool Function()? isToolsOpen;
  final ValueChanged<bool> onToggleTools;

  /// Whether the [batch]th run of consecutive tool calls (separate-bubbles
  /// layout) is open; null treats every batch as closed.
  final bool Function(int batch)? isToolBatchOpen;
  final void Function(int batch, bool open)? onToggleToolBatch;
  final bool Function(String toolId) isToolOpen;
  final Listenable Function(String toolId)? toolExpansionListenable;
  final void Function(String toolId, bool open) onToggleTool;
  final WidgetHtmlReader? readHtml;
  final GenuiBoardReader? readBoard;
  final GenuiMarkdownReader? readBoardMarkdown;
  final Future<void> Function(String prompt)? onIntent;
  final NgAssistantItem item;
  final void Function(String sessionId, {String? title})? onOpenSessionId;

  /// Opens a files client for this chat, for `MEDIA:` deliveries.
  final RemoteFilesDataSource Function() files;
  final Object filesIdentity;
  final bool last;
  final VoidCallback? onRetry;
  final VoidCallback? onShowAllAssistant;
  final void Function(NgTool tool)? onShowAllTool;
  final bool Function(String handle)? isAgentMention;
  final void Function(String handle)? onAgentMention;
  final Object mentionEpoch;

  /// Shared transcript playback: this reply's row shows Stop while it reads.
  final NgReadAloud readAloud;

  @override
  State<_AssistantBlock> createState() => _AssistantBlockState();
}

class _AssistantBlockState extends State<_AssistantBlock> {
  final _previewOwner = GlobalKey<InlineMediaPreviewOwner>();

  @override
  void initState() {
    super.initState();
    nextGenSeparateReplyBubbles.addListener(_layoutChanged);
    // The separate-bubbles layout builds its prose outside the builder below.
    nextGenSessionLinksInChat.addListener(_layoutChanged);
  }

  @override
  void dispose() {
    nextGenSeparateReplyBubbles.removeListener(_layoutChanged);
    nextGenSessionLinksInChat.removeListener(_layoutChanged);
    super.dispose();
  }

  void _layoutChanged() => setState(() {});

  /// Rendered content by source text. Returning the same widget lets Flutter
  /// skip it, so typing, the turn timer and streamed tokens re-parse only
  /// the block that changed instead of the whole transcript.
  final Map<String, Widget> _prose = {};
  int? _proseLook;

  /// The reply text with the agent's `MEDIA:/path` deliveries as file cards
  /// (download, open, share), like the classic chat. Mid-line refs and
  /// Markdown links to delivered files stay links that open the same card.
  ///
  /// [text] draws one message of the reply instead of all of it; the caller
  /// then passes [keep], collects what each message used, and prunes the
  /// cache itself.
  List<Widget> _content(
    NgColors c,
    NgAssistantItem item, {
    String? text,
    Set<String>? keep,
  }) {
    final isFinal = !item.open;
    // Theme.of can hand back an equal but new ThemeData on each build, so
    // the cache keys on what the style sheet below reads.
    final theme = Theme.of(context);
    final reading = ReadingControls.maybeOf(context);
    final look = Object.hash(
      theme.brightness,
      theme.textTheme.bodyMedium,
      c.text,
      c.text3,
      c.accentText,
      c.well,
      c.stroke,
      c.strokeStrong,
      reading?.chatFont,
      reading?.terminalFont,
      reading?.embedMode,
      isFinal,
      nextGenSessionLinksInChat.value,
      widget.mentionEpoch,
    );
    if (look != _proseLook) {
      _prose.clear();
      _proseLook = look;
    }
    final used = keep ?? <String>{};
    final sessionLinks = nextGenSessionLinksInChat.value;
    Widget parse(String text) => NgMarkdownProse(
      // A new key re-parses when the session-links switch flips.
      key: ValueKey(sessionLinks),
      text: text,
      inlineSyntaxes: [if (sessionLinks) NgSessionChipSyntax()],
      isAgentMention: widget.isAgentMention,
      onAgentMention: widget.onAgentMention,
      onTapLink: (href) {
        if (_openDelivered(href)) return;
        if (nextGenSessionLinksInChat.value) {
          final target = ngParseSessionLink(href);
          if (target != null) {
            unawaited(
              ngOpenSessionLink(context, target, open: widget.onOpenSessionId),
            );
            return;
          }
        }
        // Web links only: handing any other scheme to the system makes
        // Windows offer the Store ("get an app to open this link").
        unawaited(openMarkdownWebLink(context, href));
      },
    );
    Widget cached(String text) {
      used.add(text);
      return _prose.putIfAbsent(
        text,
        () => transcriptEmbeds(
          context,
          text,
          transcriptBody(parse(text)),
          complete: isFinal,
        ),
      );
    }

    Widget codeBlock(String text) {
      used.add(text);
      return _prose.putIfAbsent(text, () {
        final fence = ngCodeFenceParts(text);
        return MarkdownCodeBlock(
          code: fence.code,
          language: fence.language,
          selectable: false,
          // A labelled Copy button: one obvious tap on a phone, no need to
          // discover the icon or drag a selection across the fence (#288).
          showCopyLabel: true,
        );
      });
    }

    Widget prose(String text) {
      final chunks = ngMarkdownChunks(text);
      if (chunks.length == 1) return cached(text);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final chunk in chunks) cached(chunk)],
      );
    }

    Widget card(MediaTagRef ref, Object slot) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: MediaArtifactCard(
        key: ValueKey((widget.filesIdentity, ref.path, slot)),
        ref: ref,
        filesClient: widget.files,
        sourceIdentity: widget.filesIdentity,
      ),
    );

    text ??= item.text;
    final out = <Widget>[];
    final cardPaths = <String>{};
    final seen = <String, int>{};
    for (final (block, code) in ngSplitCodeFences(text)) {
      if (code) {
        final fence = ngCodeFenceParts(block);
        out.add(
          RichFence(
            language: fence.language,
            code: fence.code,
            corpus: text,
            fallback: codeBlock(block),
            readHtml: widget.readHtml,
            onIntent: widget.onIntent,
          ),
        );
        continue;
      }
      final segments = splitMediaTags(block, isFinal: isFinal);
      if (!segments.any((s) => s.isMedia)) {
        out.addAll(
          richProseWidgets(
            text: inlineMediaTagsAsLinks(block, isFinal: isFinal),
            markdown: (chunk) => prose(chunk),
            readHtml: widget.readHtml,
            readBoard: widget.readBoard,
            readBoardMarkdown: widget.readBoardMarkdown,
            onIntent: widget.onIntent,
          ),
        );
        continue;
      }
      for (final segment in segments) {
        final media = segment.media;
        if (media != null) {
          cardPaths.add(media.path);
          final n = seen.update(media.path, (v) => v + 1, ifAbsent: () => 0);
          out.add(card(media, n));
        } else if (segment.text.trim().isNotEmpty) {
          out.addAll(
            richProseWidgets(
              text: inlineMediaTagsAsLinks(segment.text, isFinal: isFinal),
              markdown: (chunk) => prose(chunk),
              readHtml: widget.readHtml,
              readBoard: widget.readBoard,
              readBoardMarkdown: widget.readBoardMarkdown,
              onIntent: widget.onIntent,
            ),
          );
        }
      }
    }
    // Markdown links to host files the agent delivered, once each.
    for (final ref in extractMarkdownFileRefs(text, isFinal: isFinal)) {
      if (cardPaths.add(ref.path)) out.add(card(ref, 'link'));
    }
    // Same-origin trusted Kanban attachment URLs use dashboard auth/streaming
    // instead of an unauthenticated external browser.
    if (isFinal) {
      final gateway = NgScope.maybeOf(context)?.gateway;
      if (gateway != null) {
        for (final kanban in extractTrustedKanbanAttachmentUrls(
          text,
          dashboardBaseUrl: gateway.dashboard.baseUrl,
          allowedProfile: gateway.profile,
        )) {
          if (cardPaths.add(kanban.canonicalUrl)) {
            out.add(
              card(
                MediaTagRef(
                  path: kanban.canonicalUrl,
                  suggestedFilename:
                      kanban.label ??
                      context.sharedL10n.attachment_kanban_label(
                        kanban.attachmentId,
                      ),
                ),
                ('kanban', kanban.dedupeKey),
              ),
            );
          }
        }
      }
    }
    if (keep == null) _prose.removeWhere((key, _) => !used.contains(key));
    return out;
  }

  /// A tapped link to a delivered file opens its card in a sheet.
  bool _openDelivered(String? href) {
    if (href == null) return false;
    final path = deliveredFilePathFromHref(href);
    if (path != null) {
      unawaited(
        openMediaFilePreview(
          context: context,
          filesClient: widget.files,
          ref: MediaTagRef(path: path),
          sourceIdentity: widget.filesIdentity,
          owner: _previewOwner.currentState,
        ),
      );
      return true;
    }
    final gateway = NgScope.maybeOf(context)?.gateway;
    if (gateway != null) {
      final kanban = parseTrustedKanbanAttachmentUrl(
        href,
        dashboardBaseUrl: gateway.dashboard.baseUrl,
        allowedProfile: gateway.profile,
      );
      if (kanban != null) {
        unawaited(
          openMediaFilePreview(
            context: context,
            filesClient: widget.files,
            ref: MediaTagRef(
              path: kanban.canonicalUrl,
              suggestedFilename:
                  kanban.label ??
                  context.sharedL10n.attachment_kanban_label(
                    kanban.attachmentId,
                  ),
            ),
            sourceIdentity: widget.filesIdentity,
            owner: _previewOwner.currentState,
          ),
        );
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final gateway = NgScope.maybeOf(context)?.gateway;
    final isFinal = !widget.item.open;
    final kanbanRefs = isFinal && gateway != null
        ? [
            for (final kanban in extractTrustedKanbanAttachmentUrls(
              widget.item.text,
              dashboardBaseUrl: gateway.dashboard.baseUrl,
              allowedProfile: gateway.profile,
            ))
              MediaTagRef(
                path: kanban.canonicalUrl,
                suggestedFilename:
                    kanban.label ??
                    context.sharedL10n.attachment_kanban_label(
                      kanban.attachmentId,
                    ),
              ),
          ]
        : const <MediaTagRef>[];
    return InlineMediaPreviewScope(
      key: _previewOwner,
      filesClient: widget.files,
      sourceIdentity: widget.filesIdentity,
      references: [
        ...extractDeliveredFileRefs(widget.item.text, isFinal: isFinal),
        ...kanbanRefs,
      ],
      builder: _build,
    );
  }

  /// One collapsed "Tools" line for a run of consecutive [tools]: the
  /// running call while one runs, else what was used. Tapping opens every
  /// call of the run at once and tapping again folds them away.
  Widget _toolsDisclosure({
    required Key key,
    required List<NgTool> tools,
    required bool open,
    required VoidCallback onToggle,
  }) {
    final runningTool = tools.where((t) => t.running).lastOrNull;
    return KeyedSubtree(
      key: key,
      child: _Disclosure(
        icon: Icons.build_outlined,
        label: runningTool != null
            ? runningTool.detail == null
                  ? runningTool.name
                  : ngL.ng_rel_chat_tool_detail(
                      runningTool.name,
                      runningTool.detail!,
                    )
            : tools.length == 1
            ? ngL.ng_used(tools.first.name)
            : ngL.ng_used_tools(tools.length),
        busy: runningTool != null,
        open: open,
        onTap: onToggle,
        child: TranscriptSelectionArea(
          child: Column(children: [for (final t in tools) _toolRowFor(t)]),
        ),
      ),
    );
  }

  Widget _toolRowFor(NgTool t) {
    Widget row() => _ToolRow(
      tool: t,
      open: widget.isToolOpen(t.id),
      onToggle: (next) => widget.onToggleTool(t.id, next),
      onShowAll: t.truncated && t.rowId != null && widget.onShowAllTool != null
          ? () => widget.onShowAllTool!(t)
          : null,
    );
    final listenableFor = widget.toolExpansionListenable;
    if (listenableFor == null) return row();
    return ListenableBuilder(
      listenable: listenableFor(t.id),
      builder: (context, _) => row(),
    );
  }

  Widget _withExpansion(WidgetBuilder builder) {
    final listenable = widget.expansionListenable;
    if (listenable == null) return builder(context);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) => builder(context),
    );
  }

  /// Where each of this reply's reaction strips opens: 'turn', or
  /// 'bubble-N' for message N in the separate-bubbles layout.
  final _reactionAnchors = <String, GlobalKey>{};
  GlobalKey _reactionAnchor(String id) =>
      _reactionAnchors.putIfAbsent(id, GlobalKey.new);

  Widget _build(BuildContext context) {
    final c = NgColors.of(context);
    final item = widget.item;
    final tools = item.tools;
    final reading = widget.readAloud.isReading(item.key);
    final paused = reading && widget.readAloud.paused;
    // A reply that thought or used tools keeps its row; a `[SILENT]` answer
    // only hides its text and actions (#540), in either bubble layout.
    final silent = ngSilentReplyText(item);
    final showText = item.text.isNotEmpty && !silent;
    final bubbles = nextGenSeparateReplyBubbles.value
        ? _replyBubbles(c, item, hideText: silent)
        : null;
    // Reactions are offered once the reply is finished; no hashing per token.
    final reactionId = item.open ? '' : ngReactionId(item);
    return transcriptDirection(
      context,
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.reasoning.trim().isNotEmpty)
              _withExpansion((context) {
                final open =
                    widget.isThinkingOpen?.call() ?? widget.showThinking;
                return _Disclosure(
                  icon: Icons.psychology_outlined,
                  label: item.open && item.text.isEmpty
                      ? ngL.ng_thinking
                      : ngL.ng_thought,
                  open: open,
                  onTap: () => widget.onToggleThinking(!open),
                  child: Text(
                    item.reasoning.trim(),
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                );
              }),
            if (bubbles != null) ...bubbles.children,
            if (bubbles == null && tools.isNotEmpty)
              _withExpansion((context) {
                final open = widget.isToolsOpen?.call() ?? widget.showTools;
                return _toolsDisclosure(
                  key: ValueKey('ng-tools-group-${item.key}'),
                  tools: tools,
                  open: open,
                  onToggle: () => widget.onToggleTools(!open),
                );
              }),
            if (bubbles == null && showText)
              // One SelectionArea spans the whole reply so a single drag can
              // select across paragraphs, lists and code fences — as much of
              // the response as the user wants, not just one block.
              ReactionBubble(
                id: reactionId,
                anchor: _reactionAnchor('turn'),
                child: ValueListenableBuilder<bool>(
                  // Settings > Open session links in chat, both ways (#498).
                  valueListenable: nextGenSessionLinksInChat,
                  builder: (context, _, _) => TranscriptSelectionArea(
                    key: const ValueKey('message-reaction-content'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: _content(c, item),
                    ),
                  ),
                ),
              ),
            if (widget.onShowAllAssistant != null)
              NgShowAllButton(
                onShowAll: widget.onShowAllAssistant!,
                contentBytes: item.contentBytes,
                loading: item.loadingFull,
                error: item.fullLoadError,
              ),
            if (item.open && reading && !isParkedAutomotive)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    _ActionIcon(
                      key: const ValueKey('ng-streaming-tts-stop'),
                      icon: Icons.stop_circle_outlined,
                      tooltip: ngL.ng_h1vs_stop_speaking,
                      onTap: () => unawaited(widget.readAloud.stop()),
                    ),
                    Text(
                      ngL.ng_h1vs_streaming_tts_speaking,
                      style: NgType.caption.copyWith(
                        color: c.accentText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            NgReadAloudSegmentCaption(
              readAloud: widget.readAloud,
              itemKey: item.key,
            ),
            if (!item.open && showText)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _ActionIcon(
                      icon: Icons.copy_rounded,
                      tooltip: ngL.ng_copy,
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(
                            text: bubbles?.lastMessage ?? item.text,
                          ),
                        );
                        ngToast(context, ngL.ng_copied);
                      },
                    ),
                    if (!isParkedAutomotive && reading) ...[
                      if (widget.readAloud.canPause)
                        _ActionIcon(
                          key: const ValueKey('ng-read-aloud-pause'),
                          fullTarget: true,
                          icon: paused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          tooltip: paused ? ngL.ng_resume : ngL.ng_pause,
                          onTap: () {
                            if (paused) {
                              unawaited(widget.readAloud.resume());
                            } else {
                              unawaited(widget.readAloud.pause());
                            }
                          },
                        ),
                      _ActionIcon(
                        icon: Icons.stop_circle_outlined,
                        tooltip: ngL.ng_stop,
                        onTap: () {
                          unawaited(widget.readAloud.stop());
                        },
                      ),
                    ],
                    if (!isParkedAutomotive && !reading)
                      _ActionIcon(
                        icon: Icons.volume_up_outlined,
                        tooltip: ngL.ng_read_aloud,
                        onTap: () {
                          unawaited(widget.readAloud.read(item.key, item.text));
                        },
                      ),
                    _ActionIcon(
                      icon: Icons.flag_outlined,
                      tooltip: ngL.report_ai_output,
                      onTap: reportAresAiOutput,
                    ),
                    if (MessageReaction.action(
                          context,
                          id: bubbles?.lastReactionId ?? reactionId,
                          anchor: _reactionAnchor(
                            bubbles?.lastAnchor ?? 'turn',
                          ),
                        )
                        case final react?)
                      _ActionIcon(
                        key: const ValueKey('ng-reply-react'),
                        fullTarget: true,
                        icon: Icons.add_reaction_outlined,
                        tooltip: ngL.ng_bubbles_react,
                        onTap: react,
                      ),
                    if (widget.onRetry != null)
                      _ActionIcon(
                        icon: Icons.refresh_rounded,
                        tooltip: ngL.ng_retry,
                        onTap: widget.onRetry!,
                      ),
                    if (bubbles != null) _ReplyOverflow(text: item.text),
                    if (item.outputTokens != null && item.outputTokens! > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          ngL.ng_models_token_count(
                            ngCompactNumber(item.outputTokens!),
                          ),
                          style: NgType.caption.copyWith(color: c.textMuted),
                        ),
                      ),
                    if (widget.verbose &&
                        ((item.inputTokens != null && item.inputTokens! > 0) ||
                            (item.outputTokens != null &&
                                item.outputTokens! > 0) ||
                            item.tools.isNotEmpty))
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          [
                            if (item.inputTokens != null &&
                                item.inputTokens! > 0)
                              ngL.ng_gap_verbose_in_tokens(
                                ngCompactNumber(item.inputTokens!),
                              ),
                            if (item.outputTokens != null &&
                                item.outputTokens! > 0)
                              ngL.ng_gap_verbose_out_tokens(
                                ngCompactNumber(item.outputTokens!),
                              ),
                            if (item.tools.isNotEmpty)
                              ngL.ng_gap_verbose_tools_count(item.tools.length),
                          ].join(' · '),
                          key: ValueKey('ng-verbose-meta-${item.key}'),
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                      ),
                    if (item.time != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          ngStamp(context, item.time!),
                          key: const ValueKey('ng-reply-time'),
                          style: NgType.caption.copyWith(color: c.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.fullTarget = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  /// Kept for callers; every action icon now has a 48 dp target (#541).
  final bool fullTarget;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    // The glyph stays small; the hit area is a full 48 dp target (#541).
    return IconButton(
      tooltip: tooltip,
      iconSize: NgIconScale.size(context, 17),
      constraints: const BoxConstraints(
        minWidth: kNgMinTapTarget,
        minHeight: kNgMinTapTarget,
      ),
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded),
      color: c.text3,
      icon: Icon(icon),
      onPressed: onTap,
    );
  }
}

class _Disclosure extends StatelessWidget {
  const _Disclosure({
    required this.icon,
    required this.label,
    required this.open,
    required this.onTap,
    required this.child,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool open;
  final bool busy;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(NgRadii.sm),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: c.accent,
                      ),
                    )
                  else
                    Icon(icon, size: 16, color: c.text3),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(color: c.text3),
                    ),
                  ),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: c.text3,
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(NgRadii.md),
                border: Border.all(color: c.stroke),
              ),
              child: child,
            ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.tool,
    required this.open,
    required this.onToggle,
    this.onShowAll,
  });
  final NgTool tool;
  final bool open;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final t = tool;
    final detail = t.summary ?? (t.running || open ? t.detail : null);
    final hasBody =
        (t.input?.isNotEmpty ?? false) || (t.output?.isNotEmpty ?? false);
    final canToggle =
        hasBody ||
        (!t.running && t.summary == null && (t.detail?.isNotEmpty ?? false));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectionContainer.disabled(
          child: InkWell(
            onTap: canToggle ? () => onToggle(!open) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    t.running
                        ? Icons.more_horiz
                        : t.failed
                        ? Icons.error_outline
                        : Icons.check,
                    size: 15,
                    color: t.failed ? c.danger : c.text3,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: Text(
                      t.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(color: c.text2),
                    ),
                  ),
                  if (detail != null && detail.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (t.startedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        ngStamp(context, t.startedAt!, seconds: true),
                        key: const ValueKey('ng-tool-time'),
                        style: NgType.caption.copyWith(color: c.textMuted),
                      ),
                    ),
                  if (t.durationSeconds != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        ngL.ng_release_chat_tool_seconds(
                          t.durationSeconds!.toStringAsFixed(1),
                        ),
                        style: NgType.caption.copyWith(color: c.textMuted),
                      ),
                    )
                  else if (t.startedAt != null &&
                      t.finishedAt != null &&
                      t.finishedAt!.isAfter(t.startedAt!))
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        ngL.ng_release_chat_tool_seconds(
                          (t.finishedAt!
                                      .difference(t.startedAt!)
                                      .inMilliseconds /
                                  1000)
                              .toStringAsFixed(1),
                        ),
                        style: NgType.caption.copyWith(color: c.textMuted),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (open) ...[
          if (t.input?.isNotEmpty ?? false) _codeBlock(c, t.input!),
          if (t.output?.isNotEmpty ?? false)
            _codeBlock(c, t.output!, full: t.fullLoaded),
          if (onShowAll != null)
            SelectionContainer.disabled(
              child: NgShowAllButton(
                onShowAll: onShowAll!,
                contentBytes: t.contentBytes,
                loading: t.loadingFull,
                error: t.fullLoadError,
              ),
            ),
          if (t.name == 'vision_analyze' || t.name == 'image_generate')
            SelectionContainer.disabled(
              child: InspectedImageTile(
                source: t.input ?? '',
                output: t.output,
              ),
            ),
        ],
      ],
    );
  }

  Widget _codeBlock(NgColors c, String text, {bool full = false}) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: c.well,
      borderRadius: BorderRadius.circular(NgRadii.sm),
    ),
    child: Text(
      !full && text.length > 4000 ? '${text.substring(0, 4000)}…' : text,
      style: NgType.code.copyWith(color: c.text2, fontSize: 11.5),
    ),
  );
}

/// What the agent is waiting on: approval, a question or a secret.
class _InputPanel extends StatefulWidget {
  const _InputPanel({
    super.key,
    required this.chat,
    required this.request,
    this.available = double.infinity,
    this.clarifyImagePicker,
  });
  final NgChatController chat;
  final NgInputRequest request;

  /// The chat body's height (keyboard already removed).
  final double available;

  final Future<List<XFile>> Function({required bool camera})?
  clarifyImagePicker;

  @override
  State<_InputPanel> createState() => _InputPanelState();
}

class _InputPanelState extends State<_InputPanel> with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _user = TextEditingController();
  final _imagePicker = ImagePicker();
  late List<Set<String>> _picked;
  late List<TextEditingController> _answers;
  late List<List<AttachmentDraft>> _clarifyImages;
  Future<void> _pendingClarifyWork = Future.value();
  bool _clarifyPreparing = false;
  bool _clarifySubmitting = false;
  String? _clarifyError;
  bool _appActive = true;
  bool _appBackgrounded = false;

  bool get _clarifyBusy => _clarifyPreparing || _clarifySubmitting;

  bool _stillOwnsClarify(NgInputRequest target) =>
      mounted &&
      !widget.chat.isDisposed &&
      identical(widget.request, target) &&
      identical(widget.chat.request, target) &&
      widget.chat.draftOwnerCurrent &&
      identical(
        widget.chat.gateway.openRequests[target.request.id]?.raw,
        target.request.raw,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reset();
    _scheduleApprovalReceipt();
  }

  @override
  void didUpdateWidget(covariant _InputPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ownerOrRequestChanged =
        oldWidget.request != widget.request ||
        oldWidget.request.request.id != widget.request.request.id ||
        !identical(oldWidget.request.request.raw, widget.request.request.raw) ||
        !identical(oldWidget.chat, widget.chat) ||
        !identical(oldWidget.chat.gateway, widget.chat.gateway);
    if (ownerOrRequestChanged) {
      final stale = [for (final list in _clarifyImages) ...list];
      if (stale.isNotEmpty) {
        unawaited(
          _cleanupClarifyImages(
            oldWidget.chat.attachmentService,
            stale,
            _pendingClarifyWork,
          ),
        );
      }
      for (final a in _answers) {
        a.dispose();
      }
      _text.clear();
      _user.clear();
      _reset();
      _scheduleApprovalReceipt();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    final backgrounded =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    final wasBackgrounded = _appBackgrounded;
    if (backgrounded) {
      _appBackgrounded = true;
      if (mounted && !wasBackgrounded) {
        releaseMobileFocusOnBackground(context);
      }
    } else if (_appActive) {
      _appBackgrounded = false;
    }
    if (_appActive) _scheduleApprovalReceipt();
  }

  void _scheduleApprovalReceipt() {
    final target = widget.request;
    if (target.kind != NgRequestKind.approval ||
        target.request.method != 'approval') {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(widget.request, target) ||
          !isWidgetRouteVisible(
            context,
            mounted: mounted,
            appActive: _appActive,
          )) {
        return;
      }
      unawaited(widget.chat.acknowledgeApprovalVisible(target));
    });
  }

  void _reset() {
    _picked = [for (final _ in widget.request.questions) <String>{}];
    _answers = [
      for (final _ in widget.request.questions) TextEditingController(),
    ];
    _clarifyImages = [
      for (final _ in widget.request.questions) <AttachmentDraft>[],
    ];
    _clarifyPreparing = false;
    _clarifySubmitting = false;
    _clarifyError = null;
  }

  Future<void> _cleanupClarifyImages(
    AttachmentDraftService service,
    List<AttachmentDraft> drafts,
    Future<void> pending,
  ) {
    return cleanupDraftThumbnails(
      service: service,
      drafts: drafts,
      cacheWidth: ngClarifyThumbnailCacheExtent,
      cacheHeight: ngClarifyThumbnailCacheExtent,
      pendingWork: pending,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final stale = [for (final list in _clarifyImages) ...list];
    if (stale.isNotEmpty) {
      unawaited(
        _cleanupClarifyImages(
          widget.chat.attachmentService,
          stale,
          _pendingClarifyWork,
        ),
      );
    }
    _text.dispose();
    _user.dispose();
    for (final a in _answers) {
      a.dispose();
    }
    super.dispose();
  }

  void _pickClarifyImages(int questionIndex, {bool camera = false}) {
    final target = widget.request;
    if (_clarifyBusy || !_stillOwnsClarify(target)) return;
    if (!widget.chat.canAttachToClarify(target)) {
      setState(() {
        _clarifyError = ngL.ng_gap_clarify_images_unsupported;
      });
      return;
    }
    setState(() {
      _clarifyPreparing = true;
      _clarifyError = null;
    });
    _pendingClarifyWork = _prepareClarifyImages(
      questionIndex: questionIndex,
      target: target,
      camera: camera,
    );
  }

  Future<void> _prepareClarifyImages({
    required int questionIndex,
    required NgInputRequest target,
    required bool camera,
  }) async {
    final ownerChat = widget.chat;
    final service = ownerChat.attachmentService;
    final bucket = _clarifyImages[questionIndex];
    try {
      final ownerKey =
          '${ownerChat.gateway.connection.id}:'
          '${ownerChat.gateway.profile ?? ''}:'
          '${target.request.id}:$questionIndex';
      final images = await ImagePickerRecoveryGuard.pickForClarification(
        owner: ownerKey,
        pick: () async {
          if (!_stillOwnsClarify(target)) return <XFile>[];
          final custom = widget.clarifyImagePicker;
          if (custom != null) {
            return custom(camera: camera);
          }
          if (camera) {
            final image = await _imagePicker.pickImage(
              source: ImageSource.camera,
              imageQuality: 75,
              maxWidth: 1600,
              maxHeight: 1600,
            );
            return image == null ? <XFile>[] : [image];
          }
          return _imagePicker.pickMultiImage(
            imageQuality: 75,
            maxWidth: 1600,
            maxHeight: 1600,
          );
        },
      );
      for (final image in images) {
        if (!_stillOwnsClarify(target)) return;
        final draft = await service.prepareImage(
          sourcePath: image.path,
          displayName: image.name,
          existingDrafts: bucket,
          mode: AttachmentDraftMode.remoteGateway,
        );
        if (!_stillOwnsClarify(target)) {
          await service.removeCachedFile(draft);
          return;
        }
        setState(() => bucket.add(draft));
      }
    } on AttachmentDraftException catch (error) {
      if (_stillOwnsClarify(target)) {
        setState(() => _clarifyError = error.message);
      }
    } on StateError {
      if (_stillOwnsClarify(target)) {
        setState(() => _clarifyError = ngL.ng_gap_clarify_picker_busy);
      }
    } catch (_) {
      if (_stillOwnsClarify(target)) {
        setState(() {
          _clarifyError =
              context.l10n.unable_to_prepare_this_image_try_another_one;
        });
      }
    } finally {
      if (mounted) setState(() => _clarifyPreparing = false);
    }
  }

  void _removeClarifyImage(int questionIndex, AttachmentDraft draft) {
    if (_clarifyBusy) return;
    final bucket = _clarifyImages[questionIndex];
    setState(() {
      bucket.remove(draft);
      _clarifyError = null;
    });
    unawaited(
      cleanupDraftThumbnails(
        service: widget.chat.attachmentService,
        drafts: [draft],
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
      ),
    );
  }

  void _submitClarify(NgInputRequest r) {
    if (_clarifyBusy || !_stillOwnsClarify(r)) return;
    final hasImages = _clarifyImages.any((list) => list.isNotEmpty);
    if (!hasImages) {
      _done(
        widget.chat.answerClarify([
          for (var i = 0; i < r.questions.length; i++)
            _answers[i].text.trim().isNotEmpty
                ? [_answers[i].text.trim()]
                : _picked[i].toList(),
        ]),
      );
      return;
    }
    if (!widget.chat.canAttachToClarify(r)) {
      setState(() {
        _clarifyError = ngL.ng_gap_clarify_images_unsupported;
      });
      return;
    }
    setState(() {
      _clarifySubmitting = true;
      _clarifyError = null;
    });
    _pendingClarifyWork = _uploadAndAnswerClarify(r);
  }

  Future<void> _uploadAndAnswerClarify(NgInputRequest target) async {
    final ownerChat = widget.chat;
    final service = ownerChat.attachmentService;
    try {
      final finalAnswers = <List<String>>[];
      for (var i = 0; i < target.questions.length; i++) {
        final typed = _answers[i].text.trim();
        final picked = _picked[i].toList();
        final images = _clarifyImages[i];
        if (images.isEmpty) {
          finalAnswers.add(typed.isNotEmpty ? [typed] : picked);
          continue;
        }
        late List<String> uploadedRefs;
        try {
          await AttachmentDraftSendCoordinator(service).uploadThenSubmit(
            drafts: images,
            retainUploadedFiles: true,
            upload: ({required draft, required dataUrl}) {
              if (!_stillOwnsClarify(target) ||
                  !ownerChat.canAttachToClarify(target)) {
                throw StateError(ngL.ng_gap_clarify_request_expired);
              }
              return ownerChat.attachToClarify(
                target: target,
                draft: draft,
                dataUrl: dataUrl,
              );
            },
            onChanged: (_) {
              if (_stillOwnsClarify(target)) setState(() {});
            },
            submitPrompt: (refs) async {
              uploadedRefs = refs;
            },
          );
        } finally {
          final uploaded = [
            for (final draft in images)
              if (draft.status == AttachmentDraftStatus.attached) draft,
          ];
          if (uploaded.isNotEmpty) {
            await cleanupDraftThumbnails(
              service: service,
              drafts: uploaded,
              cacheWidth: ngClarifyThumbnailCacheExtent,
              cacheHeight: ngClarifyThumbnailCacheExtent,
            );
          }
        }
        final textAnswer = typed.isNotEmpty ? typed : picked.join(', ');
        finalAnswers.add([
          [if (textAnswer.isNotEmpty) textAnswer, ...uploadedRefs].join('\n\n'),
        ]);
      }
      if (!_stillOwnsClarify(target)) {
        if (mounted) {
          setState(() {
            _clarifySubmitting = false;
            _clarifyError = ngL.ng_gap_clarify_request_expired;
          });
        }
        return;
      }
      final ok = ownerChat.answerClarify(finalAnswers);
      if (!ok && mounted) {
        setState(() {
          _clarifySubmitting = false;
          _clarifyError = ngL.ng_the_gateway_connection_dropped_try_again;
        });
      }
    } catch (_) {
      if (_stillOwnsClarify(target)) {
        setState(() {
          _clarifySubmitting = false;
          _clarifyError = ngL.ng_gap_clarify_image_upload_failed;
        });
      } else if (mounted) {
        setState(() {
          _clarifySubmitting = false;
        });
      }
    }
  }

  void _done(bool ok) {
    if (!ok && mounted) {
      ngToast(context, ngL.ng_the_gateway_connection_dropped_try_again);
    }
  }

  static String _choiceLabel(String choice) => switch (choice) {
    'once' => ngL.ng_allow_once,
    'session' => ngL.ng_allow_for_this_chat,
    'always' => ngL.ng_always_allow,
    'deny' => ngL.ng_deny,
    _ => choice,
  };

  Widget _choiceChild(String choice) {
    final grant = widget.request.request.params['kind']?.toString();
    final sandboxGrant = grant == 'access' || grant == 'network';
    if (choice != 'once' || !sandboxGrant) {
      return Text(_choiceLabel(choice));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_choiceLabel(choice)),
        Text(ngL.ng_allow_until_sandbox_off),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final r = widget.request;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(NgRadii.xl),
          border: Border.all(color: c.accent.withValues(alpha: 0.5)),
        ),
        // A share of the space above the keyboard, so the answer field
        // stays in sight while typing.
        constraints: BoxConstraints(
          maxHeight: ngAboveComposerMaxHeight(
            context,
            available: widget.available,
            fraction: 0.6,
          ),
        ),
        // The question scrolls; its buttons stay in sight under it.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.pan_tool_alt, size: 18, color: c.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.title,
                            style: NgType.heading.copyWith(color: c.text),
                          ),
                        ),
                      ],
                    ),
                    if (r.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        r.body,
                        style: NgType.bodySmall.copyWith(color: c.text2),
                      ),
                    ],
                    if (r.command != null && r.command!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.well,
                          borderRadius: BorderRadius.circular(NgRadii.sm),
                        ),
                        child: SelectableText(
                          r.command!,
                          style: NgType.code.copyWith(color: c.text),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ..._body(c, r),
                  ],
                ),
              ),
            ),
            ?_actions(c, r),
          ],
        ),
      ),
    );
  }

  /// The clarify card's Skip and Answer, kept below the scrolling questions
  /// so long options never push them out of sight.
  Widget? _actions(NgColors c, NgInputRequest r) {
    if (r.kind != NgRequestKind.clarify) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Marks where the scrolling questions end.
        Divider(height: 1, thickness: 1, color: c.stroke),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton(
              key: const ValueKey('clarify-skip'),
              onPressed: _clarifyBusy
                  ? null
                  : () => _done(widget.chat.cancelClarify()),
              child: Text(ngL.ng_skip),
            ),
            const Spacer(),
            FilledButton(
              key: const ValueKey('clarify-answer'),
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                shape: const StadiumBorder(),
              ),
              onPressed: _clarifyBusy ? null : () => _submitClarify(r),
              child: _clarifySubmitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(ngL.ng_answer),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _body(NgColors c, NgInputRequest r) {
    switch (r.kind) {
      case NgRequestKind.setupBeat:
        // Drawn by SetupBeatCard instead of this panel.
        return const [];
      case NgRequestKind.approval:
        return [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in r.choices)
                choice == 'deny'
                    ? OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.danger,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () =>
                            _done(widget.chat.answerApproval(choice)),
                        child: _choiceChild(choice),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: choice == 'once'
                              ? c.accent
                              : c.surface3,
                          foregroundColor: choice == 'once'
                              ? c.onAccent
                              : c.text,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () =>
                            _done(widget.chat.answerApproval(choice)),
                        child: _choiceChild(choice),
                      ),
            ],
          ),
        ];
      case NgRequestKind.clarify:
        final canAttach = widget.chat.canAttachToClarify(r);
        return [
          for (var i = 0; i < r.questions.length; i++) ...[
            if (r.questions.length > 1 || r.questions[i].question.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  r.questions[i].question,
                  style: NgType.label.copyWith(color: c.text),
                ),
              ),
            // One full-width row per option: long wording wraps onto as many
            // lines as it needs instead of being cut off.
            for (final (j, choice) in r.questions[i].choices.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ClarifyChoice(
                  key: ValueKey('clarify-choice-$i-$j'),
                  label: choice,
                  selected: _picked[i].contains(choice),
                  multiSelect: r.questions[i].multiSelect,
                  onTap: _clarifyBusy
                      ? null
                      : () => setState(() {
                          _clarifyError = null;
                          final on = !_picked[i].contains(choice);
                          if (!r.questions[i].multiSelect) _picked[i].clear();
                          on
                              ? _picked[i].add(choice)
                              : _picked[i].remove(choice);
                        }),
                ),
              ),
            const SizedBox(height: 8),
            NgField(
              controller: _answers[i],
              hint: r.questions[i].choices.isEmpty
                  ? ngL.ng_your_answer
                  : ngL.ng_or_type_an_answer,
            ),
            if (canAttach || _clarifyImages[i].isNotEmpty) ...[
              const SizedBox(height: 6),
              if (canAttach)
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      key: ValueKey('ng-clarify-choose-images-$i'),
                      onPressed:
                          _clarifyBusy ||
                              _clarifyImages[i].length >=
                                  maxRemoteAttachmentDrafts
                          ? null
                          : () => _pickClarifyImages(i),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(context.l10n.choose_images),
                    ),
                    TextButton.icon(
                      key: ValueKey('ng-clarify-take-photo-$i'),
                      onPressed:
                          _clarifyBusy ||
                              _clarifyImages[i].length >=
                                  maxRemoteAttachmentDrafts
                          ? null
                          : () => _pickClarifyImages(i, camera: true),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: Text(context.l10n.take_photo),
                    ),
                  ],
                ),
              for (final image in _clarifyImages[i])
                Padding(
                  key: ValueKey('ng-clarify-image-$i-${image.id}'),
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      if (image.status == AttachmentDraftStatus.ready ||
                          image.status == AttachmentDraftStatus.failed)
                        Image(
                          image: draftThumbnailImageProvider(
                            image.cachedPath,
                            cacheWidth: ngClarifyThumbnailCacheExtent,
                            cacheHeight: ngClarifyThumbnailCacheExtent,
                          ),
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.image_outlined),
                        )
                      else if (image.status == AttachmentDraftStatus.uploading)
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        const Icon(Icons.check_circle_outline, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          image.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      ),
                      IconButton(
                        key: ValueKey('ng-clarify-remove-$i-${image.id}'),
                        tooltip: context.l10n.remove_attachment,
                        onPressed: _clarifyBusy
                            ? null
                            : () => _removeClarifyImage(i, image),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 12),
          ],
          if (_clarifyPreparing) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
          ],
          if (_clarifyError != null) ...[
            Text(
              _clarifyError!,
              key: const ValueKey('ng-clarify-error'),
              style: NgType.caption.copyWith(color: c.danger),
            ),
            const SizedBox(height: 8),
          ],
        ];
      case NgRequestKind.secret:
        return [
          NgField(controller: _text, obscure: r.masked, autofocus: true),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: () => _done(widget.chat.answerValue('')),
                child: Text(ngL.ng_cancel),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => _done(widget.chat.answerValue(_text.text)),
                child: Text(ngL.ng_send),
              ),
            ],
          ),
        ];
      case NgRequestKind.saveLogin:
        return [
          NgField(controller: _user, label: ngL.ng_username_or_email),
          const SizedBox(height: 10),
          NgField(controller: _text, label: ngL.ng_password, obscure: true),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: () => _done(widget.chat.answerSaveLogin('', '')),
                child: Text(ngL.ng_not_now),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => _done(
                  widget.chat.answerSaveLogin(_user.text.trim(), _text.text),
                ),
                child: Text(ngL.ng_save),
              ),
            ],
          ),
        ];
    }
  }
}

/// One clarify option: the whole width of the card, its wording wrapped onto
/// as many lines as it needs, with a radio (one answer) or a tick box (several).
class _ClarifyChoice extends StatelessWidget {
  const _ClarifyChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.multiSelect,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool multiSelect;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final icon = multiSelect
        ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
        : (selected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accent.withValues(alpha: 0.14) : c.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NgRadii.md),
          side: BorderSide(
            color: selected ? c.accent : c.stroke,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      icon,
                      size: 18,
                      color: selected ? c.accent : c.text3,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      softWrap: true,
                      style: NgType.bodySmall.copyWith(
                        color: c.text,
                        fontWeight: selected ? FontWeight.w600 : null,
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
  }
}

class _NoListenable implements Listenable {
  const _NoListenable();
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}
