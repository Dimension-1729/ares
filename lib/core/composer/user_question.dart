/// Whether [text] is an agent message that needs the reader to respond.
///
/// A sentence counts when it is a question and addresses the reader
/// (`you`, `your`, `should I`, `can I`, and the same), or when it is a
/// decision or wait aimed at the reader (`your decision`, `decisions for
/// you`, `up to you`, `waiting on you`, `need your answer`, `your call`).
/// A sentence that tags another agent with `@` is for that agent, so it
/// does not count. "I made the decision for you" and "no action needed
/// from you" do not count. Code spans are ignored, and so are the legacy
/// mention annotations Ares used to append to saved prompts.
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
/// on them. These usually have no question mark. Phrases are ones that showed
/// up in the Pantheon room as well as the short forms (`waiting on you`).
final _needsReader = RegExp(
  r"\b("
  r"wait(?:ing|s)? (?:on|for) you"
  r"|decisions? for you"
  r"|your (?:decision|choice|approval|go-ahead|sign-off|say-so)"
  r"|up to you"
  r"|over to you"
  r"|(?:need|needs|needed) you to (?:decide|choose|pick|approve|confirm)"
  r"|(?:need|needs) your (?:decision|choice|approval|go-ahead|answer|input)"
  r"|for you to (?:decide|choose|pick|approve|confirm)"
  r"|yours to decide"
  r"|(?:holding|blocked|paused) (?:on|for) you"
  r"|need from you"
  r"|until you (?:answer|choose|decide|pick|confirm)"
  r"|the (?:choice|question|decision) is yours"
  r"|(?:can(?:not|'t)|cannot) be finished without you"
  r"|deferred to you"
  r")\b",
  caseSensitive: false,
);

/// The agent already chose, or is telling the reader they can ignore it.
final _notARequest = RegExp(
  r"\b(?:"
  r"(?:made|make|making|makes) (?:the |a |an )?decision for you"
  r"|no action needed"
  r"|don'?t need|don’t need"
  r"|doesn'?t need|doesn’t need"
  r"|didn'?t need|didn’t need"
  r")\b",
  caseSensitive: false,
);

/// "Your call." / "It's your call." even mid-sentence. "Your call stack"
/// is not a request, because `call` is not followed by punctuation.
final _yourCall = RegExp(
  r"(?:that(?:'s| is) |it(?:'s| is) )?your call[.!]",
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
    final question = sentence.contains('?') || sentence.contains('？');
    if (!question && _notARequest.hasMatch(sentence)) continue;
    final asks = question && _asksReader.hasMatch(sentence);
    if (asks ||
        _needsReader.hasMatch(sentence) ||
        _yourCall.hasMatch(sentence)) {
      return true;
    }
  }
  return false;
}
