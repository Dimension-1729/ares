import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import 'latex_math_preference.dart';

export 'latex_math_preference.dart';

/// Maximum TeX source length parsed into a widget tree. Longer inputs fall
/// back to raw text so huge replies stay responsive.
const int maxLatexMathChars = 4096;
const int _maxLatexDepth = 16;

/// Markdown block syntaxes for display LaTeX (`$$...$$` and `\[...\]`).
/// Empty while [latexMathTypesetting] is off, so the source stays plain
/// Markdown exactly as before maths support. Callers that must follow a
/// live change rebuild on [latexMathTypesetting].
List<md.BlockSyntax> latexMarkdownBlockSyntaxes() =>
    latexMathTypesetting.value ? [LatexBlockMathSyntax()] : const [];

/// Markdown inline syntaxes for inline and inline-written display LaTeX.
List<md.InlineSyntax> latexMarkdownInlineSyntaxes() =>
    latexMathTypesetting.value
    ? [LatexDisplayInlineMathSyntax(), LatexInlineMathSyntax()]
    : const [];

/// Element builders paired with [latexMarkdownBlockSyntaxes] and
/// [latexMarkdownInlineSyntaxes].
Map<String, MarkdownElementBuilder> latexMarkdownBuilders() =>
    latexMathTypesetting.value
    ? {'mathblock': LatexMathBlockBuilder(), 'math': LatexMathInlineBuilder()}
    : const {};

/// TeX inside `$$…$$` never holds a bare `$`; one there means a run of
/// dollar signs or prices, not maths.
bool _hasBareDollar(String source) => _findUnescaped(source, r'$') >= 0;

/// A display-maths node carrying its TeX in an attribute, with no text
/// child: flutter_markdown leaves a dangling inline (a debug assertion) when
/// a block element's builder renders its text itself.
md.Element _displayMath(String tex) =>
    md.Element.empty('mathblock')..attributes['tex'] = tex;

/// Parses block-level `$$...$$` and `\[...\]` math expressions.
class LatexBlockMathSyntax extends md.BlockSyntax {
  @override
  RegExp get pattern => RegExp(r'^[ \t]{0,3}(\$\$|\\\[)(.*)$');

  @override
  md.Node? parse(md.BlockParser parser) {
    final firstLine = parser.current.content;
    final match = pattern.firstMatch(firstLine);
    if (match == null) return null;
    final opener = match.group(1)!;
    final closer = opener == r'$$' ? r'$$' : r'\]';
    final rest = match.group(2) ?? '';

    final singleClose = _findUnescaped(rest, closer);
    if (singleClose >= 0) {
      final trailing = rest.substring(singleClose + closer.length).trim();
      final body = rest.substring(0, singleClose).trim();
      // `$$$$` or `$$ $5 $$` is not maths: leave the line to prose.
      if (trailing.isEmpty && body.isNotEmpty && !_hasBareDollar(body)) {
        parser.advance();
        return _displayMath(body);
      }
      return null;
    }

    final buffer = StringBuffer();
    if (rest.trim().isNotEmpty) {
      buffer.writeln(rest);
    }
    var consumed = 1;
    parser.advance();
    var closed = false;
    while (!parser.isDone) {
      final line = parser.current.content;
      final closeAt = _findUnescaped(line, closer);
      if (closeAt >= 0) {
        final before = line.substring(0, closeAt);
        final after = line.substring(closeAt + closer.length).trim();
        if (after.isEmpty) {
          if (before.trim().isNotEmpty) buffer.writeln(before);
          parser.advance();
          consumed++;
          closed = true;
          break;
        }
      }
      buffer.writeln(line);
      parser.advance();
      consumed++;
      if (buffer.length > maxLatexMathChars) break;
    }
    final body = buffer.toString().trim();
    if (!closed || body.isEmpty || _hasBareDollar(body)) {
      // Unclosed while streaming (or not maths at all): hand the lines back
      // so they render as ordinary Markdown, untypeset, until it closes.
      parser.retreatBy(consumed);
      return null;
    }
    return _displayMath(body);
  }
}

