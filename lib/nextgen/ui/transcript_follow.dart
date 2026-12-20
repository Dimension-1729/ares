// Scroll anchoring for the reversed NextGen transcript.
//
// The transcript is a `ListView(reverse: true)`: offset 0 is the bottom of the
// chat and rows are laid out upwards from it. When a row near the bottom
// grows (a streamed reply) or a row is inserted below the reader, every row
// above it moves on screen. Correcting that after the frame (a post-frame
// `jumpTo`) paints the moved frame first and the corrected one next, which
// shows as a one-line oscillation while a reply streams.
//
// [NgTranscriptListView] lays its rows out with [_RenderAnchoredSliverList],
// which corrects the scroll offset during layout through
// `SliverGeometry.scrollOffsetCorrection`, so the viewport lays out again
// before anything is painted. It applies three rules:
//
//  * Following at the bottom: no correction. Growth stays pinned to the end
//    (the usual reversed-list behaviour).
//  * Following a reply with "keep the start of new replies in view" on: once
//    the reply's first line reaches the top of the viewport, the view holds
//    it there while the rest streams in below.
//  * Reading (the person scrolled or navigated away from the bottom): what is
//    on screen keeps its place when rows below it grow or new rows arrive.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Space kept between the top of the viewport and a held reply's first line.
const ngTranscriptReplyStartMargin = 12.0;

/// Distance from the end, in logical pixels, after which the view counts as
/// scrolled away from the latest message.
const ngTranscriptAwayFromLatest = 24.0;

/// Mutable follow state shared by the chat view and the transcript's render
/// object. Mode changes never move the view by themselves; the next layout
/// reads the current values.
class NgTranscriptFollow {
  /// Whether the view follows the newest message (true) or keeps the reader's
  /// place (false).
  bool following = true;

  /// A reply that first appears after [startReply] is held at its first line
  /// even if it arrives in one large chunk.
  bool _armed = false;

  /// The next layout re-decides whether the current reply is held, from where
  /// the view now is (set when the person returns to the newest message).
  bool _recheck = false;

  /// The next layout follows the newest reply to its end instead of holding
  /// its first line (Jump to latest; issues #562, #563).
  bool _pinEnd = false;

  /// True while the view is scrolled away from the latest message. Updated
  /// after layout, so listeners never rebuild the transcript mid-frame.
  final ValueNotifier<bool> awayFromLatest = ValueNotifier(false);

  /// A send (or retry) starts a new turn: follow it from the bottom.
  void startReply(ScrollController scroll) {
    following = true;
    _armed = true;
    _recheck = false;
    if (scroll.hasClients) {
      final position = scroll.position;
      if (position.pixels != position.minScrollExtent) {
        scroll.jumpTo(position.minScrollExtent);
      }
    }
  }

  /// The person scrolled or navigated: keep what they are reading in place.
  void read() => following = false;

  /// Back at the newest message (scrolled there): follow it to the end. A reply
  /// whose start is still on screen is held again once its start reaches the
  /// top.
  void resume() {
    following = true;
    _recheck = true;
  }

  /// Jump-to-latest landing: follow the newest reply to its end rather than
  /// holding its first line at the top, so the viewport pins to the true
  /// bottom last row (issues #562, #563).
  void resumeLatest() {
    following = true;
    _recheck = false;
    _armed = false;
    _pinEnd = true;
  }

  /// Re-arm [resumeLatest] on the layout after a reload, without holding the
  /// reply start.
  void pinEnd() {
    following = true;
    _recheck = false;
    _pinEnd = true;
  }

  /// A different chat is shown.
  void reset() {
    following = true;
    _armed = false;
    _recheck = false;
    _pinEnd = false;
  }

  /// Tracks user scrolling: a drag or fling reads; coming to rest at the
  /// bottom follows again. Returns false so the notification keeps bubbling.
  bool handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
            notification.dragDetails != null ||
        notification is ScrollUpdateNotification &&
            notification.dragDetails != null ||
        notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle) {
      read();
    } else if (notification is ScrollEndNotification && !following) {
      final metrics = notification.metrics;
      if (metrics.pixels <= metrics.minScrollExtent + 0.5) resume();
    }
    return false;
  }

  void dispose() => awayFromLatest.dispose();
}

