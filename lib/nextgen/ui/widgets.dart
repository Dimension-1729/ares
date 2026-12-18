// Small building blocks shared by the NextGen screens: cards, pills, section
// labels, the top glow and a segmented control, all drawn from [NgColors].
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/nextgen_theme.dart';
import '../nextgen_l10n.dart';

/// A page scaffold with Kyllene's soft accent glow behind the top edge.
class NgPage extends StatelessWidget {
  const NgPage({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.leading,
    this.floating,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? leading;
  final Widget? floating;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    // The glow sits behind the whole page, app bar included, so it never
    // shows a hard edge where the body starts.
    return ColoredBox(
      color: c.background,
      child: NgGlow(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: floating,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: leading,
            title: Text(title, style: NgType.heading.copyWith(color: c.text)),
            actions: actions,
          ),
          body: body,
        ),
      ),
    );
  }
}

/// Paints the optional accent glow behind [child].
class NgGlow extends StatelessWidget {
  const NgGlow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    if (!c.glow) return child;
    return Stack(
      children: [
        Positioned(
          top: -220,
          left: -120,
          right: -120,
          height: 440,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    c.accent.withValues(alpha: 0.18),
                    c.accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class NgCard extends StatelessWidget {
  const NgCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final radius = BorderRadius.circular(NgRadii.lg);
    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor ?? c.stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Uppercase label above a group of rows.
class NgSectionLabel extends StatelessWidget {
  const NgSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: NgType.eyebrow.copyWith(color: c.text3),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A row inside a card: icon, title, optional subtitle and trailing widget.
class NgRow extends StatelessWidget {
  const NgRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final color = danger ? c.danger : c.text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(NgRadii.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: danger ? c.danger : c.text2),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: NgType.label.copyWith(color: color)),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (trailing == null && onTap != null)
              Icon(Icons.chevron_right, size: 18, color: c.text3),
          ],
        ),
      ),
    );
  }
}

/// A small rounded status pill.
class NgPill extends StatelessWidget {
  const NgPill(
    this.text, {
    super.key,
    this.tone = NgTone.neutral,
    this.icon,
    this.leading,
    this.onTap,
  });

  final String text;
  final NgTone tone;
  final IconData? icon;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final (bg, fg) = switch (tone) {
      NgTone.neutral => (c.surface2, c.text2),
      NgTone.accent => (c.accentSoft, c.accentText),
      NgTone.success => (c.successSoft, c.success),
      NgTone.warning => (c.warningSoft, c.warning),
      NgTone.danger => (c.dangerSoft, c.danger),
    };
    return Material(
      color: bg,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null || leading != null) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: leading ?? Icon(icon, size: 14, color: fg),
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum NgTone { neutral, accent, success, warning, danger }

/// The material of a raised key, shared by the model wheel's wedges and
/// [NgRaisedKey] so every key catches the light the same way.
class NgKeyLook {
  NgKeyLook(NgColors c, {Color? face, double recede = 0, bool lit = false})
    : dark = c.sheet.computeLuminance() < 0.5 {
    var tone = face ?? c.surface2;
    // Dark surfaces sit within a shade of the sheet: lift the key off it.
    if (dark) tone = Color.lerp(tone, NgDepth.light, lit ? 0.1 : 0.06)!;
    if (!dark && lit) tone = Color.lerp(tone, NgDepth.light, 0.5)!;
    // Keys further from the light fall back towards the sheet.
    base = Color.lerp(Color.alphaBlend(tone, c.sheet), c.sheet, recede)!;
  }

  final bool dark;
  late final Color base;

