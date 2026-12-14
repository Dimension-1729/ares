import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bots/agent_activity.dart';
import 'slash_command_highlight.dart';
import '../bots/mention_directory.dart';
import '../bots/pantheon.dart';
import '../l10n/l10n.dart';
import '../screens/bot_profile_forms.dart' show BotFace;
import '../../nextgen/theme/nextgen_theme.dart';
import '../composer/emoji_completion.dart';
import '../composer/inline_refs.dart';
import '../composer/reference_completion.dart';
import '../composer/session_mentions.dart';
import '../composer/composer_commands.dart';

/// Chips for references already in the draft, plus @ / : / argument rows.
/// Suggestions come from [completePath] and [completeSlash]; a missing or
/// failed completer leaves the list empty rather than inventing entries.
///
/// With [mentions], `@` lists the gateway's agents first, each with its
/// avatar and live status. Send identifies the tag for the message_agent tool;
/// the gateway's own `@<profile>` rows are then not repeated below.
///
/// Like Desktop's live completion adapter, a lookup waits [debounce] after
/// the last keystroke unless its answer is cached; answers are cached per
/// prefix so typing back over a prefix never asks the gateway again.
class ComposerReferenceAssist extends StatefulWidget {
  const ComposerReferenceAssist({
    super.key,
    required this.controller,
    this.completePath,
    this.completeSlash,
    this.cacheScope,
    this.mentions,
    this.sessionMentions,
    this.activeSessionId,
    this.activeSessionProfile,
    this.inlineChipsInEditor = false,
    this.debounce = const Duration(milliseconds: 60),
  });

  final TextEditingController controller;
  final Future<List<ReferenceSuggestion>> Function(String query)? completePath;
  final Future<ArgumentCompletion> Function(String text)? completeSlash;

  /// Answers belong to one session/gateway: a new scope empties the cache.
  final Object? cacheScope;

  /// The agents `@` can tag, listed above every other `@` row.
  final BotMentionDirectory? mentions;

  /// Supplies chats for `@session:` mentions when the gateway supports
  /// Hermes 1.0 `@session:<profile>/<id>` resolution (`session_search`).
  /// Null hides `@session:` on older gateways with no error noise.
  final List<SessionMentionCandidate> Function()? sessionMentions;

  /// Currently open chat id, omitted from `@session:` suggestions.
  final String? activeSessionId;

  /// Currently open chat's profile name, paired with [activeSessionId].
  final String? activeSessionProfile;

  /// True when the editor renders wire references (`@file:`, `@folder:`, ...)
  /// inline via its own [TextEditingController.buildTextSpan]. Accepted
  /// references then insert Desktop's fenced chip form and are not repeated in
  /// the chip strip above the editor.
  final bool inlineChipsInEditor;
  final Duration debounce;

  @override
  State<ComposerReferenceAssist> createState() =>
      _ComposerReferenceAssistState();
}

class _ComposerReferenceAssistState extends State<ComposerReferenceAssist> {
  static const _cacheLimit = 64;

  List<ReferenceSuggestion> _references = const [];
  List<EmojiHit> _emoji = const [];
  ArgumentCompletion _arguments = ArgumentCompletion.empty;

  /// The line (up to the caret, leading spaces dropped) [_arguments]
  /// answered, and where it starts in the composer text.
  String _argumentLine = '';
  int _argumentShift = 0;
  int _generation = 0;
  Timer? _debounce;

