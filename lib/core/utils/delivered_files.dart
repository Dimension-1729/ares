import 'package:markdown/markdown.dart' as md;

import 'media_tags.dart';

final _controlCharsRe = RegExp(r'[\x00-\x1f\x7f]');
final _windowsDriveRe = RegExp(r'^[A-Za-z]:[/\\]');
final _markdownLinkSyntaxRe = RegExp(r'[\[\]<>`~()]');
final _quoteLineRe = RegExp(r'^\s*(?:[-+*]|\d+[.)])?\s*>\s*(.*)$');
final _stripQuotePrefixRe = RegExp(r'^(?:>\s*)+');
final _nonQuoteBlockRe = RegExp(r'^(?:`{3,}|~{3,}|#{1,6}\s)');
final _blockBoundaryRe = RegExp(
  r'^\s*(?:`{3,}|~{3,}|#{1,6}\s|[-+*]\s|\d+[.)]\s)',
);
final _quoteLinkContinuationRe = RegExp(r'^\s*!?\[');
final _leadingWhitespaceRe = RegExp(r'^\s*');

/// A Markdown file destination, never an arbitrary path found in prose.
///
/// Markdown encodes its destinations once. MEDIA paths use their own literal
/// contract and are decoded only by [mediaPathFromArtifactHref]. Web URLs,
/// relative documentation links and phone-local URI schemes are not files.
String? deliveredFilePathFromHref(String href) {
  final artifact = mediaPathFromArtifactHref(href);
  if (artifact != null) return artifact;
  try {
    final decoded = Uri.decodeComponent(href);
    if (decoded.contains(_controlCharsRe)) return null;
    if (decoded.startsWith('~/') || _windowsDriveRe.hasMatch(decoded)) {
      return decoded;
    }
    if (decoded.startsWith('/') && !decoded.startsWith('//')) return decoded;
    final uri = Uri.tryParse(href);
    // `sandbox:/path` is how some models link a file they wrote. No app owns
    // that scheme, so it is read as the host path it names.
    final sandbox = uri?.scheme == 'sandbox';
    if (uri == null ||
        (uri.scheme != 'file' && !sandbox) ||
        (uri.host.isNotEmpty && (sandbox || uri.host != 'localhost')) ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    final path = sandbox
        ? Uri.decodeComponent(uri.path)
        : uri.toFilePath(windows: false);
    return path.startsWith('/') && path.length > 1 ? path : null;
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  } on UnsupportedError {
    return null;
  }
}

/// Explicit file links and image destinations outside code and quotations.
///
/// Wait for an authoritative answer before indexing Markdown links: an
/// incomplete streaming fence or destination can still become an example.
/// No URL is fetched or converted to an authenticated file request here.
List<MediaTagRef> extractMarkdownFileRefs(String text, {bool isFinal = true}) {
  if (!isFinal) return const [];
  // A file link needs inline syntax `](`, a reference definition `]:` or an
  // autolink `<`. Without them there is nothing to find, and the Markdown
  // parse is skipped: on some long replies it costs seconds on the UI thread
  // (20 KB of one character took 9 s) or overflows the stack (deep `>`).
  if (!_mayHoldFileLink(text)) return const [];
  final cached = _markdownRefCache.remove(text);
  if (cached != null) {
    _markdownRefCache[text] = cached;
    return cached;
  }
  final refs = _parseMarkdownFileRefs(text);
  _markdownRefCache[text] = refs;
  while (_markdownRefCache.length > _markdownRefCacheSize) {
    _markdownRefCache.remove(_markdownRefCache.keys.first);
  }
  return refs;
}

const _markdownRefCacheSize = 64;
const _blockPrefix = ' \t#-*+=_.)0123456789';
// Replies are final and rebuilt often; parse each one once (LRU by text).
final _markdownRefCache = <String, List<MediaTagRef>>{};

bool _mayHoldFileLink(String text) =>
    text.contains('](') || text.contains(']:') || text.contains('<');

/// Bound expensive, irrelevant parser work in the indexer's private copy.
/// Rendering and explicit destinations are never changed.
String _boundIndexLines(String text) {
  const limit = 2048;
  if (text.length <= limit) return text;
  final lines = text.split('\n');
  var changed = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.length <= limit) continue;
    final quoted = _boundConsecutiveQuoteDepth(line);
    if (quoted != line) {
      lines[i] = quoted;
      changed = true;
      continue;
    }
    if (line.contains(_markdownLinkSyntaxRe)) continue;
    // Keep the block prefix (indentation, heading/list/break markers) so the
    // line keeps its block kind, and drop the long plain text after it.
    var end = 0;
    while (end < line.length && _blockPrefix.contains(line[end])) {
      end++;
    }
    final prefix = line.substring(0, end > 16 ? 16 : end);
    lines[i] = end == line.length ? prefix : '${prefix}x';
    changed = true;
  }
  return changed ? lines.join('\n') : text;
}

