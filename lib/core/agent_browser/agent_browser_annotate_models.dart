import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import '../models/attachment_draft.dart';
import '../services/attachment_draft_service.dart';

/// Models, compaction, structural grouping and prompt packaging for the
/// in-app Agent Browser Annotate mode.
///
/// Wire and prompt formats match Hermes Desktop's `preview-annotate` package:
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/tokens.ts`
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/identity.ts`
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/stack.ts`
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/group.ts`
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/pack.ts`
/// - `hermes-agent/apps/desktop/src/lib/preview-annotate/flush.ts`

/// Padding (CSS px) added around a picked element or area when cropping.
/// Matches `ANNOTATE_CROP_PAD` in Desktop `tokens.ts`.
const double annotateCropPad = 12.0;

/// Character budget for a single pin's serialised HTML snippet.
/// Matches `ANNOTATE_HTML_BUDGET` in Desktop `tokens.ts`.
const int annotateHtmlBudget = 600;

/// Maximum visible text length captured per element pin (`MAX_TEXT` in `identity.ts`).
const int annotateMaxText = 80;

/// Maximum CSS selector length captured per element pin (`MAX_SELECTOR` in `identity.ts`).
const int annotateMaxSelector = 180;

/// Maximum computed CSS value length per property (`MAX_CSS_VALUE` in `identity.ts`).
const int annotateMaxCssValue = 80;

/// Maximum length of a tag name accepted from the guest page.
const int annotateMaxTag = 32;

/// Maximum user-authored note length per pin.
const int annotateMaxNote = 500;

/// Hard cap on active pins in one annotation batch.
const int annotateMaxPins = 20;

/// Minimum batch size before structural grouping is applied (`GROUP_THRESHOLD` in `pack.ts`).
const int annotateGroupThreshold = 4;

/// Curated computed CSS properties captured per element pin.
/// Exact allowlist from `ANNOTATE_CSS_KEYS` in Desktop `tokens.ts`.
const List<String> annotateCssKeys = <String>[
  'color',
  'background-color',
  'font-size',
  'font-family',
  'font-weight',
  'line-height',
  'letter-spacing',
  'text-align',
  'display',
  'position',
  'width',
  'height',
  'max-width',
  'padding',
  'margin',
  'border',
  'border-radius',
  'box-shadow',
  'opacity',
  'overflow',
  'z-index',
  'transform',
  'flex-direction',
  'gap',
  'grid-template-columns',
  'justify-content',
  'align-items',
];

const Set<String> _semanticTags = <String>{
  'a',
  'button',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'img',
  'input',
  'label',
  'select',
  'textarea',
};

const Set<String> _droppedCssValues = <String>{
  '',
  'normal',
  'none',
  'auto',
  '0px',
};

enum AnnotatePinKind { element, area }

/// Honest outcome of region screenshot capture for one pin.
enum AnnotateScreenshotStatus {
  captured,
  platformUnsupported,
  redactedSecret,
  ambiguousGeometry,
  captureFailed,
  attachmentLimitReached,
}

/// Returns a normalised `scheme://host[:port]` origin for valid `http:` or
/// `https:` URLs, or `null` for invalid, empty, or opaque origins (fail closed).
String? annotateOriginOf(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (uri.host.trim().isEmpty || uri.userInfo.isNotEmpty) return null;
  try {
    final origin = uri.origin.toLowerCase();
    return origin.isEmpty ? null : origin;
  } catch (_) {
    return null;
  }
}

/// Live viewport geometry reported by the guest page at capture time.
class AnnotateViewportMetrics {
  const AnnotateViewportMetrics({
    required this.innerWidth,
    required this.innerHeight,
    required this.visualViewportScale,
    required this.visualViewportOffsetLeft,
    required this.visualViewportOffsetTop,
    this.devicePixelRatio,
  });

  final double innerWidth;
  final double innerHeight;
  final double visualViewportScale;
  final double visualViewportOffsetLeft;
  final double visualViewportOffsetTop;
  final double? devicePixelRatio;

  static AnnotateViewportMetrics? tryParse(Object? raw) {
    if (raw is! Map) return null;
    double? finiteNum(Object? v) {
      if (v is! num) return null;
      final d = v.toDouble();
      return d.isFinite ? d : null;
    }

    final innerWidth = finiteNum(raw['innerWidth']);
    final innerHeight = finiteNum(raw['innerHeight']);
    final vvScale = finiteNum(raw['visualViewportScale']);
    final vvOffLeft = finiteNum(raw['visualViewportOffsetLeft']) ?? 0.0;
    final vvOffTop = finiteNum(raw['visualViewportOffsetTop']) ?? 0.0;
    final dpr = finiteNum(raw['devicePixelRatio']);
    if (innerWidth == null ||
        innerHeight == null ||
        vvScale == null ||
        innerWidth <= 0.0 ||
        innerHeight <= 0.0 ||
        vvScale <= 0.0) {
      return null;
    }
    return AnnotateViewportMetrics(
      innerWidth: innerWidth,
      innerHeight: innerHeight,
      visualViewportScale: vvScale,
      visualViewportOffsetLeft: vvOffLeft,
      visualViewportOffsetTop: vvOffTop,
      devicePixelRatio: dpr,
    );
  }
}

