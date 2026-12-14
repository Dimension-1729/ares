import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/hermes_theme.dart';
import 'inline_embeds.dart';
import 'reading_controls.dart';

/// Chat face for prose. Missing scope keeps the surrounding theme.
TextStyle? chatTypeface(BuildContext context, TextStyle? style) {
  final family = ReadingControls.maybeOf(context)?.chatFont.family;
  if (family == null || style == null) return style;
  return style.copyWith(fontFamily: family);
}

/// Monospace face for code. Missing scope keeps the token face.
TextStyle terminalTypeface(BuildContext context, TextStyle style) {
  final family = ReadingControls.maybeOf(context)?.terminalFont.family;
  if (family == null) return style;
  return style.copyWith(fontFamily: family);
}

/// User bubbles fade toward the surface. Assistant bubbles stay opaque so
/// body text keeps the contrast the palette already measured.
Color userBubbleFill(BuildContext context, Color color) {
  final opacity = ReadingControls.maybeOf(context)?.bubbleOpacity;
  if (opacity == null || opacity >= 1) return color;
  return color.withValues(alpha: opacity);
}

/// Wraps a transcript when the reader has forced a direction.
Widget transcriptDirection(BuildContext context, Widget child) {
  final direction = ReadingControls.maybeOf(context)?.direction.textDirection;
  if (direction == null) return child;
  return Directionality(textDirection: direction, child: child);
}

/// The transcript's Markdown image hook, shared by both layouts. Inline
/// Embeds decides: Off keeps a link to the image, Ask shows a placeholder
/// naming the host until Load or Always allow, Always shows the image.
/// Only https images are ever downloaded; other sources stay [blocked].
/// [linkColor] is the prose's own link colour, for the links drawn in it.
Widget externalEmbed(
  BuildContext context, {
  required String? uri,
  required String? alt,
  required Widget blocked,
  Color? linkColor,
}) => inlineImageEmbed(
  context,
  uri: uri,
  alt: alt,
  blocked: blocked,
  linkColor: linkColor,
);

/// The transcript's provider-link hook, shared by both layouts: previews
/// for the bare YouTube, X, TikTok, Spotify, Maps… links in [markdown],
/// under its rendered [body]. The links in [body] stay tappable.
Widget transcriptEmbeds(
  BuildContext context,
  String markdown,
  Widget body, {
  required bool complete,
}) => withProviderEmbeds(context, markdown, body, complete: complete);

/// The chat a transcript's reactions belong to. Message ids are only unique
/// inside one chat (NextGen numbers every chat's rows from the same
/// sequence), so reactions are kept per chat, never in one shared map.
///
/// [chat] is either a string that names a stored chat on one connection and
/// profile (Classic), or the object that owns one visit to a chat (NextGen's
/// chat controller): those reactions last as long as that object.
class ReactionScope extends InheritedWidget {
  const ReactionScope({super.key, required this.chat, required super.child});

  final Object chat;

  static Object? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReactionScope>()?.chat;

  @override
  bool updateShouldNotify(ReactionScope oldWidget) => oldWidget.chat != chat;
}

abstract final class _ReactionStore {
  /// Most recently used stored chats; an old chat's reactions age out.
  static const maxChats = 64;
  static final _byName = <String, Map<String, String>>{};
  static final _byOwner = Expando<Map<String, String>>('message reactions');

  static Map<String, String> of(Object chat) {
    if (chat is! String) return _byOwner[chat] ??= <String, String>{};
    final bucket = _byName.remove(chat) ?? <String, String>{};
    _byName[chat] = bucket;
    if (_byName.length > maxChats) _byName.remove(_byName.keys.first);
    return bucket;
  }
}

/// One reaction from a fixed set, kept for the message [messageId] in the
/// surrounding [ReactionScope]. Without a scope or an id it lasts only as
/// long as this widget.
class MessageReaction extends StatefulWidget {
  const MessageReaction({
    super.key,
    required this.messageId,
    required this.removeLabel,
    required this.builder,
  });