  Color get wall => Color.lerp(base, NgDepth.shade, dark ? 0.5 : 0.3)!;
  Color get foot => Color.lerp(base, NgDepth.shade, dark ? 0.72 : 0.45)!;
  Color get edge => Color.lerp(base, NgDepth.light, dark ? 0.42 : 0.9)!;
  Color get faceTop => Color.lerp(base, NgDepth.light, dark ? 0.17 : 0.4)!;
  Color get faceBottom => Color.lerp(base, NgDepth.shade, dark ? 0.08 : 0.06)!;
  Color get castShadow => NgDepth.shade.withValues(alpha: dark ? 0.55 : 0.22);
  Color get rimShadow => NgDepth.shade.withValues(alpha: dark ? 0.6 : 0.2);
  Color get rimLight => NgDepth.light.withValues(alpha: dark ? 0.26 : 0.95);
  Color get rimLine =>
      Color.lerp(base, dark ? NgDepth.light : NgDepth.shade, 0.22)!;
}

/// A glass pill: a faint sheen of fill inside a hairline edge that is
/// brighter at the top. Quiet on dark surfaces where a solid chip would
/// glare.
class NgGlassPill extends StatefulWidget {
  const NgGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  State<NgGlassPill> createState() => _NgGlassPillState();
}

class _NgGlassPillState extends State<NgGlassPill> {
  bool _down = false;
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onHighlightChanged: (value) => setState(() => _down = value),
        onHover: (value) => setState(() => _hover = value),
        onFocusChange: (value) => setState(() => _focus = value),
        child: TweenAnimationBuilder<double>(
          // The glass brightens under the pointer and more under a press.
          tween: Tween(
            end: _down
                ? 1
                : _hover
                ? 0.4
                : 0,
          ),
          duration: const Duration(milliseconds: 120),
          builder: (context, glow, child) => CustomPaint(
            painter: _GlassPillPainter(colors: c, glow: glow, focused: _focus),
            child: child,
          ),
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}

class _GlassPillPainter extends CustomPainter {
  _GlassPillPainter({
    required this.colors,
    required this.glow,
    required this.focused,
  });

  final NgColors colors;
  final double glow;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    // White glass on dark surfaces, smoked glass on light ones.
    final dark = colors.sheet.computeLuminance() < 0.5;
    final tint = dark ? NgDepth.light : NgDepth.shade;
    final strength = (dark ? 1.0 : 0.6) * (1 + glow * 0.9);
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final down = Offset(0, size.height);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tint.withValues(alpha: 0.10 * strength),
            tint.withValues(alpha: 0.03 * strength),
          ],
        ).createShader(Offset.zero & size),
    );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (focused) {
      edge.color = colors.accentText;
    } else {
      edge.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          tint.withValues(alpha: 0.28 * strength),
          tint.withValues(alpha: 0.05 * strength),
        ],
      ).createShader(Offset.zero & Size(size.width, down.dy));
    }
    canvas.drawRRect(shape.deflate(0.5), edge);
  }

  @override
  bool shouldRepaint(_GlassPillPainter old) =>
      old.colors != colors || old.glow != glow || old.focused != focused;
}

/// A raised key in the model wheel's style: side wall, cast shadow, lit top
/// edge and an embossed rim. It sinks while pressed.
class NgRaisedKey extends StatefulWidget {
  const NgRaisedKey({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    this.radius = 12,
    this.depth = 4,
    this.accentRim = false,
  });

  /// Draw the embossed rim in the theme accent, softly lit.
  final bool accentRim;

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;

  /// Height of the side wall; the key's box includes it.
  final double depth;

  @override
  State<NgRaisedKey> createState() => _NgRaisedKeyState();
}

