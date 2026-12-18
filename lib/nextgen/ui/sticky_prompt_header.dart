// Sticky prompt header for NextGen chat transcripts.
//
// While scrolling through a long agent turn, keeps the human prompt that
// started that turn pinned as a compact, single-line ellipsised bar at the top
// of the transcript viewport (mirroring Desktop's `StickyHumanMessageContainer`
// in `apps/desktop/src/components/assistant-ui/thread/user-message.tsx`).
//
// Listens to the transcript's [ScrollController] and updates a local
// [ValueNotifier] only when the pinned prompt changes, so the transcript list
// never rebuilds on scroll frames.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/l10n/l10n.dart';
import '../data/chat_controller.dart';
import '../theme/nextgen_theme.dart';

/// Immutable snapshot of the human prompt currently pinned at the top of the
/// transcript viewport.
@immutable
class NgStickyPrompt {
  const NgStickyPrompt({required this.itemKey, required this.text, this.rowId});

  final String itemKey;
  final String text;
  final int? rowId;

  @override
  bool operator ==(Object other) =>
      other is NgStickyPrompt &&
      other.itemKey == itemKey &&
      other.text == text &&
      other.rowId == rowId;

  @override
  int get hashCode => Object.hash(itemKey, text, rowId);
}

/// Snapshot derived from inspecting the currently laid-out transcript sliver.
@immutable
class NgTranscriptViewportState {
  const NgTranscriptViewportState({
    this.stickyPrompt,
    this.activePromptKey,
    this.activePromptRowId,
    this.scrolledAway = false,
  });

  /// Non-null when the prompt owning the topmost visible turn has scrolled
  /// above the top of the viewport.
  final NgStickyPrompt? stickyPrompt;

  /// Key of the loaded [NgUserItem] owning the turn currently at the top of
  /// the viewport (whether or not its own bubble has scrolled out of view).
  final String? activePromptKey;

  /// Durable row id of the active prompt when known.
  final int? activePromptRowId;

  /// True when the transcript is scrolled meaningfully away from the newest
  /// content at the bottom of the viewport.
  final bool scrolledAway;

  @override
  bool operator ==(Object other) =>
      other is NgTranscriptViewportState &&
      other.stickyPrompt == stickyPrompt &&
      other.activePromptKey == activePromptKey &&
      other.activePromptRowId == activePromptRowId &&
      other.scrolledAway == scrolledAway;

  @override
  int get hashCode => Object.hash(
    stickyPrompt,
    activePromptKey,
    activePromptRowId,
    scrolledAway,
  );
}

String _singleLinePrompt(NgUserItem item) {
  final raw = item.text.trim().isNotEmpty ? item.text : item.files.join(', ');
  return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
}

RenderSliverMultiBoxAdaptor? _findTranscriptSliver(RenderObject? root) {
  RenderSliverMultiBoxAdaptor? result;
  void visit(RenderObject node) {
    if (result != null) return;
    if (node is RenderSliverMultiBoxAdaptor) {
      result = node;
    } else {
      node.visitChildren(visit);
    }
  }

  if (root != null) visit(root);
  return result;
}

/// Computes which human prompt owns the top of a `reverse: true` NextGen
/// transcript and whether that prompt bubble has scrolled off the top edge.
NgTranscriptViewportState inspectNextGenTranscriptViewport({
  required RenderObject? viewportRoot,
  required List<NgItem> items,
  required bool running,
  bool scrolledAway = false,
}) {
  if (viewportRoot is! RenderBox || !viewportRoot.hasSize || items.isEmpty) {
    return NgTranscriptViewportState(scrolledAway: scrolledAway);
  }
  final sliver = _findTranscriptSliver(viewportRoot);
  if (sliver == null || sliver.firstChild == null) {
    return NgTranscriptViewportState(scrolledAway: scrolledAway);
  }

  final lead = running ? 1 : 0;
  // In the reversed ListView: builderIndex = items.length - 1 - chronoIndex + lead.
  int? topVisibleChronoIndex;
  int? lastRenderedBuilderIndex;
  final renderedBoxes = <int, RenderBox>{};

  for (var box = sliver.firstChild; box != null; box = sliver.childAfter(box)) {
    final builderIndex = sliver.indexOf(box);
    if (lastRenderedBuilderIndex == null ||
        builderIndex > lastRenderedBuilderIndex) {
      lastRenderedBuilderIndex = builderIndex;
    }
    final chronoIndex = items.length - 1 - (builderIndex - lead);
    if (chronoIndex < 0 || chronoIndex >= items.length) continue;
    renderedBoxes[builderIndex] = box;
    if (!box.hasSize) continue;
    final top = box.localToGlobal(Offset.zero, ancestor: viewportRoot).dy;
    final bottom = top + box.size.height;
    // Visually topmost item intersecting or below the top edge of the viewport.
    if (bottom > 4) {
      if (topVisibleChronoIndex == null ||
          chronoIndex < topVisibleChronoIndex) {
        topVisibleChronoIndex = chronoIndex;
      }
    }
  }

  if (topVisibleChronoIndex == null) {
    return NgTranscriptViewportState(scrolledAway: scrolledAway);
  }

  // Walk back to the human prompt that started the visible turn.
  var promptIndex = -1;
  for (var i = topVisibleChronoIndex; i >= 0; i--) {
    if (items[i] is NgUserItem) {
      promptIndex = i;
      break;
    }
  }
  if (promptIndex < 0) {
    return NgTranscriptViewportState(scrolledAway: scrolledAway);
  }

  final prompt = items[promptIndex] as NgUserItem;
  final preview = _singleLinePrompt(prompt);
  if (preview.isEmpty) {
    return NgTranscriptViewportState(
      activePromptKey: prompt.key,
      activePromptRowId: prompt.rowId,
      scrolledAway: scrolledAway,
    );
  }

  // Only pin while scrolling through agent work belonging to this prompt.
  final hasTurnWork =
      (promptIndex + 1 < items.length &&
          items[promptIndex + 1] is! NgUserItem) ||
      (promptIndex == items.length - 1 && running);

  NgStickyPrompt? sticky;
  if (hasTurnWork) {
    final promptBuilderIndex = items.length - 1 - promptIndex + lead;
    final promptBox = renderedBoxes[promptBuilderIndex];
    if (promptBox == null) {
      // Prompt bubble was culled above the viewport top.
      if (lastRenderedBuilderIndex != null &&
          promptBuilderIndex > lastRenderedBuilderIndex) {
        sticky = NgStickyPrompt(
          itemKey: prompt.key,
          text: preview,
          rowId: prompt.rowId,
        );
      }
    } else if (promptBox.hasSize) {
      final top = promptBox
          .localToGlobal(Offset.zero, ancestor: viewportRoot)
          .dy;
      final bottom = top + promptBox.size.height;
      // Pin once the prompt bubble has scrolled above the top edge so we never
      // cover a visible prompt bubble with a duplicate header.
      if (bottom <= 12) {
        sticky = NgStickyPrompt(
          itemKey: prompt.key,
          text: preview,
          rowId: prompt.rowId,
        );
      }
    }
  }

  return NgTranscriptViewportState(
    stickyPrompt: sticky,
    activePromptKey: prompt.key,
    activePromptRowId: prompt.rowId,
    scrolledAway: scrolledAway,
  );
}

