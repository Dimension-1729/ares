part of 'chat_controller.dart';

NgBridgeException _asBridgeFailure(Object cause) {
  if (cause is NgBridgeException) return cause;
  if (cause is JsonRpcError) {
    final reason = cause.reason;
    return NgBridgeException(
      cause.code == -32601
          ? NgBridgeFailure.unsupported
          : NgBridgeFailure.refused,
      reason != null && RegExp(r'^[A-Za-z0-9_.:-]{1,160}$').hasMatch(reason)
          ? reason
          : null,
    );
  }
  return const NgBridgeException(NgBridgeFailure.unknown);
}

/// Device-local mode/intent WAL, but authoritative jobs and child links are server-owned.
/// Reconnect/open only read. They never retry stage, submit, or create a bot child.
final class _SharedBotTurns {
  _SharedBotTurns(this.parent);
  final _InlineBotTurns parent;
  NgChatController get owner => parent.owner;
  NgBotTurnMode mode = NgBotTurnMode.legacyLocal;
  NgBridgeDescription? description;
  NgBridgeException? error;
  bool visible = false;
  bool _hasBeenVisible = false;
  Object focusIdentity = Object();
  final viewIdentity = ValueNotifier<Object?>(null);
  bool _closed = false;
  bool _opened = false;
  bool _journalInvalid = false;
  Future<void>? _refreshing;
  bool _dirty = false;
  int _generation = 0;
  final _intents = <String, Map<String, dynamic>>{};
  final _jobs = <String, NgBridgeJob>{};
  final _attaching = <String>{};
  Timer? _poll;
  StreamSubscription<dynamic>? _events;
  StreamSubscription<void>? _reconnect;
  Future<void> _saving = Future<void>.value();

  bool get current =>
      !_closed &&
      parent.current &&
      !owner.inlineBotChild &&
      owner.dispatchInlineBotMentions;
  String get _profileKey => base64Url.encode(
    utf8.encode(
      jsonEncode([
        owner.gateway.draftPresentation.recoveryScope,
        owner.gateway.connection.id,
        owner.gateway.profile,
      ]),
    ),
  );
  String get _intentKey => 'ares.shared-bots.intent.v1.${parent._scopeKey()}';
  String get _modeKey => 'ares.shared-bots.mode.v1.$_profileKey';

  bool Function() _lease() {
    final scope = parent._scopeKey();
    final binding = owner._bindingEpoch;
    final socket = owner.gateway.socket;
    final epoch = socket?.socketEpoch;
    return () =>
        current &&
        scope == parent._scopeKey() &&
        binding == owner._bindingEpoch &&
        identical(socket, owner.gateway.socket) &&
        epoch == socket?.socketEpoch;
  }

  NgSharedChatBridge _client({bool Function()? maySend}) {
    final id = owner.storedId;
    if (id == null || !current) {
      throw const NgBridgeException(NgBridgeFailure.stale);
    }
    final lease = _lease();
    bool owns() => lease() && maySend?.call() != false;
    return NgSharedChatBridge(
      (method, params) =>
          owner.gateway.callGuarded(method, params, maySend: owns),
      id,
      owns: owns,
    );
  }

  Future<void> open() async {
    if (!current || owner.storedId == null) return;
    if (!_opened) {
      _opened = true;
      final owns = _lease();
      final prefs = await SharedPreferences.getInstance();
      if (!owns()) {
        _opened = false;
        return;
      }
      mode = prefs.getString(_modeKey) == NgBotTurnMode.serverShared.name
          ? NgBotTurnMode.serverShared
          : NgBotTurnMode.legacyLocal;
      try {
        final raw = prefs.getString(_intentKey);
        final rows = raw == null ? const [] : jsonDecode(raw);
        if (rows is! List || rows.length > 4096) {
          throw const FormatException('invalid intent journal');
        }
        for (final row in rows) {
          if (row is! Map ||
              row['logical'] is! String ||
              !NgBotTurnMode.values.any((mode) => mode.name == row['mode']) ||
              row['stage'] is! String ||
              row['phase'] is! String ||
              row['prompt'] is! String ||
              row['targets'] is! List ||
              (row['targets'] as List).any((target) => target is! String) ||
              (row['source'] != null && row['source'] is! String)) {
            throw const FormatException('invalid intent journal');
          }
          _intents[row['logical'] as String] = Map<String, dynamic>.from(row);
        }
      } catch (_) {
        _journalInvalid =
            true; // unknown original mode must never become a local paid fallback
      }
      _events = owner.gateway.events.listen((event) {
        if (event.type == 'chat.bridge.changed' &&
            (event.sessionId == owner.storedId ||
                event.sessionId == owner.runtimeId)) {
          if (visible) {
            unawaited(refresh());
          } else {
            _dirty = true;
          }
        }
      });
      _reconnect = owner.gateway.reconnected.listen((_) {
        description = null;
        if (visible) {
          unawaited(refresh());
        } else {
          _dirty = true;
        }
      });
      _updatePolling();
    }
    await refresh();
  }