/// A reversed transcript [ListView] that keeps the reader's place and
/// (optionally) a new reply's first line during layout. See the file comment.
class NgTranscriptListView extends ListView {
  NgTranscriptListView({
    super.key,
    super.controller,
    super.padding,
    required super.itemBuilder,
    super.findChildIndexCallback,
    super.itemCount,
    required this.follow,
    required this.holdReplyStart,
    required this.replyIndex,
    required this.keyAt,
    required this.indexOfKey,
  }) : super.builder(reverse: true);

  /// Shared follow state.
  final NgTranscriptFollow follow;

  /// The "keep the start of new replies in view" setting.
  final bool holdReplyStart;

  /// Builder index of the first row of the newest reply, if any.
  final int? replyIndex;

  /// Stable identity of the row at a builder index (null for status rows).
  final Object? Function(int index) keyAt;

  /// Current builder index of a row identity, if it is still in the list.
  final int? Function(Object key) indexOfKey;

  @override
  Widget buildChildLayout(BuildContext context) => _AnchoredSliverList(
    delegate: childrenDelegate,
    follow: follow,
    holdReplyStart: holdReplyStart,
    replyIndex: replyIndex,
    keyAt: keyAt,
    indexOfKey: indexOfKey,
  );
}

class _AnchoredSliverList extends SliverList {
  const _AnchoredSliverList({
    required super.delegate,
    required this.follow,
    required this.holdReplyStart,
    required this.replyIndex,
    required this.keyAt,
    required this.indexOfKey,
  });

  final NgTranscriptFollow follow;
  final bool holdReplyStart;
  final int? replyIndex;
  final Object? Function(int index) keyAt;
  final int? Function(Object key) indexOfKey;

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderAnchoredSliverList(
          childManager: context as SliverMultiBoxAdaptorElement,
        )
        ..follow = follow
        ..holdReplyStart = holdReplyStart
        ..replyIndex = replyIndex
        ..keyAt = keyAt
        ..indexOfKey = indexOfKey;

  @override
  void updateRenderObject(BuildContext context, RenderSliverList renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderAnchoredSliverList)
      ..follow = follow
      ..holdReplyStart = holdReplyStart
      ..replyIndex = replyIndex
      ..keyAt = keyAt
      ..indexOfKey = indexOfKey;
  }
}

class _RenderAnchoredSliverList extends RenderSliverList {
  _RenderAnchoredSliverList({required super.childManager});

  late NgTranscriptFollow follow;
  bool holdReplyStart = true;
  int? replyIndex;
  Object? Function(int index) keyAt = _noKey;
  int? Function(Object key) indexOfKey = _noIndex;

  static Object? _noKey(int _) => null;
  static int? _noIndex(Object _) => null;

  /// The reader's anchor row after the last settled layout: which edge of it
  /// is held, that edge's position, and its lower edge, in this sliver's
  /// scroll coordinates.
  Object? _anchorKey;
  bool _anchorByTop = false;
  double _anchorAt = 0;
  double _anchorLead = 0;

  /// Newest reply seen, and whether it may be held at its first line. A reply
  /// whose start was already above the top when it was first seen (the chat
  /// was opened at its end) or when the person returned to the end is
  /// followed to the end instead.
  Object? _replyKey;
  bool _holdReply = true;

  /// The held reply's first line has been pinned at the top of the viewport.
  /// While pinned, a viewport that grows (the keyboard closing after a send)
  /// must not drop the line below the pin until the next text growth pulls
  /// it back — that alternation is the #577 jitter.
  bool _holdPinned = false;

  bool _awayScheduled = false;
  bool _away = false;

  RenderBox? _childAt(int index) {
    for (var box = firstChild; box != null; box = childAfter(box)) {
      final at = indexOf(box);
      if (at == index) return box;
      if (at > index) return null;
    }
    return null;
  }

  /// Visual top edge of a row (the far edge in a reversed list).
  double _top(RenderBox box) => childScrollOffset(box)! + paintExtentOf(box);

