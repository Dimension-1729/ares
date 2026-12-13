final _ngFenceMarkerRe = RegExp(r'^\s{0,3}(`{3,}|~{3,})');
final _ngFenceOpeningRe = RegExp(r'^\s{0,3}(`{3,}|~{3,})(.*)$');
final _ngTrailingCrRe = RegExp(r'\r$');
final _ngFenceWsRe = RegExp(r'\s+');

/// Splits Markdown into (text, isCode) runs on fenced code blocks, keeping
/// each fence verbatim. An unclosed fence runs to the end, as Markdown does.
List<(String, bool)> ngSplitCodeFences(String text) {
  if (text.isEmpty) return const [];
  if (!text.contains('```') && !text.contains('~~~')) {
    return [(text, false)];
  }
  final out = <(String, bool)>[];
  final buffer = StringBuffer();
  String? fence;
  void flush(bool code) {
    if (buffer.isEmpty) return;
    out.add((buffer.toString(), code));
    buffer.clear();
  }

  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final eol = i == lines.length - 1 ? '' : '\n';
    final marker = _ngFenceMarkerRe.firstMatch(line)?.group(1);
    if (fence == null && marker != null) {
      flush(false);
      fence = marker;
      buffer.write('$line$eol');
    } else if (fence != null &&
        marker != null &&
        marker[0] == fence[0] &&
        marker.length >= fence.length &&
        line.trim() == marker) {
      buffer.write('$line$eol');
      flush(true);
      fence = null;
    } else {
      buffer.write('$line$eol');
    }
  }
  flush(fence != null);
  return out;
}

/// Extracts the selectable source and optional language from one run produced
/// by [ngSplitCodeFences]. Open fences are supported too, so a reply keeps its
/// copy control while Hermes is still streaming the code.
({String code, String? language}) ngCodeFenceParts(String block) {
  final firstBreak = block.indexOf('\n');
  if (firstBreak < 0) return (code: '', language: null);
  final firstLine = block
      .substring(0, firstBreak)
      .replaceFirst(_ngTrailingCrRe, '');
  final opening = _ngFenceOpeningRe.firstMatch(firstLine);
  if (opening == null) return (code: block, language: null);
  final fence = opening.group(1)!;
  final info = opening.group(2)!.trim();
  final language = info.isEmpty ? null : info.split(_ngFenceWsRe).first;
  final contentStart = firstBreak + 1;

  // A closing fence is the final non-empty line of a split code run. Keep the
  // line break before it in the copied source, matching Classic's renderer.
  var lastLineEnd = block.length;
  if (block.endsWith('\n')) lastLineEnd--;
  if (lastLineEnd > contentStart && block[lastLineEnd - 1] == '\r') {
    lastLineEnd--;
  }
  if (lastLineEnd >= contentStart) {
    final lastLineStart = block.lastIndexOf('\n', lastLineEnd - 1) + 1;
    final lastLine = block.substring(lastLineStart, lastLineEnd);
    final closing = _ngFenceMarkerRe.firstMatch(lastLine)?.group(1);
    if (closing != null &&
        closing[0] == fence[0] &&
        closing.length >= fence.length &&
        lastLine.trim() == closing) {
      return (
        code: block.substring(contentStart, lastLineStart),
        language: language,
      );
    }
  }
  return (code: block.substring(contentStart), language: language);
}

/// Splits long Markdown prose at paragraph breaks into chunks of roughly
/// [target] characters, so a long reply lays out and re-parses piecewise.
/// It only breaks before an unindented line, keeping list continuations
/// and indented code with their item. Short text stays whole.
List<String> ngMarkdownChunks(String text, {int target = 1500}) {
  if (text.length <= target * 2) return [text];
  final out = <String>[];
  final parts = text.split('\n\n');
  final buffer = StringBuffer();
  for (final part in parts) {
    final breakable =
        buffer.length >= target &&
        part.isNotEmpty &&
        !part.startsWith(' ') &&
        !part.startsWith('\t');
    if (breakable) {
      out.add(buffer.toString());
      buffer.clear();
    }
    if (buffer.isNotEmpty) buffer.write('\n\n');
    buffer.write(part);
  }
  if (buffer.isNotEmpty) out.add(buffer.toString());
  return out;
}
