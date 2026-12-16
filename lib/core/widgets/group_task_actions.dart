import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/remote_workspace.dart';
import 'kanban_dock.dart' show kanbanStatusLabel;

/// Explicit user-driven Kanban actions. Opening a picker performs only reads.
/// Room allocation reads exact attested card references, never a global board.
class GroupTaskActions extends StatelessWidget {
  const GroupTaskActions({
    super.key,
    required this.resolveTarget,
    required this.isCurrent,
    required this.connectionId,
    this.room,
  });

  final Future<WorkspaceTarget> Function() resolveTarget;
  final bool Function(WorkspaceTarget) isCurrent;
  final String connectionId;
  final RoomSummary? room;

  Future<void> _open(BuildContext context, bool assign) async {
    final account = ConnectionMutationBarrier.capture(connectionId);
    try {
      final target = await resolveTarget();
      bool current() =>
          target.route.connectionId == connectionId &&
          isCurrent(target) &&
          ConnectionMutationBarrier.isCurrent(connectionId, account);
      if (!context.mounted || !current()) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _TaskAllocationDialog(
          target: target,
          current: current,
          room: room,
          assign: assign,
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.sharedL10n.group_task_failed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<bool>(
    key: const Key('group-task-actions'),
    tooltip: context.sharedL10n.group_task_actions,
    icon: const Icon(Icons.add_task),
    padding: EdgeInsets.zero,
    style: const ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(40, 48)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    onSelected: (assign) => unawaited(_open(context, assign)),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: false,
        child: Text(context.sharedL10n.group_task_create),
      ),
      PopupMenuItem(
        value: true,
        child: Text(context.sharedL10n.group_task_assign),
      ),
    ],
  );
}

class _TaskAllocationDialog extends StatefulWidget {
  const _TaskAllocationDialog({
    required this.target,
    required this.current,
    required this.room,
    required this.assign,
  });
  final WorkspaceTarget target;
  final bool Function() current;
  final RoomSummary? room;
  final bool assign;

