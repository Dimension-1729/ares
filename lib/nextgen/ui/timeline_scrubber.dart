// Edge timeline scrubber for NextGen chat transcripts.
//
// A slim trailing-edge marker rail with one marker per human prompt (mirroring
// Desktop's `TimelineRail` in
// `apps/desktop/src/components/assistant-ui/thread/timeline-rail.tsx`).
// Tapping or dragging jumps between turns, including unloaded or compacted
// prompts via `NgChatController.jumpToTimelinePrompt`.
//
// Hidden when a chat has fewer than three prompts. Inset from the outer edge
// so touch devices keep the system back-gesture zone clear and desktop keeps
// the scrollbar unobstructed.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../data/chat_controller.dart';
import '../theme/nextgen_theme.dart';
import 'sticky_prompt_header.dart';

/// Minimum number of human prompts required before the scrubber rail is shown.
const ngTimelineScrubberMinPrompts = 3;

/// Hit-target width of the scrubber rail (comfortably reachable by touch while
/// keeping painted markers slim along the trailing side).
const ngTimelineScrubberHitWidth = 44.0;

/// Touch-target dimension for the bottom "Jump to bottom" arrow control (>=48dp).
const ngTimelineBottomArrowSize = 48.0;

/// Enlarged resting width for the latest (last) prompt's tick. Wider than
/// ordinary resting ticks (`8.0`) and active ticks (`18.0`) so width alone
/// carries the "latest" anchor signal without relying on accent color.
const ngTimelineLatestBarWidth = 20.0;

/// Maximum marker width and its padding from the outer edge of the hit target.
const ngTimelineScrubberMarkerWidth = 18.0;
const ngTimelineScrubberMarkerEdgePadding = 4.0;

/// Trailing inset on touch platforms to stay clear of Android/iOS system
/// edge-back gestures (~16–20 px).
const ngTimelineScrubberTouchTrailingInset = 18.0;

/// Trailing inset on desktop platforms to stay clear of the scrollbar.
const ngTimelineScrubberDesktopTrailingInset = 14.0;

/// Shared physical-edge clearance for both the rail and transcript padding.
/// Include actual system gesture insets, not just a guessed touch-edge width.
double ngTimelineScrubberInset(BuildContext context, {required bool onLeft}) {
  final padding = MediaQuery.paddingOf(context);
  final gestures = MediaQuery.systemGestureInsetsOf(context);
  final safe = onLeft
      ? math.max(padding.left, gestures.left)
      : math.max(padding.right, gestures.right);
  final base = _isDesktopPlatform(defaultTargetPlatform)
      ? ngTimelineScrubberDesktopTrailingInset
      : ngTimelineScrubberTouchTrailingInset;
  return math.max(base, safe + 8);
}

/// Width reserved beside the transcript for the scrubber rail, including the
/// edge inset and the widest hit slot (rail or bottom arrow). Both slots stay
/// inside this gutter, inset from the screen edge, so their opaque hit areas
/// cannot cover transcript content.
double ngTimelineScrubberGutterWidth(BuildContext context, {required bool onLeft}) {
  final inset = ngTimelineScrubberInset(context, onLeft: onLeft);
  return inset +
      math.max(ngTimelineScrubberHitWidth, ngTimelineBottomArrowSize);
}

/// Left coordinate of a painted marker inside its rail slot. The slot is
/// already positioned inset from the screen edge, so only the marker's own
/// edge padding applies here.
double ngTimelineMarkerSlotLeft({
  required double slotWidth,
  required double markerWidth,
  required bool rtl,
}) =>
    rtl
        ? ngTimelineScrubberMarkerEdgePadding
        : slotWidth - ngTimelineScrubberMarkerEdgePadding - markerWidth;

/// Localised bar-width focus curve matching Desktop's `timelineBarWidth`
/// (`apps/desktop/src/components/assistant-ui/thread/timeline-data.ts`).
/// Returns logical pixels between `8.0` (resting) and `18.0` (active/focused),
/// or [ngTimelineLatestBarWidth] (`20.0`) when [isLatest] is true so the last
/// prompt tick is visually distinct by width regardless of selection color.
double ngTimelineBarWidth(
  int index,
  int activeIndex,
  double? focusIndex, {
  bool isLatest = false,
}) {
  double curve(double distance) =>
      distance.abs() > 3 ? 0 : math.exp(-(distance * distance) / 1.35);

  final activeCurve = curve((index - activeIndex).toDouble());
  final hoverCurve = focusIndex == null ? 0.0 : curve(index - focusIndex);
  final base =
      8.0 +
      (ngTimelineScrubberMarkerWidth - 8.0) * math.max(activeCurve, hoverCurve);
  return isLatest ? math.max(base, ngTimelineLatestBarWidth) : base;
}