/// Parses inline `$$...$$` and `\[...\]` when embedded inside a paragraph.
class LatexDisplayInlineMathSyntax extends md.InlineSyntax {
  LatexDisplayInlineMathSyntax()
    : super(r'(?<!\\)(?:\$\$([\s\S]+?)\$\$|\\\[([\s\S]+?)\\\])');

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    startMatchPos ??= parser.pos;
    final match = pattern.matchAsPrefix(parser.source, startMatchPos);
    if (match == null) return false;
    final source = (match[1] ?? match[2] ?? '').trim();
    if (source.isEmpty || source.length > maxLatexMathChars) return false;
    if (match[1] != null && (source.endsWith(r'\') || _hasBareDollar(source))) {
      return false;
    }
    parser.writeText();
    parser.addNode(_displayMath(source));
    parser.consume(match[0]!.length);
    return true;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) => true;
}

/// Parses inline `$...$` and `\(...\)` math while leaving currency literals
/// (`$50`, `$50 and $100`, `$50-$100`) and code spans untouched.
class LatexInlineMathSyntax extends md.InlineSyntax {
  LatexInlineMathSyntax()
    : super(r'(?<!\\)(?:\$(?!\s)([^$\n]+?)(?<!\s)\$|\\\((.+?)\\\))');

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    startMatchPos ??= parser.pos;
    final match = pattern.matchAsPrefix(parser.source, startMatchPos);
    if (match == null) return false;
    final parenBody = match[2];
    if (parenBody != null) {
      final trimmed = parenBody.trim();
      if (trimmed.isEmpty || trimmed.length > maxLatexMathChars) return false;
      parser.writeText();
      parser.addNode(md.Element.text('math', trimmed));
      parser.consume(match[0]!.length);
      return true;
    }
    final dollarBody = match[1]!;
    if (dollarBody.isEmpty || dollarBody.length > maxLatexMathChars) {
      return false;
    }
    if (match.start > 0 && parser.source[match.start - 1] == r'$') {
      return false;
    }
    if (match.end < parser.source.length) {
      final next = parser.source.codeUnitAt(match.end);
      if (next == 0x24 || (next >= 0x30 && next <= 0x39)) return false;
    }
    if (dollarBody.endsWith(r'\')) return false;
    parser.writeText();
    parser.addNode(md.Element.text('math', dollarBody.trim()));
    parser.consume(match[0]!.length);
    return true;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) => true;
}

int _findUnescaped(String text, String needle) {
  var at = text.indexOf(needle);
  while (at >= 0) {
    var slashes = 0;
    var i = at - 1;
    while (i >= 0 && text.codeUnitAt(i) == 0x5c) {
      slashes++;
      i--;
    }
    if (slashes.isEven) return at;
    at = text.indexOf(needle, at + 1);
  }
  return -1;
}

/// Renders `mathblock` elements as centered, horizontally scrollable display math.
class LatexMathBlockBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final source = (element.attributes['tex'] ?? element.textContent).trim();
    if (source.isEmpty) return const SizedBox.shrink();
    final baseStyle = preferredStyle ?? DefaultTextStyle.of(context).style;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: LatexMathView(source: source, display: true, style: baseStyle),
        ),
      ),
    );
  }
}

/// Renders inline `math` elements inside a [WidgetSpan] so `flutter_markdown`
/// merges them cleanly into the surrounding paragraph's [RichText].
class LatexMathInlineBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => false;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final source = element.textContent.trim();
    if (source.isEmpty) return null;
    final style =
        parentStyle ?? preferredStyle ?? DefaultTextStyle.of(context).style;
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            // An expression wider than the line scrolls instead of
            // overflowing the paragraph.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: LatexMathView(
                source: source,
                display: false,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders a LaTeX math expression into Flutter widgets, falling back cleanly
/// to raw source text if parsing fails or exceeds complexity limits.
class LatexMathView extends StatelessWidget {
  const LatexMathView({
    super.key,
    required this.source,
    this.display = false,
    this.style,
  });

  final String source;
  final bool display;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final baseStyle = (style ?? DefaultTextStyle.of(context).style);
    final effectiveStyle = baseStyle.copyWith(
      fontSize: baseStyle.fontSize ?? 15,
      color:
          baseStyle.color ??
          DefaultTextStyle.of(context).style.color ??
          Theme.of(context).colorScheme.onSurface,
    );
    final parsed = _parseLatex(source);
    if (parsed == null) {
      return Text(
        display ? '\$\$$source\$\$' : '\$$source\$',
        style: effectiveStyle,
      );
    }
    return Semantics(
      label: source,
      child: _MathRenderer(
        style: effectiveStyle,
        display: display,
      ).render(parsed),
    );
  }
}

