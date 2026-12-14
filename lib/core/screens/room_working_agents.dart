import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import 'room_conversation_widgets.dart';
import 'room_execution_feedback.dart';
import '../services/remote_workspace.dart'
    show RoomMember, RoomMemberActivity, RoomMemberSessionReference;

/// Only the current room's public activity, never profiles.list's global
/// activity or private tool payloads. Kept in the composer's model slot.
class RoomWorkingAgentsButton extends StatelessWidget {
  const RoomWorkingAgentsButton({
    super.key,
    required this.presentation,
    required this.feedback,
    required this.expanded,
    required this.onPressed,
  });
  final RoomConversationPresentation presentation;
  final RoomExecutionFeedback feedback;
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final members = presentation.activeMembers;
    final first = members.firstOrNull;
    final state = feedback.phase == RoomExecutionPhase.quiescent
        ? l.ng_group_feedback_quiet_short
        : feedback.label(context);
    final label = first == null
        ? state
        : '$state · ${first.title} · ${l.ng_group_workspace_active(members.length)}';
    final tone = switch (feedback.phase) {
      RoomExecutionPhase.working ||
      RoomExecutionPhase.queued ||
      RoomExecutionPhase.stopping => c.success,
      RoomExecutionPhase.waiting ||
      RoomExecutionPhase.needsAttention ||
      RoomExecutionPhase.pausedRounds ||
      RoomExecutionPhase.pausedMessages ||
      RoomExecutionPhase.pausedTime ||
      RoomExecutionPhase.pausedProvider => c.warning,
      _ => c.text3,
    };
    return Semantics(
      expanded: expanded,
      child: InkWell(
        key: const Key('room-working-agents-toggle'),
        borderRadius: BorderRadius.circular(NgRadii.full),
        onTap: onPressed,
        child: Tooltip(
          message:
              '${expanded ? l.ng_group_workspace_collapse : l.ng_group_workspace_expand}\n$label\n${feedback.checkedLabel(context)}',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                if (first != null) ...[
                  presentation.face(context, first, size: 20),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact =
                          first != null && constraints.maxWidth < 180;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (compact)
                            Row(
                              key: ValueKey(
                                'room-execution-${feedback.phase.name}',
                              ),
                              children: [
                                Expanded(
                                  child: Text(
                                    first.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NgType.caption.copyWith(color: tone),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${members.length}',
                                  semanticsLabel: l.ng_group_workspace_active(
                                    members.length,
                                  ),
                                  style: NgType.caption.copyWith(color: tone),
                                ),
                              ],
                            )
                          else
                            Text(
                              label,
                              key: ValueKey(
                                'room-execution-${feedback.phase.name}',
                              ),
                              maxLines: first == null ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.caption.copyWith(color: tone),
                            ),
                          Text(
                            feedback.checkedLabel(context),
                            key: const Key('room-execution-last-observation'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.caption.copyWith(
                              color: c.text3,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: c.text3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RoomWorkingAgentsPanel extends StatelessWidget {
  const RoomWorkingAgentsPanel({
    super.key,
    required this.presentation,
    required this.feedback,
    this.onContinue,
    this.canOpenMember,
    this.onOpenMember,
    this.canOpenMemberTask,
    this.onOpenMemberTask,
    this.taskDock,
  });
  final RoomConversationPresentation presentation;
  final RoomExecutionFeedback feedback;
  final VoidCallback? onContinue;
  // Consumer seams: the gateway DTO adapter must provide authoritative targets
  // and task linkage. No profile-name/session or same-title task inference here.
  final bool Function(RoomMember member)? canOpenMember;
  final ValueChanged<RoomMember>? onOpenMember;
  final bool Function(RoomMember member, RoomMemberSessionReference reference)?
  canOpenMemberTask;
  final void Function(RoomMember member, RoomMemberSessionReference reference)?
  onOpenMemberTask;
  final Widget? taskDock;

  IconData _taskIcon(String status) => switch (status) {
    'blocked' => Icons.error_outline,
    'waiting' || 'awaiting_approval' => Icons.hourglass_top_outlined,
    'stopping' => Icons.stop_circle_outlined,
    'queued' => Icons.schedule,
    _ => Icons.play_circle_outline,
  };

  Widget _multiTaskRow(
    BuildContext context,
    NgColors c,
    AppLocalizations l,
    RoomMember member,
    RoomMemberActivity task,
    int index,
  ) {
    final taskKey = task.taskId ?? '$index';
    final reference = task.sessionReference;
    final openable =
        !member.isPeer &&
        reference != null &&
        canOpenMemberTask?.call(member, reference) == true &&
        onOpenMemberTask != null;
    final statusColor = presentation.taskStatusColor(context, task.status);
    final safeTool = RoomConversationPresentation.safeTool(task.tool);
    final label = [
      presentation.taskStatusLabel(context, task.status),
      if (safeTool.isNotEmpty) safeTool,
      if (task.taskId != null) task.taskId!,
    ].join(' · ');
    return Padding(
      key: ValueKey('room-working-agent-task-${member.memberId}-$taskKey'),
      padding: const EdgeInsetsDirectional.fromSTEB(36, 3, 0, 3),
      child: InkWell(
        key: ValueKey('room-open-agent-task-${member.memberId}-$taskKey'),
        borderRadius: BorderRadius.circular(NgRadii.sm),
        onTap: openable
            ? () {
                if (!member.isPeer &&
                    canOpenMemberTask?.call(member, reference) == true) {
                  onOpenMemberTask?.call(member, reference);
                }
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              Icon(_taskIcon(task.status), size: 15, color: statusColor),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.caption.copyWith(color: statusColor),
                    ),
                    if (!openable)
                      Text(
                        l.ng_group_workspace_chat_unavailable,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                  ],
                ),
              ),
              if (openable)
                Tooltip(
                  message: l.history_open_chat,
                  child: Icon(Icons.open_in_new, size: 16, color: c.accentText),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final members = presentation.activeMembers;
    return Column(
      key: const Key('room-working-agents-panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          feedback.label(context),
          key: const Key('room-execution-detail'),
          style: NgType.label.copyWith(color: c.text),
        ),
        Text(
          feedback.checkedLabel(context),
          style: NgType.caption.copyWith(color: c.text3),
        ),
        if (feedback.safeActivity case final activity?)
          Text(
            l.ng_group_feedback_last_activity(activity),
            style: NgType.caption.copyWith(color: c.text3),
          ),
        if (onContinue != null)
          TextButton(
            key: const Key('room-feedback-continue'),
            onPressed: onContinue,
            child: Text(l.ng_h1mg_room_continue_action),
          ),
        for (final member in members)
          Builder(
            builder: (context) {
              final memberTasks = presentation.activeTasksFor(member);
              final multiTask = memberTasks.length > 1;
              final openableSingle =
                  !multiTask &&
                  !member.isPeer &&
                  canOpenMember?.call(member) == true &&
                  onOpenMember != null;
              return Padding(
                key: ValueKey('room-working-agent-${member.memberId}'),
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      key: ValueKey('room-open-agent-${member.memberId}'),
                      onTap: openableSingle
                          ? () {
                              if (!member.isPeer &&
                                  canOpenMember?.call(member) == true) {
                                onOpenMember?.call(member);
                              }
                            }
                          : null,
                      child: Row(
                        children: [
                          presentation.face(context, member, size: 28),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  member.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NgType.label.copyWith(color: c.text),
                                ),
                                Text(
                                  [
                                    presentation.status(context, member),
                                    if (presentation.tool(member).isNotEmpty)
                                      presentation.tool(member),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NgType.caption.copyWith(color: c.text2),
                                ),
                                // Only a confirmed current local attempt can open.
                                // Never substitute the profile's canonical/last chat.
                                if (!multiTask && !openableSingle)
                                  Text(
                                    l.ng_group_workspace_chat_unavailable,
                                    style: NgType.caption.copyWith(
                                      color: c.text3,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (openableSingle)
                            Tooltip(
                              message: l.history_open_chat,
                              child: Icon(
                                Icons.open_in_new,
                                size: 18,
                                color: c.accentText,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (multiTask)
                      for (var i = 0; i < memberTasks.length; i++)
                        _multiTaskRow(
                          context,
                          c,
                          l,
                          member,
                          memberTasks[i],
                          i,
                        ),
                  ],
                ),
              );
            },
          ),
        const Divider(),
        if (taskDock != null)
          taskDock!
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.view_kanban_outlined, size: 18, color: c.text3),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.ng_group_workspace_kanban_unavailable,
                  key: const Key('room-kanban-unavailable'),
                  style: NgType.caption.copyWith(color: c.text3),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
