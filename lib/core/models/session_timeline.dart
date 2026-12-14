// Wire models for Hermes Agent v1.0.0 stored-transcript REST endpoints:
// - GET /api/sessions/{session_id}/timeline
// - GET /api/sessions/{session_id}/messages/around
// - GET /api/sessions/{session_id}/messages/{message_id}
//
// Authority:
// - hermes-agent/hermes_cli/web_routers/sessions.py:1060,1085,1112
// - hermes-agent/persistence/conversation/messages.py:1072-1140

/// Opt-in preview size (characters) for generic tool outputs on paged reads.
/// Matches Desktop's `TOOL_OUTPUT_PREVIEW_CHARS` in `apps/desktop/src/api/sessions.ts`.
const ngToolOutputPreviewChars = 2048;

/// Maximum prompt entries requested per `/timeline` page (`sessions.py:1063`).
const ngTimelinePageLimit = 500;

/// Maximum rows requested per `/messages/around` page (`sessions.py:1088`).
const ngMessagesAroundLimit = 120;

/// One human prompt entry returned by `GET /api/sessions/{id}/timeline`.
class SessionTimelineEntry {
  final int rowId;
  final String preview;
  final double? timestamp;

  const SessionTimelineEntry({
    required this.rowId,
    required this.preview,
    this.timestamp,
  });

  factory SessionTimelineEntry.fromJson(Map<String, dynamic> json) {
    final rawRowId = json['row_id'];
    final rowId = rawRowId is int
        ? rawRowId
        : (rawRowId is num ? rawRowId.toInt() : 0);
    final rawTs = json['timestamp'];
    return SessionTimelineEntry(
      rowId: rowId,
      preview: json['preview']?.toString() ?? '',
      timestamp: rawTs is num ? rawTs.toDouble() : null,
    );
  }
}

/// Response from `GET /api/sessions/{id}/timeline` (`sessions.py:1075-1080`).
class SessionTimelinePage {
  final String sessionId;
  final String? profile;
  final List<SessionTimelineEntry> entries;
  final int limit;
  final int afterRowId;
  final int returned;
  final int total;
  final bool hasMore;
  final int? nextCursor;

  const SessionTimelinePage({
    required this.sessionId,
    required this.profile,
    required this.entries,
    required this.limit,
    required this.afterRowId,
    required this.returned,
    required this.total,
    required this.hasMore,
    required this.nextCursor,
  });

  factory SessionTimelinePage.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    final entries = <SessionTimelineEntry>[
      if (rawEntries is List)
        for (final item in rawEntries)
          if (item is Map)
            SessionTimelineEntry.fromJson(Map<String, dynamic>.from(item)),
    ];
    final pagination = json['pagination'] is Map
        ? Map<String, dynamic>.from(json['pagination'] as Map)
        : const <String, dynamic>{};
    int asInt(Object? value, int fallback) =>
        value is int ? value : (value is num ? value.toInt() : fallback);
    final rawNext = pagination['next_cursor'];
    return SessionTimelinePage(
      sessionId: json['session_id']?.toString() ?? '',
      profile: json['profile']?.toString(),
      entries: entries,
      limit: asInt(pagination['limit'], ngTimelinePageLimit),
      afterRowId: asInt(pagination['after_row_id'], 0),
      returned: asInt(pagination['returned'], entries.length),
      total: asInt(pagination['total'], entries.length),
      hasMore: pagination['has_more'] == true,
      nextCursor: rawNext is int
          ? rawNext
          : (rawNext is num ? rawNext.toInt() : null),
    );
  }
}

/// Response from `GET /api/sessions/{id}/messages/around` (`sessions.py:1100-1104`).
class SessionMessagesAroundPage {
  final String sessionId;
  final String? profile;
  final List<Map<String, dynamic>> messages;
  final int rowId;
  final int limit;
  final int returned;
  final String order;
  final int offset;
  final int total;
  final bool hasOlder;
  final bool hasNewer;

  const SessionMessagesAroundPage({
    required this.sessionId,
    required this.profile,
    required this.messages,
    required this.rowId,
    required this.limit,
    required this.returned,
    required this.order,
    required this.offset,
    required this.total,
    required this.hasOlder,
    required this.hasNewer,
  });

  factory SessionMessagesAroundPage.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'];
    final messages = <Map<String, dynamic>>[
      if (rawMessages is List)
        for (final row in rawMessages)
          if (row is Map) Map<String, dynamic>.from(row),
    ];
    final pagination = json['pagination'] is Map
        ? Map<String, dynamic>.from(json['pagination'] as Map)
        : const <String, dynamic>{};
    int asInt(Object? value, int fallback) =>
        value is int ? value : (value is num ? value.toInt() : fallback);
    return SessionMessagesAroundPage(
      sessionId: json['session_id']?.toString() ?? '',
      profile: json['profile']?.toString(),
      messages: messages,
      rowId: asInt(pagination['row_id'], 0),
      limit: asInt(pagination['limit'], ngMessagesAroundLimit),
      returned: asInt(pagination['returned'], messages.length),
      order: pagination['order']?.toString() ?? 'oldest',
      offset: asInt(pagination['offset'], 0),
      total: asInt(pagination['total'], messages.length),
      hasOlder: pagination['has_older'] == true,
      hasNewer: pagination['has_newer'] == true,
    );
  }
}

/// Response from `GET /api/sessions/{id}/messages/{message_id}` (`sessions.py:1142-1146`).
class SessionFullMessage {
  final String sessionId;
  final String? profile;
  final Map<String, dynamic> message;

  const SessionFullMessage({
    required this.sessionId,
    required this.profile,
    required this.message,
  });

  factory SessionFullMessage.fromJson(Map<String, dynamic> json) {
    final raw = json['message'];
    return SessionFullMessage(
      sessionId: json['session_id']?.toString() ?? '',
      profile: json['profile']?.toString(),
      message: raw is Map ? Map<String, dynamic>.from(raw) : const {},
    );
  }
}

/// Human-readable byte length for truncated message previews (e.g. `48.9 KB`, `1.2 MB`).
/// Matches Desktop's `formatToolOutputBytes` in `store/tool-output-expansion.ts`.
String? formatTruncatedBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb >= 100 ? kb.round() : kb.toStringAsFixed(1)} KB';
  }
  final mb = kb / 1024;
  return '${mb >= 100 ? mb.round() : mb.toStringAsFixed(1)} MB';
}
