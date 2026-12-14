import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/agent_browser/agent_browser_annotate_models.dart';
import '../../l10n/app_localizations.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';

/// RepaintBoundary subclass that captures a cropped viewport PNG from
/// Texture-backed WebView widgets (e.g. `webview_windows`).
class AgentBrowserCropBoundary extends SingleChildRenderObjectWidget {
  const AgentBrowserCropBoundary({super.key, required super.child});

  @override
  AgentBrowserCropLayer createRenderObject(BuildContext context) =>
      AgentBrowserCropLayer();
}

class AgentBrowserCropLayer extends RenderRepaintBoundary {
  static const double _maxSidePx = 1024.0;

  Size? get logicalSize => attached && hasSize ? size : null;

  Future<Uint8List?> captureRegionPng(Rect viewportRect) async {
    if (!attached || !hasSize || debugNeedsPaint || layer is! OffsetLayer) {
      return null;
    }
    if (!viewportRect.left.isFinite ||
        !viewportRect.top.isFinite ||
        !viewportRect.width.isFinite ||
        !viewportRect.height.isFinite ||
        viewportRect.width <= 0 ||
        viewportRect.height <= 0) {
      return null;
    }
    final clipped = viewportRect.intersect(Offset.zero & size);
    if (clipped.width < 2 || clipped.height < 2) return null;
    final longest = math.max(clipped.width, clipped.height);
    final pixelRatio = math.min(1.5, _maxSidePx / longest);
    final image = await (layer! as OffsetLayer).toImage(
      clipped,
      pixelRatio: pixelRatio > 0 ? pixelRatio : 1.0,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }
}

/// Compact banner shown while Annotate mode is active.
/// Wraps cleanly at 320 px width and 2.0x text scale.
class AgentBrowserAnnotateBanner extends StatelessWidget {
  const AgentBrowserAnnotateBanner({
    super.key,
    required this.pinCount,
    required this.atCap,
    required this.supportsScreenshot,
    required this.onDone,
  });

  final int pinCount;
  final bool atCap;
  final bool supportsScreenshot;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;
    final message = atCap
        ? l.ng_h1ba_annotate_cap_reached(annotateMaxPins)
        : l.ng_h1ba_annotate_banner_hint;