class _NgRaisedKeyState extends State<NgRaisedKey> {
  bool _down = false;
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final travel = widget.depth - 1;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.radius),
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        customBorder: shape,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onHighlightChanged: (value) => setState(() => _down = value),
        onHover: (value) => setState(() => _hover = value),
        onFocusChange: (value) => setState(() => _focus = value),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _down ? 1 : 0),
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          builder: (context, press, child) => CustomPaint(
            painter: _RaisedKeyPainter(
              colors: c,
              radius: widget.radius,
              depth: widget.depth,
              press: press,
              lit: _hover && widget.onTap != null,
              focused: _focus,
              accentRim: widget.accentRim,
            ),
            child: Padding(
              padding: widget.padding.add(
                EdgeInsets.only(
                  top: press * travel,
                  bottom: widget.depth - press * travel,
                ),
              ),
              child: child,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _RaisedKeyPainter extends CustomPainter {
  _RaisedKeyPainter({
    required this.colors,
    required this.radius,
    required this.depth,
    required this.press,
    required this.lit,
    required this.focused,
    required this.accentRim,
  });

  final bool accentRim;
  final NgColors colors;
  final double radius;
  final double depth;
  final double press;
  final bool lit;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final look = NgKeyLook(colors, lit: lit);
    final top = press * (depth - 1);
    final r = Radius.circular(radius);
    final face = RRect.fromLTRBR(
      0,
      top,
      size.width,
      size.height - depth + top,
      r,
    );
    final body = RRect.fromLTRBR(0, top, size.width, size.height, r);

    // Cast shadow shortens as the key sinks towards the surface.
    final lift = 1 - press;
    canvas.drawRRect(
      body.shift(Offset(0, 1 + 2 * lift)),
      Paint()
        ..color = look.castShadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 + 3 * lift),
    );
    canvas.drawRRect(body, Paint()..color = look.foot);
    canvas.drawRRect(
      RRect.fromLTRBR(0, top, size.width, size.height - 1, r),
      Paint()..color = look.wall,
    );

    // Top edge catching the light, then the face one pixel lower.
    canvas.drawRRect(face, Paint()..color = look.edge);
    final plate = RRect.fromLTRBR(0, face.top + 1, size.width, face.bottom, r);
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [look.faceTop, look.faceBottom],
        ).createShader(plate.outerRect),
    );

    // Raised rim: shadow below-right, highlight above-left, then the line.
    const inset = 3.0;
    final rim = plate.deflate(inset);
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    canvas.drawRRect(
      rim.shift(const Offset(0.6, 1)),
      line(look.rimShadow, 1.6),
    );
    canvas.drawRRect(
      rim.shift(const Offset(-0.4, -0.8)),
      line(look.rimLight, 1.1),
    );
    if (focused || accentRim) {
      canvas.drawRRect(
        rim,
        line(colors.accentText.withValues(alpha: focused ? 0.7 : 0.4), 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawRRect(
      rim,
      line(
        focused
            ? colors.accentText
            : accentRim
            ? colors.accentText.withValues(alpha: 0.85)
            : look.rimLine,
        1.3,
      ),
    );
  }

  @override
  bool shouldRepaint(_RaisedKeyPainter old) =>
      old.colors != colors ||
      old.radius != radius ||
      old.depth != depth ||
      old.press != press ||
      old.lit != lit ||
      old.focused != focused ||
      old.accentRim != accentRim;
}

/// Primary full-width button.
class NgPrimaryButton extends StatelessWidget {
  const NgPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 50,
      ),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.surface3,
          shape: const StadiumBorder(),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.text2,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18),
                    const SizedBox(width: 8),
                  ],
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
  }
}

/// Secondary full-width button.
class NgSecondaryButton extends StatelessWidget {
  const NgSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 50,
      ),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.strokeStrong),
          shape: const StadiumBorder(),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

/// Text field styled like Kyllene's inputs.
class NgField extends StatelessWidget {
  const NgField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.onSubmitted,
    this.suffix,
    this.autofocus = false,
    this.autofillHints,
    this.textInputAction,
    this.onChanged,
    this.errorText,
    this.minLines,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String? label;

