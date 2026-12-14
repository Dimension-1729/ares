import 'package:flutter/services.dart';

/// Wire-format inline reference kinds matching Hermes Desktop's
/// `WIRE_REFERENCE_KINDS` (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:138`).
enum InlineRefKind {
  file,
  folder,
  url,
  image,
  tool,
  line,
  terminal,
  session;

  static InlineRefKind? tryParse(String raw) => switch (raw) {
    'file' => InlineRefKind.file,
    'folder' => InlineRefKind.folder,
    'url' => InlineRefKind.url,
    'image' => InlineRefKind.image,
    'tool' => InlineRefKind.tool,
    'line' => InlineRefKind.line,
    'terminal' => InlineRefKind.terminal,
    'session' => InlineRefKind.session,
    _ => null,
  };
}

/// Ordered list of wire reference kind names, matching `WIRE_REFERENCE_KINDS`
/// (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:138`).
const List<String> kInlineRefKinds = [
  'file',
  'folder',
  'url',
  'image',
  'tool',
  'line',
  'terminal',
  'session',
];

/// Matches one `@kind:value` inline reference in composer or message text.
///
/// Mirrors Desktop's `REFERENCE_PATTERN`
/// (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:147`),
/// combined with the server's word-boundary guard (`(?<![\w/])`) and optional
/// quoted-path line range suffix (`(?::\d+(?:-\d+)?)?`) from
/// `agent/context_references.py:108-111`.
final RegExp kInlineRefPattern = RegExp(
  r'(?<![\w/])@(file|folder|url|image|tool|line|terminal|session):'
  r'((?:`[^`\n]+`|"[^"\n]+"|'
  "'"
  r"[^'\n]+'"
  r')(?::\d+(?:-\d+)?)?|\S+)',
);

final RegExp _needsQuotingRe = RegExp(r'''[\s()\[\]{}<>"'`]''');
final RegExp _trailingPunctuationRe = RegExp(r'[,.;!?]+$');
final RegExp _quotedWithRangeRe = RegExp(
  r'^(?:(`)([^`\n]+)`|(")([^"\n]+)"|'
  "'"
  r"([^'\n]+)')(:\d+(?:-\d+)?)?$",
);

/// A parsed `@kind:value` span within a composer draft.
class InlineRefSpan {
  const InlineRefSpan({
    required this.start,
    required this.end,
    required this.raw,
    required this.kind,
    required this.value,
    required this.isQuoted,
  });

  /// Inclusive start offset in the backing text.
  final int start;

  /// Exclusive end offset in the backing text.
  final int end;

  /// Exact slice `text.substring(start, end)`.
  final String raw;

  /// Reference kind.
  final InlineRefKind kind;

  /// Unquoted value (with any line range retained, e.g. `src/a.dart:10-20`).
  final String value;

  /// Whether the raw value was fenced in backticks, double quotes or single
  /// quotes (so typing after the closing fence cannot be absorbed into it).
  final bool isQuoted;

  int get length => end - start;

  @override
  bool operator ==(Object other) =>
      other is InlineRefSpan &&
      other.start == start &&
      other.end == end &&
      other.raw == raw &&
      other.kind == kind &&
      other.value == value &&
      other.isQuoted == isQuoted;

  @override
  int get hashCode => Object.hash(start, end, raw, kind, value, isQuoted);
}

/// Quotes [value] only when it contains whitespace or punctuation that would
/// break bare `\S+` parsing.
///
/// Mirrors `formatRefValue` (`apps/desktop/src/components/assistant-ui/directive-text.tsx:154-172`)
/// and `format_reference_value` (`agent/context_references.py:171-179`).
String formatInlineRefValue(String value) {
  if (!_needsQuotingRe.hasMatch(value)) return value;
  if (!value.contains('`')) return '`$value`';
  if (!value.contains('"')) return '"$value"';
  if (!value.contains("'")) return "'$value'";
  return value;
}