// ── AST ─────────────────────────────────────────────────────────────────────

sealed class _MathNode {
  const _MathNode();
}

class _MathSeq extends _MathNode {
  const _MathSeq(this.items);
  final List<_MathNode> items;
}

class _MathAtom extends _MathNode {
  const _MathAtom(
    this.text, {
    this.italic = false,
    this.bold = false,
    this.mono = false,
  });
  final String text;
  final bool italic;
  final bool bold;
  final bool mono;
}

class _MathFrac extends _MathNode {
  const _MathFrac(this.numerator, this.denominator);
  final _MathNode numerator;
  final _MathNode denominator;
}

class _MathSqrt extends _MathNode {
  const _MathSqrt(this.radicand, {this.degree});
  final _MathNode radicand;
  final _MathNode? degree;
}

class _MathScripts extends _MathNode {
  const _MathScripts(this.base, {this.sub, this.sup});
  final _MathNode base;
  final _MathNode? sub;
  final _MathNode? sup;
}

class _MathAccent extends _MathNode {
  const _MathAccent(this.accent, this.base);
  final String accent;
  final _MathNode base;
}

class _MathBigOp extends _MathNode {
  const _MathBigOp(this.symbol, {this.sub, this.sup});
  final String symbol;
  final _MathNode? sub;
  final _MathNode? sup;
}

class _MathDelim extends _MathNode {
  const _MathDelim(this.left, this.body, this.right);
  final String left;
  final _MathNode body;
  final String right;
}

class _MathMatrix extends _MathNode {
  const _MathMatrix(this.rows, {this.left = '', this.right = ''});
  final List<List<_MathNode>> rows;
  final String left;
  final String right;
}

// ── Parser ──────────────────────────────────────────────────────────────────

_MathNode? _parseLatex(String source) {
  final trimmed = source.trim();
  if (trimmed.isEmpty || trimmed.length > maxLatexMathChars) return null;
  try {
    final parser = _LatexParser(trimmed);
    final node = parser.parseSequence();
    if (!parser.isAtEnd) return null;
    return node;
  } on _LatexParseException {
    return null;
  }
}

class _LatexParseException implements Exception {
  const _LatexParseException();
}

class _LatexParser {
  _LatexParser(this.input);

  final String input;
  int pos = 0;

  bool get isAtEnd => pos >= input.length;

  void _skipSpace() {
    while (pos < input.length && _isSpace(input.codeUnitAt(pos))) {
      pos++;
    }
  }

  static bool _isSpace(int c) =>
      c == 0x20 || c == 0x09 || c == 0x0a || c == 0x0d;
  static bool _isAlpha(int c) =>
      (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a);
  static bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

  _MathNode parseSequence({
    String? stopToken,
    bool stopOnMatrixCell = false,
    int depth = 0,
  }) {
    if (depth > _maxLatexDepth) throw const _LatexParseException();
    final items = <_MathNode>[];
    while (!isAtEnd) {
      _skipSpace();
      if (isAtEnd) break;
      if (stopToken != null && input.startsWith(stopToken, pos)) break;
      if (stopOnMatrixCell &&
          (input.codeUnitAt(pos) == 0x26 || input.startsWith(r'\\', pos))) {
        break;
      }
      final ch = input.codeUnitAt(pos);
      if (ch == 0x7d /* } */ ) break;
      final atom = _parseScriptedAtom(depth: depth);
      if (atom != null) items.add(atom);
    }
    if (items.length == 1) return items.single;
    return _MathSeq(items);
  }