  /// Multi-line entry (e.g. a description); defaults to one line.
  final int? minLines;
  final int? maxLines;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final bool autofocus;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(NgRadii.md),
      borderSide: BorderSide(color: c.stroke),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(label!, style: NgType.label.copyWith(color: c.text2)),
          ),
        TextField(
          controller: controller,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure,
          keyboardType: keyboardType,
          autofocus: autofocus,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          onChanged: onChanged,
          minLines: obscure ? null : minLines,
          maxLines: obscure ? 1 : maxLines,
          style: NgType.body.copyWith(color: c.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: NgType.body.copyWith(color: c.textMuted),
            filled: true,
            fillColor: c.input,
            suffixIcon: suffix,
            errorText: errorText,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: c.accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Segmented choice control (Kyllene's theme and filter switchers).
class NgSegmented<T> extends StatelessWidget {
  const NgSegmented({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(NgRadii.full),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: v == selected ? c.thumb : Colors.transparent,
                    borderRadius: BorderRadius.circular(NgRadii.full),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labelOf(v),
                    style: NgType.label.copyWith(
                      color: v == selected ? c.text : c.text3,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A centred message for empty and error states.
class NgEmpty extends StatelessWidget {
  const NgEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.titleWidget,
    this.header,
  });

  final Widget? titleWidget;

  /// No icon when null.
  final IconData? icon;
  final String title;
  final String? body;
  final Widget? action;

  /// Optional decorative header above the greeting.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (header != null) ...[
              header!,
              SizedBox(height: icon == null ? 26 : 30),
            ],
            if (icon != null) ...[
              Icon(icon, size: 36, color: c.text3),
              const SizedBox(height: 14),
            ],
            titleWidget ??
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: NgType.heading.copyWith(color: c.text),
                ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: NgType.bodySmall.copyWith(color: c.text3),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Bottom clearance (logical px) a modal bottom sheet's content must reserve
/// so active controls stay above both the on-screen keyboard and any OS bottom
/// navigation / gesture bar.
///
/// Accounts for `MediaQuery.padding.bottom`, preserves `viewPadding.bottom`
/// when a route removed `padding.bottom` without lifting the enclosing
/// `Navigator` above the navigation bar, avoids double-insetting when an
/// ancestor `SafeArea` or resized `Scaffold` already cleared the bar, and
/// avoids adding the navigation bar height on top of `viewInsets.bottom`.
double ngSheetBottomClearance(BuildContext context) {
  final media = MediaQuery.of(context);
  final keyboard = media.viewInsets.bottom;
  final viewBottom = media.viewPadding.bottom;
  final padBottom = media.padding.bottom;

  double safeBottom;
  if (padBottom > 0) {
    safeBottom = math.max(padBottom, viewBottom);
  } else if (viewBottom > 0) {
    final navRender = Navigator.maybeOf(context)?.context.findRenderObject();
    if (navRender is RenderBox && navRender.hasSize) {
      final navBottom = navRender
          .localToGlobal(Offset(0, navRender.size.height))
          .dy;
      safeBottom = (navBottom - (media.size.height - viewBottom)).clamp(
        0.0,
        viewBottom,
      );
    } else {
      safeBottom = viewBottom;
    }
  } else {
    safeBottom = 0.0;
  }

  return math.max(keyboard, safeBottom);
}

/// Reserves [ngSheetBottomClearance] below [child] (or [builder]) once and
/// strips `MediaQuery.padding.bottom` from descendants so inner scrollables
/// never double-inset gesture or button navigation bars.
class NgSheetInset extends StatefulWidget {
  const NgSheetInset({super.key, this.child, this.builder})
    : assert(child != null || builder != null);

  final Widget? child;
  final Widget Function(BuildContext context, double bottomClearance)? builder;

  @override
  State<NgSheetInset> createState() => _NgSheetInsetState();
}

class _NgSheetInsetState extends State<NgSheetInset> {
  double _lastClearance = 0.0;
  bool _postFrameScheduled = false;

  void _syncAfterLayout() {
    if (_postFrameScheduled) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (!mounted) return;
      final next = ngSheetBottomClearance(context);
      if ((next - _lastClearance).abs() > 0.5) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final clearance = ngSheetBottomClearance(context);
    _lastClearance = clearance;
    if (media.padding.bottom == 0 && media.viewPadding.bottom > 0) {
      _syncAfterLayout();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final effective = math.min(
          clearance,
          math.max(0.0, constraints.maxHeight),
        );
        final inner = MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: widget.builder?.call(context, effective) ?? widget.child!,
        );
        return Padding(
          padding: EdgeInsets.only(bottom: effective),
          child: inner,
        );
      },
    );
  }
}

/// A rounded bottom sheet in NextGen colours.
Future<T?> showNgSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool scrollControlled = true,
}) {
  final c = NgColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: scrollControlled,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: c.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(NgRadii.xl)),
    ),
    builder: builder,
  );
}