  /// Rereads the agents' live status while `@` rows are up.
  Timer? _mentionTimer;
  // Map literals are insertion-ordered: the oldest key goes first.
  final _pathCache = <String, List<ReferenceSuggestion>>{};
  final _slashCache = <String, ArgumentCompletion>{};
  bool _pathRpcUnsupported = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    widget.mentions?.addListener(_onMentions);
    _collect(notify: false);
  }

  void _onMentions() {
    if (!mounted) return;
    final controller = widget.controller;
    if (controller is SlashCommandHighlightController) {
      controller.refreshMentionHighlights();
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant ComposerReferenceAssist oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheScope != widget.cacheScope) {
      _pathCache.clear();
      _slashCache.clear();
      _pathRpcUnsupported = false;
    }
    if (oldWidget.mentions != widget.mentions) {
      oldWidget.mentions?.removeListener(_onMentions);
      widget.mentions?.addListener(_onMentions);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
      _refresh();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mentionTimer?.cancel();
    widget.mentions?.removeListener(_onMentions);
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => _collect(notify: true);

  static void _remember<T>(Map<String, T> cache, String key, T v) {
    cache.remove(key);
    cache[key] = v;
    while (cache.length > _cacheLimit) {
      cache.remove(cache.keys.first);
    }
  }

  void _collect({required bool notify}) {
    final value = widget.controller.value;
    final caret = value.selection.isValid
        ? value.selection.extentOffset.clamp(0, value.text.length)
        : value.text.length;
    final at = activeTrigger(value.text, caret, '@');
    final emoji = at == null ? activeTrigger(value.text, caret, ':') : null;
    final line = value.text.substring(0, caret);
    final slash = _argumentQuery(line);
    final shift = line.length - line.trimLeft().length;
    final generation = ++_generation;
    _debounce?.cancel();
    _syncMentions(at != null);
    final sessionSearch =
        at != null &&
        widget.sessionMentions != null &&
        isSessionMentionQuery(at.query);
    final references = at == null || sessionSearch
        ? const <ReferenceSuggestion>[]
        : _pathCache[at.query] ?? starterSuggestions(at.query);
    final emojiHits = emoji == null
        ? const <EmojiHit>[]
        : emojiMatches(emoji.query);
    final cachedSlash = slash == null ? null : _slashCache[slash.toLowerCase()];
    void apply() {
      _references = references;
      _emoji = emojiHits;
      if (slash == null) {
        _arguments = ArgumentCompletion.empty;
      } else if (cachedSlash != null) {
        _arguments = cachedSlash;
        _argumentLine = slash;
        _argumentShift = shift;
      } else if (_argumentLine != slash) {
        // Rows for another line would replace the wrong span.
        _arguments = ArgumentCompletion.empty;
      }
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
    final complete = widget.completePath;
    final needPath =
        at != null &&
        !sessionSearch &&
        complete != null &&
        !_pathRpcUnsupported &&
        !_pathCache.containsKey(at.query);
    final slashComplete = widget.completeSlash;
    final needSlash =
        slash != null && slashComplete != null && cachedSlash == null;
    if (!needPath && !needSlash) return;
    void run() {
      if (!mounted || generation != _generation) return;
      if (needPath) {
        complete(at.query).then(
          (rows) {
            _remember(_pathCache, at.query, rows);
            if (!mounted || generation != _generation) return;
            setState(() {
              _references = rows.isEmpty ? starterSuggestions(at.query) : rows;
            });
          },
          onError: (Object error) {
            if (missingRpcMethod(error)) {
              _pathRpcUnsupported = true;
            }
            if (!mounted || generation != _generation) return;
            setState(() => _references = starterSuggestions(at.query));
          },
        );
      }
      if (needSlash) {
        slashComplete(slash).then(
          (answer) {
            _remember(_slashCache, slash.toLowerCase(), answer);
            if (!mounted || generation != _generation) return;
            setState(() {
              _arguments = answer;
              _argumentLine = slash;
              _argumentShift = shift;
            });
          },
          onError: (_) {
            if (!mounted || generation != _generation) return;
            setState(() => _arguments = ArgumentCompletion.empty);
          },
        );
      }
    }

    _debounce = Timer(widget.debounce, run);
  }

  /// While an `@` token is being typed, keeps the agents and their status
  /// fresh; stops as soon as it is not.
  void _syncMentions(bool active) {
    final mentions = widget.mentions;
    if (!active || mentions == null) {
      _mentionTimer?.cancel();
      _mentionTimer = null;
      return;
    }
    unawaited(mentions.refresh());
    _mentionTimer ??= Timer.periodic(mentions.activityEvery, (_) {
      if (!mounted) return;
      unawaited(widget.mentions?.refresh());
    });
  }

  void _apply(int start, int end, String insert) {
    final text = widget.controller.text;
    final reusedTrailingSpace =
        insert.endsWith(' ') && end < text.length && text[end] == ' ';
    final effective = reusedTrailingSpace
        ? insert.substring(0, insert.length - 1)
        : insert;
    final next = effective.endsWith(' ')
        ? text.replaceRange(start, end, effective)
        : applyInsert(text, start, end, effective);
    final added = next.length - (text.length - (end - start));
    final caret = start + added + (reusedTrailingSpace ? 1 : 0);
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: caret.clamp(0, next.length)),
    );
  }

  /// The `/command arg…` line the caret is in, without leading spaces; null
  /// before the command has an argument.
  String? _argumentQuery(String line) {
    final trimmed = line.trimLeft();
    if (!trimmed.startsWith('/') || !trimmed.contains(' ')) return null;
    if (trimmed.contains('\n')) return null;
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller is SlashCommandHighlightController) {
      controller.mentionResolver = (handle) =>
          widget.mentions?.isRosterMention('@$handle') == true;
    }
    final l10n = context.sharedL10n;
    final allChips = referenceChips(widget.controller.text);
    final chips = widget.inlineChipsInEditor
        ? [
            for (final chip in allChips)
              if (InlineRefKind.tryParse(chip.kind) == null) chip,
          ]
        : allChips;
    final arguments = _arguments.hints;
    final value = widget.controller.value;
    final caret = value.selection.isValid
        ? value.selection.extentOffset.clamp(0, value.text.length)
        : value.text.length;
    final at = activeTrigger(value.text, caret, '@');
    final emoji = at == null ? activeTrigger(value.text, caret, ':') : null;
    final mentions = widget.mentions;
    final sessionProvider = widget.sessionMentions;
    final inSessionQuery =
        at != null &&
        sessionProvider != null &&
        isSessionMentionQuery(at.query);
    final sessionHits = inSessionQuery
        ? filterSessionMentions(
            sessionProvider(),
            sessionMentionSearchText(at.query),
            excludeSessionId: widget.activeSessionId,
            excludeProfile: widget.activeSessionProfile,
          )
        : const <SessionMentionCandidate>[];
    final bots =
        at == null ||
            mentions == null ||
            inSessionQuery ||
            !value.selection.isCollapsed
        ? const <MentionBot>[]
        : matchMentionBots(mentions.bots, at.query);
    // The gateway lists agents among its own `@` rows; they show above.
    final baseReferences = inSessionQuery
        ? const <ReferenceSuggestion>[]
        : mentions != null && mentions.loaded
        ? [
            for (final row in _references)
              if (!mentions.isRosterMention(row.insert)) row,
          ]
        : _references;
    final includeSessionStarter =
        at != null &&
        sessionProvider != null &&
        !inSessionQuery &&
        matchesSessionStarter(at.query) &&
        !baseReferences.any((r) => r.insert == '@session:');
    final references = includeSessionStarter
        ? [
            ...baseReferences,
            ReferenceSuggestion(
              insert: '@session:',
              label: '@session:',
              meta: l10n.ng_h1cr_mention_session_meta,
              kind: 'session',
            ),
          ]
        : baseReferences;
    if (chips.isEmpty &&
        bots.isEmpty &&
        references.isEmpty &&
        !inSessionQuery &&
        _emoji.isEmpty &&
        arguments.isEmpty) {
      return const SizedBox.shrink();
    }
    // Rows are ListTiles: their ink needs a Material between them and the
    // composer's decorated pill.
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chips.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final chip in chips)
                  InputChip(
                    label: Text(chip.raw, overflow: TextOverflow.ellipsis),
                    onPressed: () => _chipMenu(context, l10n, chip),
                    onDeleted: () => _remove(chip),
                  ),
              ],
            ),
          if (bots.isNotEmpty && at != null)
            for (final bot in bots)
              _MentionRow(
                key: Key('composer-mention-${bot.name}'),
                bot: bot,
                board: mentions!.board,
                onTap: () {
                  if (!mounted ||
                      widget.controller.value != value ||
                      !identical(widget.mentions, mentions) ||
                      !mentions.bots.any(
                        (b) => b.name == bot.name && b.handle == bot.handle,
                      )) {
                    return;
                  }
                  _apply(at.start, at.end, '${bot.insert} ');
                },
              ),
          if (inSessionQuery) _sessionRows(context, l10n, at, sessionHits),
          if (references.isNotEmpty && at != null)
            _rows(
              references.map(
                (row) => (
                  row.label,
                  row.meta,
                  () => _apply(
                    at.start,
                    at.end,
                    widget.inlineChipsInEditor
                        ? formatSuggestionInsertForInlineChip(row.insert)
                        : row.insert,
                  ),
                ),
              ),
            ),
          if (_emoji.isNotEmpty && emoji != null)
            _rows(
              _emoji.map(
                (row) => (
                  '${row.character} :${row.code}',
                  '',
                  () => _apply(emoji.start, emoji.end, row.character),
                ),
              ),
            ),
          if (arguments.isNotEmpty)
            _rows(
              arguments.map(
                (row) => (
                  row.label,
                  row.label == row.text ? '' : row.text,
                  () => _replaceArgument(row),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Puts [hint] in place of the argument being typed: from the gateway's
  /// `replace_from` to the caret. The command before it and anything after
  /// the caret stay.
  void _replaceArgument(ArgumentHint hint) {
    final value = widget.controller.value;
    final text = value.text;
    final caret = value.selection.isValid
        ? value.selection.extentOffset.clamp(0, text.length)
        : text.length;
    final start = _argumentShift;
    final end = start + _argumentLine.length;
    if (end != caret || text.substring(start, end) != _argumentLine) {
      return; // the line changed under the rows; they no longer apply
    }
    final line = _arguments.apply(_argumentLine, hint);
    final next = text.replaceRange(start, end, line);
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + line.length),
    );
  }

  void _remove(ReferenceChip chip) {
    final next = removeChip(widget.controller.text, chip);
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Future<void> _chipMenu(
    BuildContext context,
    AppLocalizations l10n,
    ReferenceChip chip,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l10n.composer_reference_copy),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            ListTile(
              title: Text(l10n.composer_reference_remove),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: chip.value));
    } else if (action == 'remove') {
      _remove(chip);
    }
  }

  Widget _sessionRows(
    BuildContext context,
    AppLocalizations l10n,
    ActiveToken token,
    List<SessionMentionCandidate> sessions,
  ) {
    final c = NgColors.of(context);
    if (sessions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(
          l10n.ng_h1cr_no_matching_sessions,
          style: NgType.caption.copyWith(color: c.text3),
        ),
      );
    }
    return Column(
      children: [
        for (final session in sessions)
          ListTile(
            key: ValueKey('composer-session-${session.wireValue}'),
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: Icon(Icons.forum_outlined, size: 18, color: c.accentText),
            title: Text(
              session.displayTitle(
                untitledFallback: l10n.ng_h1cr_untitled_chat,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: _sessionSubtitle(session) == null
                ? null
                : Text(
                    _sessionSubtitle(session)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            onTap: () => _apply(
              token.start,
              token.end,
              widget.inlineChipsInEditor
                  ? formatSuggestionInsertForInlineChip(
                      '@session:${session.wireValue}',
                    )
                  : '${session.serializedRef} ',
            ),
          ),
      ],
    );
  }

  String? _sessionSubtitle(SessionMentionCandidate session) {
    final shortId = sessionRefFallbackLabel(session.wireValue);
    final agent = session.agentLabel;
    if (agent != null && agent.isNotEmpty) {
      return '$agent · $shortId';
    }
    return shortId;
  }

  Widget _rows(Iterable<(String, String, VoidCallback)> rows) {
    return Column(
      children: [
        for (final row in rows.take(8))
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            title: Text(row.$1, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: row.$2.isEmpty
                ? null
                : Text(row.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: row.$3,
          ),
      ],
    );
  }
}

/// One agent in the `@` list: its face (wearing its live halo), its name and
/// handle, what it is for, and its status in words.
class _MentionRow extends StatelessWidget {
  const _MentionRow({
    super.key,
    required this.bot,
    required this.board,
    required this.onTap,
  });

  static const double _face = 32;

  final MentionBot bot;
  final AgentActivityBoard board;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: board,
      builder: (context, _) {
        final activity = bot.activity(board);
        final picture = bot.picture;
        final face = picture != null
            ? AgentActivityHalo(
                activity: activity,
                size: _face,
                child: BotFace(
                  name: bot.name,
                  shape: 'circle',
                  image: picture,
                  size: _face,
                ),
              )
            : PantheonMedallion(
                god: pantheonGod(bot.pantheon.god) ?? pantheonGods.first,
                tone: bot.pantheon.tone,
                size: _face,
                activity: activity,
              );
        final subtitle = bot.subtitle;
        return ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 10),
          minLeadingWidth: _face,
          leading: SizedBox.square(
            dimension: _face + 4,
            child: Center(child: face),
          ),
          title: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: bot.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(
                  text: '  ${bot.insert}',
                  style: TextStyle(color: muted),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: subtitle.isEmpty
              ? null
              : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 112),
            child: _MentionStatus(activity: activity),
          ),
          onTap: onTap,
        );
      },
    );
  }
}

/// The agent's status in words, in its colour, shrinking to fit.
class _MentionStatus extends StatelessWidget {
  const _MentionStatus({required this.activity});

  final AgentActivity activity;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final (text, color, dot) = switch (activity) {
      AgentActivity.idle => (l10n.status_idle, c.text3, false),
      AgentActivity.working => (l10n.ng_agent_status_working, c.success, true),
      AgentActivity.waiting => (l10n.ng_agent_status_waiting, c.warning, true),
      AgentActivity.error => (l10n.ng_agent_status_error, c.danger, true),
    };
    return Row(
      key: ValueKey('agent-status-${activity.name}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: NgType.caption.copyWith(
              color: color,
              fontWeight: dot ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