  _MathNode? _parseScriptedAtom({required int depth}) {
    final base = _parsePrimary(depth: depth);
    if (base == null) return null;
    _MathNode? sub;
    _MathNode? sup;
    while (true) {
      _skipSpace();
      if (isAtEnd) break;
      final ch = input.codeUnitAt(pos);
      if (ch == 0x5f /* _ */ && sub == null) {
        pos++;
        sub = _parseGroupOrAtom(depth: depth + 1);
      } else if (ch == 0x5e /* ^ */ && sup == null) {
        pos++;
        sup = _parseGroupOrAtom(depth: depth + 1);
      } else {
        break;
      }
    }
    if (sub == null && sup == null) return base;
    if (base is _MathBigOp) {
      return _MathBigOp(
        base.symbol,
        sub: sub ?? base.sub,
        sup: sup ?? base.sup,
      );
    }
    return _MathScripts(base, sub: sub, sup: sup);
  }

  _MathNode _parseGroupOrAtom({required int depth}) {
    if (depth > _maxLatexDepth) throw const _LatexParseException();
    _skipSpace();
    if (isAtEnd) throw const _LatexParseException();
    if (input.codeUnitAt(pos) == 0x7b /* { */ ) {
      pos++;
      final inner = parseSequence(depth: depth + 1);
      _skipSpace();
      if (isAtEnd || input.codeUnitAt(pos) != 0x7d) {
        throw const _LatexParseException();
      }
      pos++;
      return inner;
    }
    final atom = _parsePrimary(depth: depth);
    if (atom == null) throw const _LatexParseException();
    return atom;
  }

  String _parseRawGroup({required int depth}) {
    if (depth > _maxLatexDepth) throw const _LatexParseException();
    _skipSpace();
    if (isAtEnd || input.codeUnitAt(pos) != 0x7b) {
      throw const _LatexParseException();
    }
    pos++;
    final start = pos;
    var braceDepth = 1;
    while (pos < input.length && braceDepth > 0) {
      final ch = input.codeUnitAt(pos++);
      if (ch == 0x5c && pos < input.length) {
        pos++;
      } else if (ch == 0x7b) {
        braceDepth++;
      } else if (ch == 0x7d) {
        braceDepth--;
      }
    }
    if (braceDepth != 0) throw const _LatexParseException();
    return input.substring(start, pos - 1);
  }

  _MathNode? _parsePrimary({required int depth}) {
    if (depth > _maxLatexDepth) throw const _LatexParseException();
    _skipSpace();
    if (isAtEnd) return null;
    final ch = input.codeUnitAt(pos);
    if (ch == 0x7b /* { */ ) {
      pos++;
      final inner = parseSequence(depth: depth + 1);
      _skipSpace();
      if (isAtEnd || input.codeUnitAt(pos) != 0x7d) {
        throw const _LatexParseException();
      }
      pos++;
      return inner;
    }
    if (ch == 0x5c /* \ */ ) {
      return _parseCommand(depth: depth);
    }
    if (_isAlpha(ch)) {
      pos++;
      return _MathAtom(String.fromCharCode(ch), italic: true);
    }
    if (_isDigit(ch)) {
      final start = pos;
      while (pos < input.length &&
          (_isDigit(input.codeUnitAt(pos)) || input.codeUnitAt(pos) == 0x2e)) {
        pos++;
      }
      return _MathAtom(input.substring(start, pos));
    }
    pos++;
    return switch (ch) {
      0x2d => const _MathAtom(' − '),
      0x2b => const _MathAtom(' + '),
      0x3d => const _MathAtom(' = '),
      0x3c => const _MathAtom(' < '),
      0x3e => const _MathAtom(' > '),
      0x2c => const _MathAtom(', '),
      _ => _MathAtom(String.fromCharCode(ch)),
    };
  }

  String _readCommandName() {
    pos++; // skip '\'
    if (isAtEnd) throw const _LatexParseException();
    if (!_isAlpha(input.codeUnitAt(pos))) {
      return input[pos++];
    }
    final start = pos;
    while (pos < input.length && _isAlpha(input.codeUnitAt(pos))) {
      pos++;
    }
    return input.substring(start, pos);
  }

  String _parseDelimiterToken() {
    _skipSpace();
    if (isAtEnd) throw const _LatexParseException();
    if (input.codeUnitAt(pos) == 0x2e /* . */ ) {
      pos++;
      return '';
    }
    if (input.codeUnitAt(pos) == 0x5c) {
      final name = _readCommandName();
      return switch (name) {
        '{' => '{',
        '}' => '}',
        '|' || 'Vert' => '‖',
        'langle' => '⟨',
        'rangle' => '⟩',
        'lfloor' => '⌊',
        'rfloor' => '⌋',
        'lceil' => '⌈',
        'rceil' => '⌉',
        _ => throw const _LatexParseException(),
      };
    }
    return input[pos++];
  }

