import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../presentation/space_fill.dart';
import '../theme/hermes_theme.dart';
import '../composer/context_status.dart';
import 'generation_speed.dart';
import 'prompt_cache_status.dart';

/// The context gauge: a pill-shaped track the height of the thinking-effort
/// slider, filled to [value] with the same drifting starfield, in the
/// meter's own colour. [label] sits inside it at the start and [percent] at
/// the end.
///
/// The starfield moves only while usage is known and animations are allowed:
/// an unknown reading is a still, empty track with no ticker running.
class ContextUsageBar extends StatefulWidget {
  const ContextUsageBar({
    super.key,
    required this.value,
    required this.color,
    required this.backgroundColor,
    required this.label,
    required this.percent,
    this.animate = true,
  });

  /// Twice the old 5 px line and the same as the thinking-effort slider.
  static const double trackHeight = 24;

  final double value;
  final Color color;
  final Color backgroundColor;
  final String label;
  final String percent;

  /// False for an unknown reading.
  final bool animate;

  /// Space between the track's ends and its words.
  static const double _inset = 10;

  static TextStyle _style(BuildContext context) => DefaultTextStyle.of(
    context,
  ).style.copyWith(fontSize: 12, height: 1.2, fontWeight: FontWeight.w600);

  /// The narrowest track that still shows [percent] whole: the label gives
  /// way first, never the number.
  static double minWidthFor(BuildContext context, String percent) {
    final painter = TextPainter(
      text: TextSpan(text: percent, style: _style(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble() + _inset * 2 + 8;
    painter.dispose();
    return width;
  }

  @override
  State<ContextUsageBar> createState() => _ContextUsageBarState();
}

class _ContextUsageBarState extends State<ContextUsageBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _space = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );

  void _sync() {
    final run = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (run && !_space.isAnimating) {
      _space.repeat();
    } else if (!run && _space.isAnimating) {
      _space.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant ContextUsageBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _space.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = widget.value.clamp(0.0, 1.0);
    // Ink that reads on the fill: whichever of the theme's surface pair is
    // on the far side of the fill colour.
    final fillIsDark =
        ThemeData.estimateBrightnessForColor(widget.color) == Brightness.dark;
    final themeIsDark = scheme.brightness == Brightness.dark;
    final onFill = fillIsDark == themeIsDark
        ? scheme.onSurface
        : scheme.surface;
    // Stars are light on every fill, whatever ink the words need.
    final light = themeIsDark ? scheme.onSurface : scheme.surface;
    final style = ContextUsageBar._style(context);

    return RepaintBoundary(
      child: ConstrainedBox(
        // Large text makes the pill taller; it never clips its words.
        constraints: const BoxConstraints(
          minHeight: ContextUsageBar.trackHeight,
        ),
        child: CustomPaint(
          painter: _ContextBarPainter(
            ratio: value,
            phase: _space,
            colors: SpaceFillColors(
              track: widget.backgroundColor,
              from: Color.lerp(widget.backgroundColor, widget.color, 0.55)!,
              mid: widget.color,
              to: Color.lerp(widget.color, light, 0.22)!,
              star: light,
              glow: Color.lerp(widget.color, light, 0.5)!,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ContextUsageBar._inset,
              vertical: 4,
            ),
            // One line of words in two inks: the fill's ink over the filled
            // width, the surface's ink over the rest of the track.
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) {
                // The words are inset from the track, so place the split
                // where the fill ends on the track, not on the words.
                const inset = ContextUsageBar._inset;
                final track = bounds.width + inset * 2;
                final split = ((track * value - inset) / bounds.width).clamp(
                  0.0,
                  1.0,
                );
                return LinearGradient(
                  colors: [onFill, onFill, scheme.onSurface, scheme.onSurface],
                  stops: [0, split, split, 1],
                ).createShader(bounds);
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.percent,
                    maxLines: 1,
                    softWrap: false,
                    style: style,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContextBarPainter extends CustomPainter {
  _ContextBarPainter({
    required this.ratio,
    required this.phase,
    required this.colors,
  }) : super(repaint: phase);

  final double ratio;
  final Animation<double> phase;
  final SpaceFillColors colors;

  @override
  void paint(Canvas canvas, Size size) => paintSpaceFill(
    canvas,
    size,
    top: 0,
    height: size.height,
    ratio: ratio,
    t: phase.value,
    colors: colors,
  );

  @override
  bool shouldRepaint(_ContextBarPainter old) =>
      old.ratio != ratio || old.colors != colors;
}

/// Customisable composer status bar with an optional live context meter and
/// diagnostic chips. Every status item honours [StatusBarLayout.visible] (the
/// meter is shown by default, the diagnostics stay hidden until chosen);
/// hiding `context-usage` hides both the
/// meter and its breakdown, and when the meter, chips and [showMenu] are all
/// off, the status bar collapses to zero height (an independent [cacheStatus]
/// or [promptCacheWarmUntil] row remains governed by its own preference).
///
/// It sits above the composer, so its height is bounded by [maxHeight]
/// (the caller passes its keyboard-aware share) and it scrolls inside. With
/// [showMenu] false the Status control lives in the composer's own menu
/// ([showComposerStatusSheet]). The context breakdown starts folded; turning
/// `context-usage` on from Status opens it on a wide (not [compact]) pane.
class ComposerContextStatus extends StatefulWidget {
  const ComposerContextStatus({
    super.key,
    required this.layout,
    required this.usage,
    required this.onLayout,
    this.breakdown,
    this.breakdownLoading = false,
    this.preferUsageContext = false,
    this.runningSinceMs,
    this.sessionSinceMs,
    this.nowMs,
    this.compact = false,
    this.cacheStatus,
    this.promptCacheWarmUntil,
    this.cacheNow = DateTime.now,
    this.meterDetail,
    this.showMenu = true,
    this.maxHeight = double.infinity,
    this.initiallyExpanded = false,
  });

  final StatusBarLayout layout;
  final UsageReading usage;
  final ContextReading? breakdown;
  final bool breakdownLoading;
  final bool preferUsageContext;
  final int? runningSinceMs;
  final int? sessionSinceMs;
  final int? nowMs;
  final ValueChanged<StatusBarLayout> onLayout;
  final bool compact;
  final Widget? cacheStatus;
  final DateTime? promptCacheWarmUntil;
  final DateTime Function() cacheNow;
  final Widget? meterDetail;
  final bool showMenu;
  final double maxHeight;

  /// Whether the context breakdown starts open when the meter is shown.
  /// The composer leaves it folded until the person opens it.
  final bool initiallyExpanded;

  @override
  State<ComposerContextStatus> createState() => _ComposerContextStatusState();
}

/// The Status choices as a sheet: the composer menu's entry on a compact
/// pane, where an always-visible Status control would crowd the editor.
Future<void> showComposerStatusSheet({
  required BuildContext context,
  required StatusBarLayout layout,
  required UsageReading usage,
  required ContextReading? breakdown,
  required int? runningSinceMs,
  required int? sessionSinceMs,
  required ValueChanged<StatusBarLayout> onLayout,
}) async {
  final l10n = context.sharedL10n;
  var current = layout;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        void toggle(String id) {
          current = current.setVisible(id, !current.visible(id));
          setSheet(() {});
          onLayout(current);
        }

        final items = _statusItems(
          l10n,
          usage: usage,
          breakdown: breakdown,
          runningSinceMs: runningSinceMs,
          sessionSinceMs: sessionSinceMs,
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(title: Text(l10n.composer_status)),
                for (final item in items)
                  CheckboxListTile(
                    key: ValueKey('composer-status-${item.id}'),
                    value: current.visible(item.id),
                    title: Text(item.label),
                    subtitle: item.reported
                        ? null
                        : Text(l10n.composer_status_not_reported),
                    onChanged: (_) => toggle(item.id),
                  ),
                ListTile(
                  title: Text(l10n.composer_status_reset),
                  onTap: () {
                    current = current.reset();
                    setSheet(() {});
                    onLayout(current);
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// The Status control on its own, for a row the composer already has (the
/// Classic model row), so it adds no height.
class ComposerStatusMenu extends StatelessWidget {
  const ComposerStatusMenu({
    super.key,
    required this.layout,
    required this.usage,
    required this.onLayout,
    this.breakdown,
    this.runningSinceMs,
    this.sessionSinceMs,
  });

  final StatusBarLayout layout;
  final UsageReading usage;
  final ContextReading? breakdown;
  final int? runningSinceMs;
  final int? sessionSinceMs;
  final ValueChanged<StatusBarLayout> onLayout;

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    return PopupMenuButton<String>(
      key: const ValueKey('composer-status-menu'),
      tooltip: l10n.composer_status,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Align(
            widthFactor: 1,
            child: Text(l10n.composer_status, overflow: TextOverflow.fade),
          ),
        ),
      ),
      itemBuilder: (context) => [
        for (final item in _statusItems(
          l10n,
          usage: usage,
          breakdown: breakdown,
          runningSinceMs: runningSinceMs,
          sessionSinceMs: sessionSinceMs,
        ))
          PopupMenuItem(
            value: item.id,
            child: Text(
              '${item.label} ${layout.visible(item.id) ? '\u2713' : ''}'
              '${item.reported ? '' : ' \u00b7 ${l10n.composer_status_not_reported}'}',
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'reset', child: Text(l10n.composer_status_reset)),
      ],
      onSelected: (id) {
        if (id == 'reset') {
          onLayout(layout.reset());
          return;
        }
        onLayout(layout.setVisible(id, !layout.visible(id)));
      },
    );
  }
}

typedef _StatusItem = ({String id, String label, bool reported});

/// The Status choices. The session timer is offered only when the gateway
/// reports when the session started.
List<_StatusItem> _statusItems(
  AppLocalizations l10n, {
  required UsageReading usage,
  required ContextReading? breakdown,
  required int? runningSinceMs,
  required int? sessionSinceMs,
}) => [
  (
    id: 'context-usage',
    label: l10n.composer_status_context,
    reported:
        (breakdown != null && breakdown.usable) ||
        contextSummary(usage).isNotEmpty ||
        contextUsagePercent(usage) != null,
  ),
  (
    id: 'cache-hit-rate',
    label: l10n.composer_status_cache,
    reported: cacheHitLabel(usage.cacheHitPct).isNotEmpty,
  ),
  (
    id: 'tokens-per-second',
    label: l10n.composer_status_throughput,
    reported: tokensPerSecondLabel(usage.avgTps).isNotEmpty,
  ),
  (
    id: 'running-timer',
    label: l10n.composer_status_running,
    reported: runningSinceMs != null,
  ),
  if (sessionSinceMs != null)
    (id: 'session-timer', label: l10n.composer_status_session, reported: true),
];

class _ComposerContextStatusState extends State<ComposerContextStatus> {
  Timer? _tick;
  int _now = 0;
  bool? _expanded;

  @override
  void initState() {
    super.initState();
    _now = widget.nowMs ?? DateTime.now().millisecondsSinceEpoch;
    _arm();
  }

  @override
  void didUpdateWidget(covariant ComposerContextStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nowMs != null) _now = widget.nowMs!;
    final shown = widget.layout.visible('context-usage');
    if (!shown) {
      _expanded = null;
    } else if (!oldWidget.layout.visible('context-usage')) {
      // Turning the meter on from Status opens its breakdown on a wide pane;
      // a narrow pane keeps it folded.
      _expanded = widget.compact ? null : true;
    }
    _arm();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _arm() {
    final live =
        widget.nowMs == null &&
        ((widget.layout.visible('running-timer') &&
                widget.runningSinceMs != null) ||
            (widget.layout.visible('session-timer') &&
                widget.sessionSinceMs != null));
    if (!live) {
      _tick?.cancel();
      _tick = null;
      return;
    }
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now().millisecondsSinceEpoch);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.sharedL10n;
    final showMeter = widget.layout.visible('context-usage');
    final speed = showMeter ? GenerationSpeedScope.of(context) : null;
    final reading = resolveContextUsageReading(
      usage: widget.usage,
      breakdown: widget.breakdown,
      preferUsageContext: widget.preferUsageContext,
    );
    final percent = contextUsagePercent(reading);
    final warning = percent != null && percent >= 65;
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = HermesTokens.of(context);
    // Quiet green below compression's 65% warning, amber at the threshold,
    // and red near exhaustion. Unknown usage is deliberately neutral.
    final meterColor = percent == null
        ? colorScheme.onSurfaceVariant
        : percent >= 90
        ? tokens.danger
        : warning
        ? tokens.warning
        : tokens.success;
    final percentText = percent == null
        ? '—'
        : '${reading.estimated ? '~' : ''}$percent%';
    final meterTooltip = '${l10n.composer_status_context} $percentText';
    final chips = <Widget>[
      if (widget.layout.visible('cache-hit-rate') &&
          cacheHitLabel(reading.cacheHitPct).isNotEmpty)
        _chip(l10n.composer_status_cache, cacheHitLabel(reading.cacheHitPct)),
      if (widget.layout.visible('tokens-per-second') &&
          tokensPerSecondLabel(reading.avgTps).isNotEmpty)
        _chip(
          l10n.composer_status_throughput,
          tokensPerSecondLabel(reading.avgTps),
        ),
      if (widget.layout.visible('running-timer') &&
          widget.runningSinceMs != null)
        _chip(
          l10n.composer_status_running,
          formatDuration(_now - widget.runningSinceMs!),
        ),
      if (widget.layout.visible('session-timer') &&
          widget.sessionSinceMs != null)
        _chip(
          l10n.composer_status_session,
          formatDuration(_now - widget.sessionSinceMs!),
        ),
    ];
    final above =
        widget.cacheStatus ??
        (widget.promptCacheWarmUntil != null
            ? PromptCacheStatus(
                until: widget.promptCacheWarmUntil,
                now: widget.cacheNow,
              )
            : null);
    final hasStatusBar = showMeter || chips.isNotEmpty || widget.showMenu;
    if (!hasStatusBar) {
      if (above == null) {
        // Nothing in the bar is wanted. The Status sheet stays reachable from
        // the + menu, which lives outside this widget, so hiding everything
        // is never a dead end.
        return const SizedBox.shrink();
      }
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: SingleChildScrollView(child: above),
      );
    }
    // The meter is on by default with its breakdown folded (as in 5.3.4), so
    // it never takes the transcript's room until asked for.
    final expanded = showMeter && (_expanded ?? widget.initiallyExpanded);
    final rows = <Widget>[
      ?above,
      if (showMeter) ...[
        MergeSemantics(
          child: Semantics(
            button: true,
            expanded: expanded,
            child: Tooltip(
              message: meterTooltip,
              excludeFromSemantics: true,
              child: InkWell(
                key: const ValueKey('composer-context-breakdown-toggle'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _expanded = !expanded),
                child: Container(
                  key: const ValueKey('composer-context-meter'),
                  color: Colors.transparent,
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  // Context label + percentage + bar run from the start inset
                  // up to the tok/s readout, which is end-aligned beside the
                  // chevron. The readout always keeps its slot (even for
                  // '— tok/s') and is capped so the bar keeps a usable width:
                  // on narrow panes the label truncates first, then tok/s
                  // ellipsizes.
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 12.0, chevronGap = 4.0, chevron = 16.0;
                      // Keep a usable bar, and never squeeze the percentage:
                      // the tok/s readout gives way first.
                      final minContext = math.max(
                        96.0,
                        ContextUsageBar.minWidthFor(context, percentText),
                      );
                      final speedMax =
                          (constraints.maxWidth -
                                  minContext -
                                  gap -
                                  chevronGap -
                                  chevron)
                              .clamp(0.0, double.infinity);
                      return Row(
                        children: [
                          Expanded(
                            // The label and the percentage live inside the
                            // bar now; the bar is the whole meter.
                            child: ContextUsageBar(
                              value: percent == null ? 0 : percent / 100,
                              color: meterColor,
                              backgroundColor:
                                  colorScheme.surfaceContainerHighest,
                              label: l10n.composer_status_context,
                              percent: percentText,
                              animate: percent != null,
                            ),
                          ),
                          const SizedBox(width: gap),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: speedMax),
                            child: GenerationSpeedLabel(
                              speed: speed,
                              averageTps: reading.avgTps,
                            ),
                          ),
                          const SizedBox(width: chevronGap),
                          ExcludeSemantics(
                            child: Icon(
                              expanded ? Icons.expand_less : Icons.expand_more,
                              size: chevron,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        ?widget.meterDetail,
      ],
      if (chips.isNotEmpty || widget.showMenu)
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [...chips, if (widget.showMenu) _menu(l10n)],
        ),
    ];
    if (!(showMeter && expanded)) {
      // Folded: the bar is a few short rows. When the keyboard leaves less
      // room than they need, whole rows drop out from the bottom instead of
      // being cut in half by the composer field below.
      return ComposerWholeRows(
        key: const ValueKey('composer-context-status'),
        maxHeight: widget.maxHeight,
        children: rows,
      );
    }
    final bar = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: SingleChildScrollView(
        key: const ValueKey('composer-context-status'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar,
            if (showMeter && expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _breakdown(l10n, context),
                    GenerationSpeedBreakdown(
                      speed: speed,
                      averageTps: reading.avgTps,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _menu(AppLocalizations l10n) => ComposerStatusMenu(
    layout: widget.layout,
    usage: widget.usage,
    breakdown: widget.breakdown,
    runningSinceMs: widget.runningSinceMs,
    sessionSinceMs: widget.sessionSinceMs,
    onLayout: widget.onLayout,
  );

  Widget _breakdown(AppLocalizations l10n, BuildContext context) {
    final breakdown = widget.breakdown;
    if (widget.breakdownLoading && (breakdown == null || !breakdown.usable)) {
      return Text(l10n.composer_status_loading);
    }
    if (breakdown == null ||
        !breakdown.usable ||
        breakdown.categories.isEmpty) {
      return Text(l10n.composer_status_empty);
    }
    // Token counts read as grouped thousands in the person's own locale
    // (190,478 in en, 190.478 in de) instead of a bare run of digits.
    final counts = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    return Column(
      key: const ValueKey('composer-context-breakdown'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final category in breakdown.categories)
          Text('${category.label} ${counts.format(category.tokens)}'),
      ],
    );
  }

  Widget _chip(String label, String value) =>
      Chip(label: Text('$label $value'));
}

/// Lays [children] out top to bottom at full width and shows only the leading
/// rows that fit whole inside [maxHeight]. The first row that would be cut,
/// and every row after it, is left out (not painted, hit-tested or announced)
/// rather than clipped, so a status chip is never half-hidden behind the
/// composer when the keyboard is up.
class ComposerWholeRows extends MultiChildRenderObjectWidget {
  const ComposerWholeRows({
    super.key,
    required this.maxHeight,
    required super.children,
  });

  final double maxHeight;

  @override
  RenderComposerWholeRows createRenderObject(BuildContext context) =>
      RenderComposerWholeRows(maxHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderComposerWholeRows renderObject,
  ) {
    renderObject.maxRowsHeight = maxHeight;
  }
}

class _WholeRowsParentData extends ContainerBoxParentData<RenderBox> {
  bool shown = false;
}

class RenderComposerWholeRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WholeRowsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WholeRowsParentData> {
  RenderComposerWholeRows(this._maxRowsHeight);

  double _maxRowsHeight;
  set maxRowsHeight(double value) {
    if (value == _maxRowsHeight) return;
    _maxRowsHeight = value;
    markNeedsLayout();
  }

  /// How many leading rows are shown after the last layout.
  int get shownRows {
    var count = 0;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WholeRowsParentData;
      if (data.shown) count++;
      child = data.nextSibling;
    }
    return count;
  }

  /// Whether [descendant] sits in a row that is shown (false when it is not
  /// inside this box at all).
  bool shows(RenderObject descendant) {
    RenderObject? node = descendant;
    while (node != null && node.parent != this) {
      node = node.parent;
    }
    final data = node?.parentData;
    return data is _WholeRowsParentData && data.shown;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WholeRowsParentData) {
      child.parentData = _WholeRowsParentData();
    }
  }

  // A hairline of tolerance so rounding never drops a row that fits.
  static const _epsilon = 0.5;

  BoxConstraints _rowConstraints(BoxConstraints constraints) =>
      constraints.hasBoundedWidth
      ? BoxConstraints.tightFor(width: constraints.maxWidth)
      : const BoxConstraints();

  double _limit(BoxConstraints constraints) =>
      math.min(_maxRowsHeight, constraints.maxHeight);

  Size _measure(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints rowConstraints) sizeOf, {
    bool place = false,
  }) {
    final limit = _limit(constraints);
    final rowConstraints = _rowConstraints(constraints);
    var height = 0.0;
    var width = 0.0;
    var fitting = true;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WholeRowsParentData;
      final size = sizeOf(child, rowConstraints);
      fitting = fitting && height + size.height <= limit + _epsilon;
      if (place) {
        data.shown = fitting;
        data.offset = Offset(0, fitting ? height : 0);
      }
      if (fitting) {
        height += size.height;
        width = math.max(width, size.width);
      }
      child = data.nextSibling;
    }
    return constraints.constrain(
      Size(constraints.hasBoundedWidth ? constraints.maxWidth : width, height),
    );
  }

  @override
  void performLayout() {
    final before = shownRows;
    size = _measure(constraints, (child, rowConstraints) {
      child.layout(rowConstraints, parentUsesSize: true);
      return child.size;
    }, place: true);
    // Rows that appear or drop out change what is announced, not only what
    // is painted.
    if (shownRows != before) markNeedsSemanticsUpdate();
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _measure(
    constraints,
    (child, rowConstraints) => child.getDryLayout(rowConstraints),
  );

  double _intrinsicHeight(double width, bool max) {
    final limit = _maxRowsHeight;
    var height = 0.0;
    var child = firstChild;
    while (child != null) {
      final row = max
          ? child.getMaxIntrinsicHeight(width)
          : child.getMinIntrinsicHeight(width);
      if (height + row > limit + _epsilon) break;
      height += row;
      child = childAfter(child);
    }
    return height;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, false);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, true);

  double _intrinsicWidth(double height, bool max) {
    var width = 0.0;
    var child = firstChild;
    while (child != null) {
      width = math.max(
        width,
        max
            ? child.getMaxIntrinsicWidth(double.infinity)
            : child.getMinIntrinsicWidth(double.infinity),
      );
      child = childAfter(child);
    }
    return width;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth(height, false);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth(height, true);

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WholeRowsParentData;
      if (data.shown) context.paintChild(child, offset + data.offset);
      child = data.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final data = child.parentData! as _WholeRowsParentData;
      if (data.shown &&
          result.addWithPaintOffset(
            offset: data.offset,
            position: position,
            hitTest: (result, transformed) =>
                child!.hitTest(result, position: transformed),
          )) {
        return true;
      }
      child = data.previousSibling;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WholeRowsParentData;
      if (data.shown) visitor(child);
      child = data.nextSibling;
    }
  }
}
