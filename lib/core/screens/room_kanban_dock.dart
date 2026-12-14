import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/session_dock.dart' show NgDock;
import '../l10n/l10n.dart';
import '../services/chat_kanban_dock.dart';
import '../services/remote_workspace.dart';
import '../widgets/kanban_dock.dart' show kanbanStatusIcon, kanbanStatusLabel;
import 'room_conversation_widgets.dart';

/// Persistent bottom strip for a group room's active and blocked associated
/// Kanban tasks. Hidden when there are no confirmed active or blocked links,
/// yellow for active-only, red precedence when any task is blocked.
class RoomActiveTasksBar extends StatelessWidget {
  const RoomActiveTasksBar({
    super.key,
    required this.dock,
    required this.references,
    required this.supported,
    required this.presentation,
    required this.expanded,
    required this.onToggle,
    required this.scrollController,
    required this.resolveOwnerMember,
    required this.canOpenTaskSession,
    required this.onOpenTaskSession,
  });

  final ChatKanbanDockController dock;
  final RoomKanbanReferences references;
  final bool supported;
  final RoomConversationPresentation presentation;
  final bool expanded;
  final VoidCallback onToggle;
  final ScrollController scrollController;
  final RoomMember? Function(ChatKanbanCard card) resolveOwnerMember;
  final bool Function(ChatKanbanCard card) canOpenTaskSession;
  final ValueChanged<ChatKanbanCard> onOpenTaskSession;

