import 'dart:convert';

import 'agent_browser_annotate_models.dart';

/// Fixed event union accepted across the untrusted guest-page annotate bridge.
///
/// The page can ONLY propose element picks, area picks, or an Escape-triggered
/// exit. It can never trigger "Add to chat", composer mutation, or message send.
sealed class AnnotateBridgeEvent {
  const AnnotateBridgeEvent();
}

final class AnnotatePickElementEvent extends AnnotateBridgeEvent {
  const AnnotatePickElementEvent({
    required this.rect,
    required this.identity,
    required this.coversSecret,
  });

  final AnnotateRect rect;
  final AnnotateIdentity identity;
  final bool coversSecret;
}

final class AnnotatePickAreaEvent extends AnnotateBridgeEvent {
  const AnnotatePickAreaEvent({required this.rect, required this.coversSecret});

  final AnnotateRect rect;
  final bool coversSecret;
}

final class AnnotateEndEvent extends AnnotateBridgeEvent {
  const AnnotateEndEvent();
}

/// Strict parser and bounds enforcer for payloads drained from the untrusted
/// guest page during Annotate mode.
abstract final class AgentBrowserAnnotateBridge {
  static const double _maxCoord = 100000.0;

  /// Hard upper bound on a raw JSON drain string accepted before `jsonDecode`.
  ///
  /// Legitimate 20-pin drains (including Android double-encoded JSON strings)
  /// stay well under 128 KiB; anything larger is dropped in O(1) before decode.
  static const int maxRawDrainChars = 131072;

  /// Upper bound on JSON nesting depth checked in linear time before decode.
  static const int maxJsonNestingDepth = 16;

  /// Upper bound on raw array entries inspected per drain cycle so an untrusted
  /// page returning thousands of bogus items cannot stall the UI isolate.
  static const int _maxInspectedEntries = 64;

  /// Hard pre-clip bounds applied to untrusted strings BEFORE any trimming,
  /// whitespace collapsing, or HTML redaction.
  static const int maxRedactHtmlInputChars = annotateHtmlBudget * 4;
  static const int _maxRawSelectorChars = annotateMaxSelector * 4;
  static const int _maxRawTextChars = annotateMaxText * 4;
  static const int _maxRawCssValueChars = annotateMaxCssValue * 4;
  static const int _maxRawTagChars = annotateMaxTag * 2;
  static const int _maxTypeChars = 32;

  static final RegExp _safeTagPattern = RegExp(r'^[a-z][a-z0-9-]{0,31}$');

  // Simple literal-alternation patterns with zero backtracking.
  static final RegExp _secretSelectorPattern = RegExp(
    r'key|token|secret|password|auth|session|credential',
    caseSensitive: false,
  );
  static final RegExp _secretControlValuePattern = RegExp(
    r'key|token|secret|password|auth|session|credential|one-time-code|cc-number|cc-csc|cc-exp',
    caseSensitive: false,
  );

  /// True when a parsed element identity indicates a visible password or
  /// secret-looking control (even if the guest page sent `coversSecret: false`).
  static bool identityCoversSecret(AnnotateIdentity identity) {
    final boundedHtml = _clipPrefix(identity.html, maxRedactHtmlInputChars);
    if (_scanHtmlForVisibleSecret(boundedHtml)) return true;
    final tag = identity.tag;
    if ((tag == 'input' || tag == 'textarea' || tag == 'select') &&
        _secretSelectorPattern.hasMatch(
          _clipPrefix(identity.selector, _maxRawSelectorChars),
        )) {
      return true;
    }
    return false;
  }

  /// Defensively scrubs secret attribute values, secret `<input>`/`<select>`
  /// `value` attributes, and secret `<textarea>` bodies in raw HTML received
  /// from an untrusted guest page.
  ///
  /// Uses a single-pass linear scanner with a hard input bound so malformed or
  /// unterminated HTML tags never trigger quadratic backtracking.
  static String redactUntrustedHtml(String html) {
    if (html.isEmpty) return html;
    final src = _clipPrefix(html, maxRedactHtmlInputChars);
    return _redactHtmlLinear(src);
  }