/// Resolves the paint color for a timeline tick.
///
/// Selected ([isActive]) always takes accent precedence — even when the tick
/// is also the latest prompt — while a resting latest tick stays in
/// [restingColor] (muted gray) so its enlarged width carries the "latest"
/// signal without conflating it with selection.
Color ngTimelineBarColor({
  required bool isActive,
  required bool isFocused,
  required bool isLoading,
  required Color restingColor,
  required Color activeColor,
  required Color focusColor,
}) {
  if (isLoading) return activeColor.withValues(alpha: 0.55);
  if (isActive) return activeColor;
  if (isFocused) return focusColor;
  return restingColor;
}

/// Resolves which entry in [entries] corresponds to the current viewport turn.
int ngResolveActiveTimelineIndex(
  List<NgTimelinePrompt> entries,
  NgTranscriptViewportState viewport,
) {
  if (entries.isEmpty) return 0;
  final key = viewport.activePromptKey;
  if (key != null) {
    final byKey = entries.indexWhere((e) => e.itemKey == key);
    if (byKey >= 0) return byKey;
  }
  final rowId = viewport.activePromptRowId;
  if (rowId != null) {
    final byRow = entries.indexWhere((e) => e.rowId == rowId);
    if (byRow >= 0) return byRow;
  }
  return entries.length - 1;
}

bool _isDesktopPlatform(TargetPlatform platform) => switch (platform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => false,
};

/// Geometry of the vertical marker track inside a rail of height [railHeight].
@immutable
class _RailGeometry {
  const _RailGeometry({
    required this.trackTop,
    required this.trackHeight,
    required this.count,
    required this.drawnCount,
  });

  final double trackTop;
  final double trackHeight;
  final int count;
  final int drawnCount;

  double centerYForEntry(int index) {
    if (count <= 1) return trackTop + trackHeight / 2;
    return trackTop + (index / (count - 1)) * trackHeight;
  }

  int entryIndexForDy(double dy) {
    if (count <= 1 || trackHeight <= 0) return 0;
    final t = ((dy - trackTop) / trackHeight).clamp(0.0, 1.0);
    return (t * (count - 1)).round().clamp(0, count - 1);
  }

  double entryFloatForDy(double dy) {
    if (count <= 1 || trackHeight <= 0) return 0;
    final t = ((dy - trackTop) / trackHeight).clamp(0.0, 1.0);
    return t * (count - 1);
  }

  static _RailGeometry compute({
    required double railHeight,
    required int count,
    required bool isDesktop,
  }) {
    const verticalPad = 10.0;
    final usable = math.max(1.0, railHeight - verticalPad * 2);
    final preferredPitch = isDesktop ? 12.0 : 18.0;
    final desiredSpan = math.max(1.0, (count - 1) * preferredPitch);
    final trackHeight = math.min(usable, desiredSpan);
    final trackTop = verticalPad + (usable - trackHeight) / 2;
    final maxDrawable = math.max(3, (usable / 4.0).floor());
    final drawnCount = math.min(count, maxDrawable);
    return _RailGeometry(
      trackTop: trackTop,
      trackHeight: trackHeight,
      count: count,
      drawnCount: drawnCount,
    );
  }
}

/// Trailing-edge prompt scrubber overlay for the NextGen transcript.
class NgTimelineScrubber extends StatefulWidget {
  const NgTimelineScrubber({
    super.key,
    required this.entries,
    required this.viewportState,
    required this.onJump,
    this.onJumpToBottom,
    this.viewingHistoryWindow = false,
    this.loadingLatest = false,
    this.loadingRowId,
    this.onLeft,
  });

  final List<NgTimelinePrompt> entries;
  final ValueListenable<NgTranscriptViewportState> viewportState;
  final void Function(NgTimelinePrompt entry) onJump;