/// Wraps the transcript list in a [Stack] and pins the active turn's human
/// prompt at the top while scrolled down into the agent's reply.
///
/// Only the compact header rebuilds when the pinned prompt changes; [child] is
/// never rebuilt on scroll frames.
class NgStickyPromptOverlay extends StatefulWidget {
  const NgStickyPromptOverlay({
    super.key,
    required this.scroll,
    required this.items,
    required this.running,
    required this.onJumpToPrompt,
    required this.child,
    this.viewportStateNotifier,
    this.trailingOverlay,
  });

  final ScrollController scroll;
  final List<NgItem> items;
  final bool running;
  final void Function(String itemKey) onJumpToPrompt;
  final Widget child;

  /// Optional external notifier updated alongside the internal sticky state so
  /// sibling widgets (such as the edge timeline scrubber) can track the active
  /// prompt without registering a second sliver walk.
  final ValueNotifier<NgTranscriptViewportState>? viewportStateNotifier;

  /// Optional overlay sibling placed inside the transcript [Stack] (such as
  /// the edge timeline scrubber) receiving this overlay's viewport state.
  final Widget Function(
    BuildContext context,
    ValueListenable<NgTranscriptViewportState> viewportState,
  )?
  trailingOverlay;

  @override
  State<NgStickyPromptOverlay> createState() => _NgStickyPromptOverlayState();
}

class _NgStickyPromptOverlayState extends State<NgStickyPromptOverlay> {
  final _viewportKey = GlobalKey();
  final _pinned = ValueNotifier<NgStickyPrompt?>(null);
  final _viewportState = ValueNotifier<NgTranscriptViewportState>(
    const NgTranscriptViewportState(),
  );
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_onScroll);
    _scheduleSample();
  }

  @override
  void didUpdateWidget(covariant NgStickyPromptOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_onScroll);
      widget.scroll.addListener(_onScroll);
    }
    _scheduleSample();
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    _pinned.dispose();
    _viewportState.dispose();
    super.dispose();
  }

  void _onScroll() {
    _scheduleSample();
  }

  void _scheduleSample() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _sampleNow();
    });
  }

  void _sampleNow() {
    final scrolledAway =
        widget.scroll.hasClients &&
        widget.scroll.position.pixels >
            widget.scroll.position.minScrollExtent + 24.0;
    final next = inspectNextGenTranscriptViewport(
      viewportRoot: _viewportKey.currentContext?.findRenderObject(),
      items: widget.items,
      running: widget.running,
      scrolledAway: scrolledAway,
    );
    if (_pinned.value != next.stickyPrompt) {
      _pinned.value = next.stickyPrompt;
    }
    if (_viewportState.value != next) {
      _viewportState.value = next;
    }
    final external = widget.viewportStateNotifier;
    if (external != null && external.value != next) {
      external.value = next;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        KeyedSubtree(key: _viewportKey, child: widget.child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<NgStickyPrompt?>(
            valueListenable: _pinned,
            builder: (context, prompt, _) {
              if (prompt == null) return const SizedBox.shrink();
              return NgStickyPromptBar(
                prompt: prompt,
                onTap: () => widget.onJumpToPrompt(prompt.itemKey),
              );
            },
          ),
        ),
        if (widget.trailingOverlay != null)
          Positioned.fill(
            child: widget.trailingOverlay!(context, _viewportState),
          ),
      ],
    );
  }
}

/// Single-line pinned prompt bar shown at the top of the transcript.
class NgStickyPromptBar extends StatelessWidget {
  const NgStickyPromptBar({
    super.key,
    required this.prompt,
    required this.onTap,
  });

  final NgStickyPrompt prompt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: l10n.ng_h1tt_sticky_prompt_label(prompt.text),
      child: Material(
        key: const ValueKey('ng-sticky-prompt-header'),
        color: c.surface2,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 14, 7),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.stroke)),
            ),
            child: Row(
              children: [
                Icon(Icons.north_rounded, size: 14, color: c.text3),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    prompt.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