  Future<void> observeFocusedControls() async {
    final focus = focusIdentity;
    await refresh();
    for (final entry in parent.entries.toList()) {
      if (!current || !visible || !identical(focus, focusIdentity)) return;
      final child = entry.chat;
      if (!entry.sharedMode ||
          !entry.sharedAuthorized ||
          child == null ||
          !owner.transcriptItems.contains(entry) ||
          !(child.running ||
              child.hasOpenRequest ||
              const {'admitting', 'admitted'}.contains(entry.phase))) {
        continue;
      }
      // Re-read questions/approvals after a queued answer was fenced, or another
      // device settled one while hidden. Existing exact session; never submit/create.
      try {
        await child.open();
      } catch (_) {
        /* normal child status exposes read failures */
      }
    }
  }

  void _updatePolling() {
    _poll?.cancel();
    _poll = null;
    if (current && visible && description?.supportsShared == true) {
      _poll = Timer.periodic(const Duration(seconds: 3), (_) {
        if (current && visible) unawaited(refresh());
      });
    }
  }

  Future<void> _save() {
    final owns = _lease();
    final key = _intentKey;
    final encoded = jsonEncode(_intents.values.toList());
    return _saving = _saving.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
      if (!await prefs.setString(key, encoded)) {
        throw const NgBridgeException(NgBridgeFailure.unknown);
      }
      if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    });
  }

  Future<void> chooseMode(NgBotTurnMode selected) async {
    final owns = _lease();
    final key = _modeKey;
    final prefs = await SharedPreferences.getInstance();
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    if (!await prefs.setString(key, selected.name)) {
      throw const NgBridgeException(NgBridgeFailure.unknown);
    }
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    mode = selected;
    owner._changedNow();
  }

  Future<NgBridgeDescription> describe() async {
    final owns = _lease();
    final result = await _client().describe();
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    description = result;
    _updatePolling();
    error = null;
    return result;
  }

  Future<void> configure(List<String> targets, {required bool enabled}) async {
    final owns = _lease();
    final saved = await _client().configure(targets, enabled: enabled);
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    final actual = await describe();
    if (saved.enabled != enabled ||
        actual.enabled != enabled ||
        !setEquals(actual.settings.targets.toSet(), targets.toSet())) {
      throw const NgBridgeException(NgBridgeFailure.invalid);
    }
    // runtime.describe has NO profile params and its cache is socket-scoped.
    // Read it fresh for host readiness, but the source-session description above
    // is the authority for this profile's enabled state and consent allowlist.
    final socket = owner.gateway.socket;
    if (socket == null) throw const NgBridgeException(NgBridgeFailure.unknown);
    final runtime = await socket.sendGuarded(
      'runtime.describe',
      const {},
      includeProfile: false,
      maySend: owns,
    );
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    final result = runtime['result'];
    if (result is! Map ||
        result['capabilities'] is! List ||
        (result['capabilities'] as List).any((cap) => cap is! String)) {
      throw const NgBridgeException(NgBridgeFailure.invalid);
    }
    owner._changedNow();
  }

  Future<NgBotTurnMode> freeze(
    String logical,
    String prompt,
    List<Map<String, dynamic>> profiles,
  ) async {
    if (_journalInvalid) {
      throw const NgBridgeException(
        NgBridgeFailure.unknown,
        'local_intent_unreadable',
      );
    }
    final old = _intents[logical];
    if (old != null) {
      if (old['prompt'] != prompt ||
          !listEquals(
            (old['targets'] as List).cast<String>(),
            profiles.map((p) => p['name'] as String).toList(),
          )) {
        throw const NgBridgeException(NgBridgeFailure.invalid);
      }
      return old['mode'] == NgBotTurnMode.serverShared.name
          ? NgBotTurnMode.serverShared
          : NgBotTurnMode.legacyLocal;
    }
    final selected =
        parent.entries.any(
          (e) =>
              e.sharedMode &&
              (e.sourceSubmission == logical || e.submission == logical),
        )
        ? NgBotTurnMode.serverShared
        : parent.entries.any((e) => !e.sharedMode && e.submission == logical)
        ? NgBotTurnMode.legacyLocal
        : mode;
    _intents[logical] = {
      'logical': logical,
      'mode': selected.name,
      'stage': const Uuid().v4(),
      'phase': 'planned',
      'targets': profiles.map((p) => p['name'] as String).toList(),
      'prompt': prompt,
    };
    await _save(); // chosen transport exists BEFORE upload/parent/model submission
    return selected;
  }

  Future<void> requireReady(List<Map<String, dynamic>> profiles) async {
    final owns = _lease();
    if (!owner.gateway.sessionAuthority) {
      throw const NgBridgeException(NgBridgeFailure.unsupported);
    }
    final actual =
        await describe(); // describe works while disabled; do not gate setup on capability
    if (!actual.supportsShared ||
        !actual.enabled ||
        !profiles.every((p) => actual.settings.targets.contains(p['name']))) {
      throw const NgBridgeException(
        NgBridgeFailure.refused,
        'sharing_not_enabled',
      );
    }
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    // Source-scoped v1 negotiation is stronger than a host/default-profile flag.
  }

  bool sharedIntent(String logical) =>
      _intents[logical]?['mode'] == NgBotTurnMode.serverShared.name;

  Future<void> bindSubmission(
    String logical,
    String source, {
    bool adopted = false,
  }) async {
    final intent = _intents[logical];
    if (intent == null) return;
    if ((adopted && intent['source'] == null) ||
        _intents.values.any(
          (other) => other['logical'] != logical && other['source'] == source,
        )) {
      throw const NgBridgeException(
        NgBridgeFailure.refused,
        'source_intent_unverified',
      );
    }
    if (intent['source'] != null && intent['source'] != source) {
      throw const NgBridgeException(NgBridgeFailure.invalid);
    }
    intent['source'] =
        source; // actual prepared-image admission id, never repaired/re-minted
    await _save();
    for (final entry in parent.entries.where(
      (e) => e.sharedMode && e.submission == logical,
    )) {
      entry.sourceSubmission = source;
    }
  }

  Future<void> stage(String logical) async {
    final intent = _intents[logical];
    if (!current || intent == null || !sharedIntent(logical)) return;
    // Only the foreground send's successful parent ACK enters here. Restore never calls stage.
    if (intent['phase'] != 'planned') {
      await refresh();
      return;
    }
    final source = intent['source'];
    if (source is! String) {
      throw const NgBridgeException(NgBridgeFailure.invalid);
    }
    intent['phase'] = 'staging';
    await _save();
    try {
      final page = await _client().stage(
        source,
        intent['stage'] as String,
        (intent['targets'] as List).cast<String>(),
      );
      if (!current) return;
      final targets = (intent['targets'] as List).cast<String>().toSet();
      if (page.jobs.length != targets.length ||
          page.jobs.map((j) => j.target).toSet().length != targets.length ||
          page.jobs.any(
            (j) =>
                j.sourceSession != owner.storedId ||
                j.sourceSubmission != source ||
                !targets.contains(j.target),
          )) {
        throw const NgBridgeException(NgBridgeFailure.invalid);
      }
      intent['phase'] = 'confirmed';
      await _save();
      await _merge(page.jobs);
      await refresh();
    } catch (cause) {
      final failure = _asBridgeFailure(cause);
      if (!current) return;
      if (intent['phase'] != 'confirmed') {
        intent['phase'] = failure.kind == NgBridgeFailure.refused
            ? 'blocked'
            : 'stage_unknown';
      }
      error = failure;
      for (final entry in parent.entries.where(
        (e) => e.sharedMode && e.submission == logical,
      )) {
        entry.phase = 'held_unknown';
        entry.failure = ngBridgeErrorMessage(failure);
        parent._report(entry);
      }
      await _save();
      owner._changedNow();
    }
  }

  Future<void> refresh() async {
    final existing = _refreshing;
    if (existing != null) {
      _dirty = true;
      return existing;
    }
    final done = Completer<void>();
    _refreshing = done.future;
    try {
      do {
        _dirty = false;
        await _reloadOnce();
      } while (_dirty && current && visible);
    } finally {
      _refreshing = null;
      done.complete();
    }
  }

  Future<void> _reloadOnce() async {
    if (!current || owner.storedId == null) return;
    final generation = ++_generation;
    final owns = _lease();
    try {
      final actual = description ?? await describe();
      if (!owns() || !actual.supportsShared) return;
      var cursor = null as String?;
      final seen = <String>{};
      // One profiles.list per refresh, shared by every page it reads.
      Map<String, dynamic>? roster;
      do {
        final page = await _client().list(cursor: cursor);
        if (!owns() || generation != _generation) return;
        roster = await _merge(page.jobs, roster: roster);
        if (!owns()) return;
        cursor = page.cursor;
        if (cursor != null && !seen.add(cursor)) {
          throw const NgBridgeException(NgBridgeFailure.invalid);
        }
        if (seen.length > 200) {
          throw const NgBridgeException(NgBridgeFailure.invalid);
        }
      } while (cursor != null);
      error = null;
    } catch (cause) {
      final failure = _asBridgeFailure(cause);
      if (!owns()) return;
      error = failure;
      // No fresh source grant: keep identifiers for observation/recovery, but
      // revoke this view's controls and close streams until an authoritative read.
      for (final entry in parent.entries.where((e) => e.sharedMode)) {
        entry.sharedAuthorized = false;
        entry.chat?.dispose();
        entry.gateway?.dispose();
        entry.chat = null;
        entry.gateway = null;
        entry.phase = 'held_unknown';
        entry.failure = ngBridgeErrorMessage(failure);
        parent._activityBoard.closeSource(entry.bot.name, source: entry);
      }
    } finally {
      if (!owns() && current) _dirty = true;
      if (current) owner._changedNow();
    }
  }

  /// Merges [jobs] into the view. [roster] is a `profiles.list` result read
  /// earlier in the same refresh; when null it is read here. Returns the
  /// roster used, so a paged refresh asks for it once, or null when this
  /// merge lost its lease.
  Future<Map<String, dynamic>?> _merge(
    List<NgBridgeJob> jobs, {
    Map<String, dynamic>? roster,
  }) async {
    final owns = _lease();
    final profiles =
        roster ??
        await owner.gateway.callGuarded('profiles.list', const {
          'include_sessions': false,
        }, maySend: owns);
    if (!owns()) return null;
    // Indexes for the lookups below, built once per merge instead of a scan
    // of every job, entry and chat item for each intent target and job.
    String pairKey(String source, String target) => '$source\u0000$target';
    final knownPairs = <String>{
      for (final j in _jobs.values) pairKey(j.sourceSubmission, j.target),
      for (final e in parent.entries)
        if (e.sharedMode && e.sourceSubmission != null)
          pairKey(e.sourceSubmission!, e.bot.name),
    };
    final userIndexBySubmission = <String, int>{};
    final userIndexByRow = <int, int>{};
    final users = owner.items.whereType<NgUserItem>().toList(growable: false);
    for (var i = 0; i < users.length; i++) {
      final submission = users[i].submissionId;
      if (submission != null) {
        userIndexBySubmission.putIfAbsent(submission, () => i);
      }
      final row = users[i].rowId;
      if (row != null) userIndexByRow.putIfAbsent(row, () => i);
    }
    NgUserItem? sourceItemFor(NgBridgeJob job) {
      final bySubmission = userIndexBySubmission[job.sourceSubmission];
      final anchor = job.snapshot?.anchorRowId;
      final byRow = anchor == null ? null : userIndexByRow[anchor];
      // The first item in chat order that matches either way, as before.
      final first = bySubmission == null
          ? byRow
          : (byRow == null || bySubmission < byRow ? bySubmission : byRow);
      return first == null ? null : users[first];
    }

    for (final intent in _intents.values) {
      if (intent['mode'] != NgBotTurnMode.serverShared.name) continue;
      final source = intent['source'] ?? intent['logical'];
      final targets = intent['targets'];
      if (source is! String || targets is! List) continue;
      for (final target in targets.whereType<String>()) {
        if (knownPairs.contains(pairKey(source, target))) continue;
        final allowed = resolveAgentMentionProfiles(
          '@$target',
          profiles,
          activeProfile: owner.gateway.profile ?? 'default',
        );
        if (allowed.length != 1) continue;
        parent.entries.add(
          NgInlineBotItem(
            id: 'shared-unconfirmed:${intent['stage']}:$target',
            submission: intent['logical'] as String,
            sourceSubmission: source,
            prompt: intent['prompt'] as String,
            profile: Map.of(allowed.single),
            time: DateTime.fromMillisecondsSinceEpoch(0),
            sharedMode: true,
            phase: 'held_unknown',
          )..failure = ngL.ng_shared_unknown,
        );
        knownPairs.add(pairKey(source, target));
      }
    }
    for (final job in jobs) {
      if (job.sourceSession != owner.storedId) {
        throw const NgBridgeException(NgBridgeFailure.invalid);
      }
      final previous = _jobs[job.id];
      if (previous != null) {
        if (previous.target != job.target ||
            previous.sourceAdmission != job.sourceAdmission ||
            (previous.snapshot != null &&
                job.snapshot != null &&
                previous.snapshot!.digest != job.snapshot!.digest) ||
            (previous.childAdmission != null &&
                job.childAdmission != null &&
                previous.childAdmission != job.childAdmission) ||
            (previous.childSubmission != null &&
                job.childSubmission != null &&
                previous.childSubmission != job.childSubmission) ||
            previous.sourceSubmission != job.sourceSubmission ||
            (previous.childSession != null &&
                job.childSession != null &&
                previous.childSession != job.childSession)) {
          throw const NgBridgeException(NgBridgeFailure.invalid);
        }
        if (job.revision < previous.revision ||
            job.changeSeq < previous.changeSeq) {
          continue;
        }
      }
      _jobs[job.id] = job;
      final allowed = resolveAgentMentionProfiles(
        '@${job.target}',
        profiles,
        activeProfile: owner.gateway.profile ?? 'default',
      );
      final source = sourceItemFor(job);
      var entry = parent.entries
          .where(
            (e) =>
                e.sharedMode &&
                (e.sharedJob?.id == job.id ||
                    (e.sharedJob == null &&
                        e.sourceSubmission == job.sourceSubmission &&
                        e.bot.name == job.target)),
          )
          .firstOrNull;
      entry ??= NgInlineBotItem(
        id: job.id,
        submission: job.sourceSubmission,
        prompt: '',
        profile: allowed.length == 1
            ? Map.of(allowed.single)
            : {'name': job.target},
        time: source?.time ?? DateTime.fromMillisecondsSinceEpoch(0),
        sharedMode: true,
        sourceSubmission: job.sourceSubmission,
      );
      if (!parent.entries.contains(entry)) parent.entries.add(entry);
      entry.sharedJob = job;
      entry.phase = job.phase;
      entry.sharedAuthorized =
          allowed.length == 1 &&
          job.childSession != null &&
          job.phase != 'tombstoned';
      entry.failure = job.reason == null
          ? null
          : ngBridgeErrorMessage(
              NgBridgeException(NgBridgeFailure.refused, job.reason),
            );
      if (allowed.length != 1) {
        entry.failure = ngL.ng_shared_refused('profile_unavailable');
      }
      if (job.outcome != null && job.outcome != 'completed') {
        entry.failure = ngL.ng_shared_refused('target_${job.outcome}');
      }
      parent._report(entry);
      if (!entry.sharedAuthorized) {
        entry.chat?.dispose();
        entry.gateway?.dispose();
        entry.chat = null;
        entry.gateway = null;
        continue;
      }
      entry.profile.addAll(allowed.single);
      entry.session = job.childSession;
      if (entry.chat == null && _attaching.add(job.id)) {
        try {
          await parent._attach(entry, reopen: true, owns: owns);
        } finally {
          _attaching.remove(job.id);
        }
        if (!owns()) return null;
      }
    }
    if (current) owner._changedNow();
    return profiles;
  }

  Future<Uint8List> attachment(
    NgInlineBotItem entry,
    NgBridgeAttachment manifest,
  ) {
    if (!current ||
        !visible ||
        !entry.sharedAuthorized ||
        entry.sharedJob == null ||
        !owner.transcriptItems.contains(entry)) {
      throw const NgBridgeException(NgBridgeFailure.stale);
    }
    return _client().attachment(entry.sharedJob!.id, manifest);
  }

  void dispose() {
    _closed = true;
    viewIdentity.value = null;
    viewIdentity.dispose();
    _generation++;
    _poll?.cancel();
    _events?.cancel();
    _reconnect?.cancel();
  }
}

