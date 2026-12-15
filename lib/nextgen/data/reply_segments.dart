// Per-message bubbles: an assistant turn seen as the messages it sent between
// tool calls.
//
// The turn stays one [NgAssistantItem] (read-aloud, regenerate, rewind,
// receipts, export, find and pins all key off it). Each tool call only
// remembers how much of the turn's text came before it
// ([NgTool.replyTextOffset]), live and on reload alike, and the view projects
// the turn into parts with [ngReplyParts] when the setting asks for it.
import 'chat_controller.dart';

/// One piece of a reply, in the order it happened: a message's text, or the
/// tool calls made between two messages.
class NgReplyPart {
  const NgReplyPart.message(String this.text, this.index) : tools = const [];
  const NgReplyPart.tools(this.tools) : text = null, index = -1;

  /// The message's own text (what its Copy copies); null for tool calls.
  final String? text;

  /// Which message of the turn this is (0 for the first); -1 for tools.
  final int index;

  /// The calls between the message before and the one after.
  final List<NgTool> tools;

  bool get isMessage => text != null;
}

final _leadingBlankLines = RegExp(r'^\s*\n');

/// [raw] without the blank lines a message boundary leaves around it, so a
/// live turn (whose messages run on) and a reloaded one (joined by a blank
/// line) give the same text. Indentation on the first line stays.
String ngReplyMessageText(String raw) =>
    raw.replaceFirst(_leadingBlankLines, '').trimRight();

/// [item] as its messages with the tool calls between them, in order.
/// Whitespace-only stretches between calls are not messages.
List<NgReplyPart> ngReplyParts(NgAssistantItem item) {
  final text = item.text;
  final parts = <NgReplyPart>[];
  var pending = <NgTool>[];
  var cursor = 0;
  var index = 0;
  void flushTools() {
    if (pending.isEmpty) return;
    parts.add(NgReplyPart.tools(pending));
    pending = <NgTool>[];
  }

  void message(String raw) {
    final body = ngReplyMessageText(raw);
    if (body.trim().isEmpty) return;
    flushTools();
    parts.add(NgReplyPart.message(body, index++));
  }

  for (final tool in item.tools) {
    final at = (tool.replyTextOffset ?? cursor).clamp(cursor, text.length);
    message(text.substring(cursor, at));
    cursor = at;
    pending.add(tool);
  }
  message(text.substring(cursor));
  flushTools();
  return parts;
}

/// How many separate messages [item] holds.
int ngReplyMessageCount(NgAssistantItem item) =>
    ngReplyParts(item).where((part) => part.isMessage).length;

final _anyWhitespace = RegExp(r'\s+');

/// A stable local name for [item]'s reply, or for its message [index] when
/// the reply is shown as separate messages: what a reaction is kept under.
/// Built from the text without whitespace, so the live turn and the same
/// turn reloaded from history (whose messages are joined differently) get
/// the same name. Two identical replies in one chat share a name.
String ngReactionId(NgAssistantItem item, [int? index]) {
  final body = item.text.replaceAll(_anyWhitespace, '');
  var a = 0x811c9dc5;
  var b = 0x01000193;
  for (final unit in body.codeUnits) {
    a = ((a ^ unit) * 0x01000193) & 0xffffffff;
    b = ((b + unit) * 0x0001003f) & 0xffffffff;
  }
  String hex(int v) => v.toRadixString(16).padLeft(8, '0');
  final turn = 'r1:${body.length}:${hex(a)}${hex(b)}';
  return index == null ? turn : '$turn:$index';
}

/// Keeps each call's place when a reply's text is rewritten from [old] to
/// [value]: places before the change stay, places after it move with the
/// text, places inside it go to its start. Appending (the streaming case)
/// moves nothing.
void ngRemapToolOffsets(List<NgTool> tools, String old, String value) {
  if (identical(old, value) || old == value) return;
  if (value.length >= old.length && value.startsWith(old)) return;
  final shortest = old.length < value.length ? old.length : value.length;
  var prefix = 0;
  while (prefix < shortest &&
      old.codeUnitAt(prefix) == value.codeUnitAt(prefix)) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < shortest - prefix &&
      old.codeUnitAt(old.length - 1 - suffix) ==
          value.codeUnitAt(value.length - 1 - suffix)) {
    suffix++;
  }
  final oldEnd = old.length - suffix;
  final delta = value.length - old.length;
  for (final tool in tools) {
    final at = tool.replyTextOffset;
    if (at == null || at <= prefix) continue;
    tool.replyTextOffset = at >= oldEnd ? at + delta : prefix;
  }
}
