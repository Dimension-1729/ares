part of 'chat_controller.dart';

/// A separate, explicitly requested bot turn. Never watches a canonical Bot
/// Chat: the only transcript admitted here is the dedicated session we minted.
class NgInlineBotItem extends NgItem {
  NgInlineBotItem({
    required this.id,
    required this.submission,
    required this.prompt,
    required this.profile,
    required this.time,
    this.session,
    this.phase = 'planned',
    this.sharedMode = false,
    this.sourceSubmission,
  }) : super('inline-bot:$id');

  final String id;
  final String submission;
  final String prompt;
  final Map<String, dynamic> profile;
  final DateTime time;
  String? session;
  String phase;
  NgChatController? chat;
  NextGenGateway? gateway;
  Uint8List? picture;
  String? failure;
  final bool sharedMode;
  String? sourceSubmission;
  NgBridgeJob? sharedJob;
  bool sharedAuthorized = false;

  BotRosterProfile get bot => BotRosterProfile.fromJson(profile);
  AgentActivity get activity => chat?.hasOpenRequest == true
      ? AgentActivity.waiting
      : phase == 'creating' ||
            phase == 'submitting' ||
            (sharedMode &&
                const {
                  'planned',
                  'waiting_source',
                  'prepared',
                  'ready',
                  'admitting',
                  'admitted',
                }.contains(phase)) ||
            chat?.running == true
      ? AgentActivity.working
      : failure != null || chat?.lastTurnFailed == true
      ? AgentActivity.error
      : AgentActivity.idle;

  Map<String, dynamic> toJson() => {
    'id': id,
    'submission': submission,
    'prompt': prompt,
    'profile': profile,
    'time': time.toIso8601String(),
    'session': session,
    'phase': phase,
  };
}

/// Local write-ahead correlation. Reopen is READ ONLY: an interrupted create,
/// a lost admission ACK or a prepared-but-unsent child never auto-runs again.
/// Only a fresh user send can create more turns. Existing children keep their
/// original IDs, profile and dedicated session, even if the roster changes.
class _InlineBotTurns {
  _InlineBotTurns(this.owner)
    : _activityBoard = NgAgentActivityFeed.boardForConnection(
        owner.gateway.connection,
      ) {
    ConnectionMutationBarrier.addListener(_accountChanged);
  }
  void _accountChanged() {
    if (!owner.draftOwnerCurrent) dispose();
  }

  void parentFailed(String submission) {
    for (final entry in entries.where(
      (e) => e.submission == submission && e.phase == 'planned',
    )) {
      entry.failure = ngL.received_outcome_unknown;
      if (entry.sharedMode) entry.phase = 'held_unknown';
      _report(entry);
    }
  }

  final NgChatController owner;
  final AgentActivityBoard _activityBoard;
  void _report(NgInlineBotItem entry) {
    if (!current) return;
    final activity = entry.activity;
    _activityBoard.reportSource(
      entry.bot.name,
      source: entry,
      running: activity == AgentActivity.working,
      waiting: activity == AgentActivity.waiting,
      failed: activity == AgentActivity.error,
    );
  }

  late final shared = _SharedBotTurns(this);
  final entries = <NgInlineBotItem>[];
  Future<void>? _loading;
  String? _key;
  bool _closed = false;
  final _lease = Object();
  static final _leases = <String, Object>{};

  bool get current =>
      !_closed &&
      !owner._disposed &&
      owner.draftOwnerCurrent &&
      (_key == null ||
          (_scopeKey() == _key && identical(_leases[_key], _lease)));

  String _scopeKey() {
    // Reuse Ares's existing credential/configuration recovery fingerprint;
    // never store a token or allow another account at the same host to adopt it.
    final scope = [
      owner.gateway.draftPresentation.recoveryScope,
      owner.gateway.connection.id,
      owner.gateway.profile,
      owner.storedId,
    ];
    return 'ares.inline-bots.v1.${base64Url.encode(utf8.encode(jsonEncode(scope)))}';
  }

