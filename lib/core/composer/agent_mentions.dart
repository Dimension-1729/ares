/// Ordinary-chat mention tokenisation and exact local roster resolution.
/// New sends use explicit client-owned bot turns; the legacy annotation helper
/// remains for decoding and regression coverage of previously saved prompts.
library;

class AgentMentionResolutionException implements Exception {
  const AgentMentionResolutionException();
}

String publicAgentMentionText(String text) {
  const marker =
      '\n\n[@mentions resolved from the Bot Mode roster — the user is referring to: ';
  const ending =
      'If this session has no message_agent tool, agent messaging is unavailable here — say so.]';
  final start = text.lastIndexOf(marker);
  if (start >= 0 && text.endsWith(ending)) return text.substring(0, start);
  const explicitMarker = '\n\n[Ares inline bot turns: ';
  const explicitEnd = 'Their replies appear separately in this chat.]';
  final explicitStart = text.lastIndexOf(explicitMarker);
  return explicitStart >= 0 && text.endsWith(explicitEnd)
      ? text.substring(0, explicitStart)
      : text;
}

class AgentMentionToken {
  const AgentMentionToken(this.start, this.end, this.handle);
  final int start;
  final int end;
  final String handle;
}

Iterable<AgentMentionToken> agentMentionTokens(String text) sync* {
  final code = RegExp(r'```[\s\S]*?```|`[^`\n]*`').allMatches(text).toList();
  for (final m in RegExp(
    r'(^|[\s(\[{])@([a-zA-Z0-9][a-zA-Z0-9_.:-]*)',
  ).allMatches(text)) {
    final start = m.start + m.group(1)!.length;
    if (code.any((c) => start >= c.start && start < c.end)) continue;
    // Never treat a qualified/foreign identity or an email as a local tag.
    if (m.end < text.length && text[m.end] == '@') continue;
    yield AgentMentionToken(start, m.end, m.group(2)!);
  }
}

List<Map<String, dynamic>> resolveAgentMentionProfiles(
  String text,
  Map<String, dynamic> roster, {
  String? activeProfile,
}) {
  final raw = roster['profiles'];
  if (raw is! List) throw const FormatException('Invalid agent roster');
  final rows = raw
      .whereType<Map>()
      .where((r) => r['remoteSource'] != true && r['connectionId'] == null)
      .toList();
  final hermesTaken = rows.any((r) => r['name'] == 'hermes');
  final byHandle = <String, Map?>{};
  for (final row in rows) {
    final name = row['name'];
    if (name is! String ||
        !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_-]*$').hasMatch(name)) {
      continue;
    }
    final handle = name == 'default' && !hermesTaken ? 'hermes' : name;
    for (final form in {name.toLowerCase(), handle.toLowerCase()}) {
      if (byHandle.containsKey(form)) {
        byHandle[form] = null;
      } else {
        byHandle[form] = row;
      }
    }
  }
  final seen = <String>{};
  final resolved = <Map<String, dynamic>>[];
  for (final token in agentMentionTokens(text)) {
    final row = byHandle[token.handle.toLowerCase()];
    final name = row?['name'];
    if (name is! String || name == activeProfile || !seen.add(name)) continue;
    resolved.add(Map<String, dynamic>.from(row!));
  }
  return resolved;
}

/// Legacy annotation decoder/contract, retained for old saved prompts.
String identifyAgentMentions(
  String text,
  Map<String, dynamic> roster, {
  String? activeProfile,
}) {
  final rows = resolveAgentMentionProfiles(
    text,
    roster,
    activeProfile: activeProfile,
  );
  final hermesTaken = (roster['profiles'] as List).whereType<Map>().any(
    (r) => r['name'] == 'hermes',
  );
  final lines = <String>[];
  for (final row in rows) {
    final name = row['name'] as String;
    final handle = name == 'default' && !hermesTaken ? 'hermes' : name;
    lines.add(
      '@$handle = agent profile "$name" (message_agent target: "$handle")',
    );
  }
  if (lines.isEmpty) return text;
  return '$text\n\n[@mentions resolved from the Bot Mode roster — the user is referring to: ${lines.join('; ')}. If they want one of these agents contacted, compose your own message and send it with your message_agent tool; never forward the user’s text verbatim. If this session has no message_agent tool, agent messaging is unavailable here — say so.]';
}
