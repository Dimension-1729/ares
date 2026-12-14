// Session housekeeping over the existing authenticated [DashboardClient].
//
// Never creates a second HTTP client.
//
// Wire authority:
// - `hermes-agent/hermes_cli/web_routers/sessions.py`:
//   - `POST /api/sessions/bulk-delete` (lines 587-623)
//   - `POST /api/sessions/import` (lines 626-642)
//   - `GET /api/sessions/empty/count` (lines 645-650)
//   - `DELETE /api/sessions/empty` (lines 653-676)
//   - `GET /api/sessions/stats` (lines 679-700)
//   - `GET /api/sessions/{session_id}/export` (lines 1249-1281)
//   - `POST /api/sessions/prune` (lines 1284-1306; `_prune_sessions` 114-146)
// - `hermes-agent/hermes_cli/web_models.py`:
//   - `BulkDeleteSessions` (lines 301-303)
//   - `SessionImport` (lines 305-309)
//   - `SessionPrune` (lines 336-361)
// - `hermes-agent/hermes_cli/web_server_sessions.py`:
//   - `_mutate_session_request` (lines 263-313)
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'connection_manager.dart';
import 'dashboard_api_client.dart';
import 'profile_file_save.dart';

/// Raised when an older gateway lacks a session-housekeeping REST route
/// (HTTP 404/405 or HTML SPA fallback).
class SessionHousekeepingUnsupportedException implements Exception {
  const SessionHousekeepingUnsupportedException(this.route);
  final String route;

  @override
  String toString() => '$route is not supported by this gateway.';
}

/// Result of `GET /api/sessions/stats` (`sessions.py:679-700`).
@immutable
class SessionStoreStats {
  const SessionStoreStats({
    required this.total,
    required this.activeStore,
    required this.archived,
    required this.messages,
    required this.bySource,
  });

  final int total;
  final int activeStore;
  final int archived;
  final int messages;
  final Map<String, int> bySource;

  factory SessionStoreStats.fromJson(Map<String, dynamic> json) {
    final rawSources = json['by_source'];
    final bySource = <String, int>{};
    if (rawSources is Map) {
      for (final entry in rawSources.entries) {
        final value = entry.value;
        if (value is num) {
          bySource['${entry.key}'] = value.toInt();
        }
      }
    }
    return SessionStoreStats(
      total: _asInt(json['total']),
      activeStore: _asInt(json['active_store']),
      archived: _asInt(json['archived']),
      messages: _asInt(json['messages']),
      bySource: Map.unmodifiable(bySource),
    );
  }
}

/// Result of `POST /api/sessions/bulk-delete` (`sessions.py:587-623`).
@immutable
class BulkDeleteSessionsResult {
  const BulkDeleteSessionsResult({
    required this.deleted,
    required this.skippedActive,
  });

  final int deleted;
  final List<String> skippedActive;

  factory BulkDeleteSessionsResult.fromJson(Map<String, dynamic> json) {
    final rawSkipped = json['skipped_active'];
    return BulkDeleteSessionsResult(
      deleted: _asInt(json['deleted']),
      skippedActive: List.unmodifiable([
        if (rawSkipped is List)
          for (final item in rawSkipped)
            if (item != null && '$item'.isNotEmpty) '$item',
      ]),
    );
  }
}

/// Result of `DELETE /api/sessions/empty` (`sessions.py:653-676`).
@immutable
class DeleteEmptySessionsResult {
  const DeleteEmptySessionsResult({required this.deleted});

  final int deleted;

  factory DeleteEmptySessionsResult.fromJson(Map<String, dynamic> json) =>
      DeleteEmptySessionsResult(deleted: _asInt(json['deleted']));
}

/// Result of `POST /api/sessions/prune` with `dry_run: true`
/// (`sessions.py:122-137`).
@immutable
class PrunePreviewResult {
  const PrunePreviewResult({
    required this.matched,
    required this.skippedOpen,
    this.oldestLastActive,
    this.newestLastActive,
  });

  final int matched;
  final int skippedOpen;
  final double? oldestLastActive;
  final double? newestLastActive;

  factory PrunePreviewResult.fromJson(Map<String, dynamic> json) =>
      PrunePreviewResult(
        matched: _asInt(json['matched']),
        skippedOpen: _asInt(json['skipped_open']),
        oldestLastActive: _asDouble(json['oldest_last_active']),
        newestLastActive: _asDouble(json['newest_last_active']),
      );
}