  Future<void> restore() => _loading ??= _restoreAll();
  Future<void> _restoreAll() async {
    await _restore();
    if (current && !owner.inlineBotChild && owner.dispatchInlineBotMentions) {
      await shared.open();
    }
  }

  Future<void> _restore() async {
    if (owner.storedId == null ||
        owner.inlineBotChild ||
        !owner.dispatchInlineBotMentions ||
        !current) {
      return;
    }
    _key = _scopeKey();
    _leases[_key!] = _lease;
    final prefs = await SharedPreferences.getInstance();
    if (!current) return;
    final raw = prefs.getString(_key!);
    if (raw == null) return;
    try {
      final saved = jsonDecode(raw);
      if (saved is! List) return;
      final seen = <String>{};
      for (final row in saved.whereType<Map>()) {
        if (row['id'] is! String ||
            row['submission'] is! String ||
            row['prompt'] is! String ||
            row['profile'] is! Map ||
            row['phase'] is! String ||
            row['time'] is! String) {
          continue;
        }
        final profile = Map<String, dynamic>.from(row['profile'] as Map);
        // The same allowlist as live mention dispatch; foreign/invalid records
        // cannot open a profile simply because local storage named it.
        final matches = resolveAgentMentionProfiles('@${profile['name']}', {
          'profiles': [profile],
        }, activeProfile: owner.gateway.profile ?? 'default');
        if (matches.length != 1 || !seen.add(row['id'] as String)) continue;
        final time = DateTime.tryParse(row['time'] as String);
        if (time == null) continue;
        final entry = NgInlineBotItem(
          id: row['id'] as String,
          submission: row['submission'] as String,
          prompt: row['prompt'] as String,
          profile: profile,
          time: time,
          session: row['session'] is String ? row['session'] as String : null,
          phase: row['phase'] as String,
        );
        entries.add(entry);
      }
      if (entries.isEmpty) return;
      // Revalidate the current local roster before attaching ANY saved child.
      final roster = await owner.gateway.call('profiles.list', const {
        'include_sessions': false,
      });
      if (!current) return;
      await Future.wait(
        entries.map((entry) async {
          final allowed = resolveAgentMentionProfiles(
            '@${entry.profile['name']}',
            roster,
            activeProfile: owner.gateway.profile ?? 'default',
          );
          if (allowed.length != 1 ||
              allowed.single['name'] != entry.profile['name'] ||
              entry.session == null ||
              entry.session!.isEmpty) {
            entry.failure = ngL.received_outcome_unknown;
            return;
          }
          entry.profile.addAll(allowed.single);
          await _attach(entry, reopen: true);
          if (!current) return;
          if (entry.phase != 'admitted') {
            entry.failure = ngL.received_outcome_unknown;
          }
        }),
      );
    } catch (_) {
      for (final entry in entries) {
        entry.failure = ngL.received_outcome_unknown;
      }
    }
    if (current) owner._changedNow();
  }

  Future<void> _saving = Future<void>.value();
  Future<void> _save() {
    final next = _saving.catchError((Object _) {}).then((_) => _write());
    _saving = next;
    return next;
  }

  Future<void> _write() async {
    if (!current || _key == null) throw const AgentMentionResolutionException();
    final prefs = await SharedPreferences.getInstance();
    if (!current) throw const AgentMentionResolutionException();
    final ok = await prefs.setString(
      _key!,
      jsonEncode(
        entries
            .where((entry) => !entry.sharedMode)
            .map((e) => e.toJson())
            .toList(),
      ),
    );
    if (!ok || !current) throw const AgentMentionResolutionException();
  }