    return Container(
      key: const ValueKey('agent-browser-annotate-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: atCap ? c.warningSoft : c.accentSoft,
        border: Border(bottom: BorderSide(color: c.stroke)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                atCap
                    ? Icons.warning_amber_rounded
                    : Icons.add_comment_outlined,
                size: 16,
                color: atCap ? c.warning : c.accentText,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      style: NgType.caption.copyWith(
                        color: atCap ? c.text : c.accentText,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!supportsScreenshot && !atCap)
                      Text(
                        l.ng_h1ba_annotate_no_screenshot_platform,
                        key: const ValueKey('agent-browser-no-screenshot-hint'),
                        style: NgType.caption.copyWith(color: c.text2),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          TextButton(
            key: const ValueKey('agent-browser-annotate-done'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 32),
            ),
            onPressed: onDone,
            child: Text(
              l.ng_h1ba_annotate_done,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom strip listing numbered annotation pins with remove buttons and the
/// user-gesture-gated "Add to chat" action.
class AgentBrowserAnnotateStrip extends StatelessWidget {
  const AgentBrowserAnnotateStrip({
    super.key,
    required this.pins,
    required this.busy,
    required this.onTapPin,
    required this.onRemovePin,
    required this.onAddToChat,
  });

  final List<AnnotatePin> pins;
  final bool busy;
  final ValueChanged<AnnotatePin> onTapPin;
  final ValueChanged<AnnotatePin> onRemovePin;
  final VoidCallback onAddToChat;

  String _pinLabel(AppLocalizations l, AnnotatePin pin) {
    if (pin.note.trim().isNotEmpty) return pin.note.trim();
    final identity = pin.identity;
    if (identity != null) return identity.chipSummary();
    return l.ng_h1ba_annotate_pin_area(
      pin.rect.width.round(),
      pin.rect.height.round(),
    );
  }

  String? _degradationBadge(AppLocalizations l, AnnotatePin pin) {
    if (pin.hasScreenshot) return null;
    return switch (pin.screenshotStatus) {
      AnnotateScreenshotStatus.captured => null,
      AnnotateScreenshotStatus.redactedSecret =>
        l.ng_h1ba_annotate_no_screenshot_secret,
      AnnotateScreenshotStatus.ambiguousGeometry =>
        l.ng_h1ba_annotate_no_screenshot_zoom,
      AnnotateScreenshotStatus.platformUnsupported =>
        l.ng_h1ba_annotate_no_screenshot_platform,
      AnnotateScreenshotStatus.captureFailed ||
      AnnotateScreenshotStatus.attachmentLimitReached =>
        l.ng_h1ba_annotate_no_screenshot_failed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;

    return Container(
      key: const ValueKey('agent-browser-annotate-strip'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.stroke)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final pin in pins)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _PinChip(
                      key: ValueKey('agent-browser-pin-${pin.number}'),
                      pin: pin,
                      label: _pinLabel(l, pin),
                      statusNote: _degradationBadge(l, pin),
                      removeTooltip: l.ng_h1ba_annotate_remove_pin(pin.number),
                      disabled: busy,
                      onTap: () => onTapPin(pin),
                      onRemove: () => onRemovePin(pin),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              key: const ValueKey('agent-browser-annotate-add-to-chat'),
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
              onPressed: busy || pins.isEmpty ? null : onAddToChat,
              icon: const Icon(Icons.add_comment_rounded, size: 16),
              label: Text(
                l.ng_h1ba_annotate_add_to_chat(pins.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PinChip extends StatelessWidget {
  const _PinChip({
    super.key,
    required this.pin,
    required this.label,
    required this.statusNote,
    required this.removeTooltip,
    required this.disabled,
    required this.onTap,
    required this.onRemove,
  });

  final AnnotatePin pin;
  final String label;
  final String? statusNote;
  final String removeTooltip;
  final bool disabled;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Material(
      color: c.surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NgRadii.md),
        side: BorderSide(color: c.strokeStrong),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(NgRadii.md),
        onTap: disabled ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(NgRadii.full),
                  ),
                  child: Text(
                    '#${pin.number}',
                    style: NgType.caption.copyWith(
                      color: c.onAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.caption.copyWith(color: c.text),
                      ),
                      if (statusNote != null)
                        Text(
                          statusNote!,
                          key: ValueKey(
                            'agent-browser-pin-status-${pin.number}',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(
                            color:
                                pin.screenshotStatus ==
                                    AnnotateScreenshotStatus.redactedSecret
                                ? c.warning
                                : c.text3,
                            fontSize: 10.5,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('agent-browser-pin-remove-${pin.number}'),
                  tooltip: removeTooltip,
                  icon: Icon(Icons.close_rounded, size: 15, color: c.text2),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  onPressed: disabled ? null : onRemove,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal bottom sheet to inspect a pin's metadata/screenshot status and edit
/// its comment note. Fits a 320 px screen at 2.0x text with a keyboard open.
Future<String?> showAgentBrowserPinNoteSheet(
  BuildContext context, {
  required AnnotatePin pin,
}) {
  final c = NgColors.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(NgRadii.xl)),
    ),
    builder: (ctx) => _PinNoteSheet(pin: pin),
  );
}

class _PinNoteSheet extends StatefulWidget {
  const _PinNoteSheet({required this.pin});

  final AnnotatePin pin;

  @override
  State<_PinNoteSheet> createState() => _PinNoteSheetState();
}

class _PinNoteSheetState extends State<_PinNoteSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.pin.note,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;
    final pin = widget.pin;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final identity = pin.identity;
    final statusNote = pin.hasScreenshot
        ? null
        : switch (pin.screenshotStatus) {
            AnnotateScreenshotStatus.captured => null,
            AnnotateScreenshotStatus.redactedSecret =>
              l.ng_h1ba_annotate_no_screenshot_secret,
            AnnotateScreenshotStatus.ambiguousGeometry =>
              l.ng_h1ba_annotate_no_screenshot_zoom,
            AnnotateScreenshotStatus.platformUnsupported =>
              l.ng_h1ba_annotate_no_screenshot_platform,
            AnnotateScreenshotStatus.captureFailed ||
            AnnotateScreenshotStatus.attachmentLimitReached =>
              l.ng_h1ba_annotate_no_screenshot_failed,
          };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + inset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.ng_h1ba_annotate_pin_dialog_title(pin.number),
                      style: NgType.heading.copyWith(color: c.text),
                    ),
                  ),
                  IconButton(
                    tooltip: l.ng_agent_browser_dismiss,
                    icon: Icon(Icons.close_rounded, color: c.text2),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (identity != null && identity.selector.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  identity.selector,
                  style: NgType.code.copyWith(color: c.accentText),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 4),
              Text(
                '${pin.rect.x.round()},${pin.rect.y.round()} · '
                '${pin.rect.width.round()}×${pin.rect.height.round()}px',
                style: NgType.caption.copyWith(color: c.text3),
              ),
              if (pin.hasScreenshot) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                  child: Image.memory(
                    pin.pngBytes!,
                    height: 96,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ] else if (statusNote != null) ...[
                const SizedBox(height: 6),
                Text(
                  statusNote,
                  style: NgType.caption.copyWith(
                    color:
                        pin.screenshotStatus ==
                            AnnotateScreenshotStatus.redactedSecret
                        ? c.warning
                        : c.text2,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('agent-browser-pin-note-input'),
                controller: _controller,
                autofocus: true,
                maxLength: annotateMaxNote,
                maxLines: 3,
                minLines: 1,
                textInputAction: TextInputAction.done,
                style: NgType.body.copyWith(color: c.text),
                decoration: InputDecoration(
                  hintText: l.ng_h1ba_annotate_note_hint,
                  filled: true,
                  fillColor: c.input,
                ),
                onSubmitted: (value) => Navigator.of(context).pop(value),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  key: const ValueKey('agent-browser-pin-note-save'),
                  onPressed: () => Navigator.of(context).pop(_controller.text),
                  child: Text(l.ng_h1ba_annotate_save_note),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