/// Quote subtrees are excluded by the indexer. Avoid constructing thousands
/// of redundant containers, while retaining the complete body and its indent
/// (including reference definitions and code). Tabs are left alone because
/// their indentation depends on the original column.
String _boundConsecutiveQuoteDepth(String line) {
  const retainedDepth = 64;
  if (!line.startsWith('>') || line.contains('\t')) return line;
  var end = 0;
  var markers = 0;
  var retainedPrefixEnd = 0;
  while (end < line.length) {
    var probe = end;
    while (probe < line.length && line.codeUnitAt(probe) == 0x20) {
      probe++;
    }
    if (probe - end > 3 ||
        probe >= line.length ||
        line.codeUnitAt(probe) != 0x3e) {
      break;
    }
    markers++;
    end = probe + 1;
    if (markers == retainedDepth) {
      retainedPrefixEnd = end;
    }
  }
  if (markers <= retainedDepth) return line;
  return '${line.substring(0, retainedPrefixEnd)}${line.substring(end)}';
}

List<MediaTagRef> _parseMarkdownFileRefs(String text) {
  final refs = <MediaTagRef>[];
  void collect(md.Node node) {
    if (node is! md.Element ||
        const {'code', 'pre', 'blockquote'}.contains(node.tag)) {
      return;
    }
    final href = switch (node.tag) {
      'a' => node.attributes['href'],
      'img' => node.attributes['src'],
      _ => null,
    };
    final path = href == null ? null : deliveredFilePathFromHref(href);
    if (path != null) refs.add(MediaTagRef(path: path));
    node.children?.forEach(collect);
  }

  try {
    md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
    ).parse(_protectLazyQuoteLinks(_boundIndexLines(text))).forEach(collect);
  } on StackOverflowError {
    return const []; // Pathological nesting: index nothing rather than crash.
  }
  return List.unmodifiable(refs);
}

/// markdown 7.3 treats a link-led lazy continuation as a possible reference
/// definition and detaches it from its quotation. Make only that continuation
/// explicit in the parser copy; rendering text and destinations stay exact.
String _protectLazyQuoteLinks(String text) {
  var quoteParagraph = false;
  // Match Markdown's CRLF handling before classifying lazy continuations.
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    final quote = _quoteLineRe.firstMatch(line);
    if (quote != null) {
      final body = quote[1]!.replaceFirst(_stripQuotePrefixRe, '');
      quoteParagraph =
          body.trim().isNotEmpty && !_nonQuoteBlockRe.hasMatch(body);
    } else if (line.trim().isEmpty || _blockBoundaryRe.hasMatch(line)) {
      quoteParagraph = false;
    } else if (quoteParagraph && _quoteLinkContinuationRe.hasMatch(line)) {
      final indentation = _leadingWhitespaceRe.firstMatch(line)!.group(0)!;
      lines[index] = '$indentation> ${line.substring(indentation.length)}';
    }
  }
  return lines.join('\n');
}

/// Shared timeline/Assets delivery policy. Dedupe by the exact owning-host
/// path; do not normalise filesystem names or collapse across conversations.
List<MediaTagRef> extractDeliveredFileRefs(String text, {bool isFinal = true}) {
  final refs = <String, MediaTagRef>{};
  for (final ref in [
    ...extractMediaTagRefs(text, isFinal: isFinal),
    ...extractMarkdownFileRefs(text, isFinal: isFinal),
  ]) {
    refs.putIfAbsent(ref.path, () => ref);
  }
  return refs.values.toList();
}

/// Canonical MEDIA markers need rewriting; ordinary file links already retain
/// their Markdown label/layout and are routed by [deliveredFilePathFromHref].
String inlineDeliveredFilesAsLinks(String text, {bool isFinal = true}) =>
    inlineMediaTagsAsLinks(text, isFinal: isFinal);