  _MathNode _parseCommand({required int depth}) {
    final cmd = _readCommandName();
    switch (cmd) {
      case 'frac' || 'dfrac' || 'tfrac':
        final num = _parseGroupOrAtom(depth: depth + 1);
        final den = _parseGroupOrAtom(depth: depth + 1);
        return _MathFrac(num, den);
      case 'sqrt':
        _skipSpace();
        _MathNode? degree;
        if (!isAtEnd && input.codeUnitAt(pos) == 0x5b /* [ */ ) {
          pos++;
          degree = parseSequence(stopToken: ']', depth: depth + 1);
          if (isAtEnd || input.codeUnitAt(pos) != 0x5d) {
            throw const _LatexParseException();
          }
          pos++;
        }
        final radicand = _parseGroupOrAtom(depth: depth + 1);
        return _MathSqrt(radicand, degree: degree);
      case 'left':
        final left = _parseDelimiterToken();
        final body = parseSequence(stopToken: r'\right', depth: depth + 1);
        if (!input.startsWith(r'\right', pos)) {
          throw const _LatexParseException();
        }
        pos += r'\right'.length;
        final right = _parseDelimiterToken();
        return _MathDelim(left, body, right);
      case 'right':
        throw const _LatexParseException();
      case 'begin':
        final env = _parseRawGroup(depth: depth + 1).trim();
        return _parseEnvironment(env, depth: depth + 1);
      case 'text' || 'textrm' || 'mathrm' || 'operatorname':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(text);
      case 'mathbf' || 'textbf' || 'boldsymbol':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(text, bold: true);
      case 'mathit' || 'textit':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(text, italic: true);
      case 'texttt':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(text, mono: true);
      case 'mathbb':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(_blackboard(text));
      case 'mathcal':
        final text = _parseRawGroup(depth: depth + 1);
        return _MathAtom(text, italic: true);
      case 'hat' || 'widehat':
        return _MathAccent('^', _parseGroupOrAtom(depth: depth + 1));
      case 'bar' || 'overline':
        return _MathAccent('¯', _parseGroupOrAtom(depth: depth + 1));
      case 'vec':
        return _MathAccent('→', _parseGroupOrAtom(depth: depth + 1));
      case 'tilde' || 'widetilde':
        return _MathAccent('~', _parseGroupOrAtom(depth: depth + 1));
      case 'dot':
        return _MathAccent('˙', _parseGroupOrAtom(depth: depth + 1));
      case 'ddot':
        return _MathAccent('¨', _parseGroupOrAtom(depth: depth + 1));
      case 'sum':
        return const _MathBigOp('∑');
      case 'prod':
        return const _MathBigOp('∏');
      case 'int':
        return const _MathBigOp('∫');
      case 'iint':
        return const _MathBigOp('∬');
      case 'oint':
        return const _MathBigOp('∮');
      case 'bigcup':
        return const _MathBigOp('⋃');
      case 'bigcap':
        return const _MathBigOp('⋂');
      case 'lim':
        return const _MathBigOp('lim');
      case 'sup':
        return const _MathBigOp('sup');
      case 'inf':
        return const _MathBigOp('inf');
      case 'max':
        return const _MathBigOp('max');
      case 'min':
        return const _MathBigOp('min');
    }
    final symbol = _latexSymbols[cmd];
    if (symbol != null) return _MathAtom(symbol);
    final fn = _latexFunctions[cmd];
    if (fn != null) return _MathAtom(fn);
    // Unknown macro: fail cleanly so the caller displays raw TeX source.
    throw const _LatexParseException();
  }