  @override
  Widget build(BuildContext context) {
    if (!supported ||
        references.status != RoomKanbanReferenceStatus.ready ||
        references.cards.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: dock,
      builder: (context, _) {
        if (dock.block?.refusesOpen == true) return const SizedBox.shrink();
        final blocked = <ChatKanbanCard>[];
        final active = <ChatKanbanCard>[];
        for (final card in dock.cards) {
          if (!card.confirmed || card.archived) continue;
          if (isRoomBlockedKanbanStatus(card.status)) {
            blocked.add(card);
          } else if (isRoomActiveKanbanStatus(card.status)) {
            active.add(card);
          }
        }
        if (blocked.isEmpty && active.isEmpty) return const SizedBox.shrink();

        final l = context.sharedL10n;
        final c = NgColors.of(context);
        final hasBlocked = blocked.isNotEmpty;
        final tone = hasBlocked ? c.danger : c.warning;
        final fill = hasBlocked ? c.dangerSoft : c.warningSoft;
        final border = tone.withValues(alpha: 0.45);
        final summary = [
          if (blocked.isNotEmpty) l.ng_room_tasks_blocked(blocked.length),
          if (active.isNotEmpty) l.ng_board_active('${active.length}'),
        ].join(' · ');
        final ordered = [...blocked, ...active];

        final bar = Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Container(
            key: const Key('room-active-tasks-bar'),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(NgRadii.md),
              border: Border.all(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  button: true,
                  expanded: expanded,
                  label:
                      '${expanded ? l.ng_hide_kanban : l.ng_show_kanban} · $summary',
                  child: InkWell(
                    key: const Key('room-active-tasks-toggle'),
                    onTap: onToggle,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 34),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasBlocked
                                  ? Icons.error_outline
                                  : Icons.pending_actions_outlined,
                              size: 17,
                              color: tone,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                summary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.label.copyWith(color: tone),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              expanded ? Icons.expand_less : Icons.expand_more,
                              size: 18,
                              color: tone,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (expanded) ...[
                  Divider(height: 1, thickness: 1, color: border),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Scrollbar(
                      controller: scrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        key: const Key('room-active-tasks-scroll'),
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Column(
                          key: const Key('room-active-tasks-panel'),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final card in ordered)
                              _RoomActiveTaskRow(
                                key: ValueKey(
                                  'room-active-task-row-${card.board ?? ''}/${card.id}',
                                ),
                                card: card,
                                presentation: presentation,
                                ownerMember: resolveOwnerMember(card),
                                canOpen: canOpenTaskSession(card),
                                onOpen: () {
                                  if (canOpenTaskSession(card)) {
                                    onOpenTaskSession(card);
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
        return expanded ? bar : SingleChildScrollView(child: bar);
      },
    );
  }
}

class _RoomActiveTaskRow extends StatelessWidget {
  const _RoomActiveTaskRow({
    super.key,
    required this.card,
    required this.presentation,
    required this.ownerMember,
    required this.canOpen,
    required this.onOpen,
  });

  final ChatKanbanCard card;
  final RoomConversationPresentation presentation;
  final RoomMember? ownerMember;
  final bool canOpen;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final blocked = isRoomBlockedKanbanStatus(card.status);
    final statusColor = blocked ? c.danger : c.warning;
    final statusIcon = blocked
        ? Icons.error_outline
        : kanbanStatusIcon(card.status);
    final statusText = kanbanStatusLabel(l, card.status);
    final ownerLabel = ownerMember?.title ??
        (card.assignee != null && card.assignee!.isNotEmpty
            ? '@${card.assignee}'
            : '');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        key: ValueKey('room-active-task-open-${card.board ?? ''}/${card.id}'),
        borderRadius: BorderRadius.circular(NgRadii.sm),
        onTap: canOpen ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              if (ownerMember != null)
                presentation.face(context, ownerMember!, size: 24)
              else
                CircleAvatar(
                  radius: 14,
                  backgroundColor: c.surface2,
                  child: Icon(Icons.person_outline, size: 16, color: c.text3),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(statusIcon, size: 13, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusText,
                          style: NgType.caption.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (ownerLabel.isNotEmpty) ...[
                          Text(
                            ' · ',
                            style: NgType.caption.copyWith(color: c.text3),
                          ),
                          Expanded(
                            child: Text(
                              ownerLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.caption.copyWith(color: c.text2),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (!canOpen)
                      Text(
                        l.ng_group_workspace_chat_unavailable,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                  ],
                ),
              ),
              if (canOpen)
                Tooltip(
                  message: l.history_open_chat,
                  child: Icon(Icons.open_in_new, size: 17, color: c.accentText),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ordinary task dock, backed only by current authoritative room links.
/// NgDock owns one visibility/route attachment; no card adds its own poller.
class RoomKanbanDock extends StatelessWidget {
  const RoomKanbanDock({
    super.key,
    required this.dock,
    required this.references,
    required this.supported,
    required this.onOpenCard,
    required this.onShowAll,
    required this.available,
  });
  final ChatKanbanDockController dock;
  final RoomKanbanReferences references;
  final bool supported;
  final ValueChanged<ChatKanbanCard> onOpenCard;
  final VoidCallback onShowAll;
  final double available;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    Widget message(String key, String text) => Padding(
      key: ValueKey(key),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Tooltip(
        message: text,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: NgType.caption.copyWith(color: c.text3),
        ),
      ),
    );
    if (!supported ||
        references.status == RoomKanbanReferenceStatus.unsupported) {
      return message(
        'room-kanban-unavailable',
        l.ng_group_workspace_kanban_unavailable,
      );
    }
    if (references.status == RoomKanbanReferenceStatus.failed) {
      return message('room-kanban-failed', l.ng_room_tasks_failed);
    }
    if (references.cards.isEmpty) {
      return message('room-kanban-empty', l.ng_room_tasks_empty);
    }
    return ListenableBuilder(
      listenable: dock,
      // The room composer can be shorter than the scaled dock header.
      // Keep every control reachable rather than overflowing its flex slot.
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Keep the shared dock mounted even while the details read is pending:
            // its route/pane attachment is what starts and stops the source.
            NgDock(
              kanban: dock,
              available: available,
              onOpenKanbanCard: onOpenCard,
              onShowAllKanban: onShowAll,
              onOpenControl: () {},
              onStopSubagent: (_) async {},
            ),
            if (dock.loading && dock.cards.every((card) => !card.confirmed))
              message('room-kanban-loading', l.loading),
            if (!dock.loading && dock.cards.isEmpty && dock.block == null)
              message('room-kanban-failed', l.ng_room_tasks_failed),
          ],
        ),
      ),
    );
  }
}