extension NgSharedBotControls on NgChatController {
  NgBotTurnMode get botTurnMode => _inlineBots.shared.mode;
  NgBridgeException? get sharedBotError => _inlineBots.shared.error;
  Object? get sharedBotViewIdentity => _inlineBots.shared.viewIdentity.value;
  Listenable get sharedBotViewChanges => _inlineBots.shared.viewIdentity;
  void claimSharedBotView(Object token) {
    if (!_inlineBots.shared.current) return;
    _inlineBots.shared.viewIdentity.value = token;
    _inlineBots.shared.focusIdentity = Object();
  }

  void releaseSharedBotView(Object token) {
    if (identical(sharedBotViewIdentity, token)) {
      _inlineBots.shared.viewIdentity.value = null;
      setSharedBotsVisible(false);
    }
  }

  /// Called by the composer control's route/TickerMode lifecycle. Hidden views
  /// retain observation but cannot answer or stop a shared native child.
  void setSharedBotsVisible(bool visible) {
    if (_inlineBots.shared.visible == visible) return;
    final revisit = visible && _inlineBots.shared._hasBeenVisible;
    if (visible) _inlineBots.shared._hasBeenVisible = true;
    _inlineBots.shared.visible = visible;
    _inlineBots.shared.focusIdentity = Object();
    _inlineBots.shared._updatePolling();
    if (visible && !_disposed && storedId != null) {
      unawaited(_inlineBots.restore());
    }
    if (visible && _inlineBots.shared._opened) {
      unawaited(
        revisit
            ? _inlineBots.shared.observeFocusedControls()
            : _inlineBots.shared.refresh(),
      );
    }
  }

