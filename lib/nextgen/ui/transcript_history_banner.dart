// History-window return banner and on-demand "Show all" control for truncated
// transcript rows in NextGen chat.
import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/session_timeline.dart';
import '../theme/nextgen_theme.dart';

/// Compact banner shown at the top of the transcript while the user is viewing
/// a bounded historical window loaded via `GET /api/sessions/{id}/messages/around`.
class NgHistoryWindowBanner extends StatelessWidget {
  const NgHistoryWindowBanner({
    super.key,
    required this.onJumpToLatest,
    this.loading = false,
  });

  final VoidCallback onJumpToLatest;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return Container(
      key: const ValueKey('ng-history-window-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface2,
        border: Border(bottom: BorderSide(color: c.stroke)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history, size: 15, color: c.text3),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l10n.ng_h1tt_viewing_earlier_history,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(color: c.text2),
                ),
              ),
            ],
          ),
          TextButton.icon(
            key: const ValueKey('ng-history-jump-latest'),
            onPressed: loading ? null : onJumpToLatest,
            style: TextButton.styleFrom(
              foregroundColor: c.accentText,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: loading
                ? SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.75,
                      color: c.accentText,
                    ),
                  )
                : const Icon(Icons.vertical_align_bottom, size: 15),
            label: Text(
              l10n.ng_h1tt_jump_to_latest,
              style: NgType.label.copyWith(color: c.accentText),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline "Show all" control for a truncated message or tool output row.
/// Triggers `GET /api/sessions/{id}/messages/{message_id}` on demand.
class NgShowAllButton extends StatelessWidget {
  const NgShowAllButton({
    super.key,
    required this.onShowAll,
    this.contentBytes,
    this.loading = false,
    this.error,
    this.onBubble = false,
  });

  final VoidCallback onShowAll;
  final int? contentBytes;
  final bool loading;
  final String? error;

  /// True when drawn inside a tinted user bubble where [NgColors.onUserBubble]
  /// provides contrast.
  final bool onBubble;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final formatted = formatTruncatedBytes(contentBytes);
    final label = formatted == null
        ? l10n.ng_h1tt_show_all
        : l10n.ng_h1tt_show_all_with_size(formatted);
    final fg = onBubble ? c.onUserBubble : c.accentText;
    final muted = onBubble ? c.onUserBubble.withValues(alpha: 0.85) : c.danger;

    if (loading) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 1.75, color: fg),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.ng_h1tt_loading_full_message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NgType.caption.copyWith(color: fg),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          if (error != null)
            Text(error!, style: NgType.caption.copyWith(color: muted)),
          TextButton.icon(
            key: const ValueKey('ng-show-all-button'),
            onPressed: onShowAll,
            style: TextButton.styleFrom(
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.unfold_more, size: 15),
            label: Text(
              error != null ? l10n.ng_h1tt_retry : label,
              style: NgType.label.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