  @override
  State<_TaskAllocationDialog> createState() => _TaskAllocationDialogState();
}

class _TaskAllocationDialogState extends State<_TaskAllocationDialog>
    with WidgetsBindingObserver {
  final _title = TextEditingController();
  final _body = TextEditingController();
  List<KanbanBoardMeta> _boards = const [];
  List<KanbanProfileEntry> _profiles = const [];
  List<KanbanTaskCard> _tasks = const [];
  RoomReadResult? _roomState;
  String? _board;
  String? _assignee;
  String? _task;
  String? _receipt;
  String? _savedTaskId;
  String? _warning;
  bool _loading = true;
  bool _busy = false;
  bool _failed = false;
  bool _revoked = false;
  bool _written = false;
  int _generation = 0;
  void Function()? _detach;

  bool get _current => mounted && !_revoked && widget.current();
  void _check() {
    if (!_current) throw const WorkspaceException(WorkspaceFailure.stale);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detach = widget.target.observeInvalidation(() => _revoked = true);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Latch invalidation: returning A-B-A must not revive an old confirmation.
    if (state != AppLifecycleState.resumed) _revoked = true;
  }

  @override
  void dispose() {
    _generation++;
    _detach?.call();
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<RoomReadResult?> _readRoom() async {
    final room = widget.room;
    if (room == null) return null;
    _check();
    final caps = await widget.target.roomCapabilities(roomId: room.roomId);
    _check();
    if (!caps.supports('groups.state')) {
      throw const WorkspaceException(WorkspaceFailure.unsupported);
    }
    final state = await widget.target.roomState(room.roomId);
    _check();
    if (state.room.disbanded ||
        state.room.revision != room.revision ||
        state.room.authorityEpoch != room.authorityEpoch ||
        state.room.authorityGatewayId != room.authorityGatewayId ||
        caps.authorityGatewayId != room.authorityGatewayId) {
      throw const WorkspaceException(WorkspaceFailure.stale);
    }
    if (widget.assign &&
        (!caps.features.contains(RoomObservationFeatures.kanban) ||
            state.kanbanReferences.status != RoomKanbanReferenceStatus.ready)) {
      throw const WorkspaceException(WorkspaceFailure.unsupported);
    }
    return state;
  }

  Future<List<KanbanProfileEntry>> _readProfiles(RoomReadResult? state) async {
    _check();
    final roster = await widget.target.botRoster(includeSessions: false);
    _check();
    final profiles = await widget.target.kanbanProfiles();
    _check();
    final names = roster.profiles.map((p) => p.name).toSet();
    final members = state?.room.members;
    return profiles
        .where(
          (p) =>
              names.contains(p.name) &&
              (members == null ||
                  members.any(
                    (m) =>
                        !m.isPeer &&
                        (m.target == null || m.target?['kind'] == 'local') &&
                        m.profile == p.name &&
                        (m.target?['profile'] == null ||
                            m.target?['profile'] == p.name),
                  )),
        )
        .toList();
  }

  Future<void> _load() async {
    try {
      _roomState = await _readRoom();
      _check();
      _profiles = await _readProfiles(_roomState);
      _check();
      final boards = await widget.target.kanbanBoards();
      _check();
      _boards = boards.boards.where((b) => !b.archived).toList();
      _board = _boards.any((b) => b.slug == boards.current)
          ? boards.current
          : _boards.firstOrNull?.slug;
      if (widget.assign && widget.room != null) {
        final linkedBoards = _roomState!.kanbanReferences.cards
            .map((r) => r.board)
            .toSet();
        _boards = _boards.where((b) => linkedBoards.contains(b.slug)).toList();
        _board = _boards.firstOrNull?.slug;
      }
      await _loadTasks();
      _check();
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadTasks() async {
    final generation = ++_generation;
    final board = _board;
    _tasks = const [];
    _task = null;
    if (!widget.assign || board == null) return;
    List<KanbanTaskCard> tasks;
    if (widget.room != null) {
      tasks = [];
      for (final ref in _roomState!.kanbanReferences.cards.where(
        (r) => r.board == board,
      )) {
        _check();
        final detail = await widget.target.kanbanTaskDetail(
          taskId: ref.taskId,
          board: board,
        );
        _check();
        if (generation != _generation) return;
        if (detail.task.id != ref.taskId) {
          throw const WorkspaceException(WorkspaceFailure.invalid);
        }
        tasks.add(detail.task);
      }
    } else {
      final snapshot = await widget.target.kanbanBoardSnapshot(board: board);
      _check();
      tasks = snapshot.allTasks;
    }
    if (generation != _generation) return;
    _tasks = tasks.where((t) => t.status != 'archived').toList();
  }

  Future<void> _validateLastRoom(
    String assignee,
    String board,
    String? taskId,
  ) async {
    final state = await _readRoom();
    _check();
    if (state == null) return;
    if (!state.room.members.any((m) => !m.isPeer && m.profile == assignee) ||
        (taskId != null &&
            !state.kanbanReferences.cards.any(
              (r) => r.board == board && r.taskId == taskId,
            ))) {
      throw const WorkspaceException(WorkspaceFailure.denied);
    }
  }

  Future<void> _submit() async {
    if (_busy ||
        _written ||
        _board == null ||
        _assignee == null ||
        (widget.assign ? _task == null : _title.text.trim().isEmpty)) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    final board = _board!;
    final assignee = _assignee!;
    final taskId = _task;
    try {
      _check();
      final state = await _readRoom();
      _check();
      final profiles = await _readProfiles(state);
      _check();
      if (!profiles.any((p) => p.name == assignee)) {
        throw const WorkspaceException(WorkspaceFailure.denied);
      }
      final boards = await widget.target.kanbanBoards();
      _check();
      if (!boards.boards.any((b) => b.slug == board && !b.archived)) {
        throw const WorkspaceException(WorkspaceFailure.stale);
      }
      if (widget.assign) {
        if (state != null &&
            !state.kanbanReferences.cards.any(
              (r) => r.board == board && r.taskId == taskId,
            )) {
          throw const WorkspaceException(WorkspaceFailure.denied);
        }
        final detail = await widget.target.kanbanTaskDetail(
          taskId: taskId!,
          board: board,
        );
        _check();
        if (detail.task.id != taskId || detail.task.status == 'archived') {
          throw const WorkspaceException(WorkspaceFailure.stale);
        }
        await _validateLastRoom(assignee, board, taskId);
        _check();
        _written =
            true; // A lost response is not permission to duplicate a write.
        await widget.target.kanbanReassignTask(
          taskId: taskId,
          board: board,
          profile: assignee,
          reclaimFirst: true,
        );
        _written = true;
        _check();
        final confirmed = await widget.target.kanbanTaskDetail(
          taskId: taskId,
          board: board,
        );
        _check();
        if (confirmed.task.id != taskId ||
            confirmed.task.assignee != assignee) {
          throw const WorkspaceException(WorkspaceFailure.invalid);
        }
        _savedTaskId = taskId;
        _receipt = '$board / $taskId';
      } else {
        _check();
        await _validateLastRoom(assignee, board, null);
        _check();
        _written = true;
        final created = await widget.target.kanbanCreateTask(
          board: board,
          title: _title.text.trim(),
          body: _body.text,
          assignee: assignee,
        );
        _written = true;
        _check();
        final confirmed = await widget.target.kanbanTaskDetail(
          taskId: created.task.id,
          board: board,
        );
        _check();
        if (confirmed.task.id != created.task.id ||
            confirmed.task.assignee != assignee ||
            confirmed.task.title != _title.text.trim() ||
            confirmed.task.body != _body.text) {
          throw const WorkspaceException(WorkspaceFailure.invalid);
        }
        _warning = created.warning;
        _savedTaskId = confirmed.task.id;
        _receipt = '$board / ${confirmed.task.id}';
      }
      await _readRoom();
      _check();
      if (_current) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _viewSavedTask() async {
    final id = _savedTaskId;
    final board = _board;
    if (!_current || id == null || board == null) return;
    try {
      final detail = await widget.target.kanbanTaskDetail(
        taskId: id,
        board: board,
      );
      _check();
      if (detail.task.id != id) {
        throw const WorkspaceException(WorkspaceFailure.invalid);
      }
      if (!mounted) return;
      final l = context.sharedL10n;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('group-task-saved-card'),
          scrollable: true,
          title: Text(detail.task.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText('$board / $id'),
              Text(kanbanStatusLabel(l, detail.task.status)),
              Text(detail.task.assignee ?? ''),
              Text(detail.task.body),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.group_task_close),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    return AlertDialog(
      key: const Key('group-task-dialog'),
      scrollable: true,
      title: Text(widget.assign ? l.group_task_assign : l.group_task_create),
      content: SizedBox(
        width: 440,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.group_task_scheduling),
                  if (widget.room != null) ...[
                    const SizedBox(height: 8),
                    Text(l.group_task_board_only),
                    if (widget.room!.members.any((m) => m.isPeer))
                      Text(l.group_task_peer),
                  ],
                  if (_receipt != null && !_failed && _current)
                    SelectableText('${l.group_task_saved}\n$_receipt'),
                  if (_receipt != null && !_failed && _current)
                    TextButton(
                      onPressed: _viewSavedTask,
                      child: Text(l.group_task_open_board),
                    ),
                  if (_warning != null && _current) Text(_warning!),
                  if (_failed || !_current)
                    Text(
                      _written ? l.group_task_unverified : l.group_task_failed,
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('group-task-board'),
                    initialValue: _board,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.group_task_board),
                    items: [
                      for (final b in _boards)
                        DropdownMenuItem(
                          value: b.slug,
                          child: Text(
                            '${b.name} (${b.slug})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy || _written
                        ? null
                        : (value) async {
                            setState(() {
                              _board = value;
                              _busy = true;
                            });
                            try {
                              await _loadTasks();
                            } catch (_) {
                              _failed = true;
                            }
                            if (mounted) setState(() => _busy = false);
                          },
                  ),
                  const SizedBox(height: 12),
                  if (widget.assign)
                    DropdownButtonFormField<String>(
                      key: ValueKey('group-task-card-$_board'),
                      initialValue: _task,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l.group_task_card),
                      items: [
                        for (final t in _tasks)
                          DropdownMenuItem(
                            value: t.id,
                            child: Text(
                              '${t.title} (${t.id})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy || _written
                          ? null
                          : (v) => setState(() => _task = v),
                    )
                  else ...[
                    TextField(
                      key: const Key('group-task-title'),
                      controller: _title,
                      onChanged: (_) => setState(() {}),
                      enabled: !_busy && !_written,
                      decoration: InputDecoration(
                        labelText: l.group_task_title,
                      ),
                    ),
                    TextField(
                      key: const Key('group-task-body'),
                      controller: _body,
                      enabled: !_busy && !_written,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: l.group_task_description,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('group-task-assignee'),
                    initialValue: _assignee,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.group_task_agent),
                    items: [
                      for (final p in _profiles)
                        DropdownMenuItem(
                          value: p.name,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: _busy || _written
                        ? null
                        : (v) => setState(() => _assignee = v),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l.group_task_close),
        ),
        FilledButton(
          key: const Key('group-task-submit'),
          onPressed:
              _loading ||
                  _busy ||
                  _written ||
                  !_current ||
                  _board == null ||
                  _assignee == null ||
                  (widget.assign ? _task == null : _title.text.trim().isEmpty)
              ? null
              : _submit,
          child: Text(
            widget.assign ? l.group_task_assign : l.group_task_create,
          ),
        ),
      ],
    );
  }
}