  Future<String> prepare(
    String submission,
    String prompt,
    List<Map<String, dynamic>> profiles,
  ) async {
    await restore();
    await shared.open();
    if (!current) throw const AgentMentionResolutionException();
    if (profiles.isNotEmpty &&
        await shared.freeze(submission, prompt, profiles) ==
            NgBotTurnMode.serverShared) {
      await shared.requireReady(profiles);
      if (!current) throw const NgBridgeException(NgBridgeFailure.stale);
      if (!entries.any((e) => e.sharedMode && e.submission == submission)) {
        for (final profile in profiles) {
          entries.add(
            NgInlineBotItem(
              id: 'shared-pending:$submission:${profile['name']}',
              submission: submission,
              prompt: prompt,
              profile: Map.of(profile),
              time: DateTime.now(),
              sharedMode: true,
              sourceSubmission:
                  shared._intents[submission]?['source'] as String?,
            ),
          );
        }
      }
      return '$prompt\n\n[Ares inline bot turns: the user requested independent server-owned turns for ${profiles.map((p) => p['name']).join(', ')}. Their attributed public history and eligible attachments are shared separately after this source admission. Answer independently with this chat’s selected model; do not contact, delegate to or speak for these agents. Their replies are separate and are not inserted into your context.]';
    }
    final existing = entries
        .where((e) => !e.sharedMode && e.submission == submission)
        .toList();
    if (existing.any((e) => e.prompt != prompt)) {
      throw const AgentMentionResolutionException();
    }
    if (existing.isEmpty) {
      for (final profile in profiles) {
        entries.add(
          NgInlineBotItem(
            id: const Uuid().v4(),
            submission: submission,
            prompt: prompt,
            profile: Map.of(profile),
            time: DateTime.now(),
          ),
        );
      }
    }
    if (entries.any((e) => e.submission == submission)) await _save();
    final targets = entries
        .where((e) => e.submission == submission)
        .map((e) => e.profile['name'])
        .join(', ');
    if (targets.isEmpty) return prompt;
    return '$prompt\n\n[Ares inline bot turns: the user explicitly requested separate turns for agent profiles $targets. Ares dispatches those turns after this prompt is accepted. Do not contact these agents with message_agent, delegation tools or shell commands, and do not claim to speak for them. Answer independently using this chat’s selected model. Their replies appear separately in this chat.]';
  }

  Future<void> launch(String submission) async {
    if (!current) return;
    if (shared.sharedIntent(submission)) {
      await shared.stage(submission);
      return;
    }
    final pending = entries
        .where((e) => e.submission == submission && e.phase == 'planned')
        .toList();
    if (pending.isEmpty) return;
    final binding = owner._bindingEpoch;
    final socket = owner.gateway.socket;
    final epoch = socket?.socketEpoch;
    Map<String, dynamic> roster;
    try {
      roster = await owner.gateway.call('profiles.list', const {
        'include_sessions': false,
      });
    } catch (_) {
      for (final entry in pending) {
        entry.phase = 'unknown';
        entry.failure = ngL.received_outcome_unknown;
      }
      if (current) owner._changedNow();
      return;
    }
    if (!current) return;
    final sourceRuntime = owner.runtimeId;
    final sourceStored = owner.storedId;
    bool owns() =>
        current &&
        binding == owner._bindingEpoch &&
        owner.runtimeId == sourceRuntime &&
        owner.storedId == sourceStored &&
        identical(socket, owner.gateway.socket) &&
        epoch == socket?.socketEpoch;
    await Future.wait(
      entries.where((e) => e.submission == submission && e.phase == 'planned').map((
        entry,
      ) async {
        // Reserve synchronously, before either sibling or a repeated send yields.
        entry.phase = 'creating';
        entry.failure = null;
        try {
          final allowed = resolveAgentMentionProfiles(
            '@${entry.profile['name']}',
            roster,
            activeProfile: owner.gateway.profile ?? 'default',
          );
          if (allowed.length != 1 ||
              allowed.single['name'] != entry.profile['name']) {
            entry.phase = 'unknown';
            entry.failure = ngL.received_outcome_unknown;
            await _save();
            return;
          }
          await _save();
          if (!owns()) return;
          await _attach(entry, reopen: false, owns: owns);
          if (!owns() || entry.chat == null) return;
          // Persist the exact session BEFORE the paid send. A crash here is held,
          // never interpreted as permission to replay or create a replacement.
          entry.session = entry.chat!.storedId;
          entry.phase = 'submitting';
          await _save();
          if (!owns()) return;
          final accepted = await entry.chat!.send(
            '${entry.prompt}\n\n[Ares inline bot turn: answer the user directly as agent profile ${entry.profile['name']}. Other tagged agents have their own separate turns; do not contact or delegate to them. This turn receives the user’s text only, not the original chat’s attachments or earlier history.]',
            submissionId: entry.id,
            display: entry.prompt,
          );
          if (!owns()) return;
          entry.phase = accepted ? 'admitted' : 'unknown';
          if (!accepted) entry.failure = ngL.received_outcome_unknown;
          await _save();
        } catch (_) {
          if (current) {
            entry.phase = 'unknown';
            entry.failure = ngL.received_outcome_unknown;
            try {
              await _save();
            } catch (_) {
              /* WAL is deliberately left held. */
            }
          }
        } finally {
          if (current &&
              !owns() &&
              (entry.phase == 'creating' || entry.phase == 'submitting')) {
            entry.phase = 'unknown';
            entry.failure = ngL.received_outcome_unknown;
            try {
              await _save();
            } catch (_) {
              /* Keep the previous held WAL. */
            }
          }
          if (current) {
            owner.gateway.noteChatActivityChanged();
            owner._changedNow();
          }
        }
      }),
    );
  }