  /// Parses raw platform JS result from `drain()` into bounded bridge events.
  ///
  /// - Returns empty immediately when [annotateActive] is false.
  /// - Rejects oversized or deeply nested JSON strings BEFORE `jsonDecode`.
  /// - Reads platform-decoded [Map] payloads by direct O(1) key lookup without
  ///   copying or recursively serialising untrusted objects.
  /// - Accepts only `'pick-element'`, `'pick-area'`, and `'end'`.
  /// - Caps accepted pick events so [currentPinCount] never exceeds [maxPins].
  static List<AnnotateBridgeEvent> parseDrainPayload(
    Object? raw, {
    required bool annotateActive,
    required int currentPinCount,
    int maxPins = annotateMaxPins,
  }) {
    if (!annotateActive) return const <AnnotateBridgeEvent>[];
    final decoded = _decodeBoundedDrainMap(raw);
    if (decoded == null) return const <AnnotateBridgeEvent>[];
    final rawEvents = decoded['events'];
    if (rawEvents is! List) return const <AnnotateBridgeEvent>[];

    final remainingSlots = (maxPins - currentPinCount).clamp(0, maxPins);
    var picksAccepted = 0;
    var inspected = 0;
    final out = <AnnotateBridgeEvent>[];

    for (final entry in rawEvents) {
      if (inspected >= _maxInspectedEntries) break;
      inspected++;
      if (out.length >= maxPins + 1) break;
      if (entry is! Map) continue;
      final type = entry['type'];
      if (type is! String || type.length > _maxTypeChars) continue;

      if (type == 'end') {
        out.add(const AnnotateEndEvent());
        continue;
      }

      if (picksAccepted >= remainingSlots) continue;

      final rect = parseBoundedRect(entry['rect']);
      if (rect == null) continue;
      final coversSecret = entry['coversSecret'] == true;

      if (type == 'pick-area') {
        picksAccepted++;
        out.add(AnnotatePickAreaEvent(rect: rect, coversSecret: coversSecret));
      } else if (type == 'pick-element') {
        final rawIdentity = entry['identity'];
        if (rawIdentity is! Map) continue;
        final identity = _parseIdentity(rawIdentity);
        final effectiveCoversSecret =
            coversSecret || identityCoversSecret(identity);
        picksAccepted++;
        out.add(
          AnnotatePickElementEvent(
            rect: rect,
            identity: identity,
            coversSecret: effectiveCoversSecret,
          ),
        );
      }
      // Any other message type (e.g. spoofed 'add-to-chat', 'send', 'submit')
      // is intentionally ignored.
    }

    return out;
  }

  /// Parses an untrusted viewport rectangle, intersecting negative/offscreen
  /// edges into the non-negative viewport instead of clamping each coordinate
  /// independently, and rejecting non-finite, empty, or fully offscreen shapes.
  static AnnotateRect? parseBoundedRect(Object? raw) {
    if (raw is! Map) return null;
    final rawX = _finiteNum(raw['x']);
    final rawY = _finiteNum(raw['y']);
    final rawWidth = _finiteNum(raw['width']);
    final rawHeight = _finiteNum(raw['height']);
    if (rawX == null || rawY == null || rawWidth == null || rawHeight == null) {
      return null;
    }
    if (rawWidth <= 0.0 || rawHeight <= 0.0) return null;
    if (!(rawX + rawWidth).isFinite || !(rawY + rawHeight).isFinite) {
      return null;
    }

    var x = rawX;
    var y = rawY;
    var width = rawWidth;
    var height = rawHeight;

    if (x < 0.0) {
      width += x;
      x = 0.0;
    }
    if (y < 0.0) {
      height += y;
      y = 0.0;
    }
    if (width < 1.0 || height < 1.0) return null;

    x = x.clamp(0.0, _maxCoord);
    y = y.clamp(0.0, _maxCoord);
    width = width.clamp(1.0, _maxCoord);
    height = height.clamp(1.0, _maxCoord);
    return AnnotateRect(x: x, y: y, width: width, height: height);
  }

