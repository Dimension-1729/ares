import 'package:flutter/material.dart';

import '../../core/presentation/space_fill.dart';
import '../../l10n/app_localizations.dart';
import '../theme/nextgen_theme.dart';

/// Honest indeterminate progress: the effort starfield inside a travelling
/// segment, not a percentage or a stationary full-width shimmer.
class SpaceLoadingBar extends StatefulWidget {
  const SpaceLoadingBar({super.key});

  @override
  State<SpaceLoadingBar> createState() => _SpaceLoadingBarState();
}

class _SpaceLoadingBarState extends State<SpaceLoadingBar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 10800),
  );
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    _syncAnimation();
  }

  void _syncAnimation() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final visible = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (_enabled && visible) {
      if (!_phase.isAnimating) _phase.repeat();
    } else {
      _phase.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncAnimation();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.extension<NgColors>();
    final scheme = theme.colorScheme;
    // Classic does not install NgColors. Use its active ColorScheme rather
    // than NgColors.of's dark fallback, so light/profile themes stay legible.
    final colors = SpaceFillColors(
      track: c?.surface3 ?? scheme.surfaceContainerHighest,
      from: Color.lerp(
        c?.well ?? scheme.surface,
        c?.accent ?? scheme.primary,
        0.38,
      )!,
      mid: c?.accent ?? scheme.primary,
      to: c?.accentText ?? Color.lerp(scheme.primary, scheme.onSurface, 0.25)!,
      star: c?.text ?? scheme.onSurface,
      glow: c?.accentText ?? scheme.primary,
    );
    return Semantics(
      label: AppLocalizations.of(context)!.loading,
      // Like Material indeterminate progress, omit numeric value/range.
      // Flutter requires a determinate range for SemanticsRole.progressBar.
      child: RepaintBoundary(
        child: SizedBox(
          height: 10,
          width: double.infinity,
          child: CustomPaint(
            painter: SpaceLoadingPainter(
              phase: _phase,
              rtl: Directionality.of(context) == TextDirection.rtl,
              stationary: MediaQuery.disableAnimationsOf(context),
              colors: colors,
            ),
          ),
        ),
      ),
    );
  }
}

/// The phase is a repaint listenable: catalogue widgets never rebuild per tick.
@visibleForTesting
class SpaceLoadingPainter extends CustomPainter {
  SpaceLoadingPainter({
    required this.phase,
    required this.rtl,
    required this.stationary,
    required this.colors,
  }) : super(repaint: phase);
  final Animation<double> phase;
  final bool rtl;
  final bool stationary;
  final SpaceFillColors colors;

  Rect segmentBounds(Size size) {
    final width = size.width * 0.38;
    final t = stationary
        ? 0.5
        : Curves.easeInOut.transform((phase.value * 6) % 1);
    var left = (size.width + width) * t - width;
    if (rtl) left = size.width - left - width;
    return Rect.fromLTWH(left, 0, width, size.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(99),
    );
    canvas.drawRRect(track, Paint()..color = colors.track);
    canvas.save();
    canvas.clipRRect(track);
    final segment = segmentBounds(size);
    canvas.translate(segment.left, 0);
    paintSpaceFill(
      canvas,
      segment.size,
      top: 0,
      height: size.height,
      ratio: 1,
      t: stationary ? 0 : phase.value,
      colors: colors,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpaceLoadingPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.rtl != rtl ||
      oldDelegate.stationary != stationary ||
      oldDelegate.colors != colors;
}
