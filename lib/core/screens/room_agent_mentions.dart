import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../widgets/slash_command_highlight.dart';
import '../services/remote_workspace.dart';
import 'room_conversation_widgets.dart';
import '../../nextgen/ui/composer_primitives.dart';
import '../../nextgen/theme/nextgen_theme.dart';

/// A cursor-local token. Offsets use the controller's UTF-16 coordinates.
class RoomMentionToken {
  const RoomMentionToken(this.start, this.end, this.query);
  final int start;
  final int end;
  final String query;
}

final _handle = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]*$');
final _tokenChar = RegExp(r'[A-Za-z0-9._:\-\u0080-\uFFFF]');

RoomMentionToken? activeRoomMention(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid ||
      !selection.isCollapsed ||
      selection.extentOffset > value.text.length) {
    return null;
  }
  // IMEs also compose ordinary Latin handles. Reading/filtering must not hide
  // suggestions or mutate that region; only an explicit selection commits it.
  final text = value.text;
  final caret = selection.extentOffset;
  var start = caret;
  while (start > 0 && _tokenChar.hasMatch(text[start - 1])) {
    start--;
  }
  if (start == 0 || text[start - 1] != '@') return null;
  start--;
  // Do not offer completion inside emails, words, escapes or doubled @.
  if (start > 0 && !RegExp(r'[\s(\[\{]').hasMatch(text[start - 1])) {
    return null;
  }
  var end = caret;
  while (end < text.length && _tokenChar.hasMatch(text[end])) {
    end++;
  }
  return RoomMentionToken(start, end, text.substring(start + 1, caret));
}

List<RoomMember> roomMentionMatches(
  List<RoomMember> members,
  RoomMentionToken token,
) {
  final query = token.query.toLowerCase();
  // Never derive routing handles from a profile or title. Older rooms without
  // canonical handles cannot safely offer completion.
  return members
      .where(
        (member) =>
            _handle.hasMatch(member.handle) &&
            (member.handle.toLowerCase().contains(query) ||
                member.title.toLowerCase().contains(query)),
      )
      .toList();
}

TextEditingValue replaceRoomMention(
  TextEditingValue value,
  RoomMentionToken token,
  String handle,
) {
  final suffix = value.text.substring(token.end);
  final separator = suffix.isEmpty || !RegExp(r'^\s').hasMatch(suffix)
      ? ' '
      : '';
  final insert = '@$handle$separator';
  return TextEditingValue(
    text: value.text.replaceRange(token.start, token.end, insert),
    selection: TextSelection.collapsed(
      offset:
          token.start +
          insert.length +
          (separator.isEmpty && suffix.startsWith(' ') ? 1 : 0),
    ),
  );
}

/// Lives inside the pinned composer's scroll area; Send remains outside it.
class RoomMentionInput extends StatefulWidget {
  const RoomMentionInput({
    super.key,
    required this.controller,
    required this.enabled,
    required this.canMention,
    required this.isCurrent,
    required this.presentation,
    required this.pickerHeight,
    this.focusNode,
    this.readOnly = false,
  });
  final TextEditingController controller;
  final bool enabled;
  final bool canMention;
  final bool Function() isCurrent;
  final RoomConversationPresentation presentation;
  final double pickerHeight;
  final FocusNode? focusNode;
  final bool readOnly;

  @override
  State<RoomMentionInput> createState() => _RoomMentionInputState();
}

class _RoomMentionInputState extends State<RoomMentionInput> {
  late final _focus = widget.focusNode ?? FocusNode();
  final _completedHandles = <String>{};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.removeListener(_changed);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller is SlashCommandHighlightController) {
      controller.mentionResolver = (handle) => widget.presentation.room.members
          .any((member) => member.handle.toLowerCase() == handle.toLowerCase());
    }
    final value = widget.controller.value;
    final token = activeRoomMention(value);
    final completed =
        token != null &&
        _completedHandles.contains(
          value.text.substring(token.start + 1, token.end),
        );
    final matches =
        widget.enabled &&
            widget.canMention &&
            _focus.hasFocus &&
            token != null &&
            !completed
        ? roomMentionMatches(widget.presentation.room.members, token)
        : const <RoomMember>[];
    return TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('room-message-input'),
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            minLines: 1,
            maxLines: 3,
            maxLength: 65536,
            style: NgType.body.copyWith(color: NgColors.of(context).text),
            textCapitalization: TextCapitalization.sentences,
            decoration: ngComposerInputDecoration(
              context,
              context.sharedL10n.ng_bots_room_hint,
            ),
          ),
          if (matches.isNotEmpty)
            ConstrainedBox(
              key: const Key('room-mention-picker'),
              constraints: BoxConstraints(maxHeight: widget.pickerHeight),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: matches.length,
                itemBuilder: (context, index) {
                  final member = matches[index];
                  final room = widget.presentation.room;
                  return Focus(
                    canRequestFocus: false,
                    descendantsAreFocusable: false,
                    child: ListTile(
                      key: ValueKey('room-mention-${member.memberId}'),
                      leading: widget.presentation.face(
                        context,
                        member,
                        size: 28,
                      ),
                      title: Text(
                        member.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '@${member.handle}',
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        // A queued pointer callback must not cross a room/owner
                        // replacement or insert against a changed cursor/draft.
                        if (!mounted ||
                            !widget.isCurrent() ||
                            !widget.enabled ||
                            !widget.canMention ||
                            !identical(room, widget.presentation.room) ||
                            widget.controller.value != value ||
                            !widget.presentation.room.members.contains(
                              member,
                            )) {
                          return;
                        }
                        final next = replaceRoomMention(
                          value,
                          token!,
                          member.handle,
                        );
                        _completedHandles.add(member.handle);
                        widget.controller.value = next;
                        _focus.requestFocus();
                      },
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