/// Validates live CSS/visual viewport geometry against [boundaryLogicalSize]
/// and maps [cssRect] (padded by [pad]) into capture coordinates.
///
/// Fails closed (returns `null`) whenever viewport metrics are missing,
/// non-finite, pinch-zoomed (`visualViewport.scale != 1`), visually panned
/// (`visualViewport.offsetLeft/Top != 0`), page-zoomed (`boundary / inner`
/// differs from 1.0 by more than 2%), or aspect-mismatched.
Rect? mapAnnotateCssRectToCaptureRect({
  required AnnotateRect cssRect,
  required AnnotateViewportMetrics? viewport,
  Size? boundaryLogicalSize,
  double pad = annotateCropPad,
}) {
  if (viewport == null) return null;
  if (!cssRect.x.isFinite ||
      !cssRect.y.isFinite ||
      !cssRect.width.isFinite ||
      !cssRect.height.isFinite ||
      cssRect.width <= 0.0 ||
      cssRect.height <= 0.0) {
    return null;
  }
  if ((viewport.visualViewportScale - 1.0).abs() > 0.01) return null;
  if (viewport.visualViewportOffsetLeft.abs() > 1.0 ||
      viewport.visualViewportOffsetTop.abs() > 1.0) {
    return null;
  }

  final paddedCss = cssRect.padded(
    pad,
    viewport.innerWidth,
    viewport.innerHeight,
  );
  if (paddedCss.width < 2.0 || paddedCss.height < 2.0) return null;

  if (boundaryLogicalSize == null) {
    return paddedCss.toUiRect();
  }
  if (!boundaryLogicalSize.width.isFinite ||
      !boundaryLogicalSize.height.isFinite ||
      boundaryLogicalSize.width < 2.0 ||
      boundaryLogicalSize.height < 2.0) {
    return null;
  }

  final scaleX = boundaryLogicalSize.width / viewport.innerWidth;
  final scaleY = boundaryLogicalSize.height / viewport.innerHeight;
  if (!scaleX.isFinite || !scaleY.isFinite) return null;
  if ((scaleX - 1.0).abs() > 0.02 ||
      (scaleY - 1.0).abs() > 0.02 ||
      (scaleX - scaleY).abs() > 0.02) {
    return null;
  }

  final mapped = Rect.fromLTWH(
    paddedCss.x * scaleX,
    paddedCss.y * scaleY,
    paddedCss.width * scaleX,
    paddedCss.height * scaleY,
  ).intersect(Offset.zero & boundaryLogicalSize);
  if (mapped.width < 2.0 || mapped.height < 2.0) return null;
  return mapped;
}

/// Viewport-relative bounding box in CSS pixels (`AnnotateRect` in `stack.ts`).
class AnnotateRect {
  const AnnotateRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  AnnotateRect padded([
    double pad = annotateCropPad,
    double? viewportWidth,
    double? viewportHeight,
  ]) {
    if (!x.isFinite ||
        !y.isFinite ||
        !width.isFinite ||
        !height.isFinite ||
        width <= 0.0 ||
        height <= 0.0) {
      return const AnnotateRect(x: 0.0, y: 0.0, width: 0.0, height: 0.0);
    }
    final safePad = pad.isFinite && pad > 0.0 ? pad : 0.0;
    final left = math.max(0.0, x - safePad);
    final top = math.max(0.0, y - safePad);
    var right = x + width + safePad;
    var bottom = y + height + safePad;
    if (viewportWidth != null &&
        viewportWidth.isFinite &&
        viewportWidth > 0.0) {
      right = math.min(right, viewportWidth);
    }
    if (viewportHeight != null &&
        viewportHeight.isFinite &&
        viewportHeight > 0.0) {
      bottom = math.min(bottom, viewportHeight);
    }
    return AnnotateRect(
      x: left,
      y: top,
      width: math.max(0.0, right - left),
      height: math.max(0.0, bottom - top),
    );
  }

  Rect toUiRect() => Rect.fromLTWH(x, y, width, height);

  Map<String, double> toJson() => <String, double>{
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };

  @override
  bool operator ==(Object other) =>
      other is AnnotateRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);
}