  final String? messageId;
  final String removeLabel;
  final Widget Function(
    BuildContext context,
    Widget Function(Widget) bubble,
    VoidCallback? onReact,
  )
  builder;

  static const choices = <String>['👍', '👎', '✅', '👀', '❓'];

  @override
  State<MessageReaction> createState() => _MessageReactionState();
}

class _MessageReactionState extends State<MessageReaction> {
  String? _local;
  final _bubbleKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final enabled = ReadingControls.maybeOf(context)?.emojiReactions ?? false;
    final chat = ReactionScope.maybeOf(context);
    final id = widget.messageId;
    final saved = chat == null || id == null ? null : _ReactionStore.of(chat);
    final selected = saved == null ? _local : saved[id];

    return widget.builder(
      context,
      (child) => Stack(
        key: _bubbleKey,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(
              bottom: enabled && selected != null ? 8 : 0,
            ),
            child: child,
          ),
          if (enabled && selected != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                key: const ValueKey('message-reaction-badge'),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(selected, style: const TextStyle(fontSize: 14)),
                ),
              ),
            ),
        ],
      ),
      !enabled
          ? null
          : () async {
              final box = _bubbleKey.currentContext?.findRenderObject();
              if (box is! RenderBox || !box.hasSize) return;
              final overlay = Overlay.of(
                context,
                rootOverlay: true,
              ).context.findRenderObject();
              if (overlay is! RenderBox) return;
              final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
              final width = math.min(overlay.size.width - 16, 320.0);
              if (width <= 0) return;
              final left = origin.dx.clamp(8.0, overlay.size.width - width - 8);
              final top = math.max(
                MediaQuery.paddingOf(context).top + 8,
                origin.dy - 56,
              );
              final choice = await showDialog<String>(
                context: context,
                barrierColor: Colors.transparent,
                useSafeArea: false,
                builder: (dialogContext) => Stack(
                  children: [
                    Positioned(
                      left: left,
                      top: top,
                      width: width,
                      child: Material(
                        key: const ValueKey('message-reaction-picker'),
                        elevation: 4,
                        borderRadius: BorderRadius.circular(24),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final emoji in MessageReaction.choices)
                                IconButton(
                                  tooltip: emoji,
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, emoji),
                                  icon: Text(emoji),
                                ),
                              if (selected != null)
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, ''),
                                  child: Text(widget.removeLabel),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
              if (!mounted || choice == null || widget.messageId != id) return;
              if (ReactionScope.maybeOf(context) != chat) return;
              setState(() {
                final next = choice.isEmpty ? null : choice;
                if (saved == null) {
                  _local = next;
                } else if (next == null) {
                  saved.remove(id);
                } else {
                  saved[id!] = next;
                }
              });
            },
    );
  }
}

/// A short heart burst when a reply arrived and the reader opted in.
class CelebrationHearts extends StatefulWidget {
  const CelebrationHearts({super.key, required this.play});

  final bool play;

  @override
  State<CelebrationHearts> createState() => _CelebrationHeartsState();
}

class _CelebrationHeartsState extends State<CelebrationHearts>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CelebrationHearts oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final enabled =
        widget.play &&
        (ReadingControls.maybeOf(context)?.celebrationHearts ?? false);
    if (!enabled) {
      _clock.reset();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (!_clock.isAnimating && _clock.value == 0) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.play ||
        !(ReadingControls.maybeOf(context)?.celebrationHearts ?? false)) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: 28,
      height: 28,
      child: AnimatedBuilder(
        animation: _clock,
        // The active theme's danger red; an imported theme's error colour
        // when one is selected.
        builder: (context, _) => Icon(
          Icons.favorite,
          size: 16 + 8 * (1 - _clock.value),
          color: HermesTokens.of(
            context,
          ).danger.withValues(alpha: 1 - _clock.value),
        ),
      ),
    );
  }
}