  @override
  void performLayout() {
    super.performLayout();
    final laid = geometry!;
    if (laid.scrollOffsetCorrection case final shift?) {
      // The list re-based its own coordinates together with the offset.
      _anchorAt += shift;
      _anchorLead += shift;
      return;
    }
    if (firstChild == null) return;
    final c = constraints;
    final viewTop = c.scrollOffset + c.remainingPaintExtent;
    final pixels =
        c.precedingScrollExtent +
        c.scrollOffset -
        (c.viewportMainAxisExtent - c.remainingPaintExtent);
    final atBottom = pixels <= 0.5;

    final replyAt = replyIndex;
    final replyKey = replyAt == null ? null : keyAt(replyAt);
    final replyBox = replyAt == null ? null : _childAt(replyAt);
    final replyOver = replyBox == null
        ? null
        : _top(replyBox) + ngTranscriptReplyStartMargin - viewTop;
    final startInView = replyOver == null || replyOver <= 0.5;
    if (replyKey != _replyKey) {
      _replyKey = replyKey;
      _holdReply = follow._armed || startInView;
      _holdPinned = false;
      if (replyKey != null) follow._armed = false;
    }
    if (follow._recheck) {
      follow._recheck = false;
      _holdReply = startInView;
      _holdPinned = false;
    }
    if (follow._pinEnd) {
      follow._pinEnd = false;
      _holdReply = false;
      _holdPinned = false;
      _anchorKey = null;
    }

    var correction = 0.0;
    if (follow.following &&
        holdReplyStart &&
        _holdReply &&
        replyOver != null &&
        (replyOver > 0.5 || (_holdPinned && replyOver < -0.5))) {
      correction = replyOver;
      // A negative correction may never drag the end of the content past
      // the viewport: once the whole reply fits, the bottom pin takes over.
      // Only clamp negative corrections; the positive hold correction stays
      // unchanged even during a negative-pixels bouncing overscroll.
      if (correction < 0) {
        final floor = pixels > 0 ? -pixels : 0.0;
        if (correction < floor) correction = floor;
      }
      _holdPinned = true;
      // Re-measured on the next pass, at the corrected offset.
      _anchorKey = null;
    } else if (!(follow.following && atBottom)) {
      correction = _readingCorrection();
      // What is already compensated; the next pass corrects only the rest.
      _anchorAt += correction;
      _anchorLead += correction;
    }
    if (correction.abs() > 0.5) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }

    _recordAnchor();
    _publishAway(pixels > ngTranscriptAwayFromLatest);
  }

  /// How far the reader's row moved since the last settled layout.
  double _readingCorrection() {
    final key = _anchorKey;
    if (key == null) return 0;
    final index = indexOfKey(key);
    if (index == null) return 0;
    final box = _childAt(index);
    if (box != null) {
      return (_anchorByTop ? _top(box) : childScrollOffset(box)!) - _anchorAt;
    }
    // New rows below pushed the reader's row past the built range: move at
    // least that far; the next pass measures the rest.
    final last = lastChild!;
    if (indexOf(last) >= index) return 0;
    final end = childScrollOffset(last)! + paintExtentOf(last);
    return end > _anchorLead ? end - _anchorLead : 0;
  }

  /// Remembers the lowest keyed row on screen (the one crossing the bottom
  /// edge, or the first above it): rows below it are what grow or arrive
  /// while someone reads. A row of the newest reply is held by its top, so a
  /// partly read reply keeps its passage still as text streams in; any other
  /// row is held by its lower edge, so a row expanded on screen grows upwards
  /// as it always has in this reversed list.
  void _recordAnchor() {
    final viewBottom = constraints.scrollOffset;
    final reply = replyIndex;
    for (var box = firstChild; box != null; box = childAfter(box)) {
      final index = indexOf(box);
      final key = keyAt(index);
      if (key == null || _top(box) <= viewBottom) continue;
      _anchorKey = key;
      _anchorByTop = reply != null && index <= reply;
      _anchorLead = childScrollOffset(box)!;
      _anchorAt = _anchorByTop ? _top(box) : _anchorLead;
      return;
    }
    _anchorKey = null;
  }

  /// Listeners rebuild after this frame, never during layout.
  void _publishAway(bool away) {
    _away = away;
    if (follow.awayFromLatest.value == away || _awayScheduled) return;
    _awayScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _awayScheduled = false;
      if (attached) follow.awayFromLatest.value = _away;
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }
}

/// Small "Jump to latest" button shown over the transcript while the view is
/// away from the newest message.
class NgJumpToLatestButton extends StatelessWidget {
  const NgJumpToLatestButton({
    super.key,
    required this.away,
    required this.label,
    required this.onPressed,
  });

  final ValueListenable<bool> away;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: away,
    builder: (context, show, _) => show
        ? IconButton.filledTonal(
            key: const ValueKey('ng-jump-to-latest'),
            tooltip: label,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onPressed,
            icon: const Icon(Icons.arrow_downward),
          )
        : const SizedBox.shrink(),
  );
}
