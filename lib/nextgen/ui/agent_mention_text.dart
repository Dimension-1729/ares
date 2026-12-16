import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/composer/agent_mentions.dart';
import 'transcript_selection_to_composer.dart';

/// Selectable user-message text that paints known `@handles` in the composer
/// accent and opens [onTap] for each one. Selection and the transcript menu
/// stay the same as [TranscriptSelectableText].
class AgentMentionSelectable extends StatefulWidget {
  const AgentMentionSelectable(
    this.data, {
    super.key,
    this.style,
    required this.mentions,
    required this.onTap,
  });

  final String data;
  final TextStyle? style;
  final List<AgentMentionToken> mentions;
  final void Function(String handle) onTap;

  @override
  State<AgentMentionSelectable> createState() => _AgentMentionSelectableState();
}

class _AgentMentionSelectableState extends State<AgentMentionSelectable> {
  TranscriptSelectionController? _controller;
  final _recognizers = <String, TapGestureRecognizer>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = TranscriptSelectionScope.maybeOf(context)?.controller;
    if (!identical(_controller, next)) {
      _controller?.clearIfSource(this);
      _controller = next;
    }
  }

  @override
  void dispose() {
    _controller?.clearIfSource(this);
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _recognizer(String handle) =>
      _recognizers[handle] ??= TapGestureRecognizer()
        ..onTap = () => widget.onTap(handle);

  @override
  Widget build(BuildContext context) {
    final accent = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w500,
    );
    final children = <InlineSpan>[];
    var cursor = 0;
    for (final token in widget.mentions) {
      if (token.start < cursor || token.end > widget.data.length) continue;
      if (token.start > cursor) {
        children.add(
          TextSpan(text: widget.data.substring(cursor, token.start)),
        );
      }
      children.add(
        TextSpan(
          text: widget.data.substring(token.start, token.end),
          style: accent,
          recognizer: _recognizer(token.handle),
          mouseCursor: SystemMouseCursors.click,
        ),
      );
      cursor = token.end;
    }
    if (cursor < widget.data.length) {
      children.add(TextSpan(text: widget.data.substring(cursor)));
    }
    return SelectableText.rich(
      TextSpan(children: children),
      style: widget.style,
      contextMenuBuilder: transcriptSelectableTextMenu,
      onSelectionChanged: (selection, _) =>
          _controller?.updateFromTextSelection(this, widget.data, selection),
    );
  }
}