/// Bounded element identity captured for an element pin (`CompactIdentity` in `identity.ts`).
class AnnotateIdentity {
  const AnnotateIdentity({
    required this.tag,
    required this.selector,
    required this.text,
    required this.html,
    required this.css,
  });

  final String tag;
  final String selector;
  final String text;
  final String html;
  final Map<String, String> css;

  /// Human-readable target line matching `formatIdentityLine` in Desktop `identity.ts`.
  String formatIdentityLine() {
    if (text.isEmpty) {
      return selector.isNotEmpty ? selector : tag;
    }
    final label = '"$text"';
    return _semanticTags.contains(tag) ? '$tag $label' : label;
  }

  /// Compact summary for UI chips.
  String chipSummary() {
    if (text.isNotEmpty) return text;
    if (selector.isNotEmpty) return selector;
    return tag;
  }
}

/// Clips [value] after collapsing whitespace, adding a trailing ellipsis when truncated.
String clipAnnotateText(String value, int max) {
  final trimmed = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (trimmed.length <= max) return trimmed;
  if (max <= 1) return trimmed.substring(0, math.max(0, max));
  return '${trimmed.substring(0, max - 1)}…';
}

String _camelCaseCssKey(String key) =>
    key.replaceAllMapped(RegExp(r'-([a-z])'), (m) => m.group(1)!.toUpperCase());

/// Normalises and bounds an element snapshot (`compactIdentity` in Desktop `identity.ts`).
AnnotateIdentity compactAnnotateIdentity({
  required String tag,
  required String selector,
  required String text,
  String html = '',
  Map<String, String> css = const <String, String>{},
}) {
  final filteredCss = <String, String>{};
  for (final key in annotateCssKeys) {
    final raw = css[key] ?? css[_camelCaseCssKey(key)];
    if (raw == null) continue;
    final trimmed = raw.trim();
    if (_droppedCssValues.contains(trimmed)) continue;
    filteredCss[key] = clipAnnotateText(trimmed, annotateMaxCssValue);
  }

  final cleanTag = clipAnnotateText(
    tag.isEmpty ? 'div' : tag.toLowerCase(),
    annotateMaxTag,
  );
  final resolvedTag = cleanTag.isEmpty ? 'div' : cleanTag;
  final cleanSelector = clipAnnotateText(
    selector.isEmpty ? resolvedTag : selector,
    annotateMaxSelector,
  );
  final cleanText = clipAnnotateText(text, annotateMaxText);
  final cleanHtml = clipAnnotateText(html, annotateHtmlBudget);

  return AnnotateIdentity(
    tag: resolvedTag,
    selector: cleanSelector,
    text: cleanText,
    html: cleanHtml,
    css: Map<String, String>.unmodifiable(filteredCss),
  );
}

/// One numbered annotation pin (`AnnotatePin` in Desktop `stack.ts`).
class AnnotatePin {
  const AnnotatePin({
    required this.id,
    required this.number,
    required this.kind,
    required this.rect,
    required this.pageUrl,
    required this.pageTitle,
    this.pageOrigin,
    this.note = '',
    this.identity,
    this.pngBytes,
    this.screenshotStatus = AnnotateScreenshotStatus.platformUnsupported,
    this.coversSecret = false,
  });

  final String id;
  final int number;
  final AnnotatePinKind kind;
  final AnnotateRect rect;
  final String pageUrl;
  final String pageTitle;
  final String? pageOrigin;
  final String note;
  final AnnotateIdentity? identity;
  final Uint8List? pngBytes;
  final AnnotateScreenshotStatus screenshotStatus;
  final bool coversSecret;

  /// Normalised `scheme://host[:port]` origin for this pin, or `null` when
  /// [pageUrl] is empty, invalid, or opaque (fail closed).
  String? get resolvedPageOrigin => pageOrigin ?? annotateOriginOf(pageUrl);

  bool get hasScreenshot =>
      screenshotStatus == AnnotateScreenshotStatus.captured &&
      pngBytes != null &&
      pngBytes!.isNotEmpty;

  AnnotatePin copyWith({
    String? note,
    Uint8List? pngBytes,
    bool clearPng = false,
    AnnotateScreenshotStatus? screenshotStatus,
    bool? coversSecret,
  }) => AnnotatePin(
    id: id,
    number: number,
    kind: kind,
    rect: rect,
    pageUrl: pageUrl,
    pageTitle: pageTitle,
    pageOrigin: pageOrigin,
    note: note ?? this.note,
    identity: identity,
    pngBytes: clearPng ? null : (pngBytes ?? this.pngBytes),
    screenshotStatus: screenshotStatus ?? this.screenshotStatus,
    coversSecret: coversSecret ?? this.coversSecret,
  );

