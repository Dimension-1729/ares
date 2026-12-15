import 'package:flutter/material.dart';

import '../theme/nextgen_theme.dart';

/// Shared by ordinary and room chats. Keep the controls outside scrollable
/// draft/attachment content so Send remains hit-testable with a keyboard.
class NgComposerSurface extends StatelessWidget {
  const NgComposerSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Material(
      color: c.input,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NgRadii.xl),
        side: BorderSide(color: c.stroke),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
        child: child,
      ),
    );
  }
}

class NgComposerAttachButton extends StatelessWidget {
  const NgComposerAttachButton({
    super.key,
    required this.label,
    this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    icon: Icon(Icons.add_circle_outline, color: NgColors.of(context).text2),
    onPressed: onPressed,
  );
}

class NgComposerSendButton extends StatelessWidget {
  const NgComposerSendButton({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return IconButton.filled(
      tooltip: label,
      style: IconButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.surface3,
        // Desktop's compact density would shrink the button to its 40 px
        // circle and leave it touching the editor outline and the surface
        // edge; keep the mobile 48 px box so 4 px stays clear all round.
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: const Icon(Icons.arrow_upward_rounded),
      onPressed: onPressed,
    );
  }
}

/// A lease on this editor's keyboard, not a global unfocus of a later page.
class ComposerSendFocusLease {
  ComposerSendFocusLease(this.node) : _focused = node.hasFocus;
  final FocusNode node;
  final bool _focused;

  void accepted({required bool Function() isCurrent}) {
    if (_focused &&
        isCurrent() &&
        node.hasFocus &&
        identical(FocusManager.instance.primaryFocus, node)) {
      node.unfocus();
    }
  }
}

InputDecoration ngComposerInputDecoration(BuildContext context, String hint) =>
    InputDecoration(
      hintText: hint,
      hintMaxLines: 1,
      hintStyle: NgType.body.copyWith(color: NgColors.of(context).textMuted),
      border: InputBorder.none,
      counterText: '',
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
    );