  _MathNode _parseEnvironment(String env, {required int depth}) {
    final delimiters = switch (env) {
      'pmatrix' => ('(', ')'),
      'bmatrix' => ('[', ']'),
      'Bmatrix' => ('{', '}'),
      'vmatrix' => ('|', '|'),
      'Vmatrix' => ('‖', '‖'),
      'matrix' || 'aligned' || 'align' || 'align*' || 'gathered' => ('', ''),
      'cases' => ('{', ''),
      _ => throw const _LatexParseException(),
    };
    final endTag = '\\end{$env}';
    final rows = <List<_MathNode>>[];
    var currentRow = <_MathNode>[];
    while (!isAtEnd) {
      _skipSpace();
      if (input.startsWith(endTag, pos)) {
        pos += endTag.length;
        if (currentRow.isNotEmpty) rows.add(currentRow);
        return _MathMatrix(rows, left: delimiters.$1, right: delimiters.$2);
      }
      final cell = parseSequence(
        stopToken: endTag,
        stopOnMatrixCell: true,
        depth: depth + 1,
      );
      currentRow.add(cell);
      _skipSpace();
      if (input.startsWith(r'\\', pos)) {
        pos += 2;
        rows.add(currentRow);
        currentRow = <_MathNode>[];
      } else if (!isAtEnd && input.codeUnitAt(pos) == 0x26 /* & */ ) {
        pos++;
      } else if (!input.startsWith(endTag, pos)) {
        throw const _LatexParseException();
      }
    }
    throw const _LatexParseException();
  }
}

String _blackboard(String input) {
  const map = {
    'C': 'ℂ',
    'H': 'ℍ',
    'N': 'ℕ',
    'P': 'ℙ',
    'Q': 'ℚ',
    'R': 'ℝ',
    'Z': 'ℤ',
  };
  return input.split('').map((c) => map[c] ?? c).join();
}

const Map<String, String> _latexFunctions = {
  'sin': 'sin',
  'cos': 'cos',
  'tan': 'tan',
  'cot': 'cot',
  'sec': 'sec',
  'csc': 'csc',
  'arcsin': 'arcsin',
  'arccos': 'arccos',
  'arctan': 'arctan',
  'sinh': 'sinh',
  'cosh': 'cosh',
  'tanh': 'tanh',
  'log': 'log',
  'ln': 'ln',
  'exp': 'exp',
  'arg': 'arg',
  'det': 'det',
  'dim': 'dim',
  'ker': 'ker',
  'gcd': 'gcd',
  'deg': 'deg',
  'Pr': 'Pr',
  'bmod': ' mod ',
};

