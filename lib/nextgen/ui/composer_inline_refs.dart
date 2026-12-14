import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/composer/inline_refs.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/slash_command_highlight.dart';
import '../theme/nextgen_theme.dart';

/// NextGen composer [TextEditingController] that renders accepted `@kind:value`
/// references as structured, removable inline chips while keeping the backing
/// [text] in Hermes Desktop's exact serialised wire format.
///
/// Because [value.text] remains the serialised wire text:
/// - draft save/restore round-trips chips automatically,
/// - copy/paste yields and re-hydrates the serialised form,
/// - IME composition and long-paste detection operate on unmodified offsets,
/// - leading `/command` highlighting from [SlashCommandHighlightController]
///   continues to work alongside inline chips.
class NgComposerController extends SlashCommandHighlightController {
  NgComposerController({
    super.text,
    this.sessionLabelResolver,
    this.inlineChipsEnabled = true,
  });

  NgComposerController.fromValue(
    super.value, {
    this.sessionLabelResolver,
    this.inlineChipsEnabled = true,
  }) : super.fromValue();

  /// Resolves a `@session:<profile>/<id>` wire value to its friendly title.
  String? Function(String value)? sessionLabelResolver;

  /// Whether `@kind:value` tokens render as inline chips.
  bool inlineChipsEnabled;

  /// Reference spans in [editingValue] that should render as inline chips.
  ///
  /// Spans overlapping an active IME composing range or a highlighted leading
  /// slash command stay plain text, and an unquoted reference actively being
  /// typed at the end of the draft stays plain text until completed or
  /// terminated by whitespace.
  List<InlineRefSpan> activeChipsFor(
    TextEditingValue editingValue, {
    required bool withComposing,
  }) {
    if (!inlineChipsEnabled) return const [];
    final rawText = editingValue.text;
    final parsed = parseInlineRefs(rawText);
    if (parsed.isEmpty) return const [];

    final composing =
        withComposing &&
            editingValue.isComposingRangeValid &&
            !editingValue.composing.isCollapsed
        ? editingValue.composing
        : null;
    final slash = rawText == text ? highlight?.token : null;
    final selection = editingValue.selection;
    final collapsedCaret = selection.isValid && selection.isCollapsed
        ? selection.baseOffset
        : null;

    final out = <InlineRefSpan>[];
    for (final chip in parsed) {
      if (composing != null &&
          chip.start < composing.end &&
          chip.end > composing.start) {
        continue;
      }
      if (slash != null && chip.start < slash.end && chip.end > slash.start) {
        continue;
      }
      // Keep a bare (unquoted) ref at the end of the draft editable while the
      // person is typing it; once followed by whitespace or quoted it chips.
      if (!chip.isQuoted &&
          collapsedCaret != null &&
          chip.end == rawText.length &&
          collapsedCaret > chip.start &&
          collapsedCaret <= chip.end) {
        continue;
      }
      out.add(chip);
    }
    return out;
  }

  /// Removes [chip] from the draft and places the caret where it stood.
  void removeInlineRef(InlineRefSpan chip) {
    final current = text;
    if (chip.start < 0 ||
        chip.end > current.length ||
        current.substring(chip.start, chip.end) != chip.raw) {
      return;
    }
    final removed = removeInlineRefRange(current, chip.start, chip.end);
    value = TextEditingValue(
      text: removed.text,
      selection: TextSelection.collapsed(offset: removed.caret),
    );
  }

