// Emoji reactions on assistant replies (Settings › Appearance › Emoji
// reactions): a React action opens a quick strip above the reply, and the
// chosen emoji shows as a small badge on the reply's corner.
//
// Reactions are local decoration. They are kept on this device, per stored
// chat, so they survive a reload or restart; they are never sent to the
// server (there is no agreed wire contract for them yet).
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import 'reading_controls.dart';

/// The chat a transcript's reactions belong to. Message ids are only unique
/// inside one chat, so reactions are kept per chat, never in one shared map.
///
/// [chat] is either a string that names a stored chat on one connection and
/// profile (kept in [preferences] across restarts, or for this run of the
/// app without them), or an object that owns one visit to a chat that is
/// not stored yet: those reactions last as long as that object.
class ReactionScope extends InheritedWidget {
  const ReactionScope({
    super.key,
    required this.chat,
    this.preferences,
    required super.child,
  });

  final Object chat;
  final SharedPreferences? preferences;

  static ReactionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReactionScope>();

  @override
  bool updateShouldNotify(ReactionScope oldWidget) =>
      oldWidget.chat != chat || oldWidget.preferences != preferences;
}

/// Where reactions live: [preferenceKey] for stored chats, memory otherwise.
abstract final class MessageReactionStore {
  static const preferenceKey = 'message_reactions_v1';

  /// Most recently used stored chats; an old chat's reactions age out.
  static const maxChats = 64;

  /// Most recent reactions kept per chat.
  static const maxPerChat = 500;

  /// Bumped on every change, so every badge and button can redraw.
  static final revision = ValueNotifier<int>(0);

  static final _byOwner = Expando<Map<String, String>>('message reactions');
  static final _byName = <String, Map<String, String>>{};
  static final _saved = Expando<Map<String, Map<String, String>>>(
    'stored message reactions',
  );

  static Map<String, Map<String, String>> _load(SharedPreferences prefs) =>
      _saved[prefs] ??= () {
        final out = <String, Map<String, String>>{};
        try {
          final raw = prefs.getString(preferenceKey);
          final decoded = raw == null ? null : jsonDecode(raw);
          if (decoded is Map) {
            for (final MapEntry(:key, :value) in decoded.entries) {
              if (key is! String || value is! Map) continue;
              out[key] = {
                for (final MapEntry(key: id, value: emoji) in value.entries)
                  if (id is String &&
                      emoji is String &&
                      MessageReaction.choices.contains(emoji))
                    id: emoji,
              };
            }
          }
        } catch (_) {
          // A damaged entry starts again empty; it is only decoration.
        }
        return out;
      }();

  static Map<String, String>? _bucket(
    Object chat,
    SharedPreferences? prefs, {
    bool create = false,
  }) {
    if (chat is! String) {
      return create ? _byOwner[chat] ??= <String, String>{} : _byOwner[chat];
    }
    final all = prefs == null ? _byName : _load(prefs);
    if (!create) return all[chat];
    // Most recently used last, so the oldest chat ages out first.
    final bucket = all.remove(chat) ?? <String, String>{};
    all[chat] = bucket;
    while (all.length > maxChats) {
      all.remove(all.keys.first);
    }
    return bucket;
  }

  /// The reaction on message [id] of [chat], if any.
  static String? read(Object chat, String id, SharedPreferences? prefs) =>
      _bucket(chat, prefs)?[id];

  /// Sets ([emoji]) or removes (null) the reaction on message [id].
  static Future<void> write(
    Object chat,
    String id,
    String? emoji,
    SharedPreferences? prefs,
  ) async {
    final bucket = _bucket(chat, prefs, create: true)!;
    bucket.remove(id);
    if (emoji != null) bucket[id] = emoji;
    while (bucket.length > maxPerChat) {
      bucket.remove(bucket.keys.first);
    }
    if (chat is String && prefs != null) {
      final all = _load(prefs)..removeWhere((_, value) => value.isEmpty);
      revision.value++;
      await prefs.setString(preferenceKey, jsonEncode(all));
    } else {
      revision.value++;
    }
  }
}

/// The fixed reaction set, in strip order, and what each is called.
abstract final class MessageReaction {
  static const choices = <String>['👍', '👎', '✅', '👀', '❓'];

