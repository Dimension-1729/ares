import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';

/// The pieces of the Agents screen, after the approved mock-up: a plain
/// header, a pill switcher, flat rows under small capital headings, and the
/// overview of one agent.

/// The screen's own header: where it is, how much is in it, and its actions.
class AgentsHeader extends StatelessWidget {
  const AgentsHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(onBack == null ? 16 : 4, 8, 8, 4),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: const BackButtonIcon(),
              onPressed: onBack,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.title.copyWith(color: c.text),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(color: c.text2),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// The round "new" button in the theme colour.
class AgentsPlusButton extends StatelessWidget {
  const AgentsPlusButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return IconButton.filled(
      tooltip: tooltip,
      icon: const Icon(Icons.add),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
      ),
    );
  }
}

/// The pill switcher. Labels show when they all fit at the current text
/// size; otherwise each pill is its icon, with the name as a tooltip.
class AgentsSegments<T> extends StatelessWidget {
  const AgentsSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<(T value, String label, IconData icon)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final style = NgType.label;
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final each = (constraints.maxWidth - 6) / segments.length - 8;
        var labels = true;
        for (final (_, label, _) in segments) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          if (painter.width > each) labels = false;
          painter.dispose();
        }
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(NgRadii.sm + 2),
            border: Border.all(color: c.stroke),
          ),
          child: Row(
            children: [
              for (final (value, label, icon) in segments)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: value == selected,
                    label: labels ? null : label,
                    child: Tooltip(
                      message: labels ? '' : label,
                      child: Material(
                        color: value == selected ? c.surface3 : c.surface,
                        borderRadius: BorderRadius.circular(NgRadii.sm - 1),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(NgRadii.sm - 1),
                          onTap: () => onChanged(value),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
                            child: Center(
                              child: labels
                                  ? Text(
                                      label,
                                      maxLines: 1,
                                      style: style.copyWith(
                                        color: value == selected
                                            ? c.text
                                            : c.text2,
                                      ),
                                    )
                                  : Icon(
                                      icon,
                                      size: 20,
                                      color: value == selected
                                          ? c.text
                                          : c.text2,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A small capital heading over a group of rows.
class AgentsSectionLabel extends StatelessWidget {
  const AgentsSectionLabel(this.text, {super.key});

  final String text;

  /// How a heading is shown: in capitals, as in the mock-up.
  static String shown(String name) => name.toUpperCase();

  @override
  Widget build(BuildContext context) => Text(
    shown(text),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: NgType.eyebrow.copyWith(color: NgColors.of(context).text3),
  );
}

/// One flat row: a face, a name, what it is, its latest line, and when.
class AgentRow extends StatelessWidget {
  const AgentRow({
    super.key,
    required this.face,
    required this.name,
    required this.subtitle,
    this.preview,
    this.when = '',
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  final Widget face;
  final String name;
  final String subtitle;
  final String? preview;
  final String when;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final line = preview;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      child: Material(
        color: selected ? c.accentSoft : c.background.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(NgRadii.md - 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(NgRadii.md - 2),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              10,
              8,
              trailing == null ? 10 : 0,
              8,
            ),
            child: Row(
              children: [
                face,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NgType.label.copyWith(
                          color: c.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      if (line != null && line.isNotEmpty)
                        Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                    ],
                  ),
                ),
                if (when.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: Text(
                      when,
                      style: NgType.caption.copyWith(
                        color: c.text3,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One agent at a glance: its face, what draws it, the facts about it, and
/// whatever [children] the screen adds (routines, actions).
class AgentOverview extends StatelessWidget {
  const AgentOverview({
    super.key,
    required this.face,
    required this.name,
    this.avatarLine,
    required this.changeAvatarLabel,
    required this.onChangeAvatar,
    this.description = '',
    this.facts = const [],
    this.factsTitle = '',
    this.children = const [],
  });

  final Widget face;
  final String name;

  /// What the face is, e.g. "Athena · Your theme"; null for a picture.
  final String? avatarLine;
  final String changeAvatarLabel;
  final VoidCallback onChangeAvatar;
  final String description;
  final String factsTitle;
  final List<(String label, String value)> facts;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final line = avatarLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: InkWell(
            key: const Key('bots-detail-face'),
            customBorder: const CircleBorder(),
            onTap: onChangeAvatar,
            child: face,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          name,
          textAlign: TextAlign.center,
          style: NgType.heading.copyWith(color: c.text),
        ),
        if (line != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              line,
              textAlign: TextAlign.center,
              style: NgType.caption.copyWith(color: c.text2),
            ),
          ),
        const SizedBox(height: 8),
        Center(
          child: OutlinedButton(
            key: const Key('bots-change-avatar'),
            onPressed: onChangeAvatar,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.accentText,
              side: BorderSide(color: c.strokeStrong),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NgRadii.sm),
              ),
            ),
            child: Text(changeAvatarLabel),
          ),
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            description,
            textAlign: TextAlign.center,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
        ],
        const SizedBox(height: 12),
        Divider(height: 1, color: c.stroke),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 14),
          if (factsTitle.isNotEmpty) AgentsSectionLabel(factsTitle),
          const SizedBox(height: 6),
          for (final (label, value) in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: NgType.caption.copyWith(color: c.text2)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: NgType.caption.copyWith(
                        color: c.text,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        ...children,
      ],
    );
  }
}

/// The top of an agent's chat: who it is, and that this is its one chat.
class BotChatHeader extends StatelessWidget {
  const BotChatHeader({
    super.key,
    required this.face,
    required this.name,
    required this.subtitle,
    required this.pin,
  });

  final Widget face;
  final String name;
  final String subtitle;
  final String pin;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Row(
      children: [
        face,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NgType.heading.copyWith(color: c.text),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.caption.copyWith(color: c.text2),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NgRadii.xs),
            border: Border.all(color: c.strokeStrong),
          ),
          child: Text(
            pin,
            style: NgType.caption.copyWith(color: c.accentText, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