  /// Called when the user taps the bottom down-arrow control to return to the
  /// newest content at the true bottom of the transcript.
  final VoidCallback? onJumpToBottom;

  /// True while the transcript is showing a bounded history window loaded via
  /// `/messages/around`. Keeps the rail visible even for short timelines and
  /// highlights the bottom arrow as the return-to-latest anchor control.
  final bool viewingHistoryWindow;

  /// True while a history-window reload back to the live tail is in flight.
  final bool loadingLatest;

  final int? loadingRowId;

  /// Explicit physical edge. Null preserves the existing directional default.
  final bool? onLeft;

  @override
  State<NgTimelineScrubber> createState() => _NgTimelineScrubberState();
}

class _NgTimelineScrubberState extends State<NgTimelineScrubber> {
  int? _scrubIndex;
  int? _scrubStartIndex;
  double? _hoverFloatIndex;
  int? _hoverIndex;
  double _lastRailHeight = 0;

  bool get _isDesktop => _isDesktopPlatform(defaultTargetPlatform);

  void _updateScrub(double localDy, double railHeight) {
    final geom = _RailGeometry.compute(
      railHeight: railHeight,
      count: widget.entries.length,
      isDesktop: _isDesktop,
    );
    final next = geom.entryIndexForDy(localDy);
    if (next != _scrubIndex) {
      HapticFeedback.selectionClick();
      setState(() {
        _scrubIndex = next;
        _hoverFloatIndex = next.toDouble();
        _hoverIndex = next;
      });
    }
  }

  void _commitTap(double localDy, double railHeight) {
    final geom = _RailGeometry.compute(
      railHeight: railHeight,
      count: widget.entries.length,
      isDesktop: _isDesktop,
    );
    final index = geom.entryIndexForDy(localDy);
    HapticFeedback.selectionClick();
    widget.onJump(widget.entries[index]);
  }

  void _commitScrub() {
    final index = _scrubIndex;
    setState(() {
      _scrubIndex = null;
      _hoverFloatIndex = null;
      _hoverIndex = null;
    });
    final start = _scrubStartIndex;
    _scrubStartIndex = null;
    // A drag only previews. Ending it back on the marker it started from
    // cancels it, so the transcript does not move.
    if (index != null &&
        index >= 0 &&
        index < widget.entries.length &&
        index != start) {
      widget.onJump(widget.entries[index]);
    }
  }

  void _cancelScrub() {
    _scrubStartIndex = null;
    if (_scrubIndex == null && _hoverIndex == null) return;
    setState(() {
      _scrubIndex = null;
      _hoverFloatIndex = null;
      _hoverIndex = null;
    });
  }

