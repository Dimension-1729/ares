import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/session_dock.dart' show NgDock;
import '../l10n/l10n.dart';
import '../services/chat_kanban_dock.dart';
import '../services/remote_workspace.dart';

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