  /// Descriptor sent back to the guest overlay for numbered marker sync.
  Map<String, Object?> toOverlayChromeJson() => <String, Object?>{
    'kind': kind == AnnotatePinKind.element ? 'element' : 'area',
    'number': number,
    'rect': rect.toJson(),
    if (identity?.selector != null && identity!.selector.isNotEmpty)
      'selector': identity!.selector,
  };
}

/// Draft payload before a number and id are assigned.
class AnnotatePinDraft {
  const AnnotatePinDraft({
    required this.kind,
    required this.rect,
    required this.pageUrl,
    required this.pageTitle,
    this.pageOrigin,
    this.note = '',
    this.identity,
    this.pngBytes,
    this.screenshotStatus = AnnotateScreenshotStatus.platformUnsupported,
    this.coversSecret = false,
  });

  final AnnotatePinKind kind;
  final AnnotateRect rect;
  final String pageUrl;
  final String pageTitle;
  final String? pageOrigin;
  final String note;
  final AnnotateIdentity? identity;
  final Uint8List? pngBytes;
  final AnnotateScreenshotStatus screenshotStatus;
  final bool coversSecret;

  String? get resolvedPageOrigin => pageOrigin ?? annotateOriginOf(pageUrl);
}

/// Immutable numbered pin stack matching Desktop `stack.ts`.
///
/// Pin numbers are assigned monotonically (`1..N`) and stay put if a pin is
/// removed, so Comment 3 in the composer still matches marker 3 on the page.
class AnnotateStack {
  const AnnotateStack({this.nextNumber = 1, this.pins = const <AnnotatePin>[]});

  final int nextNumber;
  final List<AnnotatePin> pins;

  bool get isEmpty => pins.isEmpty;
  bool get isNotEmpty => pins.isNotEmpty;
  int get length => pins.length;
  bool get isAtCap => pins.length >= annotateMaxPins;

  AnnotateStack addPin(AnnotatePinDraft draft) {
    if (pins.length >= annotateMaxPins) return this;
    final number = nextNumber;
    final pin = AnnotatePin(
      id: 'annotate-$number',
      number: number,
      kind: draft.kind,
      rect: draft.rect,
      pageUrl: draft.pageUrl,
      pageTitle: draft.pageTitle,
      pageOrigin: draft.resolvedPageOrigin,
      note: clipAnnotateText(draft.note, annotateMaxNote),
      identity: draft.identity,
      pngBytes: draft.pngBytes,
      screenshotStatus: draft.screenshotStatus,
      coversSecret: draft.coversSecret,
    );
    return AnnotateStack(
      nextNumber: number + 1,
      pins: List<AnnotatePin>.unmodifiable(<AnnotatePin>[...pins, pin]),
    );
  }

  AnnotateStack updatePinNote(String id, String note) {
    final bounded = clipAnnotateText(note, annotateMaxNote);
    return AnnotateStack(
      nextNumber: nextNumber,
      pins: List<AnnotatePin>.unmodifiable(<AnnotatePin>[
        for (final pin in pins)
          pin.id == id ? pin.copyWith(note: bounded) : pin,
      ]),
    );
  }

  AnnotateStack removePin(String id) {
    return AnnotateStack(
      nextNumber: nextNumber,
      pins: List<AnnotatePin>.unmodifiable(<AnnotatePin>[
        for (final pin in pins)
          if (pin.id != id) pin,
      ]),
    );
  }

  /// Removes only the specified flushed pin [ids], keeping any newly picked
  /// pins and preserving monotonic numbering.
  AnnotateStack removePinsByIds(Iterable<String> ids) {
    final idSet = ids is Set<String> ? ids : ids.toSet();
    if (idSet.isEmpty) return this;
    final remaining = <AnnotatePin>[
      for (final pin in pins)
        if (!idSet.contains(pin.id)) pin,
    ];
    if (remaining.length == pins.length) return this;
    return AnnotateStack(
      nextNumber: nextNumber,
      pins: List<AnnotatePin>.unmodifiable(remaining),
    );
  }

  /// Clears flushed pins while keeping numbers unique for the page session
  /// (`clearAnnotatePins` in Desktop `stack.ts`).
  AnnotateStack clearPins() =>
      AnnotateStack(nextNumber: nextNumber, pins: const <AnnotatePin>[]);

  /// Full reset (`clearAnnotateStack` in Desktop `stack.ts`).
  static const AnnotateStack empty = AnnotateStack();
}