/// Always-quoted form for committed composer chips, so typing immediately
/// after a chip never merges into its value on round-trip.
///
/// Mirrors `quoteRefValue` (`apps/desktop/src/app/chat/composer/rich-editor.ts:113-127`).
String quoteInlineRefValue(String value) {
  if (!value.contains('`')) return '`$value`';
  if (!value.contains('"')) return '"$value"';
  if (!value.contains("'")) return "'$value'";
  return formatInlineRefValue(value);
}

/// Serialises a committed chip to the exact wire text Hermes Desktop emits:
/// `@<kind>:<quotedValue>` (`apps/desktop/src/app/chat/composer/rich-editor.ts:138-140`).
String serializeInlineRef(InlineRefKind kind, String value) {
  final clean = unwrapInlineRefValue(value);
  return '@${kind.name}:${quoteInlineRefValue(clean)}';
}

/// Removes matching outer backticks, double quotes or single quotes without
/// modifying any characters inside.
///
/// Mirrors `unquoteReferenceValue` (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:201-212`).
String unquoteInlineRefValue(String raw) {
  final quoted = _quotedWithRangeRe.firstMatch(raw);
  if (quoted != null) {
    final inner = quoted.group(2) ?? quoted.group(4) ?? quoted.group(5) ?? '';
    final range = quoted.group(6) ?? '';
    return '$inner$range';
  }
  if (raw.length < 2) return raw;
  final head = raw[0];
  final tail = raw[raw.length - 1];
  if ((head == '`' && tail == '`') ||
      (head == '"' && tail == '"') ||
      (head == "'" && tail == "'")) {
    return raw.substring(1, raw.length - 1);
  }
  return raw;
}

/// Removes wire quotes; for bare (unquoted) values, also sheds trailing
/// sentence punctuation (`,.;!?`).
///
/// Mirrors `unwrapReferenceValue` (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:220-224`).
String unwrapInlineRefValue(String raw) {
  final unquoted = unquoteInlineRefValue(raw);
  return identical(unquoted, raw) || unquoted == raw
      ? raw.replaceFirst(_trailingPunctuationRe, '')
      : unquoted;
}

/// Parses every `@kind:value` reference in [text] in source order.
List<InlineRefSpan> parseInlineRefs(String text) {
  if (!text.contains('@')) return const [];
  final spans = <InlineRefSpan>[];
  for (final match in kInlineRefPattern.allMatches(text)) {
    final kindName = match.group(1);
    final rawValue = match.group(2);
    if (kindName == null || rawValue == null || rawValue.isEmpty) continue;
    final kind = InlineRefKind.tryParse(kindName);
    if (kind == null) continue;
    final isQuoted = _quotedWithRangeRe.hasMatch(rawValue);
    var end = match.end;
    String value;
    if (isQuoted) {
      value = unquoteInlineRefValue(rawValue);
    } else {
      final stripped = rawValue.replaceFirst(_trailingPunctuationRe, '');
      if (stripped.isEmpty) continue;
      end -= rawValue.length - stripped.length;
      value = stripped;
    }
    if (value.isEmpty) continue;
    spans.add(
      InlineRefSpan(
        start: match.start,
        end: end,
        raw: text.substring(match.start, end),
        kind: kind,
        value: value,
        isQuoted: isQuoted,
      ),
    );
  }
  return spans;
}

/// Splits a `@session:` value (`<profile>/<id>` or bare `<id>`).
///
/// Mirrors `parseSessionRefValue` (`apps/desktop/src/lib/session-refs.ts:48-60`)
/// and `tools/session_search_tool.py:1008-1015`.
({String? profile, String sessionId}) parseSessionRefValue(String value) {
  final trimmed = value.trim();
  final slash = trimmed.indexOf('/');
  if (slash == -1) return (profile: null, sessionId: trimmed);
  final profile = trimmed.substring(0, slash).trim();
  final sessionId = trimmed.substring(slash + 1).trim();
  if (sessionId.isEmpty) return (profile: null, sessionId: trimmed);
  return (profile: profile.isEmpty ? null : profile, sessionId: sessionId);
}