  static String label(AppLocalizations l, String emoji) => switch (emoji) {
    '👍' => l.ng_bubbles_reaction_thumbs_up,
    '👎' => l.ng_bubbles_reaction_thumbs_down,
    '✅' => l.ng_bubbles_reaction_done,
    '👀' => l.ng_bubbles_reaction_looking,
    '❓' => l.ng_bubbles_reaction_question,
    _ => emoji,
  };

  /// Whether reactions are on here (Settings › Appearance › Emoji reactions).
  static bool enabled(BuildContext context) =>
      ReadingControls.maybeOf(context)?.emojiReactions ?? false;

  /// Opens the strip above [anchor] for message [id]; null when reactions
  /// are off, so callers show no action at all.
  static VoidCallback? action(
    BuildContext context, {
    required String id,
    required GlobalKey anchor,
  }) {
    if (!enabled(context)) return null;
    return () => unawaited(_open(context, id: id, anchor: anchor));
  }

  static Future<void> _open(
    BuildContext context, {
    required String id,
    required GlobalKey anchor,
  }) async {
    final scope = ReactionScope.maybeOf(context);
    final chat = scope?.chat;
    final prefs = scope?.preferences;
    if (chat == null) return;
    final current = MessageReactionStore.read(chat, id, prefs);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject();
    final box =
        anchor.currentContext?.findRenderObject() ?? context.findRenderObject();
    if (overlayBox is! RenderBox || box is! RenderBox || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final l = context.sharedL10n;
    final media = MediaQuery.of(context);
    final choice = await showDialog<String>(
      context: context,
      barrierColor: Colors.transparent,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      useSafeArea: false,
      builder: (dialogContext) => _ReactionStrip(
        area: overlayBox.size,
        bubbleTop: origin.dy,
        bubbleLeft: origin.dx,
        minTop: media.padding.top + 8,
        current: current,
        l: l,
      ),
    );
    if (choice == null) return;
    await MessageReactionStore.write(
      chat,
      id,
      choice.isEmpty ? null : choice,
      prefs,
    );
  }
}

class _ReactionStrip extends StatelessWidget {
  const _ReactionStrip({
    required this.area,
    required this.bubbleTop,
    required this.bubbleLeft,
    required this.minTop,
    required this.current,
    required this.l,
  });

  final Size area;
  final double bubbleTop;
  final double bubbleLeft;
  final double minTop;
  final String? current;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = math.min(area.width - 16, 360.0);
    final double left = width <= 0
        ? 8.0
        : bubbleLeft.clamp(8.0, math.max(8.0, area.width - width - 8));
    // Above the bubble (Telegram's place); below the top inset when the
    // bubble starts off-screen.
    final top = math.max(minTop, bubbleTop - 60);
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: math.max(0.0, width),
          child: Material(
            key: const ValueKey('message-reaction-picker'),
            elevation: 4,
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(28),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final emoji in MessageReaction.choices)
                    IconButton(
                      key: ValueKey('message-reaction-choice-$emoji'),
                      tooltip: MessageReaction.label(l, emoji),
                      isSelected: emoji == current,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: emoji == current
                            ? scheme.secondaryContainer
                            : null,
                      ),
                      onPressed: () => Navigator.pop(context, emoji),
                      icon: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  if (current != null)
                    TextButton(
                      key: const ValueKey('message-reaction-remove'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => Navigator.pop(context, ''),
                      child: Text(l.ng_remove),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// [child] as the bubble of message [id]: the chosen reaction shows as a
/// small badge on its corner, and the strip opens above it ([anchor]).
class ReactionBubble extends StatelessWidget {
  const ReactionBubble({
    super.key,
    required this.id,
    required this.anchor,
    required this.child,
  });

  final String id;
  final GlobalKey anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = ReactionScope.maybeOf(context);
    final on = MessageReaction.enabled(context) && scope != null;
    return KeyedSubtree(
      key: anchor,
      child: !on
          ? child
          : ValueListenableBuilder<int>(
              valueListenable: MessageReactionStore.revision,
              child: child,
              builder: (context, _, child) {
                final emoji = MessageReactionStore.read(
                  scope.chat,
                  id,
                  scope.preferences,
                );
                if (emoji == null) return child!;
                final scheme = Theme.of(context).colorScheme;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: child,
                    ),
                    PositionedDirectional(
                      end: 0,
                      bottom: 0,
                      child: Semantics(
                        label: MessageReaction.label(context.sharedL10n, emoji),
                        excludeSemantics: true,
                        child: DecoratedBox(
                          key: const ValueKey('message-reaction-badge'),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
