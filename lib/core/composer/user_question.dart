/// Whether [text] is an agent message asking the reader to respond.
///
/// A sentence counts when it is a question and addresses the reader
/// (`you`, `your`, `should I`, `can I`, and the same). A sentence that
/// tags another agent with `@` is for that agent, so it does not count.
/// Code spans are ignored, and so are the legacy mention annotations
/// Ares used to append to saved prompts.
library;

import 'agent_mentions.dart';

final _codeFence = RegExp(r'```[\s\S]*?```');
final _inlineCode = RegExp(r'`[^`\n]*`');
final _agentTag = RegExp(r'(^|[\s(\[{])@[A-Za-z0-9]');
final _asksReader = RegExp(
  "\\b(you|your|yours|yourself|you're|you’re|you'd|you’d|you'll|you’ll|should i|shall i|can i|may i|want me to)\\b",
  caseSensitive: false,
);

bool messageAsksTheUser(String text) {
  final prose = publicAgentMentionText(
    text.replaceAll(_codeFence, ' ').replaceAll(_inlineCode, ' '),
  );
  for (final raw in prose.split(RegExp(r'(?<=[.!?？])\s+|\n+'))) {
    final sentence = raw.trim();
    if (sentence.isEmpty) continue;
    if (!sentence.contains('?') && !sentence.contains('？')) continue;
    if (_agentTag.hasMatch(sentence)) continue;
    if (_asksReader.hasMatch(sentence)) return true;
  }
  return false;
}
