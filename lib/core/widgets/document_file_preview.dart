import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../render/rich_blocks.dart';
import '../render/rich_transcript.dart';
import 'markdown_file_preview.dart';

bool isHtmlFilename(String filename) =>
    RegExp(r'\.(?:html?|xhtml)$', caseSensitive: false).hasMatch(filename);

bool isDocumentPreviewFilename(String filename) =>
    isHtmlFilename(filename) || isMarkdownFilename(filename);

/// Displays text already admitted by the owning file route. Never loads files,
/// supplies authenticated origins, or gives document scripts a chat callback.
class DocumentFilePreview extends StatelessWidget {
  const DocumentFilePreview({
    required this.filename,
    required this.text,
    super.key,
  });

  final String filename;
  final String text;

  @override
  Widget build(BuildContext context) => isHtmlFilename(filename)
      ? HtmlFilePreview(text: text)
      : MarkdownFilePreview(text: text);
}

class HtmlFilePreview extends StatefulWidget {
  const HtmlFilePreview({required this.text, super.key});

  final String text;

  @override
  State<HtmlFilePreview> createState() => _HtmlFilePreviewState();
}

class _HtmlFilePreviewState extends State<HtmlFilePreview> {
  static const _maxChars = 128 * 1024;
  bool _source = false;
  late bool _tooLarge;
  late String _text;
  SandboxDocument? _document;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(HtmlFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _prepare();
  }

  void _prepare() {
    _source = false;
    var end = widget.text.length.clamp(0, _maxChars);
    if (end < widget.text.length && end > 0) {
      final last = widget.text.codeUnitAt(end - 1);
      if (last >= 0xd800 && last <= 0xdbff) end--;
    }
    _text = widget.text.substring(0, end);
    // Bound both bytes/characters and recursive DOM work. Do not render a
    // partially received script/page; the owning route retains full download.
    _tooLarge =
        widget.text.length > _maxChars ||
        _text.codeUnits.where((unit) => unit == 60).take(2049).length > 2048;
    _document = _tooLarge ? null : parseSandboxedHtml(_text);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
            key: const Key('html-preview-source-toggle'),
            label: Text(context.sharedL10n.markdown_source),
            selected: _source,
            onSelected: (value) => setState(() => _source = value),
          ),
        ),
        if (_tooLarge) Text(context.sharedL10n.render_artifact_too_long),
        if (_document case final document? when !_source)
          SandboxHtmlDocumentView(document: document)
        else
          SelectableText(
            _text,
            key: const Key('html-preview-source'),
            style: const TextStyle(fontFamily: 'monospace'),
          ),
      ],
    ),
  );
}
