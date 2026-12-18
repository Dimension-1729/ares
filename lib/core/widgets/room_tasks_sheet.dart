import 'dart:async';

import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';
import 'kanban_dock.dart' show kanbanStatusIcon, kanbanStatusLabel;

/// Draws a room member's face; the room screen supplies its own avatars.
typedef RoomTaskFaceBuilder =
    Widget Function(BuildContext context, RoomMember member, double size);

/// Opens the group's tasks in a popup: a bottom sheet on a phone, a dialog on
/// a wide pane. Opening only reads. Every write is an explicit tap and is
/// re-validated against the live room (membership, authority, the exact
/// attested task link) immediately before it is sent.
Future<void> showRoomTasksSheet(
  BuildContext context, {
  required WorkspaceTarget target,
  required bool Function() current,
  required RoomSummary room,
  required RoomTaskFaceBuilder face,
  Listenable? changes,
  VoidCallback? onChanged,
  void Function(String board, String taskId)? onOpenBoard,
  List<Widget> Function(RoomSummary liveRoom)? actions,
}) {
  Widget panel(BuildContext ctx) => RoomTasksPanel(
    target: target,
    current: current,
    room: room,
    face: face,
    changes: changes,
    onChanged: onChanged,
    actions: actions,
    onOpenBoard: onOpenBoard == null
        ? null
        : (board, taskId) {
            Navigator.of(ctx).pop();
            onOpenBoard(board, taskId);
          },
    onClose: () => Navigator.of(ctx).pop(),
  );
  final size = MediaQuery.sizeOf(context);
  // A short wide window (a phone on its side) gets the sheet: a centred
  // dialog would leave no room above the keyboard.
  if (size.width >= 640 && size.height >= 480) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        key: const Key('room-tasks-dialog'),
        backgroundColor: NgColors.of(ctx).sheet,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 760),
          child: panel(ctx),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: NgColors.of(context).sheet,
    clipBehavior: Clip.antiAlias,
    builder: (ctx) {
      final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        // The resolution field must stay above the keyboard.
        padding: EdgeInsets.only(bottom: keyboard),
        child: FractionallySizedBox(
          key: const Key('room-tasks-sheet'),
          // With the keyboard up every remaining pixel is needed.
          heightFactor: keyboard > 0 ? 1.0 : 0.9,
          child: panel(ctx),
        ),
      );
    },
  );
}

class _TaskEntry {
  _TaskEntry(this.board, this.task, {required this.blockReason});

  factory _TaskEntry.fromDetail(String board, KanbanTaskDetail detail) {
    var reason = (detail.task.blockReason ?? '').trim();
    if (reason.isEmpty) {
      // Older/current Kanban responses can omit task.block_reason while still
      // returning the complete event history. The newest blocked event is the
      // authoritative reason; do not invent one from failures or diagnostics.
      for (final event in detail.events.reversed) {
        if (event.kind != 'blocked') continue;
        final payload = event.payload;
        if (payload is Map && payload['reason'] is String) {
          reason = (payload['reason'] as String).trim();
        }
        if (reason.isNotEmpty) break;
      }
    }
    return _TaskEntry(board, detail.task, blockReason: reason);
  }

  final String board;
  final KanbanTaskCard task;
  final String blockReason;
  String get key => '$board/${task.id}';
}

enum _NoticeTone { ok, warn, bad }

/// The popup's content. Public so tests can pump it without a route.
class RoomTasksPanel extends StatefulWidget {
  const RoomTasksPanel({
    super.key,
    required this.target,
    required this.current,
    required this.room,
    required this.face,
    this.changes,
    this.onChanged,
    this.onOpenBoard,
    this.onClose,
    this.actions,
    this.pollInterval = const Duration(seconds: 15),
  });

  final WorkspaceTarget target;
  final bool Function() current;
  final RoomSummary room;
  final RoomTaskFaceBuilder face;

  /// Something that ticks when the room's tasks may have changed (the room's
  /// own task dock); the panel then re-reads quietly.
  final Listenable? changes;

  /// Called after a confirmed write so the room's own strips refresh.
  final VoidCallback? onChanged;
  final void Function(String board, String taskId)? onOpenBoard;
  final VoidCallback? onClose;

