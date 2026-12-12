import 'package:flutter/material.dart';

import '../../nextgen/ui/markdown_prose.dart';
import '../../nextgen/ui/markdown_runs.dart';
import '../render/rich_transcript.dart';
import '../widgets/markdown_code_block.dart';
import '../widgets/transcript_body.dart';

/// Public text only. The source is kept verbatim. Reuse normal chat's prose,
/// table and syntax-highlighted copyable code components, with no room-foreign
/// files client, executable widgets or session navigation from message links.
class RoomMessageBody extends StatefulWidget {
  const RoomMessageBody({super.key, required this.text});
  final String text;

  @override
  State<RoomMessageBody> createState() => _RoomMessageBodyState();
}

class _RoomMessageBodyState extends State<RoomMessageBody> {
  String? _source;
  List<Widget> _blocks = const [];

  @override
  Widget build(BuildContext context) {
    // Child widgets consume theme/reading preferences themselves. Cache the
    // immutable parsed structure so status polls do not reparse long replies.
    if (_source != widget.text) {
      _source = widget.text;
      _blocks = [
        for (final (text, code) in ngSplitCodeFences(widget.text))
          if (code)
            Builder(
              builder: (context) {
                final fence = ngCodeFenceParts(text);
                return MarkdownCodeBlock(
                  code: fence.code,
                  language: fence.language,
                  selectable: false,
                  showCopyLabel: true,
                );
              },
            )
          else
            ...richProseWidgets(
              text: text,
              // Only normal prose/tables: no HTML/board/file directive reader.
              tablesOnly: true,
              markdown: (text) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final chunk in ngMarkdownChunks(text))
                    transcriptBody(NgMarkdownProse(text: chunk)),
                ],
              ),
            ),
      ];
    }
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _blocks,
      ),
    );
  }
}