/// Result of `POST /api/sessions/prune` with `dry_run: false`
/// (`sessions.py:146,1306`).
@immutable
class PruneSessionsResult {
  const PruneSessionsResult({required this.removed, required this.skippedOpen});

  final int removed;
  final int skippedOpen;

  factory PruneSessionsResult.fromJson(Map<String, dynamic> json) =>
      PruneSessionsResult(
        removed: _asInt(json['removed']),
        skippedOpen: _asInt(json['skipped_open']),
      );
}

/// Result of `POST /api/sessions/import` (`sessions.py:626-642`,
/// `web_server_sessions.py:300`).
@immutable
class SessionImportResult {
  const SessionImportResult({
    required this.imported,
    required this.skipped,
    required this.importedIds,
    required this.skippedIds,
    this.revision,
  });

  final int imported;
  final int skipped;
  final List<String> importedIds;
  final List<String> skippedIds;
  final int? revision;

  factory SessionImportResult.fromJson(Map<String, dynamic> json) {
    final rawImportedIds = json['imported_ids'];
    final rawSkippedIds = json['skipped_ids'];
    final rev = json['revision'];
    return SessionImportResult(
      imported: _asInt(json['imported']),
      skipped: _asInt(json['skipped']),
      importedIds: List.unmodifiable([
        if (rawImportedIds is List)
          for (final id in rawImportedIds)
            if (id != null && '$id'.isNotEmpty) '$id',
      ]),
      skippedIds: List.unmodifiable([
        if (rawSkippedIds is List)
          for (final id in rawSkippedIds)
            if (id != null && '$id'.isNotEmpty) '$id',
      ]),
      revision: rev is num ? rev.toInt() : null,
    );
  }
}

/// Parses a session JSON file into the `sessions` array expected by
/// `POST /api/sessions/import`.
///
/// Accepts:
/// - a single session object (direct output of `GET /api/sessions/{id}/export`),
/// - an envelope `{"sessions": [...]}`, or
/// - a top-level JSON array of session objects.
List<Map<String, dynamic>> parseSessionImportJson(String rawJson) {
  final decoded = jsonDecode(rawJson);
  List<dynamic> rawList;
  if (decoded is List) {
    rawList = decoded;
  } else if (decoded is Map) {
    final map = Map<String, dynamic>.from(decoded);
    if (map['sessions'] is List) {
      rawList = map['sessions'] as List;
    } else if (map.containsKey('id') || map.containsKey('messages')) {
      rawList = [map];
    } else {
      throw const FormatException('JSON object does not contain session data');
    }
  } else {
    throw const FormatException('Expected a JSON object or array');
  }
  final sessions = <Map<String, dynamic>>[];
  for (final item in rawList) {
    if (item is! Map) {
      throw const FormatException(
        'Each imported session must be a JSON object',
      );
    }
    sessions.add(Map<String, dynamic>.from(item));
  }
  if (sessions.isEmpty) {
    throw const FormatException('No sessions found in JSON');
  }
  return sessions;
}

/// Calls Hermes v1.0 session-housekeeping endpoints over an existing
/// [DashboardClient].
class SessionHousekeepingClient {
  SessionHousekeepingClient(
    this.dashboard, {
    String? profile,
    String Function()? newRequestId,
  }) : _profile = _normaliseProfile(profile),
       _newRequestId = newRequestId ?? const Uuid().v4;

  static const int bulkDeleteMaxIds = 500;

  final DashboardClient dashboard;
  final String? _profile;
  final String Function() _newRequestId;

  Map<String, String>? get _profileQuery =>
      _profile == null ? null : {'profile': _profile};