  /// Extra header controls (the room's create-task menu), built against the
  /// room as this panel last read it so they never act on an old revision.
  final List<Widget> Function(RoomSummary liveRoom)? actions;
  final Duration pollInterval;

  @override
  State<RoomTasksPanel> createState() => _RoomTasksPanelState();
}

class _RoomTasksPanelState extends State<RoomTasksPanel>
    with WidgetsBindingObserver {
  List<_TaskEntry> _entries = const [];
  List<KanbanProfileEntry> _profiles = const [];
  List<RoomMember> _members = const [];
  final _notes = <String, TextEditingController>{};
  final _notices = <String, ({String text, _NoticeTone tone})>{};

  /// A note the server already holds for a task: a retry after a failed
  /// unblock must not post the same note twice.
  final _savedNotes = <String, String>{};

  /// A note whose post was sent but never confirmed. The next attempt looks
  /// for it on the task before posting, so a lost reply cannot duplicate it.
  final _pendingNotes = <String, ({String text, int baseline})>{};
  RoomSummary? _liveRoom;
  Listenable? _listening;
  bool _loading = true;
  bool _failed = false;
  bool _unsupported = false;
  bool _revoked = false;
  bool _showDone = false;
  String? _busyKey;
  int _generation = 0;
  int _epoch = 0;
  Timer? _poll;
  void Function()? _detach;

  bool get _current => mounted && !_revoked && widget.current();

  void _check([int? epoch]) {
    if (!_current || (epoch != null && epoch != _epoch)) {
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detach = widget.target.observeInvalidation(() {
      _revoked = true;
      if (mounted) setState(() {});
    });
    _listen();
    if (widget.pollInterval > Duration.zero) {
      _poll = Timer.periodic(widget.pollInterval, (_) => _onChanges());
    }
    unawaited(_load());
  }

  @override
  void didUpdateWidget(RoomTasksPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.changes, widget.changes)) _listen();
  }

  /// The room disposes its task dock when the account or room changes, and
  /// by then this panel is no longer current: never attach to it after that.
  void _listen() {
    _listening?.removeListener(_onChanges);
    _listening = null;
    final changes = widget.changes;
    if (changes == null || !_current) return;
    changes.addListener(_onChanges);
    _listening = changes;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A write admitted before the app left the foreground is not sent after
    // it returns; the user taps again against freshly read state.
    if (state != AppLifecycleState.resumed) _epoch++;
  }

  @override
  void dispose() {
    _generation++;
    _epoch++;
    _poll?.cancel();
    _detach?.call();
    _listening?.removeListener(_onChanges);
    WidgetsBinding.instance.removeObserver(this);
    for (final c in _notes.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onChanges() {
    if (!mounted || _loading || _unsupported || !_current) return;
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    // The write's own completion re-reads.
    if (_busyKey != null) return;
    unawaited(_load(silent: true));
  }

  Future<RoomReadResult> _readRoom() async {
    _check();
    final caps = await widget.target.roomCapabilities(
      roomId: widget.room.roomId,
    );
    _check();
    if (!caps.supports('groups.state') ||
        !caps.features.contains(RoomObservationFeatures.kanban)) {
      throw const WorkspaceException(WorkspaceFailure.unsupported);
    }
    final state = await widget.target.roomState(widget.room.roomId);
    _check();
    if (state.room.disbanded ||
        state.room.roomId != widget.room.roomId ||
        state.room.authorityEpoch != widget.room.authorityEpoch ||
        state.room.authorityGatewayId != widget.room.authorityGatewayId ||
        caps.authorityGatewayId != widget.room.authorityGatewayId) {
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
    if (state.kanbanReferences.status ==
        RoomKanbanReferenceStatus.unsupported) {
      throw const WorkspaceException(WorkspaceFailure.unsupported);
    }
    if (state.kanbanReferences.status != RoomKanbanReferenceStatus.ready) {
      throw const WorkspaceException(WorkspaceFailure.invalid);
    }
    return state;
  }

  /// Agents a task may go to: this server's own profiles that are local
  /// members of this room. Peers cannot be assigned through the local board.
  Future<List<KanbanProfileEntry>> _readProfiles(RoomReadResult state) async {
    _check();
    final roster = await widget.target.botRoster(includeSessions: false);
    _check();
    final profiles = await widget.target.kanbanProfiles();
    _check();
    final names = roster.profiles.map((p) => p.name).toSet();
    return profiles
        .where(
          (p) =>
              names.contains(p.name) &&
              state.room.members.any(
                (m) =>
                    !m.isPeer &&
                    (m.target == null || m.target?['kind'] == 'local') &&
                    m.profile == p.name &&
                    (m.target?['profile'] == null ||
                        m.target?['profile'] == p.name),
              ),
        )
        .toList();
  }

  /// Reads every task the room links. A card that cannot be read right now
  /// keeps the copy in [keep] (what is on screen) instead of vanishing.
  Future<List<_TaskEntry>> _readTasks(
    RoomReadResult state, {
    Map<String, _TaskEntry> keep = const {},
  }) async {
    final entries = <_TaskEntry>[];
    var unreadable = false;
    for (final ref in state.kanbanReferences.cards) {
      _check();
      final KanbanTaskDetail detail;
      try {
        detail = await widget.target.kanbanTaskDetail(
          taskId: ref.taskId,
          board: ref.board,
        );
      } catch (_) {
        _check();
        // One deleted or unreadable card must not hide every other task.
        unreadable = true;
        final kept = keep['${ref.board}/${ref.taskId}'];
        if (kept != null) entries.add(kept);
        continue;
      }
      _check();
      if (detail.task.id != ref.taskId) {
        throw const WorkspaceException(WorkspaceFailure.invalid);
      }
      if (detail.task.archived) continue;
      entries.add(_TaskEntry.fromDetail(ref.board, detail));
    }
    // Nothing readable at all is a failure, not an empty room.
    if (entries.isEmpty && unreadable) {
      throw const WorkspaceException(WorkspaceFailure.unavailable);
    }
    return entries;
  }

  Set<String> _localProfiles(List<RoomMember> members) => {
    for (final m in members)
      if (!m.isPeer) m.profile,
  };

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  Future<void> _load({bool silent = false}) async {
    // A write re-reads when it finishes; a read racing it would paint the
    // state from before the write.
    if (silent && _busyKey != null) return;
    final generation = ++_generation;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final state = await _readRoom();
      final membersChanged = !_sameSet(
        _localProfiles(state.room.members),
        _localProfiles(_members),
      );
      final profiles = silent && _profiles.isNotEmpty && !membersChanged
          ? _profiles
          : await _readProfiles(state);
      final entries = await _readTasks(
        state,
        keep: silent ? {for (final e in _entries) e.key: e} : const {},
      );
      if (!mounted || generation != _generation) return;
      // Typed answers and retry state go only when the room drops the link or
      // the card is confirmed gone, never because one read failed.
      final live = entries.map((e) => e.key).toSet();
      final dropped = <TextEditingController>[];
      for (final key in _notes.keys.where((k) => !live.contains(k)).toList()) {
        dropped.add(_notes.remove(key)!);
        _notices.remove(key);
        _savedNotes.remove(key);
        _pendingNotes.remove(key);
      }
      setState(() {
        _entries = entries;
        _profiles = profiles;
        _members = state.room.members;
        _liveRoom = state.room;
        _loading = false;
        _failed = false;
        _unsupported = false;
      });
      if (dropped.isNotEmpty) {
        // Their fields are still mounted until the next frame.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          for (final c in dropped) {
            c.dispose();
          }
        });
      }
    } on WorkspaceException catch (e) {
      if (!mounted || generation != _generation) return;
      // A quiet refresh that fails keeps what is on screen.
      if (silent && e.reason != WorkspaceFailure.unsupported) return;
      setState(() {
        _loading = false;
        _unsupported = e.reason == WorkspaceFailure.unsupported;
        _failed = !_unsupported;
      });
    } catch (_) {
      if (!mounted || generation != _generation || silent) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  TextEditingController _note(String key) =>
      _notes.putIfAbsent(key, TextEditingController.new);

  RoomMember? _memberFor(String? assignee) {
    if (assignee == null || assignee.isEmpty) return null;
    final matches = _members
        .where((m) => !m.isPeer && m.profile == assignee)
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  String _nameFor(String? assignee) =>
      _memberFor(assignee)?.title ?? (assignee ?? '');

  void _setNotice(String key, String text, _NoticeTone tone) {
    if (!mounted) return;
    setState(() => _notices[key] = (text: text, tone: tone));
  }

  /// The last look before a write: still current, still in the foreground
  /// since the tap, and the room still links this exact task.
  Future<RoomReadResult> _admit(_TaskEntry entry, int epoch) async {
    _check(epoch);
    final state = await _readRoom();
    _check(epoch);
    if (!state.kanbanReferences.cards.any(
      (r) => r.board == entry.board && r.taskId == entry.task.id,
    )) {
      throw const WorkspaceException(WorkspaceFailure.denied);
    }
    return state;
  }

  Future<KanbanTaskDetail> _detail(_TaskEntry entry) =>
      widget.target.kanbanTaskDetail(taskId: entry.task.id, board: entry.board);

  /// Runs one write for one task. The live room and the exact task are read
  /// again first; a task this room no longer links is refused. [body] calls
  /// `wrote()` once anything was sent, so an unexplained failure after that
  /// point never claims nothing changed.
  Future<void> _act(
    _TaskEntry entry,
    Future<void> Function(
      RoomReadResult state,
      KanbanTaskDetail fresh,
      int epoch,
      void Function() wrote,
    )
    body,
  ) async {
    if (_busyKey != null || !_current) return;
    final epoch = _epoch;
    final l = context.sharedL10n;
    var wrote = false;
    // Retire any read already in flight: it predates this write.
    _generation++;
    setState(() {
      _busyKey = entry.key;
      _notices.remove(entry.key);
    });
    try {
      final state = await _admit(entry, epoch);
      final fresh = await _detail(entry);
      _check(epoch);
      if (fresh.task.id != entry.task.id || fresh.task.archived) {
        throw const WorkspaceException(WorkspaceFailure.stale);
      }
      await body(state, fresh, epoch, () => wrote = true);
    } on _Handled {
      // The action already explained itself.
    } catch (_) {
      _setNotice(
        entry.key,
        wrote ? l.group_task_unverified : l.room_tasks_action_failed,
        _NoticeTone.bad,
      );
    } finally {
      if (wrote && _current) widget.onChanged?.call();
      if (mounted) {
        setState(() => _busyKey = null);
        unawaited(_load(silent: true));
      }
    }
  }

  Future<void> _delete(_TaskEntry entry) async {
    await _act(entry, (state, fresh, epoch, wrote) async {
      final l = context.sharedL10n;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('room-task-delete-confirm'),
          title: Text(l.ng_delete),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fresh.task.title.isNotEmpty) Text(fresh.task.title),
              Text(l.ng_board_delete_body(entry.board)),
              if (fresh.task.status == 'running')
                Text(l.room_tasks_delete_running),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const Key('room-task-delete-confirm-go'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.ng_delete),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      _check(epoch);
      wrote();
      await widget.target.kanbanDeleteTask(
        taskId: entry.task.id,
        board: entry.board,
      );
      if (!mounted) return;
      setState(() {
        _entries = _entries.where((e) => e.key != entry.key).toList();
      });
    });
  }

  Future<bool> _confirmReassignRunning() async {
    final l = context.sharedL10n;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('room-task-reassign-confirm'),
        title: Text(l.room_tasks_reassign),
        content: Text(l.room_tasks_reassign_running),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('room-task-reassign-confirm-go'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.room_tasks_reassign),
          ),
        ],
      ),
    );
    return go == true;
  }

  Future<void> _assign(_TaskEntry entry, String profile) async {
    final l = context.sharedL10n;
    await _act(entry, (state, fresh, epoch, wrote) async {
      if (fresh.task.assignee == profile) {
        _setNotice(
          entry.key,
          l.room_tasks_assigned_ok(_nameFor(profile)),
          _NoticeTone.ok,
        );
        return;
      }
      // Asked against the task as it is now, not as it was when listed:
      // reassigning stops whoever is working on it.
      if (fresh.task.status == 'running') {
        if (!mounted || !await _confirmReassignRunning()) {
          throw const _Handled();
        }
      }
      final latest = await _admit(entry, epoch);
      final profiles = await _readProfiles(latest);
      _check(epoch);
      if (!profiles.any((p) => p.name == profile)) {
        throw const WorkspaceException(WorkspaceFailure.denied);
      }
      // Reading the agents took round trips; look at the room once more.
      final last = await _admit(entry, epoch);
      if (!last.room.members.any((m) => !m.isPeer && m.profile == profile)) {
        throw const WorkspaceException(WorkspaceFailure.denied);
      }
      wrote();
      await widget.target.kanbanReassignTask(
        taskId: entry.task.id,
        board: entry.board,
        profile: profile,
        reclaimFirst: true,
      );
      final confirmed = await _detail(entry);
      if (confirmed.task.id != entry.task.id ||
          confirmed.task.assignee != profile) {
        _setNotice(entry.key, l.group_task_unverified, _NoticeTone.bad);
        throw const _Handled();
      }
      _setNotice(
        entry.key,
        l.room_tasks_assigned_ok(_nameFor(profile)),
        _NoticeTone.ok,
      );
    });
  }

  /// Sends the typed resolution to the task (the assigned agent reads the
  /// task's notes when it resumes) and, when asked, unblocks it.
  Future<void> _resolve(_TaskEntry entry, {required bool unblock}) async {
    final l = context.sharedL10n;
    final key = entry.key;
    final text = _note(key).text.trim();
    if (text.isEmpty && !unblock) return;
    await _act(entry, (state, fresh, epoch, wrote) async {
      if (unblock && fresh.task.status != 'blocked') {
        // Someone else already moved it; nothing to send twice.
        _setNotice(key, l.room_tasks_no_longer_blocked, _NoticeTone.warn);
        throw const _Handled();
      }
      // Counted, not just looked for: the same words may have been sent as
      // an answer before.
      int copies(KanbanTaskDetail d) => d.comments
          .where((c) => c.author == 'ares' && c.body.trim() == text)
          .length;
      // An earlier attempt may have reached the server without an answer.
      final pending = _pendingNotes[key];
      if (text.isNotEmpty &&
          pending != null &&
          pending.text == text &&
          copies(fresh) > pending.baseline) {
        _savedNotes[key] = text;
        _pendingNotes.remove(key);
      }
      if (text.isNotEmpty && _savedNotes[key] != text) {
        final baseline = _pendingNotes[key]?.text == text
            ? _pendingNotes[key]!.baseline
            : copies(fresh);
        _pendingNotes[key] = (text: text, baseline: baseline);
        wrote();
        try {
          await widget.target.kanbanAddComment(
            taskId: entry.task.id,
            board: entry.board,
            body: text,
          );
        } catch (_) {
          // A lost reply is not a refusal: look before posting again. If
          // this read fails too, the note stays pending for the next try.
          if (copies(await _detail(entry)) <= baseline) {
            _pendingNotes.remove(key);
            _setNotice(key, l.room_tasks_action_failed, _NoticeTone.bad);
            throw const _Handled();
          }
        }
        _savedNotes[key] = text;
        _pendingNotes.remove(key);
      }
      final who = _nameFor(fresh.task.assignee);
      if (!unblock) {
        if (mounted) _note(key).clear();
        _savedNotes.remove(key);
        _setNotice(
          key,
          who.isEmpty
              ? l.room_tasks_sent_only_unassigned
              : l.room_tasks_sent_only(who),
          _NoticeTone.ok,
        );
        return;
      }
      Never notUnblocked() {
        _setNotice(
          key,
          text.isEmpty
              ? l.room_tasks_action_failed
              : l.room_tasks_sent_not_unblocked,
          _NoticeTone.bad,
        );
        throw const _Handled();
      }

      // The note took a round trip: the app may have left the foreground or
      // the room may have dropped the task since the first look.
      try {
        await _admit(entry, epoch);
      } catch (_) {
        notUnblocked();
      }
      wrote();
      try {
        await widget.target.kanbanPatchTask(
          taskId: entry.task.id,
          board: entry.board,
          status: 'ready',
        );
      } catch (_) {
        final KanbanTaskDetail check;
        try {
          check = await _detail(entry);
        } catch (_) {
          _setNotice(key, l.group_task_unverified, _NoticeTone.bad);
          throw const _Handled();
        }
        if (check.task.status == 'blocked') notUnblocked();
      }
      final confirmed = await _detail(entry);
      if (confirmed.task.status == 'blocked') notUnblocked();
      if (mounted) _note(key).clear();
      _savedNotes.remove(key);
      _setNotice(
        key,
        text.isEmpty
            ? l.room_tasks_unblocked
            : (who.isEmpty
                  ? l.room_tasks_sent_unblocked_unassigned
                  : l.room_tasks_sent_unblocked(who)),
        _NoticeTone.ok,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final blocked = _entries.where((e) => e.task.status == 'blocked').toList();
    final done = _entries.where((e) => e.task.status == 'done').toList();
    final open = _entries
        .where((e) => e.task.status != 'blocked' && e.task.status != 'done')
        .toList();
    final unassigned = open
        .where((e) => (e.task.assignee ?? '').isEmpty)
        .toList();
    final assigned = open
        .where((e) => (e.task.assignee ?? '').isNotEmpty)
        .toList();
    final usable = _current;

    Widget body;
    if (_loading) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    } else if (_unsupported) {
      body = _message(
        'room-tasks-unsupported',
        l.ng_group_workspace_kanban_unavailable,
        c,
      );
    } else if (_failed) {
      body = _message(
        'room-tasks-failed',
        l.ng_room_tasks_failed,
        c,
        retry: usable ? () => unawaited(_load()) : null,
      );
    } else if (_entries.isEmpty) {
      body = _message('room-tasks-empty', l.ng_room_tasks_empty, c);
    } else {
      body = ListView(
        key: const Key('room-tasks-list'),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          if (!usable)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l.group_task_failed,
                key: const Key('room-tasks-stale'),
                style: NgType.bodySmall.copyWith(color: c.danger),
              ),
            ),
          if (blocked.isNotEmpty) ...[
            _sectionHeader(
              l.ng_kanban_status_blocked,
              blocked.length,
              c.danger,
              icon: Icons.error_outline,
            ),
            for (final e in blocked) _taskCard(e, usable),
          ],
          if (unassigned.isNotEmpty) ...[
            _sectionHeader(
              l.ng_board_unassigned,
              unassigned.length,
              c.warning,
              icon: Icons.person_add_alt_1_outlined,
            ),
            for (final e in unassigned) _taskCard(e, usable),
          ],
          if (assigned.isNotEmpty) ...[
            _sectionHeader(
              l.room_tasks_section_open,
              assigned.length,
              c.text2,
              icon: Icons.pending_actions_outlined,
            ),
            for (final e in assigned) _taskCard(e, usable),
          ],
          if (done.isNotEmpty) ...[
            InkWell(
              key: const Key('room-tasks-done-toggle'),
              borderRadius: BorderRadius.circular(NgRadii.sm),
              onTap: () => setState(() => _showDone = !_showDone),
              child: Row(
                children: [
                  Expanded(
                    child: _sectionHeader(
                      l.ng_kanban_status_done,
                      done.length,
                      c.success,
                      icon: Icons.check_circle_outline,
                    ),
                  ),
                  Icon(
                    _showDone ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: c.text3,
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            if (_showDone)
              for (final e in done) _taskCard(e, usable),
          ],
        ],
      );
    }

    final summary = [
      if (blocked.isNotEmpty) l.ng_room_tasks_blocked(blocked.length),
      if (open.isNotEmpty) l.ng_board_active('${open.length}'),
    ].join(' · ');

    return Material(
      color: c.sheet,
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxHeight < 220
            // Too short for a header and a field: the list gets it all.
            ? body
            : Column(
                mainAxisSize: MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.room_tasks_title,
                                key: const Key('room-tasks-title'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.title.copyWith(color: c.text),
                              ),
                              if (summary.isNotEmpty && !_loading)
                                Text(
                                  summary,
                                  key: const Key('room-tasks-summary'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NgType.caption.copyWith(
                                    color: blocked.isNotEmpty
                                        ? c.danger
                                        : c.text3,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ...?widget.actions?.call(_liveRoom ?? widget.room),
                        IconButton(
                          key: const Key('room-tasks-refresh'),
                          tooltip: l.refresh,
                          icon: const Icon(Icons.refresh),
                          onPressed: _loading || _busyKey != null || !usable
                              ? null
                              : () => unawaited(_load()),
                        ),
                        if (widget.onClose != null)
                          IconButton(
                            key: const Key('room-tasks-close'),
                            tooltip: l.group_task_close,
                            icon: const Icon(Icons.close),
                            onPressed: widget.onClose,
                          ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: c.stroke),
                  Expanded(child: body),
                ],
              ),
      ),
    );
  }

  Widget _message(String key, String text, NgColors c, {VoidCallback? retry}) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                key: Key(key),
                textAlign: TextAlign.center,
                style: NgType.body.copyWith(color: c.text2),
              ),
              if (retry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('room-tasks-retry'),
                  onPressed: retry,
                  child: Text(context.sharedL10n.retry),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _sectionHeader(
    String label,
    int count,
    Color color, {
    required IconData icon,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$label · $count',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: NgType.label.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _taskCard(_TaskEntry entry, bool usable) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final task = entry.task;
    final key = entry.key;
    final blocked = task.status == 'blocked';
    final done = task.status == 'done';
    final assignee = task.assignee ?? '';
    final member = _memberFor(assignee);
    final busy = _busyKey == key;
    final enabled = usable && _busyKey == null;
    final notice = _notices[key];
    final statusColor = switch (task.status) {
      'blocked' => c.danger,
      'done' => c.success,
      'running' => c.accentText,
      'review' || 'scheduled' => c.warning,
      _ => c.text3,
    };
    final others = done
        ? const <KanbanProfileEntry>[]
        : _profiles.where((p) => p.name != assignee).toList();
    final canOpenBoard = widget.onOpenBoard != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        key: ValueKey('room-task-card-$key'),
        decoration: BoxDecoration(
          color: blocked ? c.dangerSoft : c.surface,
          borderRadius: BorderRadius.circular(NgRadii.md),
          border: Border.all(
            color: blocked ? c.danger : c.stroke,
            width: blocked ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: member != null
                      ? widget.face(context, member, 30)
                      : CircleAvatar(
                          radius: 15,
                          backgroundColor: c.surface2,
                          child: Icon(
                            assignee.isEmpty
                                ? Icons.person_add_alt_1_outlined
                                : Icons.person_outline,
                            size: 17,
                            color: c.text3,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title.isEmpty ? task.id : task.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.label.copyWith(
                          color: done ? c.text2 : c.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                blocked
                                    ? Icons.error_outline
                                    : kanbanStatusIcon(task.status),
                                size: 13,
                                color: statusColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  kanbanStatusLabel(l, task.status),
                                  key: ValueKey('room-task-status-$key'),
                                  style: NgType.caption.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '·',
                            style: NgType.caption.copyWith(color: c.text3),
                          ),
                          Text(
                            assignee.isEmpty
                                ? l.ng_board_unassigned
                                : l.room_tasks_assigned_to(_nameFor(assignee)),
                            key: ValueKey('room-task-assignee-$key'),
                            style: NgType.caption.copyWith(
                              color: assignee.isEmpty ? c.warning : c.text2,
                              fontWeight: assignee.isEmpty
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  PopupMenuButton<String>(
                    key: ValueKey('room-task-menu-$key'),
                    tooltip: others.isEmpty
                        ? l.group_task_open_board
                        : (assignee.isEmpty
                              ? l.room_tasks_assign
                              : l.room_tasks_reassign),
                    enabled: enabled,
                    icon: Icon(
                      assignee.isEmpty
                          ? Icons.person_add_alt_1
                          : Icons.more_vert,
                      color: assignee.isEmpty && enabled ? c.accentText : null,
                    ),
                    onSelected: (value) {
                      if (value == _openBoardValue) {
                        widget.onOpenBoard?.call(entry.board, task.id);
                      } else if (value == _deleteValue) {
                        unawaited(_delete(entry));
                      } else {
                        unawaited(_assign(entry, value));
                      }
                    },
                    itemBuilder: (_) => [
                      if (!done) ...[
                        PopupMenuItem<String>(
                          enabled: false,
                          height: 32,
                          child: Text(
                            others.isEmpty
                                ? l.room_tasks_no_agents
                                : (assignee.isEmpty
                                      ? l.room_tasks_assign
                                      : l.room_tasks_reassign),
                            style: NgType.caption.copyWith(color: c.text3),
                          ),
                        ),
                        for (final p in others)
                          PopupMenuItem<String>(
                            key: ValueKey('room-task-assign-$key-${p.name}'),
                            value: p.name,
                            child: Row(
                              children: [
                                if (_memberFor(p.name) case final m?) ...[
                                  widget.face(context, m, 24),
                                  const SizedBox(width: 8),
                                ],
                                Flexible(
                                  child: Text(
                                    _nameFor(p.name),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (canOpenBoard) ...[
                        if (!done) const PopupMenuDivider(),
                        PopupMenuItem<String>(
                          key: ValueKey('room-task-open-board-$key'),
                          value: _openBoardValue,
                          child: Text(l.group_task_open_board),
                        ),
                      ],
                      if (!done || canOpenBoard) const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        key: ValueKey('room-task-delete-$key'),
                        value: _deleteValue,
                        child: Text(
                          l.ng_delete,
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (blocked) ..._blockedControls(entry, enabled),
            if (notice != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 4, 0),
                child: Text(
                  notice.text,
                  key: ValueKey('room-task-notice-$key'),
                  style: NgType.caption.copyWith(
                    color: switch (notice.tone) {
                      _NoticeTone.ok => c.success,
                      _NoticeTone.warn => c.warning,
                      _NoticeTone.bad => c.danger,
                    },
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static const _openBoardValue = '\u0000open-board';
  static const _deleteValue = '\u0000delete';

  List<Widget> _blockedControls(_TaskEntry entry, bool enabled) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final key = entry.key;
    final reason = entry.blockReason;
    final assignee = entry.task.assignee ?? '';
    final note = _note(key);
    return [
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(NgRadii.sm),
            border: Border.all(color: c.danger.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.room_tasks_block_reason,
                style: NgType.caption.copyWith(
                  color: c.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                reason.isEmpty ? l.room_tasks_no_reason : reason,
                key: ValueKey('room-task-reason-$key'),
                style: NgType.bodySmall.copyWith(
                  color: reason.isEmpty ? c.text3 : c.text,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: TextField(
          key: ValueKey('room-task-note-$key'),
          controller: note,
          enabled: enabled,
          minLines: 1,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.input,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(NgRadii.sm),
            ),
            hintText: assignee.isEmpty
                ? l.room_tasks_note_hint
                : l.room_tasks_note_hint_for(_nameFor(assignee)),
            helperText: assignee.isEmpty
                ? l.room_tasks_blocked_unassigned
                : l.room_tasks_note_explain,
            helperMaxLines: 4,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (note.text.trim().isNotEmpty)
              TextButton(
                key: ValueKey('room-task-send-only-$key'),
                onPressed: enabled
                    ? () => unawaited(_resolve(entry, unblock: false))
                    : null,
                child: Text(l.room_tasks_send_only),
              ),
            FilledButton(
              key: ValueKey('room-task-resolve-$key'),
              style: FilledButton.styleFrom(
                backgroundColor: c.danger,
                foregroundColor: c.onAccent,
              ),
              onPressed: enabled
                  ? () => unawaited(_resolve(entry, unblock: true))
                  : null,
              child: Text(
                note.text.trim().isEmpty
                    ? l.room_tasks_unblock
                    : l.room_tasks_send_unblock,
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Handled implements Exception {
  const _Handled();
}