  static Map<dynamic, dynamic>? _decodeBoundedDrainMap(Object? raw) {
    if (raw == null) return null;
    if (raw is Map) return raw;
    if (raw is! String) return null;
    if (raw.length > maxRawDrainChars) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'undefined') {
      return null;
    }
    Object? current = trimmed;
    for (var depth = 0; depth < 3; depth++) {
      if (current is Map) return current;
      if (current is! String) return null;
      if (current.length > maxRawDrainChars) return null;
      if (!_withinJsonNestingLimit(current, maxJsonNestingDepth)) return null;
      try {
        current = jsonDecode(current);
      } catch (_) {
        return null;
      }
    }
    if (current is Map) return current;
    return null;
  }

  static bool _withinJsonNestingLimit(String src, int maxDepth) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    final len = src.length;
    for (var i = 0; i < len; i++) {
      final ch = src.codeUnitAt(i);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == 0x5C) {
          // '\'
          escaped = true;
        } else if (ch == 0x22) {
          // '"'
          inString = false;
        }
        continue;
      }
      if (ch == 0x22) {
        inString = true;
      } else if (ch == 0x7B || ch == 0x5B) {
        // '{' or '['
        depth++;
        if (depth > maxDepth) return false;
      } else if (ch == 0x7D || ch == 0x5D) {
        // '}' or ']'
        if (depth > 0) depth--;
      }
    }
    return true;
  }

  static double? _finiteNum(Object? value) {
    if (value is! num) return null;
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }

  static String _clipPrefix(String value, int maxChars) =>
      value.length <= maxChars ? value : value.substring(0, maxChars);

  static String _boundedString(Object? value, int maxChars) {
    if (value is! String || value.isEmpty) return '';
    return _clipPrefix(value, maxChars);
  }

  static AnnotateIdentity _parseIdentity(Map<dynamic, dynamic> raw) {
    final rawTag = _boundedString(
      raw['tag'],
      _maxRawTagChars,
    ).trim().toLowerCase();
    final tag = _safeTagPattern.hasMatch(rawTag) ? rawTag : 'div';
    final selector = _boundedString(raw['selector'], _maxRawSelectorChars);
    final text = _boundedString(raw['text'], _maxRawTextChars);
    final rawHtml = _boundedString(raw['html'], maxRedactHtmlInputChars);
    final html = _redactHtmlLinear(rawHtml);
    final css = <String, String>{};
    final rawCss = raw['css'];
    if (rawCss is Map) {
      for (final key in annotateCssKeys) {
        final val = _boundedString(rawCss[key], _maxRawCssValueChars);
        if (val.isNotEmpty) {
          css[key] = val;
        }
      }
    }
    return compactAnnotateIdentity(
      tag: tag,
      selector: selector,
      text: text,
      html: html,
      css: css,
    );
  }

  // ── Linear HTML tag scanner (zero backtracking) ───────────────────────────

  static bool _isAsciiLetter(int c) =>
      (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);

  static bool _isTagNameChar(int c) =>
      _isAsciiLetter(c) || (c >= 0x30 && c <= 0x39) || c == 0x2D || c == 0x5F;

  static bool _isWhitespace(int c) =>
      c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0x0C;

  static bool _isAttrNameStop(int c) =>
      _isWhitespace(c) ||
      c == 0x3D || // '='
      c == 0x3E || // '>'
      c == 0x2F || // '/'
      c == 0x22 || // '"'
      c == 0x27; // "'"

  static bool _scanHtmlForVisibleSecret(String src) {
    final len = src.length;
    var i = 0;
    while (i < len) {
      final lt = src.indexOf('<', i);
      if (lt == -1) return false;
      if (lt + 1 >= len || !_isAsciiLetter(src.codeUnitAt(lt + 1))) {
        i = lt + 1;
        continue;
      }
      final parsed = _parseOpeningTag(src, lt);
      if (parsed == null) {
        i = lt + 1;
        continue;
      }
      if (parsed.isVisibleSecret) return true;
      i = parsed.tagEnd;
    }
    return false;
  }

  static String _redactHtmlLinear(String src) {
    final len = src.length;
    final out = StringBuffer();
    var i = 0;
    while (i < len) {
      final lt = src.indexOf('<', i);
      if (lt == -1) {
        out.write(src.substring(i));
        break;
      }
      if (lt > i) {
        out.write(src.substring(i, lt));
      }
      if (lt + 1 >= len || !_isAsciiLetter(src.codeUnitAt(lt + 1))) {
        out.write('<');
        i = lt + 1;
        continue;
      }
      final parsed = _parseOpeningTag(src, lt);
      if (parsed == null) {
        out.write('<');
        i = lt + 1;
        continue;
      }

      var seg = lt;
      for (final attr in parsed.attrs) {
        if (!attr.hasValue) continue;
        final redactAttr =
            (parsed.isSecretControl && attr.lowerName == 'value') ||
            (_secretSelectorPattern.hasMatch(attr.lowerName) &&
                attr.lowerName != 'type' &&
                attr.lowerName != 'name' &&
                attr.lowerName != 'id' &&
                attr.lowerName != 'autocomplete');
        if (redactAttr) {
          out.write(src.substring(seg, attr.rawValStart));
          out.write('"[redacted]"');
          seg = attr.rawValEnd;
        }
      }
      out.write(src.substring(seg, parsed.tagEnd));

      if (parsed.closed &&
          parsed.tagName == 'textarea' &&
          parsed.isSecretControl) {
        final closeIdx = _indexOfClosingTextarea(src, parsed.tagEnd);
        out.write('[redacted]');
        i = closeIdx == -1 ? len : closeIdx;
      } else {
        i = parsed.tagEnd;
      }
    }
    return out.toString();
  }

  static _ParsedOpeningTag? _parseOpeningTag(String src, int lt) {
    final len = src.length;
    var p = lt + 1;
    while (p < len && _isTagNameChar(src.codeUnitAt(p))) {
      p++;
    }
    if (p == lt + 1) return null;
    final tagName = src.substring(lt + 1, p).toLowerCase();
    if (p < len) {
      final boundary = src.codeUnitAt(p);
      if (!_isWhitespace(boundary) && boundary != 0x3E && boundary != 0x2F) {
        return null;
      }
    }

    final isFormControl =
        tagName == 'input' || tagName == 'textarea' || tagName == 'select';
    final attrs = <_ParsedHtmlAttr>[];
    var isSecretControl = false;
    var isVisibleSecret = false;
    var closed = false;
    var tagEnd = len;

    while (p < len) {
      while (p < len && _isWhitespace(src.codeUnitAt(p))) {
        p++;
      }
      if (p >= len) break;
      final ch = src.codeUnitAt(p);
      if (ch == 0x3E) {
        tagEnd = p + 1;
        closed = true;
        break;
      }
      if (ch == 0x2F) {
        if (p + 1 < len && src.codeUnitAt(p + 1) == 0x3E) {
          tagEnd = p + 2;
          closed = true;
          break;
        }
        p++;
        continue;
      }
      final nameStart = p;
      while (p < len && !_isAttrNameStop(src.codeUnitAt(p))) {
        p++;
      }
      if (p == nameStart) {
        p++;
        continue;
      }
      final lowerName = src.substring(nameStart, p).toLowerCase();

      while (p < len && _isWhitespace(src.codeUnitAt(p))) {
        p++;
      }

      var hasValue = false;
      var valStart = p;
      var valEnd = p;
      var rawValStart = p;
      var rawValEnd = p;

      if (p < len && src.codeUnitAt(p) == 0x3D) {
        hasValue = true;
        p++; // '='
        while (p < len && _isWhitespace(src.codeUnitAt(p))) {
          p++;
        }
        rawValStart = p;
        if (p < len &&
            (src.codeUnitAt(p) == 0x22 || src.codeUnitAt(p) == 0x27)) {
          final quote = src.codeUnitAt(p);
          p++;
          valStart = p;
          final closeQuote = src.indexOf(String.fromCharCode(quote), p);
          if (closeQuote == -1) {
            valEnd = len;
            rawValEnd = len;
            p = len;
          } else {
            valEnd = closeQuote;
            rawValEnd = closeQuote + 1;
            p = closeQuote + 1;
          }
        } else {
          valStart = p;
          while (p < len &&
              !_isWhitespace(src.codeUnitAt(p)) &&
              src.codeUnitAt(p) != 0x3E) {
            if (src.codeUnitAt(p) == 0x2F &&
                p + 1 < len &&
                src.codeUnitAt(p + 1) == 0x3E) {
              break;
            }
            p++;
          }
          valEnd = p;
          rawValEnd = p;
        }
      }

      if (lowerName == 'data-secret') {
        isVisibleSecret = true;
      }
      if (isFormControl && hasValue) {
        final val = src.substring(valStart, valEnd).trim().toLowerCase();
        if (lowerName == 'type') {
          if (val == 'password') {
            isSecretControl = true;
            isVisibleSecret = true;
          } else if (val == 'hidden') {
            isSecretControl = true;
          }
        } else if (lowerName == 'name' ||
            lowerName == 'id' ||
            lowerName == 'autocomplete') {
          if (_secretControlValuePattern.hasMatch(val)) {
            isSecretControl = true;
            isVisibleSecret = true;
          }
        }
      }

      attrs.add(
        _ParsedHtmlAttr(
          lowerName: lowerName,
          hasValue: hasValue,
          rawValStart: rawValStart,
          rawValEnd: rawValEnd,
        ),
      );
    }

    return _ParsedOpeningTag(
      tagName: tagName,
      tagEnd: tagEnd,
      closed: closed,
      isSecretControl: isSecretControl,
      isVisibleSecret: isVisibleSecret,
      attrs: attrs,
    );
  }

  static int _indexOfClosingTextarea(String src, int start) {
    const needle = '</textarea';
    final len = src.length;
    final limit = len - needle.length;
    for (var i = start; i <= limit; i++) {
      if (src.codeUnitAt(i) != 0x3C || src.codeUnitAt(i + 1) != 0x2F) {
        continue;
      }
      if (src.substring(i, i + needle.length).toLowerCase() == needle) {
        final after = i + needle.length;
        if (after < len) {
          final next = src.codeUnitAt(after);
          if (next == 0x3E || _isWhitespace(next)) {
            return i;
          }
        }
      }
    }
    return -1;
  }
}

final class _ParsedHtmlAttr {
  const _ParsedHtmlAttr({
    required this.lowerName,
    required this.hasValue,
    required this.rawValStart,
    required this.rawValEnd,
  });

  final String lowerName;
  final bool hasValue;
  final int rawValStart;
  final int rawValEnd;
}

final class _ParsedOpeningTag {
  const _ParsedOpeningTag({
    required this.tagName,
    required this.tagEnd,
    required this.closed,
    required this.isSecretControl,
    required this.isVisibleSecret,
    required this.attrs,
  });

  final String tagName;
  final int tagEnd;
  final bool closed;
  final bool isSecretControl;
  final bool isVisibleSecret;
  final List<_ParsedHtmlAttr> attrs;
}