  void _updateHover(double localDy, double railHeight) {
    if (_scrubIndex != null) return;
    final geom = _RailGeometry.compute(
      railHeight: railHeight,
      count: widget.entries.length,
      isDesktop: _isDesktop,
    );
    final floatIndex = geom.entryFloatForDy(localDy);
    final index = floatIndex.round().clamp(0, widget.entries.length - 1);
    if (_hoverFloatIndex != floatIndex || _hoverIndex != index) {
      setState(() {
        _hoverFloatIndex = floatIndex;
        _hoverIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    if (!widget.viewingHistoryWindow &&
        entries.length < ngTimelineScrubberMinPrompts) {
      return const SizedBox.shrink();
    }
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final onLeft =
        widget.onLeft ?? Directionality.of(context) == TextDirection.rtl;
    final edgeInset = ngTimelineScrubberInset(context, onLeft: onLeft);
    final railFootprint = edgeInset + ngTimelineScrubberHitWidth;

    return ValueListenableBuilder<NgTranscriptViewportState>(
      valueListenable: widget.viewportState,
      builder: (context, viewport, _) {
        final activeIndex = ngResolveActiveTimelineIndex(entries, viewport);
        final previewIndex = _scrubIndex ?? _hoverIndex;
        final focusFloat = _scrubIndex?.toDouble() ?? _hoverFloatIndex;
        final isScrolledAway =
            widget.viewingHistoryWindow ||
            viewport.scrolledAway ||
            (entries.isNotEmpty && activeIndex < entries.length - 1);

        return Stack(
          children: [
            Positioned(
              // Leave room at the top for the sticky prompt header and at the
              // bottom for padding above the composer.
              top: 44,
              bottom: 12,
              // The overlay container reaches the rail's screen edge so the
              // bottom arrow slot fits inside the gutter; the rail slot keeps
              // the trailing edge inset inside this container.
              left: onLeft ? 0 : 12,
              right: onLeft ? 12 : 0,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final hasBottomArrow = widget.onJumpToBottom != null;
                  final arrowReserve = hasBottomArrow
                      ? ngTimelineBottomArrowSize
                      : 0.0;
                  final railHeight = math.max(
                    0.0,
                    constraints.maxHeight - arrowReserve,
                  );
                  _lastRailHeight = railHeight;
                  final showTicks = entries.isNotEmpty && railHeight >= 32;
                  final showArrow =
                      hasBottomArrow &&
                      constraints.maxHeight >= ngTimelineBottomArrowSize;
                  if (!showTicks && !showArrow) return const SizedBox.shrink();
                  final geom = showTicks
                      ? _RailGeometry.compute(
                          railHeight: railHeight,
                          count: entries.length,
                          isDesktop: _isDesktop,
                        )
                      : null;
                  final previewMaxWidth = math.max(
                    80.0,
                    math.min(
                      220.0,
                      constraints.maxWidth - railFootprint - 12.0,
                    ),
                  );

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (showTicks && geom != null)
                        Positioned(
                          key: const ValueKey('ng-timeline-scrubber-slot'),
                          top: 0,
                          bottom: arrowReserve,
                          // The slot stays inside the gutter, inset from the
                          // screen edge to stay clear of edge-back gestures.
                          left: onLeft ? edgeInset : null,
                          right: onLeft ? null : edgeInset,
                          width: ngTimelineScrubberHitWidth,
                          child: Semantics(
                            container: true,
                            explicitChildNodes: true,
                            label: l10n.ng_h1tt_timeline_rail_label,
                            value: l10n.ng_h1tt_timeline_position(
                              activeIndex + 1,
                              entries.length,
                            ),
                            hint: widget.viewingHistoryWindow
                                ? l10n.ng_h1tt_viewing_earlier_history
                                : null,
                            increasedValue: activeIndex < entries.length - 1
                                ? l10n.ng_h1tt_timeline_position(
                                    activeIndex + 2,
                                    entries.length,
                                  )
                                : null,
                            decreasedValue: activeIndex > 0
                                ? l10n.ng_h1tt_timeline_position(
                                    activeIndex,
                                    entries.length,
                                  )
                                : null,
                            onIncrease: activeIndex < entries.length - 1
                                ? () => widget.onJump(entries[activeIndex + 1])
                                : null,
                            onDecrease: activeIndex > 0
                                ? () => widget.onJump(entries[activeIndex - 1])
                                : null,
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              onHover: (event) {
                                if (event.kind != PointerDeviceKind.mouse) {
                                  return;
                                }
                                _updateHover(
                                  event.localPosition.dy,
                                  railHeight,
                                );
                              },
                              onExit: (_) {
                                if (_scrubIndex == null &&
                                    _hoverIndex != null) {
                                  setState(() {
                                    _hoverFloatIndex = null;
                                    _hoverIndex = null;
                                  });
                                }
                              },
                              child: GestureDetector(
                                key: const ValueKey('ng-timeline-scrubber'),
                                behavior: HitTestBehavior.opaque,
                                onTapUp: (details) => _commitTap(
                                  details.localPosition.dy,
                                  railHeight,
                                ),
                                // Where the finger went down, before touch slop.
                                onVerticalDragDown: (details) =>
                                    _scrubStartIndex = geom.entryIndexForDy(
                                      details.localPosition.dy,
                                    ),
                                onVerticalDragStart: (details) => _updateScrub(
                                  details.localPosition.dy,
                                  railHeight,
                                ),
                                onVerticalDragUpdate: (details) => _updateScrub(
                                  details.localPosition.dy,
                                  _lastRailHeight,
                                ),
                                onVerticalDragEnd: (_) => _commitScrub(),
                                onVerticalDragCancel: _cancelScrub,
                                child: CustomPaint(
                                  painter: _TimelineScrubberPainter(
                                    entries: entries,
                                    activeIndex: activeIndex,
                                    focusFloat: focusFloat,
                                    loadingRowId: widget.loadingRowId,
                                    geometry: geom,
                                    rtl: onLeft,
                                    restingColor: c.text3.withValues(
                                      alpha: 0.5,
                                    ),
                                    activeColor: c.accent,
                                    focusColor: c.text,
                                    markerLabel: (index, total, preview) =>
                                        l10n.ng_h1tt_timeline_marker_label(
                                          index,
                                          total,
                                          preview,
                                        ),
                                    onJump: widget.onJump,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (showArrow)
                        Positioned(
                          key: const ValueKey(
                            'ng-timeline-jump-to-bottom-slot',
                          ),
                          bottom: 0,
                          left: onLeft ? edgeInset : null,
                          right: onLeft ? null : edgeInset,
                          width: ngTimelineBottomArrowSize,
                          height: ngTimelineBottomArrowSize,
                          child: _TimelineJumpToBottomButton(
                            onTap: widget.onJumpToBottom!,
                            loading: widget.loadingLatest,
                            emphasized: isScrolledAway,
                            inHistoryWindow: widget.viewingHistoryWindow,
                            label: l10n.ng_h1tt_jump_to_bottom,
                            rtl: onLeft,
                          ),
                        ),
                      if (showTicks &&
                          geom != null &&
                          previewIndex != null &&
                          previewIndex >= 0 &&
                          previewIndex < entries.length)
                        Positioned(
                          key: const ValueKey('ng-timeline-preview-slot'),
                          left: onLeft ? railFootprint + 6 : null,
                          right: onLeft ? null : railFootprint + 6,
                          top: (geom.centerYForEntry(previewIndex) - 20).clamp(
                            0.0,
                            math.max(0.0, railHeight - 48),
                          ),
                          child: IgnorePointer(
                            child: _TimelinePreviewPill(
                              index: previewIndex,
                              total: entries.length,
                              preview: entries[previewIndex].preview,
                              maxWidth: previewMaxWidth,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimelineJumpToBottomButton extends StatelessWidget {
  const _TimelineJumpToBottomButton({
    required this.onTap,
    required this.loading,
    required this.emphasized,
    required this.inHistoryWindow,
    required this.label,
    required this.rtl,
  });

  final VoidCallback onTap;
  final bool loading;
  final bool emphasized;
  final bool inHistoryWindow;
  final String label;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final iconColor = inHistoryWindow
        ? c.accentText
        : emphasized
        ? c.text2
        : c.text3;
    final bgColor = inHistoryWindow
        ? c.accentSoft
        : emphasized
        ? c.surface2
        : c.surface2.withValues(alpha: 0.7);
    final borderColor = inHistoryWindow
        ? c.accent.withValues(alpha: 0.5)
        : emphasized
        ? c.strokeStrong
        : c.stroke;

    void activate() {
      if (loading) return;
      HapticFeedback.selectionClick();
      onTap();
    }

    return Semantics(
      button: true,
      enabled: !loading,
      excludeSemantics: true,
      label: label,
      onTap: loading ? null : activate,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('ng-timeline-jump-to-bottom'),
            onTap: loading ? null : activate,
            borderRadius: BorderRadius.circular(NgRadii.full),
            child: SizedBox(
              width: ngTimelineBottomArrowSize,
              height: ngTimelineBottomArrowSize,
              child: Align(
                alignment: rtl ? Alignment.centerLeft : Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: rtl ? 2 : 0,
                    right: rtl ? 0 : 2,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: bgColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                    ),
                    alignment: Alignment.center,
                    child: loading
                        ? SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.75,
                              color: iconColor,
                            ),
                          )
                        : TweenAnimationBuilder<Color?>(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            tween: ColorTween(end: iconColor),
                            builder: (context, color, _) => Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: color,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelinePreviewPill extends StatelessWidget {
  const _TimelinePreviewPill({
    required this.index,
    required this.total,
    required this.preview,
    required this.maxWidth,
  });

  final int index;
  final int total;
  final String preview;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        key: const ValueKey('ng-timeline-scrubber-preview'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(NgRadii.sm),
          border: Border.all(color: c.strokeStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.ng_h1tt_timeline_position(index + 1, total),
              style: NgType.caption.copyWith(color: c.text3),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NgType.caption.copyWith(color: c.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineScrubberPainter extends CustomPainter {
  _TimelineScrubberPainter({
    required this.entries,
    required this.activeIndex,
    required this.focusFloat,
    required this.loadingRowId,
    required this.geometry,
    required this.rtl,
    required this.restingColor,
    required this.activeColor,
    required this.focusColor,
    required this.markerLabel,
    required this.onJump,
  });

  final List<NgTimelinePrompt> entries;
  final int activeIndex;
  final double? focusFloat;
  final int? loadingRowId;
  final _RailGeometry geometry;
  final bool rtl;
  final Color restingColor;
  final Color activeColor;
  final Color focusColor;
  final String Function(int index, int total, String preview) markerLabel;
  final void Function(NgTimelinePrompt entry) onJump;

  int _entryIndexForDrawn(int drawnIndex) {
    if (geometry.drawnCount <= 1 || entries.length <= 1) return 0;
    if (geometry.drawnCount == entries.length) return drawnIndex;
    return ((drawnIndex / (geometry.drawnCount - 1)) * (entries.length - 1))
        .round()
        .clamp(0, entries.length - 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty || geometry.drawnCount <= 0) return;
    final paint = Paint()..style = PaintingStyle.fill;
    const barHeight = 2.5;

    for (var d = 0; d < geometry.drawnCount; d++) {
      final entryIndex = _entryIndexForDrawn(d);
      final entry = entries[entryIndex];
      final y = geometry.centerYForEntry(entryIndex);
      final isLatest = entryIndex == entries.length - 1;
      final width = ngTimelineBarWidth(
        entryIndex,
        activeIndex,
        focusFloat,
        isLatest: isLatest,
      );
      final isActive = entryIndex == activeIndex;
      final isFocused =
          focusFloat != null && (entryIndex - focusFloat!).abs() < 0.5;
      final isLoading = loadingRowId != null && entry.rowId == loadingRowId;

      paint.color = ngTimelineBarColor(
        isActive: isActive,
        isFocused: isFocused,
        isLoading: isLoading,
        restingColor: restingColor,
        activeColor: activeColor,
        focusColor: focusColor,
      );

      final left = ngTimelineMarkerSlotLeft(
        slotWidth: size.width,
        markerWidth: width,
        rtl: rtl,
      );
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, y - barHeight / 2, width, barHeight),
        const Radius.circular(999),
      );
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (Size size) {
    if (entries.isEmpty || geometry.drawnCount <= 0) return const [];
    final nodes = <CustomPainterSemantics>[];
    final maxNodes = math.min(geometry.drawnCount, 60);
    final bandHeight = maxNodes <= 1
        ? 24.0
        : math.max(8.0, geometry.trackHeight / maxNodes);
    for (var i = 0; i < maxNodes; i++) {
      final entryIndex = maxNodes == entries.length
          ? i
          : ((i / math.max(1, maxNodes - 1)) * (entries.length - 1))
                .round()
                .clamp(0, entries.length - 1);
      final entry = entries[entryIndex];
      final y = geometry.centerYForEntry(entryIndex);
      final top = (y - bandHeight / 2).clamp(0.0, size.height);
      final bottom = (y + bandHeight / 2).clamp(top + 1, size.height);
      nodes.add(
        CustomPainterSemantics(
          rect: Rect.fromLTRB(0, top, size.width, bottom),
          properties: SemanticsProperties(
            button: true,
            selected: entryIndex == activeIndex,
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            label: markerLabel(entryIndex + 1, entries.length, entry.preview),
            onTap: () => onJump(entry),
          ),
        ),
      );
    }
    return nodes;
  };

  @override
  bool shouldRepaint(covariant _TimelineScrubberPainter oldDelegate) =>
      oldDelegate.entries.length != entries.length ||
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.focusFloat != focusFloat ||
      oldDelegate.loadingRowId != loadingRowId ||
      oldDelegate.geometry.trackHeight != geometry.trackHeight ||
      oldDelegate.geometry.trackTop != geometry.trackTop ||
      oldDelegate.rtl != rtl ||
      oldDelegate.restingColor != restingColor ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.focusColor != focusColor;
}