const Map<String, String> _latexSymbols = {
  // Greek lowercase
  'alpha': 'α',
  'beta': 'β',
  'gamma': 'γ',
  'delta': 'δ',
  'epsilon': 'ϵ',
  'varepsilon': 'ε',
  'zeta': 'ζ',
  'eta': 'η',
  'theta': 'θ',
  'vartheta': 'ϑ',
  'iota': 'ι',
  'kappa': 'κ',
  'lambda': 'λ',
  'mu': 'μ',
  'nu': 'ν',
  'xi': 'ξ',
  'pi': 'π',
  'varpi': 'ϖ',
  'rho': 'ρ',
  'varrho': 'ϱ',
  'sigma': 'σ',
  'varsigma': 'ς',
  'tau': 'τ',
  'upsilon': 'υ',
  'phi': 'ϕ',
  'varphi': 'φ',
  'chi': 'χ',
  'psi': 'ψ',
  'omega': 'ω',
  // Greek uppercase
  'Gamma': 'Γ',
  'Delta': 'Δ',
  'Theta': 'Θ',
  'Lambda': 'Λ',
  'Xi': 'Ξ',
  'Pi': 'Π',
  'Sigma': 'Σ',
  'Upsilon': 'Υ',
  'Phi': 'Φ',
  'Psi': 'Ψ',
  'Omega': 'Ω',
  // Operators & relations
  'pm': ' ± ',
  'mp': ' ∓ ',
  'times': ' × ',
  'div': ' ÷ ',
  'cdot': ' · ',
  'ast': ' * ',
  'star': ' ⋆ ',
  'circ': ' ∘ ',
  'bullet': ' • ',
  'oplus': ' ⊕ ',
  'otimes': ' ⊗ ',
  'leq': ' ≤ ',
  'le': ' ≤ ',
  'geq': ' ≥ ',
  'ge': ' ≥ ',
  'neq': ' ≠ ',
  'ne': ' ≠ ',
  'approx': ' ≈ ',
  'equiv': ' ≡ ',
  'sim': ' ∼ ',
  'simeq': ' ≃ ',
  'cong': ' ≅ ',
  'propto': ' ∝ ',
  'll': ' ≪ ',
  'gg': ' ≫ ',
  'in': ' ∈ ',
  'notin': ' ∉ ',
  'ni': ' ∋ ',
  'subset': ' ⊂ ',
  'subseteq': ' ⊆ ',
  'supset': ' ⊃ ',
  'supseteq': ' ⊇ ',
  'cup': ' ∪ ',
  'cap': ' ∩ ',
  'setminus': ' ∖ ',
  'emptyset': '∅',
  'varnothing': '∅',
  'forall': '∀',
  'exists': '∃',
  'nexists': '∄',
  'neg': '¬',
  'lnot': '¬',
  'land': ' ∧ ',
  'lor': ' ∨ ',
  'to': ' → ',
  'rightarrow': ' → ',
  'leftarrow': ' ← ',
  'leftrightarrow': ' ↔ ',
  'Rightarrow': ' ⇒ ',
  'Leftarrow': ' ⇐ ',
  'Leftrightarrow': ' ⇔ ',
  'implies': ' ⟹ ',
  'iff': ' ⟺ ',
  'mapsto': ' ↦ ',
  'infty': '∞',
  'partial': '∂',
  'nabla': '∇',
  'perp': ' ⊥ ',
  'parallel': ' ∥ ',
  'angle': '∠',
  'degree': '°',
  'prime': '′',
  'hbar': 'ℏ',
  'ell': 'ℓ',
  'Re': 'ℜ',
  'Im': 'ℑ',
  'aleph': 'ℵ',
  'cdots': '⋯',
  'ldots': '…',
  'dots': '…',
  'vdots': '⋮',
  'ddots': '⋱',
  'quad': '  ',
  'qquad': '    ',
  ',': ' ',
  ';': ' ',
  ':': ' ',
  '!': '',
  ' ': ' ',
  '{': '{',
  '}': '}',
  '%': '%',
  '&': '&',
  '#': '#',
  '_': '_',
  r'$': r'$',
  '|': '‖',
  'langle': '⟨',
  'rangle': '⟩',
  'lfloor': '⌊',
  'rfloor': '⌋',
  'lceil': '⌈',
  'rceil': '⌉',
};

// ── Renderer ────────────────────────────────────────────────────────────────

class _MathRenderer {
  const _MathRenderer({required this.style, required this.display});

  final TextStyle style;
  final bool display;

  double get _fontSize => style.fontSize ?? 15;
  // LatexMathView resolves a themed foreground before constructing this.
  Color get _color => style.color!;