  /// `GET /api/sessions/stats`. Returns `null` on older gateways that lack
  /// this route (HTTP 404/405 or non-JSON SPA fallback).
  Future<SessionStoreStats?> getStats() async {
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/stats',
      queryParameters: _profileQuery,
    );
    if (_isMissingRoute(res)) return null;
    _requireSuccess(res);
    return SessionStoreStats.fromJson(_decodeJsonMap(res));
  }

  /// `GET /api/sessions/empty/count`. Returns `null` on older gateways that
  /// lack this route.
  Future<int?> countEmptySessions() async {
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/empty/count',
      queryParameters: _profileQuery,
    );
    if (_isMissingRoute(res)) return null;
    _requireSuccess(res);
    return _asInt(_decodeJsonMap(res)['count']);
  }

  /// `DELETE /api/sessions/empty`.
  Future<DeleteEmptySessionsResult> deleteEmptySessions() async {
    final res = await dashboard.apiRequest(
      'DELETE',
      'sessions/empty',
      queryParameters: _profileQuery,
    );
    if (_isMissingRoute(res)) {
      throw const SessionHousekeepingUnsupportedException(
        'DELETE /api/sessions/empty',
      );
    }
    _requireSuccess(res);
    return DeleteEmptySessionsResult.fromJson(_decodeJsonMap(res));
  }

  /// `POST /api/sessions/bulk-delete`. Chunks automatically to honour the
  /// server's 500-id cap (`sessions.py:603`).
  Future<BulkDeleteSessionsResult> bulkDeleteSessions(List<String> ids) async {
    final unique = <String>{
      for (final id in ids)
        if (id.trim().isNotEmpty) id.trim(),
    }.toList();
    if (unique.isEmpty) {
      return const BulkDeleteSessionsResult(deleted: 0, skippedActive: []);
    }
    var totalDeleted = 0;
    final skipped = <String>[];
    for (var i = 0; i < unique.length; i += bulkDeleteMaxIds) {
      final chunk = unique.sublist(
        i,
        i + bulkDeleteMaxIds > unique.length
            ? unique.length
            : i + bulkDeleteMaxIds,
      );
      final res = await dashboard.apiRequest(
        'POST',
        'sessions/bulk-delete',
        body: {'ids': chunk, if (_profile != null) 'profile': _profile},
      );
      if (_isMissingRoute(res)) {
        throw const SessionHousekeepingUnsupportedException(
          'POST /api/sessions/bulk-delete',
        );
      }
      _requireSuccess(res);
      final parsed = BulkDeleteSessionsResult.fromJson(_decodeJsonMap(res));
      totalDeleted += parsed.deleted;
      skipped.addAll(parsed.skippedActive);
    }
    return BulkDeleteSessionsResult(
      deleted: totalDeleted,
      skippedActive: List.unmodifiable(skipped),
    );
  }

  /// `POST /api/sessions/prune` with `dry_run: true`.
  Future<PrunePreviewResult> previewPrune({
    required double olderThanDays,
    bool includeArchived = false,
    String? source,
  }) async {
    if (olderThanDays < 1) {
      throw ArgumentError.value(olderThanDays, 'olderThanDays', 'must be >= 1');
    }
    final res = await dashboard.apiRequest(
      'POST',
      'sessions/prune',
      body: {
        'older_than_days': olderThanDays,
        'include_archived': includeArchived,
        'dry_run': true,
        if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
        if (_profile != null) 'profile': _profile,
      },
    );
    if (_isMissingRoute(res)) {
      throw const SessionHousekeepingUnsupportedException(
        'POST /api/sessions/prune',
      );
    }
    _requireSuccess(res);
    return PrunePreviewResult.fromJson(_decodeJsonMap(res));
  }

  /// `POST /api/sessions/prune` with `dry_run: false`.
  Future<PruneSessionsResult> pruneSessions({
    required double olderThanDays,
    bool includeArchived = false,
    String? source,
  }) async {
    if (olderThanDays < 1) {
      throw ArgumentError.value(olderThanDays, 'olderThanDays', 'must be >= 1');
    }
    final res = await dashboard.apiRequest(
      'POST',
      'sessions/prune',
      body: {
        'older_than_days': olderThanDays,
        'include_archived': includeArchived,
        'dry_run': false,
        if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
        if (_profile != null) 'profile': _profile,
      },
    );
    if (_isMissingRoute(res)) {
      throw const SessionHousekeepingUnsupportedException(
        'POST /api/sessions/prune',
      );
    }
    _requireSuccess(res);
    return PruneSessionsResult.fromJson(_decodeJsonMap(res));
  }

  /// `GET /api/sessions/{session_id}/export`. Returns the raw JSON export text.
  Future<String> exportSessionJson(String sessionId) async {
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/export',
      queryParameters: _profileQuery,
    );
    if (_isMissingRoute(res, allowSessionNotFound: true)) {
      throw const SessionHousekeepingUnsupportedException(
        'GET /api/sessions/{id}/export',
      );
    }
    _requireSuccess(res);
    // Validate that the server returned JSON rather than an HTML fallback.
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) {
      throw const FormatException('Unexpected session export payload');
    }
    return res.body;
  }

  /// `POST /api/sessions/import`.
  ///
  /// Reads the anchor session's mutation snapshot first so `expected_revision`
  /// matches the server's authority fence (`0` for a brand-new session).
  Future<SessionImportResult> importSessions(
    List<Map<String, dynamic>> sessions, {
    String? requestId,
  }) async {
    if (sessions.isEmpty) {
      throw ArgumentError.value(sessions, 'sessions', 'must not be empty');
    }
    final anchor = (sessions.first['id'] ?? '').toString().trim();
    final expectedRevision = await _anchorRevision(anchor);
    final res = await dashboard.apiRequest(
      'POST',
      'sessions/import',
      body: {
        'request_id': requestId ?? _newRequestId(),
        'expected_revision': expectedRevision,
        'sessions': sessions,
        if (_profile != null) 'profile': _profile,
      },
    );
    if (_isMissingRoute(res)) {
      throw const SessionHousekeepingUnsupportedException(
        'POST /api/sessions/import',
      );
    }
    _requireSuccess(res);
    return SessionImportResult.fromJson(_decodeJsonMap(res));
  }

  Future<int> _anchorRevision(String anchorId) async {
    if (anchorId.isEmpty) return 0;
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(anchorId)}/mutation-snapshot',
      queryParameters: _profileQuery,
    );
    if (res.statusCode == 404 || res.statusCode == 405) return 0;
    if (!_looksJson(res)) return 0;
    if (res.statusCode < 200 || res.statusCode >= 300) return 0;
    final data = _decodeJsonMap(res);
    if (data['exists'] == false) return 0;
    final rev = data['runtime_revision'];
    return rev is num ? rev.toInt() : 0;
  }

  static bool _looksJson(http.Response res) {
    final ct = (res.headers['content-type'] ?? '').toLowerCase();
    if (ct.contains('json')) return true;
    final trimmed = res.body.trimLeft();
    return trimmed.startsWith('{') || trimmed.startsWith('[');
  }

  static bool _isMissingRoute(
    http.Response res, {
    bool allowSessionNotFound = false,
  }) {
    if (res.statusCode == 405) return true;
    if (res.statusCode == 404) {
      if (!allowSessionNotFound) return true;
      if (!_looksJson(res)) return true;
      final msg = dashboardErrorMessage(res);
      return msg == 'Not Found' || msg.startsWith('No such API endpoint');
    }
    if (res.statusCode >= 200 && res.statusCode < 300 && !_looksJson(res)) {
      return true;
    }
    return false;
  }

  static void _requireSuccess(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
  }

  static Map<String, dynamic> _decodeJsonMap(http.Response res) {
    final decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const FormatException('Expected a JSON object');
  }

  static String? _normaliseProfile(String? profile) {
    final trimmed = profile?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

/// Saves an exported session JSON string to a file chosen by the person.
/// Returns `true` when saved, `false` when cancelled.
typedef SessionExportFileSaver =
    Future<bool> Function({
      required String title,
      required String filename,
      required String content,
    });

/// Picks a JSON file from disk and returns its UTF-8 text, or `null` if
/// cancelled.
typedef SessionImportFilePicker = Future<String?> Function();

/// Default cross-platform save dialog for session JSON exports.
Future<bool> defaultSaveSessionExportFile({
  required String title,
  required String filename,
  required String content,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(content));
  final path = await saveProfileFile(
    title: title,
    filename: filename,
    bytes: bytes,
    check: () {},
  );
  return path != null;
}

/// Default cross-platform file picker for session JSON imports.
Future<String?> defaultPickSessionImportFile() async {
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
    withData: true,
  );
  if (picked == null || picked.files.isEmpty) return null;
  final file = picked.files.first;
  if (file.bytes != null) {
    return utf8.decode(file.bytes!);
  }
  final path = file.path;
  if (path == null || path.isEmpty) return null;
  return File(path).readAsString();
}

int _asInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

double? _asDouble(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value');