  Future<void> _attach(
    NgInlineBotItem entry, {
    required bool reopen,
    bool Function()? owns,
  }) async {
    if (!current || (owns != null && !owns())) return;
    final gateway = NextGenGateway(
      owner.gateway.connection.copyWith(
        gatewayProfile: entry.profile['name'] as String,
      ),
    );
    entry.gateway = gateway;
    final child = NgChatController(
      gateway,
      sessionId: entry.session,
      title: 'Ares inline ${entry.id}',
      inlineBotChild: true,
      sendOwnerIdentity: entry.sharedMode ? () => shared.focusIdentity : null,
      receiveOwner: () => current,
      sendOwner: () =>
          current &&
          (entry.sharedMode
              ? entry.sharedAuthorized &&
                    shared.visible &&
                    owner.transcriptItems.contains(entry)
              : (entry.phase == 'admitted' || owns == null || owns())),
    );
    entry.chat = child;
    child.addListener(() {
      if (!current) return;
      _report(entry);
      owner.gateway.noteChatActivityChanged();
      owner._changed();
    });
    if (reopen) {
      await child.open();
    } else {
      await child._ensureSession();
    }
    if (!current) return;
    if (entry.bot.hasAvatar) unawaited(_avatar(entry));
  }

  Future<void> _avatar(NgInlineBotItem entry) async {
    try {
      final raw = await owner.gateway.call('profiles.get_asset', {
        'name': entry.profile['name'],
        'asset': 'avatar',
      });
      if (!current || raw['found'] != true) return;
      entry.picture = DisplayThumbnail.decode(raw['data'] as String?);
      owner._changed();
    } catch (_) {
      /* The shared face renders the profile look without a picture. */
    }
  }

  /// Already-admitted work is stopped best-effort on destruction; queued or
  /// uncreated work is fenced synchronously. Reopen only observes its outcome.
  Future<void> shutdown = Future<void>.value();
  void dispose() {
    if (_closed) return;
    _closed = true;
    shared.dispose();
    ConnectionMutationBarrier.removeListener(_accountChanged);
    if (identical(_leases[_key], _lease)) _leases.remove(_key);
    final closing = <Future<void>>[];
    for (final entry in entries) {
      _activityBoard.closeSource(entry.bot.name, source: entry);
      final child = entry.chat;
      final gateway = entry.gateway;
      if (child == null) {
        gateway?.dispose();
        continue;
      }
      final stopping = !entry.sharedMode && child.running
          ? child.stop()
          : Future<void>.value();
      child.dispose();
      closing.add(
        stopping
            .timeout(const Duration(seconds: 5))
            .catchError((Object _) {})
            .whenComplete(() => gateway?.dispose()),
      );
    }
    shutdown = Future.wait(closing);
  }
}
