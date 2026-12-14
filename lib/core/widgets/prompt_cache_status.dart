import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../composer/context_status.dart';
import '../l10n/l10n.dart';
import '../services/prompt_cache_ui_preference.dart';
import '../theme/hermes_theme.dart';
import '../../nextgen/theme/nextgen_theme.dart';

/// Updates only the label, and only while its route and app are visible.
class VisibleStatusClock extends StatefulWidget {
  const VisibleStatusClock({
    super.key,
    required this.builder,
    this.running = false,
    this.until,
    this.now = DateTime.now,
  });

  final Widget Function(DateTime now) builder;
  final bool running;
  final DateTime? until;
  final DateTime Function() now;

  @override
  State<VisibleStatusClock> createState() => _VisibleStatusClockState();
}

class _VisibleStatusClockState extends State<VisibleStatusClock>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  AppLifecycleState? _lifecycle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = WidgetsBinding.instance.lifecycleState;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _arm();
  }

  @override
  void didUpdateWidget(VisibleStatusClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.until != oldWidget.until) {
      _timer?.cancel();
      _timer = null;
    }
    _arm();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _lifecycle = state);
    _arm();
  }

  void _arm() {
    final remaining = widget.until?.difference(widget.now());
    if (!_visible ||
        (_lifecycle != null && _lifecycle != AppLifecycleState.resumed) ||
        (!widget.running &&
            (remaining == null || remaining <= Duration.zero))) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    const second = Duration(seconds: 1);
    final delay =
        remaining != null && remaining > Duration.zero && remaining < second
        ? remaining
        : second;
    _timer ??= Timer(delay, () {
      _timer = null;
      if (!mounted) return;
      setState(() {});
      _arm();
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(widget.now());

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}

/// Compact theme-aware cache status indicator (animated flame when warm,
/// drifting/rotating snowflake when cold) designed to sit immediately above the
/// composer context meter and aligned with its content edge.
class PromptCacheStatus extends StatelessWidget {
  const PromptCacheStatus({
    super.key,
    required this.until,
    this.turnStartedAt,
    this.now = DateTime.now,
    this.respectSettings = true,
  });

  final DateTime? until;
  final DateTime? turnStartedAt;
  final DateTime Function() now;
  final bool respectSettings;

  @override
  Widget build(BuildContext context) {
    final end = until;
    if (end == null) return const SizedBox.shrink();
    if (!respectSettings) {
      return _buildClock(context, end, animate: true);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: promptCacheStatusEnabled,
      builder: (context, statusEnabled, _) {
        if (!statusEnabled) return const SizedBox.shrink();
        return ValueListenableBuilder<bool>(
          valueListenable: promptCacheAnimationEnabled,
          builder: (context, animateEnabled, _) =>
              _buildClock(context, end, animate: animateEnabled),
        );
      },
    );
  }

  Widget _buildClock(
    BuildContext context,
    DateTime end, {
    required bool animate,
  }) {
    final theme = Theme.of(context);
    final ng = theme.extension<NgColors>();
    final tokens = HermesTokens.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final l = context.sharedL10n;
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    final transitionDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    final warmColor = ng?.warning ?? tokens.warning;
    final lightCoreTarget = dark
        ? (ng?.text ?? scheme.onSurface)
        : (ng?.surface ?? scheme.surface);
    final warmCore = Color.lerp(warmColor, lightCoreTarget, dark ? 0.52 : 0.68)!;
    final coldColor = tokens.running;

    final baseStyle = (theme.textTheme.labelMedium ?? NgType.caption).copyWith(
      fontSize: 12,
      height: 1.25,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final labelColor = ng?.text2 ?? tokens.onSurface;
    final turnColor = ng?.text3 ?? tokens.muted;

    return VisibleStatusClock(
      running: turnStartedAt != null,
      until: end,
      now: now,
      builder: (time) {
        final leftMs = end.difference(time).inMilliseconds;
        final warm = leftMs > 0;
        final timeText = warm ? formatDuration(leftMs + 999) : '';
        final label = warm ? l.ng_cacheui_warm(timeText) : l.ng_cacheui_cold;
        final semanticLabel = warm
            ? l.ng_cacheui_warm_semantics(timeText)
            : l.ng_cacheui_cold_semantics;
        final accent = warm ? warmColor : coldColor;
        final bg = warm
            ? (ng?.warningSoft ??
                  warmColor.withValues(alpha: dark ? 0.14 : 0.10))
            : coldColor.withValues(alpha: dark ? 0.13 : 0.09);
        final borderColor = accent.withValues(alpha: dark ? 0.26 : 0.22);

        return Padding(
          key: const ValueKey('composer-prompt-cache-status'),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 0),
          child: Row(
            children: [
              Flexible(
                child: Semantics(
                  container: true,
                  label: semanticLabel,
                  child: ExcludeSemantics(
                    child: AnimatedContainer(
                      key: const ValueKey('composer-prompt-cache-pill'),
                      duration: transitionDuration,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(NgRadii.full),
                        border: Border.all(color: borderColor, width: 0.75),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          KeyedSubtree(
                            key: const ValueKey('composer-prompt-cache-icon'),
                            child: AnimatedSwitcher(
                              duration: transitionDuration,
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: PromptCacheIcon(
                                key: ValueKey<bool>(warm),
                                warm: warm,
                                animate: animate,
                                color: accent,
                                coreColor: warmCore,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: baseStyle.copyWith(color: labelColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (turnStartedAt case final start?) ...[
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(
                    l.ng_h1pa_turn_time(
                      formatDuration(time.difference(start).inMilliseconds),
                    ),
                    key: const ValueKey('composer-prompt-cache-turn-time'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: baseStyle.copyWith(color: turnColor),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Bounded custom-painted flame (warm) or snowflake (cold) icon with restrained
/// motion that honours reduced motion, [TickerMode], route visibility and app
/// lifecycle.
class PromptCacheIcon extends StatefulWidget {
  const PromptCacheIcon({
    super.key,
    required this.warm,
    required this.animate,
    required this.color,
    this.coreColor,
    this.size = 14,
  });

  final bool warm;
  final bool animate;
  final Color color;
  final Color? coreColor;
  final double size;

  @override
  State<PromptCacheIcon> createState() => _PromptCacheIconState();
}

class _PromptCacheIconState extends State<PromptCacheIcon>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _warmDuration = Duration(milliseconds: 1800);
  static const _coldDuration = Duration(seconds: 12);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.warm ? _warmDuration : _coldDuration,
  );

  bool _visible = true;
  bool _reducedMotion = false;
  AppLifecycleState? _lifecycle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = WidgetsBinding.instance.lifecycleState;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _reducedMotion = _readReducedMotion(context);
    _sync();
  }

  @override
  void didUpdateWidget(PromptCacheIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(stateChanged: oldWidget.warm != widget.warm);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    _lifecycle = state;
    _sync();
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (!mounted) return;
    _reducedMotion = _readReducedMotion(context);
    _sync();
  }

  static bool _readReducedMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;

  void _sync({bool stateChanged = false}) {
    final activeLifecycle =
        _lifecycle == null || _lifecycle == AppLifecycleState.resumed;
    final run =
        widget.animate && _visible && !_reducedMotion && activeLifecycle;
    final targetDuration = widget.warm ? _warmDuration : _coldDuration;
    if (_controller.duration != targetDuration) {
      _controller.duration = targetDuration;
    }
    if (run) {
      if (stateChanged) {
        _controller
          ..value = 0
          ..repeat();
      } else if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      if (!widget.animate || _reducedMotion) {
        _controller.value = 0;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: widget.warm
              ? _FlamePainter(
                  phase: _controller,
                  color: widget.color,
                  coreColor: widget.coreColor ?? widget.color,
                )
              : _SnowflakePainter(phase: _controller, color: widget.color),
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter({
    required this.phase,
    required this.color,
    required this.coreColor,
  }) : super(repaint: phase);

  final Animation<double> phase;
  final Color color;
  final Color coreColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = phase.value;
    final flicker = math.sin(t * math.pi * 2);
    final ripple = math.sin(t * math.pi * 4 + 0.8);
    final scaleY = 1.0 + 0.055 * flicker;
    final scaleX = 1.0 - 0.025 * flicker;
    final sway = 0.045 * w * (0.65 * flicker + 0.35 * ripple);

    canvas.save();
    canvas.translate(w * 0.50, h * 0.88);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-w * 0.50, -h * 0.88);

    final outer = Path()
      ..moveTo(w * 0.50, h * 0.90)
      ..cubicTo(w * 0.78, h * 0.90, w * 0.87, h * 0.70, w * 0.84, h * 0.52)
      ..cubicTo(
        w * 0.81,
        h * 0.36,
        w * 0.65,
        h * 0.24,
        w * 0.53 + sway,
        h * 0.08,
      )
      ..cubicTo(
        w * 0.45 + sway * 0.5,
        h * 0.24,
        w * 0.46,
        h * 0.33,
        w * 0.42,
        h * 0.39,
      )
      ..cubicTo(w * 0.38, h * 0.31, w * 0.34, h * 0.26, w * 0.31, h * 0.24)
      ..cubicTo(w * 0.22, h * 0.38, w * 0.15, h * 0.52, w * 0.16, h * 0.64)
      ..cubicTo(w * 0.17, h * 0.80, w * 0.30, h * 0.90, w * 0.50, h * 0.90)
      ..close();
    canvas.drawPath(
      outer,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    final coreScale = 1.0 + 0.06 * ripple;
    canvas.save();
    canvas.translate(w * 0.50, h * 0.85);
    canvas.scale(1.0 - 0.03 * ripple, coreScale);
    canvas.translate(-w * 0.50, -h * 0.85);
    final inner = Path()
      ..moveTo(w * 0.50, h * 0.85)
      ..cubicTo(w * 0.64, h * 0.85, w * 0.68, h * 0.72, w * 0.65, h * 0.60)
      ..cubicTo(
        w * 0.62,
        h * 0.51,
        w * 0.55,
        h * 0.45,
        w * 0.51 + sway * 0.4,
        h * 0.41,
      )
      ..cubicTo(w * 0.44, h * 0.48, w * 0.36, h * 0.57, w * 0.35, h * 0.67)
      ..cubicTo(w * 0.35, h * 0.78, w * 0.41, h * 0.85, w * 0.50, h * 0.85)
      ..close();
    canvas.drawPath(
      inner,
      Paint()
        ..color = coreColor.withValues(alpha: 0.86 + 0.10 * flicker)
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.color != color || old.coreColor != coreColor || old.phase != phase;
}

class _SnowflakePainter extends CustomPainter {
  _SnowflakePainter({required this.phase, required this.color})
    : super(repaint: phase);

  final Animation<double> phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = phase.value;
    final dx = 0.025 * w * math.cos(t * math.pi * 2);
    final dy = 0.04 * h * math.sin(t * math.pi * 2);
    // 60 degrees per cycle matches 6-fold rotational symmetry seamlessly.
    final angle = t * (math.pi / 3);
    final radius = math.min(w, h) * 0.41;
    final stroke = (math.min(w, h) * 0.095).clamp(1.1, 2.2);

    final paint = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.translate(w * 0.5 + dx, h * 0.5 + dy);
    canvas.rotate(angle);

    final branchStart = radius * 0.56;
    final branchLen = radius * 0.27;
    const branchAngle = 0.88;

    for (var i = 0; i < 6; i++) {
      final a = i * (math.pi / 3);
      final ca = math.cos(a);
      final sa = math.sin(a);
      canvas.drawLine(Offset.zero, Offset(ca * radius, sa * radius), paint);

      final bx = ca * branchStart;
      final by = sa * branchStart;
      for (final sign in const [-1.0, 1.0]) {
        final ba = a + sign * branchAngle;
        canvas.drawLine(
          Offset(bx, by),
          Offset(bx + math.cos(ba) * branchLen, by + math.sin(ba) * branchLen),
          paint,
        );
      }
    }

    canvas.drawCircle(
      Offset.zero,
      stroke * 0.65,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SnowflakePainter old) =>
      old.color != color || old.phase != phase;
}
