// On-demand "Show all" controls for truncated transcript rows in NextGen chat.
import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/session_timeline.dart';
import '../theme/nextgen_theme.dart';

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