  Future<void> _sharedSetupSession() async {
    if (_disposed ||
        !draftOwnerCurrent ||
        inlineBotChild ||
        !dispatchInlineBotMentions) {
      throw const NgBridgeException(NgBridgeFailure.stale);
    }
    await _ensureSession(); // ordinary empty draft only; never a bot child or model call
    if (_disposed || !draftOwnerCurrent) {
      throw const NgBridgeException(NgBridgeFailure.stale);
    }
    await _inlineBots.restore();
    await _inlineBots.shared.open();
  }

  Future<NgBridgeDescription> describeSharedBots() async {
    await _sharedSetupSession();
    return _inlineBots.shared.describe();
  }

  Future<void> chooseBotTurnMode(NgBotTurnMode mode) async {
    await _sharedSetupSession();
    await _inlineBots.shared.chooseMode(mode);
  }

  Future<void> configureSharedBots(
    List<String> targets, {
    required bool enabled,
  }) async {
    await _sharedSetupSession();
    await _inlineBots.shared.configure(targets, enabled: enabled);
    await _inlineBots.shared.refresh();
  }

  Future<void> reloadSharedBots() async {
    await _inlineBots.restore();
    await _inlineBots.shared.refresh();
  }

  Future<bool> holdSharedBotTurn(NgInlineBotItem item) async {
    final shared = _inlineBots.shared;
    final job = item.sharedJob;
    bool owns() =>
        shared.current && shared.visible && transcriptItems.contains(item);
    if (job == null ||
        !owns() ||
        !const {
          'staged',
          'waiting_source',
          'prepared',
          'creating',
          'ready',
        }.contains(job.phase)) {
      return false;
    }
    final client = shared._client(maySend: owns);
    final requestId = const Uuid()
        .v4(); // one explicit cancel intent, never automatically retried
    try {
      final saved = await client.hold(job.id, job.revision, requestId);
      final actual = await client.get(
        job.id,
      ); // exact authoritative read-back, not success-by-ACK
      if (saved.id != job.id ||
          actual.id != job.id ||
          actual.phase != 'held_user') {
        throw const NgBridgeException(NgBridgeFailure.invalid);
      }
      await shared._merge([actual]);
      return true;
    } catch (cause) {
      if (shared.current) {
        item.failure = ngBridgeErrorMessage(_asBridgeFailure(cause));
        _changedNow();
      }
      return false; // never retry a revision conflict or an uncertain write
    }
  }

  Future<Uint8List> readSharedBotAttachment(
    NgInlineBotItem item,
    NgBridgeAttachment attachment,
  ) => _inlineBots.shared.attachment(item, attachment);
}
