part of 'chat_view.dart';

// "Separate bubble for each message" (Settings › Appearance): an assistant
// turn drawn as the messages it sent between tool calls, each in its own
// bubble with its own Copy, and the tool calls between them as rows. The
// turn is still one [NgAssistantItem]; this only projects it
// ([ngReplyParts]), so the switch re-draws a transcript without a reload.

/// The bubbles and tool rows of [item]; the text of its last message (what
/// the turn's own action row copies in this layout), and that message's
/// reaction id and anchor (what the turn's own React acts on).
typedef _ReplyBubbles = ({
  List<Widget> children,
  String? lastMessage,
  String? lastReactionId,
  String? lastAnchor,
});

extension _SeparateReplyBubbles on _AssistantBlockState {
  /// [hideText] keeps the tool rows but drops the message bubbles, for a
  /// reply whose text is the `[SILENT]` token (#540).
  _ReplyBubbles _replyBubbles(
    NgColors c,
    NgAssistantItem item, {
    bool hideText = false,
  }) {
    final parts = ngReplyParts(item);
    final keep = <String>{};
    final last = parts.lastIndexWhere((part) => part.isMessage);
    final single = parts.where((part) => part.isMessage).length == 1;
    // A one-message reply keeps the reaction it has in the single layout.
    String reactionId(int index) => item.open
        ? ''
        : single
        ? ngReactionId(item)
        : ngReactionId(item, index);
    final children = <Widget>[];
    var batch = 0;
    for (final (i, part) in parts.indexed) {
      final text = part.text;
      if (text == null) {
        // Each run of consecutive calls between two messages is one
        // collapsed "Tools" line; a message always ends the run, so calls
        // never fold across the prose between them.
        final n = batch++;
        final batchId = part.tools.first.id;
        children.add(
          _withExpansion((context) {
            final open = widget.isToolBatchOpen?.call(batchId) ?? false;
            return _toolsDisclosure(
              key: ValueKey('ng-tools-batch-${item.key}-$n'),
              tools: part.tools,
              open: open,
              onToggle: () => widget.onToggleToolBatch?.call(batchId, !open),
            );
          }),
        );
        continue;
      }
      if (hideText) continue;
      final react = item.open
          ? null
          : MessageReaction.action(
              context,
              id: reactionId(part.index),
              anchor: _reactionAnchor('bubble-${part.index}'),
            );
      children.add(
        ReactionBubble(
          id: reactionId(part.index),
          anchor: _reactionAnchor('bubble-${part.index}'),
          child: Container(
            key: ValueKey('ng-reply-bubble-${part.index}'),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(NgRadii.md),
              border: Border.all(color: c.stroke),
            ),
            child: TranscriptSelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: _content(c, item, text: text, keep: keep),
              ),
            ),
          ),
        ),
      );
      // The last message's actions are the turn's own row, under it all.
      if (!item.open && i != last) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ActionIcon(
                  key: ValueKey('ng-reply-bubble-copy-${part.index}'),
                  fullTarget: true,
                  icon: Icons.copy_rounded,
                  tooltip: ngL.ng_copy,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: text));
                    ngToast(context, ngL.ng_copied);
                  },
                ),
                if (react != null)
                  _ActionIcon(
                    key: ValueKey('ng-reply-bubble-react-${part.index}'),
                    fullTarget: true,
                    icon: Icons.add_reaction_outlined,
                    tooltip: ngL.ng_bubbles_react,
                    onTap: react,
                  ),
              ],
            ),
          ),
        );
      }
    }
    _prose.removeWhere((key, _) => !keep.contains(key));
    return (
      children: children,
      lastMessage: last < 0 ? null : parts[last].text,
      lastReactionId: last < 0 ? null : reactionId(parts[last].index),
      lastAnchor: last < 0 ? null : 'bubble-${parts[last].index}',
    );
  }
}

/// The turn's overflow in the separate-bubbles layout: Copy all copies the
/// whole turn, exactly as the single-bubble Copy does.
class _ReplyOverflow extends StatelessWidget {
  const _ReplyOverflow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return PopupMenuButton<String>(
      key: const ValueKey('ng-reply-overflow'),
      tooltip: ngL.ng_bubbles_more_actions,
      icon: Icon(Icons.more_horiz, size: 17, color: c.text3),
      onSelected: (value) {
        if (value != 'copy-all') return;
        Clipboard.setData(ClipboardData(text: text));
        ngToast(context, ngL.ng_copied);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const ValueKey('ng-reply-copy-all'),
          value: 'copy-all',
          child: Text(ngL.ng_bubbles_copy_all),
        ),
      ],
    );
  }
}