/// Packaged single annotation ready for composer insertion (`ComposerReadyAnnotation` in `pack.ts`).
class ComposerReadyAnnotation {
  const ComposerReadyAnnotation({
    required this.number,
    required this.note,
    required this.prompt,
    required this.screenshotStatus,
    this.pageUrl = '',
    this.identity,
    this.pngBytes,
  });

  final int number;
  final String note;
  final String prompt;
  final AnnotateScreenshotStatus screenshotStatus;
  final String pageUrl;
  final AnnotateIdentity? identity;
  final Uint8List? pngBytes;

  bool get hasScreenshot =>
      screenshotStatus == AnnotateScreenshotStatus.captured &&
      pngBytes != null &&
      pngBytes!.isNotEmpty;
}

String _identityBlock(AnnotatePin pin) {
  final identity = pin.identity;
  if (identity == null) {
    return 'area on the page (${pin.rect.width.round()}×${pin.rect.height.round()}px)';
  }
  return identity.formatIdentityLine();
}

String _cssBlock(AnnotateIdentity identity) {
  if (identity.css.isEmpty) return '';
  final pairs = identity.css.entries
      .map((e) => '${e.key}: ${e.value}')
      .join('; ');
  return 'Styles: $pairs';
}

String _boxLine(AnnotateRect rect) =>
    'Box: ${rect.x.round()},${rect.y.round()} (${rect.width.round()}×${rect.height.round()}px)';

String _screenshotLine(AnnotatePin pin) {
  if (pin.hasScreenshot) {
    return 'Image ${pin.number} marks the target in blue.';
  }
  return switch (pin.screenshotStatus) {
    AnnotateScreenshotStatus.captured =>
      'Image ${pin.number} marks the target in blue.',
    AnnotateScreenshotStatus.redactedSecret =>
      'Screenshot: omitted (region covers a sensitive field).',
    AnnotateScreenshotStatus.ambiguousGeometry =>
      'Screenshot: omitted (page zoom or viewport geometry mismatch).',
    AnnotateScreenshotStatus.platformUnsupported =>
      'Screenshot: unavailable on this platform.',
    AnnotateScreenshotStatus.attachmentLimitReached =>
      'Screenshot: omitted (attachment limit reached).',
    AnnotateScreenshotStatus.captureFailed =>
      'Screenshot: unavailable (capture failed).',
  };
}

/// Packages one pin into Desktop's labelled prompt block (`packageAnnotatePin` in `pack.ts`).
///
/// When a screenshot is attached, the output matches Desktop line for line:
/// `Comment N`, `Target: ...`, `Selector: ...`, `HTML: ...`, `Styles: ...`,
/// `Note: ...`, `Image N marks the target in blue.`
///
/// When a screenshot is unavailable or redacted, degrades honestly by including
/// the bounding box (`Box: ...`) and stating why no screenshot is attached.
ComposerReadyAnnotation packageAnnotatePin(AnnotatePin pin) {
  final target = _identityBlock(pin);
  final note = pin.note.trim();
  final identity = pin.identity;
  final hasImage = pin.hasScreenshot;

  final lines = <String>[
    'Comment ${pin.number}',
    'Target: $target',
    if (identity != null && identity.selector.isNotEmpty)
      'Selector: ${identity.selector}',
    if (identity != null && identity.html.isNotEmpty) 'HTML: ${identity.html}',
    if (identity != null) _cssBlock(identity),
    if (!hasImage) _boxLine(pin.rect),
    if (note.isNotEmpty) 'Note: $note',
    _screenshotLine(pin),
  ].where((line) => line.isNotEmpty).toList(growable: false);

  return ComposerReadyAnnotation(
    number: pin.number,
    note: note,
    pageUrl: pin.pageUrl.trim(),
    identity: identity,
    pngBytes: hasImage ? pin.pngBytes : null,
    screenshotStatus: pin.screenshotStatus,
    prompt: lines.join('\n'),
  );
}

List<ComposerReadyAnnotation> packageAnnotateStack(List<AnnotatePin> pins) =>
    pins.map(packageAnnotatePin).toList(growable: false);

// ── Structural DOM grouping (ported from Desktop `group.ts`) ─────────────────

class AnnotateGroup {
  const AnnotateGroup({
    required this.key,
    required this.label,
    required this.items,
  });

  final String key;
  final String label;
  final List<ComposerReadyAnnotation> items;
}

List<String> _segments(String selector) =>
    selector.split('>').where((part) => part.isNotEmpty).toList();

List<String> _ancestorPath(String selector) {
  final parts = _segments(selector);
  return parts.length > 1 ? parts.sublist(0, parts.length - 1) : parts;
}

String _prefixAt(List<String> parts, int depth) => parts.take(depth).join('>');

String _labelFor(String key) {
  final parts = _segments(key);
  return parts.isEmpty ? '' : parts.last;
}

