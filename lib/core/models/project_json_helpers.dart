import 'session.dart';

/// Returns [value] trimmed if non-empty, otherwise `null`.
String? jsonTrimmedString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Coerces numeric JSON values to `int` when possible.
int? jsonInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

/// Coerces numeric JSON values to `double` when possible.
double? jsonDouble(Object? value) => value is num ? value.toDouble() : null;

/// Decodes a list of project-scoped session rows, skipping any entry without
/// a non-blank id and ignoring fixed `is_active` placeholders.
List<Session> parseProjectSessions(Object? raw) {
  if (raw is! List) return const [];
  final sessions = <Session>[];
  for (final entry in raw.whereType<Map>()) {
    final row = Map<String, dynamic>.from(entry);
    if (jsonTrimmedString(row['id']) == null) continue;
    sessions.add(Session.fromJson(row, ignoreIsActive: true));
  }
  return List.unmodifiable(sessions);
}
