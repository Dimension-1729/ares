// `[SILENT]` control-token suppression for NextGen (#540).
//
// The cron prompt contract (`core/models/cron_task_prompt.dart`) lets an
// agent answer exactly `[SILENT]` to mean "nothing to report". The token is
// machinery, not content, so NextGen hides it at the projection seam: the
// transcript list, notifications, auto read-aloud and the local unread mark.
// Ingress and history rows are never changed.
import '../../core/models/session.dart';
import 'chat_controller.dart';
import 'seen_chats.dart';

/// The literal control token, matched exactly after trimming.
const ngSilentToken = '[SILENT]';

/// Longer texts can never be the token; skip trimming big replies.
const _maxSilentChars = 64;

/// Whether a finished assistant text is exactly the control token.
bool ngIsSilentText(String text) =>
    text.length <= _maxSilentChars && text.trim() == ngSilentToken;

/// Whether [item]'s reply text must not be shown: it is exactly the token,
/// or, while the reply still streams, everything so far is a non-empty
/// prefix of it (so a `[SILENT]` bubble never flashes up mid-stream).
bool ngSilentReplyText(NgAssistantItem item) {
  final text = item.text;
  if (text.isEmpty || text.length > _maxSilentChars) return false;
  final trimmed = text.trim();
  if (trimmed == ngSilentToken) return true;
  return item.open && trimmed.isNotEmpty && ngSilentToken.startsWith(trimmed);
}

/// Whether the whole row is hidden: an assistant reply whose only content is
/// the (possibly still streaming) token. A reply that also thought or used
/// tools keeps its row; only its text is hidden.
bool ngIsSilentReplyItem(NgItem item) =>
    item is NgAssistantItem &&
    item.tools.isEmpty &&
    item.reasoning.trim().isEmpty &&
    ngSilentReplyText(item);

/// [items] without silent assistant rows. Returns [items] itself when there
/// is nothing to hide, so the common case allocates nothing.
List<NgItem> ngWithoutSilentReplies(List<NgItem> items) {
  if (!items.any(ngIsSilentReplyItem)) return items;
  return [
    for (final item in items)
      if (!ngIsSilentReplyItem(item)) item,
  ];
}

/// Whether the turn that just finished in [chat] answered only with the
/// control token, so it must not notify the user.
bool ngTurnEndedSilently(NgChatController chat) {
  if (chat.lastTurnFailed) return false;
  final reply = chat.items.whereType<NgAssistantItem>().lastOrNull;
  return reply != null && !reply.open && ngIsSilentText(reply.text);
}

/// Keeps a chat whose turn ended silently from turning unread on this
/// device: records a local look at the turn's end unless the chat already
/// had unseen progress ([wasUnread]). Local only; no gateway write.
void ngKeepSilentTurnSeen(
  NgSeenStore seen,
  String id, {
  Session? row,
  required bool wasUnread,
}) {
  if (wasUnread) return;
  final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
  final activity = row == null
      ? 0.0
      : (row.lastActive > 0 ? row.lastActive : row.startedAt);
  seen.markLooked(id, activity > now ? activity : now);
}