/// Short fallback label for a `@session:` chip when no chat title is known.
///
/// Mirrors `sessionRefFallbackLabel` (`apps/desktop/src/lib/session-refs.ts:69-77`).
String sessionRefFallbackLabel(String value) {
  final parsed = parseSessionRefValue(value);
  final id = parsed.sessionId;
  if (id.isEmpty) return value;
  return id.length > 10 ? '${id.substring(0, 8)}…' : id;
}

/// Builds a `@session:<profile>/<id>` wire value matching Desktop's
/// `sessionInlineRef` (`apps/desktop/src/app/chat/composer/inline-refs.ts:36-38`).
String sessionRefWireValue({required String sessionId, String? profile}) {
  final p = (profile ?? '').trim();
  return '${p.isEmpty ? 'default' : p}/${sessionId.trim()}';
}

/// Friendly chip display label for an inline reference.
///
/// Mirrors `refChipLabel` (`apps/desktop/src/components/assistant-ui/directive-text.tsx:299-322`).
String inlineRefDisplayLabel(
  InlineRefKind kind,
  String value, {
  String? Function(String value)? sessionLabelResolver,
}) {
  if (kind == InlineRefKind.terminal) {
    return value.isEmpty ? 'terminal' : value;
  }
  if (kind == InlineRefKind.session) {
    final resolved = sessionLabelResolver?.call(value)?.trim();
    if (resolved != null && resolved.isNotEmpty) return resolved;
    return sessionRefFallbackLabel(value);
  }
  if (kind == InlineRefKind.url) {
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasAuthority && uri.host.isNotEmpty) {
      final host = uri.host.replaceFirst(
        RegExp(r'^www\.', caseSensitive: false),
        '',
      );
      final query = uri.hasQuery ? '?${uri.query}' : '';
      final pathAndQuery = '${uri.path}$query'.replaceFirst(RegExp(r'/$'), '');
      final compact = '$host$pathAndQuery';
      return compact.isEmpty ? value : compact;
    }
    return value;
  }
  final stripped = value.replaceFirst(RegExp(r'^\./'), '');
  return stripped.isEmpty ? value : stripped;
}

/// Formats an accepted completion suggestion for insertion into a composer
/// that renders inline chips.
///
/// - Palette starters (`@file:`, `@session:`, ...) stay verbatim so the person
///   can keep typing the filter query (`directive-text.tsx:184-186`).
/// - Typed wire references (`@file:lib/main.dart`) become fenced chips with a
///   trailing space (``@file:`lib/main.dart` ``), matching Desktop's
///   `refChipElement` (`rich-editor.ts:138-140`).
/// - Colon-less completions (`@diff`, `@staged`, `@researcher`) stay plain
///   text with a trailing space (`directive-text.tsx:188-200`).
String formatSuggestionInsertForInlineChip(String insert) {
  final trimmed = insert.trim();
  if (trimmed.isEmpty) return insert;
  final colon = trimmed.indexOf(':');
  if (!trimmed.startsWith('@') || colon < 0) {
    return '$trimmed ';
  }
  final kindName = trimmed.substring(1, colon);
  final rest = trimmed.substring(colon + 1);
  if (rest.isEmpty) {
    // Starter like `@file:` or `@session:` — leave caret immediately after `:`.
    return trimmed;
  }
  final kind = InlineRefKind.tryParse(kindName);
  if (kind == null) {
    return '$trimmed ';
  }
  return '${serializeInlineRef(kind, rest)} ';
}