/// First depth at which ancestor paths diverge (`annotateSplitDepth` in Desktop `group.ts`).
int annotateSplitDepth(List<String> selectors) {
  final parts = selectors.map(_ancestorPath).toList();
  if (parts.length < 2) {
    return parts.isNotEmpty && parts.first.isNotEmpty ? 1 : 0;
  }
  final shortest = parts.map((list) => list.length).reduce(math.min);
  for (var depth = 1; depth <= shortest; depth++) {
    final seen = <String>{for (final list in parts) _prefixAt(list, depth)};
    if (seen.length > 1) return depth;
  }
  return parts.any((list) => list.length > shortest) ? shortest + 1 : shortest;
}

List<AnnotateGroup> _bucket(List<ComposerReadyAnnotation> items, int depth) {
  final byKey = <String, List<ComposerReadyAnnotation>>{};
  for (final item in items) {
    final key = _prefixAt(_ancestorPath(item.identity?.selector ?? ''), depth);
    byKey.putIfAbsent(key, () => <ComposerReadyAnnotation>[]).add(item);
  }
  return <AnnotateGroup>[
    for (final entry in byKey.entries)
      AnnotateGroup(
        key: entry.key,
        label: _labelFor(entry.key),
        items: entry.value,
      ),
  ];
}

List<AnnotateGroup> _refine(List<AnnotateGroup> groups, int total) {
  final ceiling = math.max(2, (total / 3).ceil());
  var current = groups;
  for (var pass = 0; pass < total; pass++) {
    AnnotateGroup? target;
    for (final group in current) {
      if (group.items.length > ceiling) {
        target = group;
        break;
      }
    }
    if (target == null) break;
    final selectors = target.items
        .map((item) => item.identity?.selector ?? '')
        .toList();
    final deeper = annotateSplitDepth(selectors);
    final split = _bucket(target.items, deeper);
    if (split.length < 2) break;
    current = <AnnotateGroup>[
      for (final group in current)
        if (identical(group, target)) ...split else group,
    ];
  }
  return current;
}

String _sharedSelectorPrefix(List<String> selectors) {
  if (selectors.isEmpty) return '';
  final parts = selectors.map(_segments).toList();
  final shortest = parts.map((list) => list.length).reduce(math.min);
  final common = <String>[];
  for (var i = 0; i < shortest; i++) {
    final seg = parts.first[i];
    if (seg.isEmpty || parts.any((list) => list[i] != seg)) break;
    common.add(seg);
  }
  return common.join('>');
}