  Widget render(_MathNode node, {double scale = 1.0}) {
    final size = math.max(9.0, _fontSize * scale);
    final scaledStyle = style.copyWith(fontSize: size);
    return switch (node) {
      _MathSeq(:final items) => _renderSeq(items, scale),
      _MathAtom(:final text, :final italic, :final bold, :final mono) => Text(
        text,
        style: scaledStyle.copyWith(
          fontStyle: italic ? FontStyle.italic : scaledStyle.fontStyle,
          fontWeight: bold ? FontWeight.w700 : scaledStyle.fontWeight,
          fontFamily: mono ? 'monospace' : scaledStyle.fontFamily,
        ),
      ),
      _MathFrac(:final numerator, :final denominator) => _renderFrac(
        numerator,
        denominator,
        scale,
      ),
      _MathSqrt(:final radicand, :final degree) => _renderSqrt(
        radicand,
        degree,
        scale,
      ),
      _MathScripts(:final base, :final sub, :final sup) => _renderScripts(
        base,
        sub,
        sup,
        scale,
      ),
      _MathAccent(:final accent, :final base) => _renderAccent(
        accent,
        base,
        scale,
      ),
      _MathBigOp(:final symbol, :final sub, :final sup) => _renderBigOp(
        symbol,
        sub,
        sup,
        scale,
      ),
      _MathDelim(:final left, :final body, :final right) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (left.isNotEmpty)
            Text(left, style: scaledStyle.copyWith(fontSize: size * 1.15)),
          render(body, scale: scale),
          if (right.isNotEmpty)
            Text(right, style: scaledStyle.copyWith(fontSize: size * 1.15)),
        ],
      ),
      _MathMatrix(:final rows, :final left, :final right) => _renderMatrix(
        rows,
        left,
        right,
        scale,
      ),
    };
  }

  Widget _renderSeq(List<_MathNode> items, double scale) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [for (final item in items) render(item, scale: scale)],
    );
  }

  Widget _renderFrac(_MathNode num, _MathNode den, double scale) {
    final childScale = display ? scale * 0.85 : scale * 0.74;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1.5),
                child: render(num, scale: childScale),
              ),
            ),
            Container(height: 1.1, color: _color),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: render(den, scale: childScale),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _renderSqrt(_MathNode radicand, _MathNode? degree, double scale) {
    final size = math.max(9.0, _fontSize * scale);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (degree != null)
          Padding(
            padding: EdgeInsets.only(bottom: size * 0.45, right: 1),
            child: render(degree, scale: scale * 0.62),
          ),
        CustomPaint(
          painter: _RadicalPainter(color: _color),
          child: Padding(
            padding: const EdgeInsets.only(left: 10, top: 3, right: 2),
            child: render(radicand, scale: scale),
          ),
        ),
      ],
    );
  }

  Widget _renderScripts(
    _MathNode base,
    _MathNode? sub,
    _MathNode? sup,
    double scale,
  ) {
    final scriptScale = scale * 0.68;
    final size = math.max(9.0, _fontSize * scale);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        render(base, scale: scale),
        if (sub != null && sup != null)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Transform.translate(
                offset: Offset(0, -size * 0.12),
                child: render(sup, scale: scriptScale),
              ),
              Transform.translate(
                offset: Offset(0, size * 0.12),
                child: render(sub, scale: scriptScale),
              ),
            ],
          )
        else if (sup != null)
          Transform.translate(
            offset: Offset(0, -size * 0.34),
            child: render(sup, scale: scriptScale),
          )
        else if (sub != null)
          Transform.translate(
            offset: Offset(0, size * 0.24),
            child: render(sub, scale: scriptScale),
          ),
      ],
    );
  }

  Widget _renderAccent(String accent, _MathNode base, double scale) {
    final size = math.max(9.0, _fontSize * scale);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.translate(
          offset: Offset(0, size * 0.28),
          child: Text(
            accent,
            style: style.copyWith(fontSize: size * 0.72, height: 0.7),
          ),
        ),
        render(base, scale: scale),
      ],
    );
  }

  Widget _renderBigOp(
    String symbol,
    _MathNode? sub,
    _MathNode? sup,
    double scale,
  ) {
    final opSize = math.max(11.0, _fontSize * scale * (display ? 1.35 : 1.1));
    final opText = Text(symbol, style: style.copyWith(fontSize: opSize));
    if (sub == null && sup == null) return opText;
    if (!display) {
      return _renderScripts(_MathAtom(symbol), sub, sup, scale);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sup != null) render(sup, scale: scale * 0.68),
          opText,
          if (sub != null) render(sub, scale: scale * 0.68),
        ],
      ),
    );
  }

  Widget _renderMatrix(
    List<List<_MathNode>> rows,
    String left,
    String right,
    double scale,
  ) {
    final size = math.max(9.0, _fontSize * scale);
    final cols = rows.fold<int>(0, (m, r) => math.max(m, r.length));
    final table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        for (final row in rows)
          TableRow(
            children: [
              for (var c = 0; c < cols; c++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Center(
                    child: c < row.length
                        ? render(row[c], scale: scale * 0.92)
                        : const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
      ],
    );
    if (left.isEmpty && right.isEmpty) return table;
    final bracketStyle = style.copyWith(
      fontSize: size * math.max(1.2, rows.length * 0.9),
      fontWeight: FontWeight.w300,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (left.isNotEmpty) Text(left, style: bracketStyle),
        table,
        if (right.isNotEmpty) Text(right, style: bracketStyle),
      ],
    );
  }
}

class _RadicalPainter extends CustomPainter {
  const _RadicalPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(1, size.height * 0.62)
      ..lineTo(3.5, size.height * 0.56)
      ..lineTo(6, size.height * 0.9)
      ..lineTo(9.5, 1.5)
      ..lineTo(size.width, 1.5);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RadicalPainter old) => old.color != color;
}