  @override
  set value(TextEditingValue newValue) {
    var resolved = newValue;
    if (inlineChipsEnabled &&
        newValue.text == value.text &&
        (!newValue.isComposingRangeValid || newValue.composing.isCollapsed)) {
      final chips = activeChipsFor(newValue, withComposing: true);
      final snapped = snapSelectionAroundInlineRefs(
        value.selection,
        newValue.selection,
        chips,
      );
      if (snapped != newValue.selection) {
        resolved = newValue.copyWith(selection: snapped);
      }
    }
    super.value = resolved;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final chips = activeChipsFor(value, withComposing: withComposing);
    if (chips.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    assert(
      !value.composing.isValid || !withComposing || value.isComposingRangeValid,
    );
    final rawText = value.text;
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : null;
    final slashMatch = highlight;
    final mentionHighlights = mentionRanges;
    final accent =
        highlightStyleOf?.call(context) ??
        SlashCommandHighlightController.defaultHighlightStyle(context);
    final c = NgColors.of(context);
    final hiddenPadStyle = TextStyle(
      fontSize: 0.01,
      height: 0.01,
      letterSpacing: 0,
      color: c.text.withValues(alpha: 0),
    );
    const underline = TextStyle(decoration: TextDecoration.underline);

    final children = <InlineSpan>[];
    void addPlainSlice(int from, int to) {
      if (from >= to) return;
      final token = slashMatch?.token;
      final cuts = <int>{
        from,
        to,
        for (final range in mentionHighlights) ...[
          if (range.start > from && range.start < to) range.start,
          if (range.end > from && range.end < to) range.end,
        ],
        if (token != null && token.start > from && token.start < to)
          token.start,
        if (token != null && token.end > from && token.end < to) token.end,
        if (composing != null && composing.start > from && composing.start < to)
          composing.start,
        if (composing != null && composing.end > from && composing.end < to)
          composing.end,
      }.toList()..sort();
      for (var i = 0; i + 1 < cuts.length; i++) {
        final segFrom = cuts[i];
        final segTo = cuts[i + 1];
        if (segFrom >= segTo) continue;
        TextStyle? segStyle;
        if ((token != null && segFrom >= token.start && segTo <= token.end) ||
            mentionHighlights.any(
              (r) => segFrom >= r.start && segTo <= r.end,
            )) {
          segStyle = accent;
        }
        if (composing != null &&
            segFrom >= composing.start &&
            segTo <= composing.end) {
          segStyle = (segStyle ?? const TextStyle()).merge(underline);
        }
        children.add(
          TextSpan(text: rawText.substring(segFrom, segTo), style: segStyle),
        );
      }
    }

    var cursor = 0;
    for (final chip in chips) {
      if (chip.start < cursor) continue;
      addPlainSlice(cursor, chip.start);
      final label = inlineRefDisplayLabel(
        chip.kind,
        chip.value,
        sessionLabelResolver: sessionLabelResolver,
      );
      // One WidgetSpan (\uFFFC, 1 UTF-16 code unit) plus (chip.length - 1)
      // zero-width spacers keeps TextPainter offsets aligned 1:1 with
      // value.text so selection, cursor painting and IME offsets stay exact.
      children.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: NgInlineRefChip(
            chip: chip,
            label: label,
            onRemove: () => removeInlineRef(chip),
          ),
        ),
      );
      final padCount = chip.length - 1;
      if (padCount > 0) {
        children.add(
          TextSpan(text: '\u200B' * padCount, style: hiddenPadStyle),
        );
      }
      cursor = chip.end;
    }
    addPlainSlice(cursor, rawText.length);
    return TextSpan(style: style, children: children);
  }
}

/// Removes an entire inline reference chip when Backspace is pressed at its
/// trailing edge (or Delete at its leading edge), on desktop keyboards and
/// mobile soft keyboards alike.
class InlineRefTextInputFormatter extends TextInputFormatter {
  const InlineRefTextInputFormatter(this.controller);

  final NgComposerController controller;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final chips = controller.activeChipsFor(oldValue, withComposing: true);
    return handleInlineRefEdgeDeletion(oldValue, newValue, chips: chips) ??
        newValue;
  }
}

/// Icon for each wire reference kind, matching Desktop's `REFERENCE_STYLES`
/// (`apps/desktop/src/components/assistant-ui/reference-kinds.ts:59-102`).
IconData inlineRefIcon(InlineRefKind kind) => switch (kind) {
  InlineRefKind.file => Icons.description_outlined,
  InlineRefKind.folder => Icons.folder_outlined,
  InlineRefKind.url => Icons.link_rounded,
  InlineRefKind.image => Icons.image_outlined,
  InlineRefKind.tool => Icons.build_outlined,
  InlineRefKind.line => Icons.format_list_numbered_rounded,
  InlineRefKind.terminal => Icons.terminal_rounded,
  InlineRefKind.session => Icons.forum_outlined,
};

/// Compact, removable inline pill rendered inside the NextGen composer.
class NgInlineRefChip extends StatelessWidget {
  const NgInlineRefChip({
    super.key,
    required this.chip,
    required this.label,
    required this.onRemove,
  });

  final InlineRefSpan chip;
  final String label;
  final VoidCallback onRemove;

  (Color fill, Color ink, Color border) _palette(NgColors c) =>
      switch (chip.kind) {
        InlineRefKind.file ||
        InlineRefKind.folder ||
        InlineRefKind.url ||
        InlineRefKind.session => (c.accentSoft, c.accentText, c.stroke),
        InlineRefKind.terminal => (c.successSoft, c.success, c.stroke),
        InlineRefKind.tool ||
        InlineRefKind.line => (c.warningSoft, c.warning, c.stroke),
        InlineRefKind.image => (c.surface3, c.text2, c.strokeStrong),
      };

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final (fill, ink, border) = _palette(c);
    final viewportWidth = MediaQuery.maybeSizeOf(context)?.width ?? 400;
    final maxWidth = (viewportWidth - 96).clamp(120.0, 220.0);

    return Tooltip(
      message: chip.value,
      waitDuration: const Duration(milliseconds: 500),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          key: ValueKey('ng-inline-ref-${chip.kind.name}-${chip.start}'),
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          padding: const EdgeInsets.fromLTRB(6, 2, 3, 2),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(NgRadii.xs),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(inlineRefIcon(chip.kind), size: 13, color: ink),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Semantics(
                button: true,
                label: l10n.ng_h1cr_remove_reference(label),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      key: ValueKey(
                        'ng-inline-ref-remove-${chip.kind.name}-${chip.start}',
                      ),
                      size: 13,
                      color: ink,
                    ),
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