/// Removes `[start, end)` from [text], collapsing any duplicate space left
/// behind or dropping a lone auto-inserted trailing space.
({String text, int caret}) removeInlineRefRange(
  String text,
  int start,
  int end,
) {
  var removeStart = start.clamp(0, text.length);
  var removeEnd = end.clamp(removeStart, text.length);
  final hasSpaceBefore = removeStart > 0 && text[removeStart - 1] == ' ';
  final hasSpaceAfter = removeEnd < text.length && text[removeEnd] == ' ';
  if (hasSpaceBefore && hasSpaceAfter) {
    // `see <chip> ok` -> `see ok`
    removeEnd += 1;
  } else if (!hasSpaceBefore && hasSpaceAfter) {
    // `<chip> ok` -> `ok` (drops the auto-inserted trailing space, matching
    // Desktop's `deleteChipBeforeCaret` in `rich-editor.ts:542-551`).
    removeEnd += 1;
  }
  final next = text.replaceRange(removeStart, removeEnd, '');
  return (text: next, caret: removeStart.clamp(0, next.length));
}

/// Handles a single-character Backspace at a chip's trailing edge or Delete at
/// its leading edge, removing the whole chip atomically.
///
/// Returns null when the edit is not a chip-edge deletion (so normal typing,
/// pasting, multi-char deletes and IME updates pass through untouched).
TextEditingValue? handleInlineRefEdgeDeletion(
  TextEditingValue oldValue,
  TextEditingValue newValue, {
  required List<InlineRefSpan> chips,
}) {
  if (chips.isEmpty) return null;
  if (oldValue.composing.isValid && !oldValue.composing.isCollapsed) {
    return null;
  }
  if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
    return null;
  }
  final oldSel = oldValue.selection;
  if (!oldSel.isValid || !oldSel.isCollapsed) return null;
  final oldText = oldValue.text;
  final newText = newValue.text;
  if (newText.length != oldText.length - 1) return null;

  final caret = oldSel.baseOffset;
  // Backspace at chip trailing edge: deleted the single char at `caret - 1`.
  if (caret > 0 &&
      newText.startsWith(oldText.substring(0, caret - 1)) &&
      newText.endsWith(oldText.substring(caret))) {
    for (final chip in chips) {
      if (chip.end == caret) {
        final removed = removeInlineRefRange(oldText, chip.start, chip.end);
        return TextEditingValue(
          text: removed.text,
          selection: TextSelection.collapsed(offset: removed.caret),
        );
      }
    }
  }
  // Forward Delete at chip leading edge: deleted the single char at `caret`.
  if (caret < oldText.length &&
      newText.startsWith(oldText.substring(0, caret)) &&
      newText.endsWith(oldText.substring(caret + 1))) {
    for (final chip in chips) {
      if (chip.start == caret) {
        final removed = removeInlineRefRange(oldText, chip.start, chip.end);
        return TextEditingValue(
          text: removed.text,
          selection: TextSelection.collapsed(offset: removed.caret),
        );
      }
    }
  }
  return null;
}

/// Snaps a selection that landed strictly inside a rendered chip to its edges,
/// so arrow keys step over a chip in one stroke and range selections include
/// the entire serialised token for copy/cut.
TextSelection snapSelectionAroundInlineRefs(
  TextSelection previous,
  TextSelection next,
  List<InlineRefSpan> chips,
) {
  if (!next.isValid || chips.isEmpty) return next;
  if (next.isCollapsed) {
    final offset = next.baseOffset;
    for (final chip in chips) {
      if (offset > chip.start && offset < chip.end) {
        final prevOffset = previous.isValid ? previous.extentOffset : offset;
        final int snapped;
        if (prevOffset >= chip.end) {
          snapped = chip.start;
        } else if (prevOffset <= chip.start) {
          snapped = chip.end;
        } else {
          snapped = (offset - chip.start) < (chip.end - offset)
              ? chip.start
              : chip.end;
        }
        return TextSelection.collapsed(offset: snapped);
      }
    }
    return next;
  }
  var base = next.baseOffset;
  var extent = next.extentOffset;
  final forward = extent >= base;
  for (final chip in chips) {
    if (base > chip.start && base < chip.end) {
      base = forward ? chip.start : chip.end;
    }
    if (extent > chip.start && extent < chip.end) {
      extent = forward ? chip.end : chip.start;
    }
  }
  if (base == next.baseOffset && extent == next.extentOffset) return next;
  return next.copyWith(baseOffset: base, extentOffset: extent);
}
