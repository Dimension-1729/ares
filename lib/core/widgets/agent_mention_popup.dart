import 'package:flutter/material.dart';

import '../bots/agent_activity.dart';
import '../l10n/l10n.dart';
import '../../nextgen/theme/nextgen_theme.dart';

/// Warning wash and label around a message that is asking the reader.
Widget asksYouFrame(
  BuildContext context, {
  required bool asks,
  required String keySuffix,
  required Color warning,
  required Color wash,
  required Widget child,
}) {
  if (!asks) return child;
  return DecoratedBox(
    key: ValueKey('asks-you-$keySuffix'),
    decoration: BoxDecoration(
      color: wash,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: warning, width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.sharedL10n.ng_message_asks_you,
            style: NgType.caption.copyWith(
              color: warning,
              fontWeight: FontWeight.w600,
            ),
          ),
          child,
        ],
      ),
    ),
  );
}

/// Status line used by the composer `@` list and the mention popup.
({String text, Color color}) agentMentionStatus(
  BuildContext context,
  AgentActivity activity,
) {
  final l = context.sharedL10n;
  final c = NgColors.of(context);
  return switch (activity) {
    AgentActivity.idle => (text: l.status_idle, color: c.text3),
    AgentActivity.working => (
      text: l.ng_agent_status_working,
      color: c.success,
    ),
    AgentActivity.waiting => (
      text: l.ng_agent_status_waiting,
      color: c.warning,
    ),
    AgentActivity.error => (text: l.ng_agent_status_error, color: c.danger),
  };
}

/// Small card for a tagged agent: face, name, handle and current status.
///
/// [live] rebuilds the status (and a face that listens itself) while the
/// card is open. Room status that is not on the activity board passes null.
Future<void> showAgentMentionCard(
  BuildContext context, {
  required String title,
  required String handle,
  required String subtitle,
  required Widget face,
  required String Function(BuildContext context) statusText,
  required Color Function(BuildContext context) statusColor,
  Listenable? live,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      Widget card(BuildContext context) {
        final c = NgColors.of(context);
        final status = statusText(context);
        final color = statusColor(context);
        return Dialog(
          key: const ValueKey('agent-mention-popup'),
          backgroundColor: c.surface2,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  face,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: NgType.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          handle.startsWith('@') ? handle : '@$handle',
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          status,
                          key: const ValueKey('agent-mention-status'),
                          style: NgType.caption.copyWith(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle.trim(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: NgType.caption.copyWith(color: c.text2),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final listenable = live;
      if (listenable == null) return card(dialogContext);
      return ListenableBuilder(
        listenable: listenable,
        builder: (context, _) => card(context),
      );
    },
  );
}
