import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import 'room_conversation_widgets.dart';

/// Only the current room's public activity, never profiles.list's global
/// activity or private tool payloads. Kept in the composer's model slot.
class RoomWorkingAgentsButton extends StatelessWidget {
  const RoomWorkingAgentsButton({
    super.key,
    required this.presentation,
    required this.expanded,
    required this.onPressed,
  });
  final RoomConversationPresentation presentation;
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final members = presentation.activeMembers;
    final first = members.firstOrNull;
    final label = !presentation.activityKnown
        ? l.ng_bots_room_unknown
        : first == null
        ? l.ng_group_workspace_no_active
        : '${first.title} · ${l.ng_group_workspace_active(members.length)}';
    return Semantics(
      expanded: expanded,
      child: InkWell(
        key: const Key('room-working-agents-toggle'),
        borderRadius: BorderRadius.circular(NgRadii.full),
        onTap: onPressed,
        child: Tooltip(
          message: expanded
              ? l.ng_group_workspace_collapse
              : l.ng_group_workspace_expand,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                if (first != null) ...[
                  presentation.face(context, first, size: 20),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(color: c.text),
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
  const RoomWorkingAgentsPanel({super.key, required this.presentation});
  final RoomConversationPresentation presentation;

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
        if (members.isEmpty)
          Text(
            presentation.activityKnown
                ? l.ng_group_workspace_no_active
                : l.ng_bots_room_unknown,
            style: NgType.caption.copyWith(color: c.text3),
          ),
        for (final member in members)
          Padding(
            key: ValueKey('room-working-agent-${member.memberId}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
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
                        style: NgType.caption.copyWith(color: c.text2),
                      ),
                      // Core currently provides no authoritative room-session
                      // target. Never substitute this profile's unrelated chat.
                      Text(
                        l.ng_group_workspace_chat_unavailable,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const Divider(),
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
