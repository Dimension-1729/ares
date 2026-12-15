/// Whether [text] is an agent message that needs the reader to respond.
///
/// A sentence counts when it is a question and addresses the reader
/// (`you`, `your`, `should I`, `can I`, and the same), or when it is a
/// decision or wait aimed at the reader (`your decision`, `up to you`,
/// `waiting on you`). A sentence that tags another agent with `@` is for
/// that agent, so it does not count. Code spans are ignored, and so are
/// the legacy mention annotations Ares used to append to saved prompts.
library;

import 'agent_mentions.dart';

final _codeFence = RegExp(r'```[\s\S]*?```');
final _inlineCode = RegExp(r'`[^`\n]*`');
final _agentTag = RegExp(r'(^|[\s(\[{])@[A-Za-z0-9]');
final _asksReader = RegExp(
  "\\b(you|your|yours|yourself|you're|you’re|you'd|you’d|you'll|you’ll|should i|shall i|can i|may i|want me to)\\b",
  caseSensitive: false,
);

/// Statements that hand a decision to the reader, or say the agent is waiting
/// on them. These usually have no question mark.
final _needsReader = RegExp(
  r"\b("
  r"wait(?:ing|s)? (?:on|for) you"
  r"|decision for you"
  r"|your (?:decision|choice|approval|go-ahead|sign-off)"
  r"|up to you"
  r"|over to you"
  r"|(?:need|needs|needed) you to (?:decide|choose|pick|approve|confirm)"
  r"|(?:need|needs) your (?:decision|choice|approval|go-ahead)"
  r"|for you to (?:decide|choose|pick|approve|confirm)"
  r"|yours to decide"
  r"|(?:holding|blocked|paused) (?:on|for) you"
  r")\b",
  caseSensitive: false,
);

/// The agent already chose. "I made the decision for you" is not a request.
final _decidedForReader = RegExp(
  r"\b(?:made|make|making|makes) (?:the |a |an )?decision for you\b",
  caseSensitive: false,
);

/// "Your call." / "It's your call." A longer sentence that merely contains
/// those words ("your call stack") is not a request.
final _yourCall = RegExp(
  r"^(?:that(?:'s| is) |it(?:'s| is) )?your call[.!]$",
  caseSensitive: false,
);

bool messageAsksTheUser(String text) {
  final prose = publicAgentMentionText(
    text.replaceAll(_codeFence, ' ').replaceAll(_inlineCode, ' '),
  );
  for (final raw in prose.split(RegExp(r'(?<=[.!?？])\s+|\n+'))) {
    final sentence = raw.trim();
    if (sentence.isEmpty) continue;
    if (_agentTag.hasMatch(sentence)) continue;
    if (_decidedForReader.hasMatch(sentence)) continue;
    final asks =
        (sentence.contains('?') || sentence.contains('\uFF1F')) &&
        _asksReader.hasMatch(sentence);
    if (asks ||
        _needsReader.hasMatch(sentence) ||
        _yourCall.hasMatch(sentence)) {
      return true;
    }
  }
  return false;
}