List<AnnotateGroup> _flattenNested(List<AnnotateGroup> groups) {
  int firstNumber(AnnotateGroup group) =>
      group.items.isEmpty ? 0 : group.items.first.number;

  List<String> selectorsOf(AnnotateGroup group) => group.items
      .map((item) => item.identity?.selector ?? '')
      .where((s) => s.isNotEmpty)
      .toList();

  bool owns(AnnotateGroup parent, AnnotateGroup child) {
    final parents = selectorsOf(parent);
    final children = selectorsOf(child);
    if (parents.isEmpty || children.isEmpty) return false;
    return children.every(
      (childSel) => parents.any(
        (parentSel) =>
            childSel == parentSel || childSel.startsWith('$parentSel>'),
      ),
    );
  }

  final sorted = List<AnnotateGroup>.of(groups)
    ..sort((left, right) {
      final leftSels = selectorsOf(left);
      final rightSels = selectorsOf(right);
      final leftMin = leftSels.isEmpty
          ? 0
          : leftSels.map((s) => s.length).reduce(math.min);
      final rightMin = rightSels.isEmpty
          ? 0
          : rightSels.map((s) => s.length).reduce(math.min);
      if (leftMin != rightMin) return leftMin.compareTo(rightMin);
      return firstNumber(left).compareTo(firstNumber(right));
    });

  final kept = <_MutableGroup>[];
  for (final group in sorted) {
    _MutableGroup? parent;
    for (final candidate in kept) {
      if (candidate.key.isNotEmpty && owns(candidate.toImmutable(), group)) {
        parent = candidate;
        break;
      }
    }
    if (parent != null) {
      parent.items.addAll(group.items);
      parent.items.sort((a, b) => a.number.compareTo(b.number));
      final allSels = parent.items
          .map((item) => item.identity?.selector ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      final key = _sharedSelectorPrefix(allSels);
      parent.key = key;
      parent.label = _labelFor(key);
      continue;
    }
    kept.add(
      _MutableGroup(
        key: group.key,
        label: group.label,
        items: List<ComposerReadyAnnotation>.of(group.items),
      ),
    );
  }

  final result = kept.map((g) => g.toImmutable()).toList()
    ..sort((a, b) => firstNumber(a).compareTo(firstNumber(b)));
  return result;
}

class _MutableGroup {
  _MutableGroup({required this.key, required this.label, required this.items});

  String key;
  String label;
  final List<ComposerReadyAnnotation> items;

  AnnotateGroup toImmutable() => AnnotateGroup(
    key: key,
    label: label,
    items: List<ComposerReadyAnnotation>.unmodifiable(items),
  );
}

/// Splits a packed batch into disjoint DOM subtree groups (`groupAnnotations` in `group.ts`).
List<AnnotateGroup> groupAnnotations(List<ComposerReadyAnnotation> items) {
  final placed = items
      .where((item) => (item.identity?.selector ?? '').isNotEmpty)
      .toList();
  final loose = items
      .where((item) => (item.identity?.selector ?? '').isEmpty)
      .toList();
  final depth = annotateSplitDepth(
    placed.map((item) => item.identity?.selector ?? '').toList(),
  );
  final groups = _flattenNested(_refine(_bucket(placed, depth), placed.length));
  if (loose.isNotEmpty) {
    groups.add(AnnotateGroup(key: '', label: '', items: loose));
  }
  return groups;
}

String _groupHeading(AnnotateGroup group, int index) {
  final what = group.label.isNotEmpty
      ? '`${group.label}`'
      : 'Unanchored (dragged areas)';
  final suffix = group.items.length == 1 ? '' : 's';
  return 'Group ${index + 1} — $what (${group.items.length} comment$suffix)';
}

String _batchGuidance(int groupCount, int total) => <String>[
  'These $total comments are pre-grouped by where they sit in the page — each group is a different part of the DOM, so the groups should touch mostly separate files.',
  'Work them as $groupCount pieces of work, not $total. Fold comments in the same group into one change.',
  'If you delegate, delegate whole groups — never split one group across workers, and never form new groups by theme (all the spacing ones, all the copy ones): those cut across the same files and the workers will collide.',
  'Regroup if the code disagrees with this split — it is derived from the page structure, not from your source layout.',
].join(' ');

/// Resolves the header URL for a batch of pins strictly from the pins' own
/// recorded URLs rather than whatever page the browser currently displays.
///
/// Returns the shared URL when every pin came from the same valid URL, or `''`
/// when pins span multiple pages or have invalid/opaque origins.
String resolveAnnotateBatchUrl(List<AnnotatePin> pins, {String? fallbackUrl}) {
  final validPinUrls = <String>{};
  var sawInvalidOrEmpty = false;
  for (final pin in pins) {
    final trimmed = pin.pageUrl.trim();
    if (trimmed.isEmpty || annotateOriginOf(trimmed) == null) {
      sawInvalidOrEmpty = true;
    } else {
      validPinUrls.add(trimmed);
    }
  }
  if (validPinUrls.length == 1 && !sawInvalidOrEmpty) {
    return validPinUrls.single;
  }
  if (validPinUrls.isNotEmpty) {
    return '';
  }
  final fallback = (fallbackUrl ?? '').trim();
  return annotateOriginOf(fallback) != null ? fallback : '';
}

String _promptWithPageAttribution(ComposerReadyAnnotation item) {
  final url = item.pageUrl.trim();
  if (url.isEmpty || annotateOriginOf(url) == null) return item.prompt;
  final lines = item.prompt.split('\n');
  if (lines.isEmpty) return item.prompt;
  return <String>[lines.first, 'Page: $url', ...lines.skip(1)].join('\n');
}

/// Builds the exact composer prompt Desktop produces (`annotateFlushPrompt` in `pack.ts`),
/// while preventing cross-origin/cross-page URL misattribution when pins come
/// from multiple pages.
String annotateFlushPrompt(
  List<ComposerReadyAnnotation> items, {
  String? pageUrl,
}) {
  if (items.isEmpty) return '';
  final distinctPinUrls = <String>{
    for (final item in items)
      if (item.pageUrl.trim().isNotEmpty &&
          annotateOriginOf(item.pageUrl) != null)
        item.pageUrl.trim(),
  };
  final mixedPages = distinctPinUrls.length > 1;
  final trimmedOverride = (pageUrl ?? '').trim();
  final resolvedUrl = mixedPages
      ? ''
      : (trimmedOverride.isNotEmpty
            ? trimmedOverride
            : (distinctPinUrls.length == 1 ? distinctPinUrls.single : ''));
  final where = mixedPages
      ? ' across ${distinctPinUrls.length} pages'
      : (resolvedUrl.isNotEmpty ? ' on $resolvedUrl' : '');
  final count = items.length;
  String renderItem(ComposerReadyAnnotation item) =>
      mixedPages ? _promptWithPageAttribution(item) : item.prompt;

  if (count == 1) {
    return <String>[
      'I left a comment$where in the in-app browser. Address it and keep the scope narrow.',
      '',
      ...items.map(renderItem),
    ].join('\n');
  }

  final groups = groupAnnotations(items);
  if (count < annotateGroupThreshold || groups.length < 2) {
    return <String>[
      'I left $count comments$where in the in-app browser. Address them and keep the scope narrow.',
      '',
      ...items.map(renderItem),
    ].join('\n');
  }

  final sections = <String>[];
  for (var i = 0; i < groups.length; i++) {
    sections.add(_groupHeading(groups[i], i));
    sections.addAll(groups[i].items.map(renderItem));
    sections.add('');
  }

  return <String>[
    'I left $count comments$where in the in-app browser. Address them and keep the scope narrow.',
    _batchGuidance(groups.length, count),
    '',
    ...sections,
  ].join('\n').trimRight();
}

/// Result of staging annotations into the chat composer.
///
/// Mirrors `AnnotateFlushResult` in Desktop `flush.ts`: staging never submits
/// a turn by itself.
class AnnotateStageResult {
  const AnnotateStageResult({
    required this.count,
    required this.attachedImages,
    required this.prompt,
  });

  final int count;
  final int attachedImages;
  final String prompt;
  bool get sent => false;
}

typedef CommitAgentBrowserAnnotations =
    void Function(String prompt, List<AttachmentDraft> crops);

/// Prepares cropped PNG drafts (named `Comment_<N>.png`, matching Desktop
/// `flush.ts`) up to the remaining composer slot budget, builds the Desktop
/// prompt text, validates the aggregate draft budget, and commits once.
///
/// Never sends/submits a turn. Any failure cleans up prepared cache files so
/// neither partial chips nor text are left behind.
Future<AnnotateStageResult> stageAgentBrowserAnnotations({
  required List<AnnotatePin> pins,
  required String pageUrl,
  required AttachmentDraftService service,
  required List<AttachmentDraft> existing,
  List<AttachmentDraft> Function()? liveExisting,
  required CommitAgentBrowserAnnotations commit,
  void Function()? check,
  int maxFileBytes = maxNextGenAttachmentBytes,
  int maxTotalBytes = maxNextGenAttachmentDraftBytes,
}) async {
  if (pins.isEmpty) {
    return const AnnotateStageResult(count: 0, attachedImages: 0, prompt: '');
  }

  final prepared = <AttachmentDraft>[];
  final effectivePins = <AnnotatePin>[];
  List<AttachmentDraft> currentDrafts() => liveExisting?.call() ?? existing;

  try {
    for (final pin in pins) {
      check?.call();
      if (pin.hasScreenshot) {
        final live = currentDrafts();
        final slotsLeft = math.max(
          0,
          maxRemoteAttachmentDrafts - live.length - prepared.length,
        );
        if (slotsLeft <= 0) {
          effectivePins.add(
            pin.copyWith(
              clearPng: true,
              screenshotStatus: AnnotateScreenshotStatus.attachmentLimitReached,
            ),
          );
          continue;
        }
        try {
          final draft = await service.preparePreviewCrop(
            png: pin.pngBytes!,
            pin: pin.number,
            displayName: 'Comment_${pin.number}.png',
            existingDrafts: <AttachmentDraft>[...live, ...prepared],
            maxTotalBytes: maxTotalBytes,
          );
          prepared.add(draft);
          effectivePins.add(pin);
        } on AttachmentDraftException {
          effectivePins.add(
            pin.copyWith(
              clearPng: true,
              screenshotStatus: AnnotateScreenshotStatus.attachmentLimitReached,
            ),
          );
        }
      } else {
        effectivePins.add(pin);
      }
    }

    check?.call();
    final liveAtCommit = currentDrafts();
    if (prepared.isNotEmpty) {
      service.validateRemoteDrafts(
        <AttachmentDraft>[...liveAtCommit, ...prepared],
        maxFileBytes: maxFileBytes,
        maxTotalBytes: maxTotalBytes,
      );
    }

    final packed = packageAnnotateStack(effectivePins);
    final resolvedUrl = resolveAnnotateBatchUrl(
      effectivePins,
      fallbackUrl: pageUrl,
    );
    final prompt = annotateFlushPrompt(packed, pageUrl: resolvedUrl);
    commit(prompt, prepared);

    return AnnotateStageResult(
      count: effectivePins.length,
      attachedImages: prepared.length,
      prompt: prompt,
    );
  } catch (_) {
    if (prepared.isNotEmpty) {
      await service.removeAll(prepared);
    }
    rethrow;
  }
}