/// Short snackbar.
void ngToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// Asks for a line of text (rename etc.).
Future<String?> ngPromptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? confirm,
}) {
  return showDialog<String>(
    context: context,
    useRootNavigator: false,
    builder: (context) =>
        _PromptTextDialog(title: title, initial: initial, confirm: confirm),
  );
}

/// Owns its [TextEditingController] for the dialog's whole lifetime, so the
/// text stays editable while the route's exit transition is still running and
/// the controller is disposed only after the route is unmounted. Disposing it
/// as soon as `showDialog` resolves (on pop) leaves the still-mounted exit
/// transition listening to a dead controller, tripping the framework's
/// `InheritedElement.debugDeactivated` assertion on the way out.
class _PromptTextDialog extends StatefulWidget {
  const _PromptTextDialog({
    required this.title,
    this.initial = '',
    this.confirm,
  });

  final String title;
  final String initial;
  final String? confirm;

  @override
  State<_PromptTextDialog> createState() => _PromptTextDialogState();
}

class _PromptTextDialogState extends State<_PromptTextDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ngL.ng_cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.confirm ?? ngL.ng_save),
        ),
      ],
    );
  }
}

/// Asks to confirm a destructive action.
Future<bool> ngConfirm(
  BuildContext context, {
  required String title,
  required String body,
  String? confirm,
}) async {
  final c = NgColors.of(context);
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(ngL.ng_cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.danger),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirm ?? ngL.ng_delete),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// "3m ago"-style relative time.
String ngAgo(DateTime? time) {
  if (time == null) return '';
  final d = DateTime.now().difference(time);
  if (d.inSeconds < 60) return ngL.now_label;
  if (d.inMinutes < 60) return ngL.ng_release_age_minutes(d.inMinutes);
  if (d.inHours < 24) return ngL.ng_release_age_hours(d.inHours);
  if (d.inDays < 7) return ngL.ng_release_age_days(d.inDays);
  if (d.inDays < 365) return ngL.ng_release_age_weeks((d.inDays / 7).floor());
  return ngL.ng_release_age_years((d.inDays / 365).floor());
}

String ngCompactNumber(num n) {
  if (n >= 1e9) {
    return ngL.ng_release_compact_billions((n / 1e9).toStringAsFixed(1));
  }
  if (n >= 1e6) {
    return ngL.ng_release_compact_millions((n / 1e6).toStringAsFixed(1));
  }
  if (n >= 1e3) {
    return ngL.ng_release_compact_thousands((n / 1e3).toStringAsFixed(1));
  }
  return n.toStringAsFixed(n is int ? 0 : 0);
}

/// A message or tool call's time: "3:45 PM" today, "12 Nov, 3:45 PM" this
/// year, else with the year. [seconds] adds seconds, for tool calls that
/// can run several to a minute. Follows the phone's 24-hour setting.
String ngStamp(BuildContext context, DateTime time, {bool seconds = false}) {
  final local = time.toLocal();
  final now = DateTime.now();
  final h24 = MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false;
  var locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'en';
  if (!DateFormat.localeExists(locale)) {
    locale = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    if (!DateFormat.localeExists(locale)) locale = 'en';
  }
  DateFormat clock() => seconds
      ? (h24 ? DateFormat.Hms(locale) : DateFormat.jms(locale))
      : (h24 ? DateFormat.Hm(locale) : DateFormat.jm(locale));
  try {
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    if (sameDay) return clock().format(local);
    final date = local.year == now.year
        ? DateFormat.MMMd(locale)
        : DateFormat.yMMMd(locale);
    return '${date.format(local)}, ${clock().format(local)}';
  } catch (_) {
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
