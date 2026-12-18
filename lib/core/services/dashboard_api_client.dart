// The classic app's [ApiClient] surface served entirely by the dashboard.
//
// A single-login connection has no API-server key: everything the classic
// screens used to read from the API server on 8642 (session list, transcript,
// rename / pin / archive / delete, models, health) is answered by the same
// dashboard routes Hermes Desktop and Kyllene use
// (hermes_cli/web_routers/sessions.py), authenticated with the one sign-in.
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'connection_manager.dart';
import 'hermes_sign_in.dart';
import 'session_search_client.dart';
import '../models/session_timeline.dart';
import '../utils/session_sources.dart' as sources;

/// Thrown for API-server-only operations a dashboard can't perform.
class DashboardUnsupportedException implements Exception {
  final String operation;
  const DashboardUnsupportedException(this.operation);

  @override
  String toString() =>
      '$operation is not available on a single sign-in connection.';
}

/// A gateway refusal, with the gateway's own words when it gave any.
class DashboardRequestException implements Exception {
  final int statusCode;
  final String message;
  const DashboardRequestException(this.statusCode, this.message);

  @override
  String toString() => message;
}

/// Reads the human message out of a dashboard error body.
String dashboardErrorMessage(http.Response res) {
  try {
    final decoded = jsonDecode(res.body);
    if (decoded is Map) {
      final detail =
          decoded['detail'] ?? decoded['error'] ?? decoded['message'];
      if (detail is String && detail.trim().isNotEmpty) return detail.trim();
      if (detail is Map) {
        final inner = detail['message'] ?? detail['detail'] ?? detail['code'];
        if (inner is String && inner.trim().isNotEmpty) return inner.trim();
      }
    }
  } catch (_) {
    // Not JSON: fall through to the status.
  }
  return 'HTTP ${res.statusCode}';
}

Map<String, dynamic> _decodeMap(http.Response res) {
  final body = res.body.trim();
  if (body.isEmpty) return <String, dynamic>{};
  final decoded = jsonDecode(body);
  if (decoded is Map<String, dynamic>) return decoded;
  return {'data': decoded};
}

/// Stored-session writes the way the dashboard takes them: the row's
/// mutation snapshot is read first and named in the write, so the gateway
/// applies it once and only over the row as read. Older gateways lack the
/// snapshot route (a 404 "Not Found" / "No such API endpoint", or a non-JSON
/// reply) and get the write without identity. A write that lost a race is
/// re-read and sent once more, unless it carries a title.
class DashboardSessionWrites {
  DashboardSessionWrites(this._dashboard, {this._profile});

  final DashboardClient _dashboard;
  final String? _profile;
  static const _uuid = Uuid();

  Map<String, String>? get _profileQuery =>
      _profile == null ? null : {'profile': _profile};

  Future<({String requestId, int revision, int? generation})?> _identity(
    String sessionId,
  ) async {
    final res = await _dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/mutation-snapshot',
      queryParameters: _profileQuery,
    );
    final isJson = (res.headers['content-type'] ?? '').contains('json');
    if (res.statusCode == 404) {
      final message = dashboardErrorMessage(res);
      if (!isJson ||
          message == 'Not Found' ||
          message.startsWith('No such API endpoint')) {
        return null;
      }
      throw SessionNotFoundException(sessionId);
    }
    if (!isJson) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    final snapshot = _decodeMap(res);
    if (snapshot['exists'] == false) throw SessionNotFoundException(sessionId);
    final revision = snapshot['runtime_revision'];
    final generation = snapshot['runtime_generation'];
    return (
      requestId: _uuid.v4(),
      revision: revision is int ? revision : 0,
      generation: generation is int ? generation : null,
    );
  }

  static bool _lostRace(http.Response res) {
    if (res.statusCode != 409) return false;
    final body = res.body;
    return body.contains('revision_conflict') ||
        body.contains('stale_generation');
  }

  /// `PATCH /api/sessions/{id}` with any of title / archived / pinned /
  /// unread.
  Future<Map<String, dynamic>> patch(
    String sessionId,
    Map<String, dynamic> fields,
  ) async {
    final attempts = fields.containsKey('title') ? 1 : 2;
    http.Response? last;
    for (var i = 0; i < attempts; i++) {
      final identity = await _identity(sessionId);
      final res = await _dashboard.apiRequest(
        'PATCH',
        'sessions/${Uri.encodeComponent(sessionId)}',
        body: {
          ...fields,
          'profile': ?_profile,
          if (identity != null) ...{
            'request_id': identity.requestId,
            'expected_revision': identity.revision,
            'expected_generation': ?identity.generation,
          },
        },
      );
      last = res;
      if (res.statusCode >= 200 && res.statusCode < 300) return _decodeMap(res);
      if (res.statusCode == 404) throw SessionNotFoundException(sessionId);
      if (identity == null || !_lostRace(res)) break;
    }
    throw DashboardRequestException(
      last!.statusCode,
      _inWords(dashboardErrorMessage(last)),
    );
  }

  /// `DELETE /api/sessions/{id}`; an already-deleted session succeeds.
  Future<void> delete(String sessionId) async {
    for (var i = 0; i < 2; i++) {
      final ({String requestId, int revision, int? generation})? identity;
      try {
        identity = await _identity(sessionId);
      } on SessionNotFoundException {
        return;
      }
      final res = await _dashboard.apiRequest(
        'DELETE',
        'sessions/${Uri.encodeComponent(sessionId)}',
        queryParameters: {
          ...?_profileQuery,
          if (identity != null) ...{
            'request_id': identity.requestId,
            'expected_revision': '${identity.revision}',
            if (identity.generation != null)
              'expected_generation': '${identity.generation}',
          },
        },
      );
      if (res.statusCode == 404) return;
      if (res.statusCode >= 200 && res.statusCode < 300) return;
      if (identity == null || !_lostRace(res)) {
        throw DashboardRequestException(
          res.statusCode,
          _inWords(dashboardErrorMessage(res)),
        );
      }
    }
  }

  static String _inWords(String message) => switch (message) {
    'session_busy' =>
      'The chat is busy with a turn right now. Try again when it finishes.',
    'revision_conflict' ||
    'stale_generation' => 'The chat changed on another device. Try again.',
    _ => message,
  };
}

/// The classic [ApiClient] backed by the dashboard. Built by
/// [ApiClient.forConnection] for single-login connections.
class DashboardApiClient extends ApiClient {
  DashboardApiClient._(this.dashboard, this._profile, http.Client? httpClient)
    : _writes = DashboardSessionWrites(dashboard, profile: _profile),
      super(baseUrl: dashboard.baseUrl, apiKey: '', httpClient: httpClient);

  /// Shares an existing [DashboardClient] (and its sign-in) with this client.
  DashboardApiClient.withDashboard(DashboardClient dashboard, {String? profile})
    : this._(dashboard, profile, null);

  factory DashboardApiClient.fromConnection(
    SavedConnection connection, {
    http.Client? httpClient,
  }) {
    final profile = connection.gatewayProfile?.trim();
    return DashboardApiClient._(
      DashboardClient.fromConnection(connection, httpClient: httpClient),
      profile == null || profile.isEmpty ? null : profile,
      httpClient,
    );
  }

  final DashboardClient dashboard;
  final String? _profile;
  final DashboardSessionWrites _writes;

  bool _timelineRouteMissing = false;
  bool _messagesAroundRouteMissing = false;
  bool _fullMessageRouteMissing = false;

  /// False once the gateway returned a missing-route status for `/timeline`.
  bool get timelineSupported => !_timelineRouteMissing;

  /// False once the gateway returned a missing-route status for `/messages/around`.
  bool get messagesAroundSupported => !_messagesAroundRouteMissing;

  /// False once the gateway returned a missing-route status for `/messages/{id}`.
  bool get fullMessageSupported => !_fullMessageRouteMissing;

  static bool _isMissingRoute(http.Response res) {
    if (res.statusCode == 405 || res.statusCode == 501) return true;
    if (res.statusCode != 404) return false;
    final isJson = (res.headers['content-type'] ?? '').contains('json');
    if (!isJson) return true;
    final message = dashboardErrorMessage(res);
    return message == 'Not Found' ||
        message.startsWith('No such API endpoint') ||
        message == 'HTTP 404';
  }

  Map<String, String> get _profileQuery => {'profile': ?_profile};

  /// How many chats each profile of a multiplexed gateway holds, from the
  /// all-profiles list (`GET /api/profiles/sessions`). Deliberately ignores
  /// this connection's own profile: a request without `profile` is answered
  /// from the gateway's default store, which hides chats kept in another one.
  Future<Map<String, int>> profileSessionCounts() async {
    final res = await dashboard.apiRequest(
      'GET',
      'profiles/sessions',
      queryParameters: {'limit': '1'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    final totals = _decodeMap(res)['profile_totals'];
    if (totals is! Map) return const {};
    return {
      for (final e in totals.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
  }

  /// Profile names of a multiplexed gateway, from the authenticated
  /// `GET /api/profiles`. A gated gateway leaves them out of the unauthenticated
  /// status probe, so this is the only place to learn them after signing in.
  Future<List<String>> listProfiles() async {
    final res = await dashboard.apiRequest('GET', 'profiles');
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    final list = _decodeMap(res)['profiles'];
    if (list is! List) return const [];
    return [
      for (final p in list)
        if (p is Map && p['name'] is String && (p['name'] as String).isNotEmpty)
          p['name'] as String,
    ];
  }

  /// Reads only the selected profile's listing preference. A missing setting
  /// is off; a failed/unsupported read is unknown, so callers preserve the
  /// server's subagent admission instead of silently overriding it.
  Future<bool?> showSubagentSessions({String? profile}) async {
    try {
      final data = await _getMap(
        'config',
        query: {'profile': ?profile},
        timeout: const Duration(seconds: 3),
      );
      final sessions = data['sessions'];
      if (sessions == null) return false;
      if (sessions is! Map) return null;
      final value = sessions['show_subagents'];
      if (value is String) {
        return const {
          '1',
          'true',
          'yes',
          'on',
        }.contains(value.trim().toLowerCase());
      }
      return value == true || (value is num && value != 0);
    } catch (_) {
      return null;
    }
  }

  /// How many chats NextGen would list for each of [profiles]: the first page
  /// of the same list, minus cron and internal rows. All-profiles totals count
  /// automated runs too and cannot establish which profile has human chats.
  Future<Map<String, int>> visibleChatCounts(List<String> profiles) async {
    final counts = <String, int>{};
    for (final profile in profiles) {
      final showSubagents = await showSubagentSessions(profile: profile);
      final res = await dashboard.apiRequest(
        'GET',
        'sessions',
        queryParameters: {
          'profile': profile,
          'limit': '100',
          'order': 'recent',
          'archived': 'exclude',
          'exclude_sources': sources.kChatListingExcludedSources,
        },
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw DashboardRequestException(
          res.statusCode,
          dashboardErrorMessage(res),
        );
      }
      counts[profile] = (_decodeMap(res)['sessions'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Session.fromJson)
          .where(
            (s) =>
                !sources.isCronSession(s) &&
                !sources.isInternalListingSession(
                  s,
                  showSubagents: showSubagents,
                ),
          )
          .length;
    }
    return counts;
  }

  Future<Map<String, dynamic>> _getMap(
    String endpoint, {
    Map<String, String>? query,
    Duration timeout = ApiClient.requestTimeout,
  }) async {
    final res = await dashboard.apiRequest(
      'GET',
      endpoint,
      queryParameters: {..._profileQuery, ...?query},
      timeout: timeout,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    return _decodeMap(res);
  }

  @override
  Future<SessionListPage> getSessionsPage({
    int limit = 50,
    int offset = 0,
    String? title,
    String? excludeSources,
    bool Function()? maySendSearch,
    Duration timeout = ApiClient.requestTimeout,
  }) async {
    if (title != null && title.trim().isNotEmpty) {
      final hits = await SessionSearchClient.searchDashboard(
        dashboard,
        title,
        profile: _profile,
        limit: limit,
        maySend: maySendSearch,
        timeout: timeout,
      );
      return SessionListPage(
        sessions: [for (final hit in hits) hit.session],
        hasMore: false,
        searchExcerpts: {for (final hit in hits) hit.session.id: hit.snippet},
      );
    }
    final pageSize = limit.clamp(1, 100);
    final Map<String, dynamic> data;
    try {
      data = await _getMap(
        'sessions',
        query: {
          'limit': '$pageSize',
          'offset': '$offset',
          'order': 'recent',
          'archived': 'exclude',
          'exclude_sources': ?excludeSources,
        },
        timeout: timeout,
      );
    } on DashboardRequestException catch (e) {
      // A brand-new HERMES_HOME (such as a fresh desktop Local Hermes install)
      // has no state.db yet and replies 503 "Session store is not initialized"
      // until the first chat creates it. Corrupt/busy 503s still propagate.
      if (e.statusCode == 503 &&
          e.message.startsWith('Session store is not initialized')) {
        return const SessionListPage(sessions: [], hasMore: false);
      }
      rethrow;
    }
    final rows = (data['sessions'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Session.fromJson)
        .toList();
    final total = data['total'];
    return SessionListPage(
      sessions: rows,
      hasMore: total is int
          ? offset + rows.length < total
          : rows.length >= pageSize,
    );
  }

  @override
  Future<Map<String, dynamic>> getSession(String sessionId) async {
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}',
      queryParameters: _profileQuery,
    );
    // A missing proxy route, wrong prefix or unavailable endpoint is not
    // evidence that this session died. Require the session-specific verdict.
    if (res.statusCode == 404 && _sessionMissing(res, sessionId)) {
      throw SessionNotFoundException(sessionId);
    }
    if (res.statusCode != 200) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    final data = _decodeMap(res);
    final nested = data['session'];
    final row = nested is Map ? Map<String, dynamic>.from(nested) : data;
    row['archived'] = row['archived'] == true || row['archived'] == 1;
    if (row.containsKey('pinned')) {
      row['pinned'] = row['pinned'] == true || row['pinned'] == 1;
    }
    return row;
  }

  static bool _sessionMissing(http.Response res, String id) {
    try {
      final body = _decodeMap(res);
      final reason = body['error'] ?? body['detail'];
      if (body['session_id'] != null && body['session_id'] != id) return false;
      if (reason is Map) {
        if (reason['session_id'] != null && reason['session_id'] != id) {
          return false;
        }
        return reason['code'] == 'session_not_found';
      }
      return reason is String &&
          const {
            'session_not_found',
            'session not found',
          }.contains(reason.toLowerCase());
    } on FormatException {
      return false;
    }
  }

  @override
  Future<String> renameSession({
    required String sessionId,
    required String title,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be blank');
    }
    await _writes.patch(sessionId, {'title': trimmed});
    final saved = await getSession(sessionId);
    return (saved['title'] as String?)?.trim().isNotEmpty == true
        ? saved['title'] as String
        : trimmed;
  }

  @override
  Future<bool> setSessionArchived({
    required String sessionId,
    required bool archived,
    bool clearPin = false,
  }) async {
    await _writes.patch(sessionId, {
      'archived': archived,
      if (archived && clearPin) 'pinned': false,
    });
    final confirmed = await getSession(sessionId);
    if (confirmed['archived'] != archived) {
      throw const FormatException('Gateway archive read-back did not match');
    }
    return archived;
  }

  @override
  Future<bool> setSessionPinned({
    required String sessionId,
    required bool pinned,
  }) async {
    await _writes.patch(sessionId, {'pinned': pinned});
    final confirmed = await getSession(sessionId);
    if (confirmed.containsKey('pinned') && confirmed['pinned'] != pinned) {
      throw const FormatException('Gateway pin read-back did not match');
    }
    return pinned;
  }

  /// Sets the gateway's shared read state (`PATCH {unread}`), which Hermes
  /// Desktop and Kyllene read too.
  Future<void> setSessionUnread(String sessionId, {required bool unread}) =>
      _writes.patch(sessionId, {'unread': unread});

  /// The raw body of a transcript page, for callers that decode it off the
  /// UI thread (NextGen). Same query as [getMessages].
  Future<Uint8List> getMessagesBytes(
    String sessionId, {
    int? limit,
    int offset = 0,
    bool latest = false,
  }) async {
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/messages',
      queryParameters: {
        ..._profileQuery,
        if (limit != null) 'limit': '${limit.clamp(0, 500)}',
        if (offset != 0) 'offset': '$offset',
        if (latest || limit == null) 'order': 'latest',
        // History never draws inline images; skip multi-MB data URIs.
        'inline_images': 'false',
      },
      timeout: ApiClient.requestTimeout,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    return res.bodyBytes;
  }

  /// Prompt metadata across compacted history:
  /// `GET /api/sessions/{session_id}/timeline` (`sessions.py:1060`).
  ///
  /// Returns null without throwing on older gateways lacking this route (HTTP
  /// 404/405/501) or when the session is absent.
  Future<SessionTimelinePage?> getSessionTimeline(
    String sessionId, {
    int limit = ngTimelinePageLimit,
    int afterRowId = 0,
  }) async {
    if (_timelineRouteMissing) return null;
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/timeline',
      queryParameters: {
        ..._profileQuery,
        'limit': '${limit.clamp(1, ngTimelinePageLimit)}',
        if (afterRowId > 0) 'after_row_id': '$afterRowId',
      },
      timeout: ApiClient.requestTimeout,
    );
    if (_isMissingRoute(res)) {
      _timelineRouteMissing = true;
      return null;
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    return SessionTimelinePage.fromJson(_decodeMap(res));
  }

  /// Raw body of `GET /api/sessions/{session_id}/messages/around`
  /// (`sessions.py:1085`), so callers can decode large pages off the UI thread.
  ///
  /// Returns null without throwing on older gateways lacking this route or
  /// when the requested prompt row is not found.
  Future<Uint8List?> getMessagesAroundBytes(
    String sessionId, {
    required int rowId,
    int limit = ngMessagesAroundLimit,
    int? toolPreviewChars = ngToolOutputPreviewChars,
  }) async {
    if (_messagesAroundRouteMissing || rowId < 1) return null;
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/messages/around',
      queryParameters: {
        ..._profileQuery,
        'row_id': '$rowId',
        'limit': '${limit.clamp(1, ngMessagesAroundLimit)}',
        if (toolPreviewChars != null)
          'tool_preview_chars': '${toolPreviewChars.clamp(1, 65536)}',
      },
      timeout: ApiClient.requestTimeout,
    );
    if (_isMissingRoute(res)) {
      _messagesAroundRouteMissing = true;
      return null;
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    return res.bodyBytes;
  }

  /// Fetches one display-visible message row with its full, untruncated body:
  /// `GET /api/sessions/{session_id}/messages/{message_id}` (`sessions.py:1112`).
  ///
  /// Returns null without throwing on older gateways lacking this route or
  /// when the message is not found.
  Future<SessionFullMessage?> getSessionMessage(
    String sessionId,
    int messageId, {
    bool inlineImages = false,
  }) async {
    if (_fullMessageRouteMissing || messageId < 1) return null;
    final res = await dashboard.apiRequest(
      'GET',
      'sessions/${Uri.encodeComponent(sessionId)}/messages/$messageId',
      queryParameters: {
        ..._profileQuery,
        if (!inlineImages) 'inline_images': 'false',
      },
      timeout: ApiClient.requestTimeout,
    );
    if (_isMissingRoute(res)) {
      _fullMessageRouteMissing = true;
      return null;
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DashboardRequestException(
        res.statusCode,
        dashboardErrorMessage(res),
      );
    }
    return SessionFullMessage.fromJson(_decodeMap(res));
  }

  @override
  Future<List<Map<String, dynamic>>> getMessages(
    String sessionId, {
    int? limit,
    int offset = 0,
    bool latest = false,
  }) async {
    final data = await _getMap(
      'sessions/${Uri.encodeComponent(sessionId)}/messages',
      query: {
        if (limit != null) 'limit': '${limit.clamp(0, 500)}',
        if (offset != 0) 'offset': '$offset',
        if (latest || limit == null) 'order': 'latest',
      },
    );
    final list = data['messages'] ?? data['data'];
    return (list is List ? list : const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  @override
  Future<void> deleteSession(String sessionId) => _writes.delete(sessionId);

  @override
  Future<List<String>> getModels() async {
    try {
      final options = await dashboard.getModelOptions();
      final ids = <String>{};
      void collect(Object? value) {
        if (value is List) {
          for (final item in value) {
            if (item is String) ids.add(item);
            if (item is Map) {
              final id = item['id'] ?? item['model'] ?? item['name'];
              if (id is String) ids.add(id);
              collect(item['models']);
            }
          }
        }
      }

      collect(options['models']);
      collect(options['providers']);
      return ids.isEmpty ? ['hermes-agent'] : ids.toList();
    } catch (_) {
      return ['hermes-agent'];
    }
  }

  @override
  Future<ApiHealthCheckResult> checkHealth() async {
    final status = Uri.parse('${dashboard.baseUrl}/api/status');
    try {
      // Same transport as every other dashboard call (embedded Tailscale).
      final probe =
          await GatewayProbe(
            clientFactory: (_) => dashboard.createTransportClient(),
          ).probe(
            GatewayUrl.parse(dashboard.baseUrl),
            customHeaders: dashboard.customHeaders,
          );
      if (probe is! ProbeReachable) {
        return ApiHealthCheckResult.httpFailure(status, 503);
      }
      final sessions = Uri.parse('${dashboard.baseUrl}/api/sessions');
      final res = await dashboard.apiRequest(
        'GET',
        'sessions',
        queryParameters: {..._profileQuery, 'limit': '1'},
        timeout: const Duration(seconds: 8),
      );
      if (res.statusCode != 200) {
        return ApiHealthCheckResult.httpFailure(sessions, res.statusCode);
      }
      return ApiHealthCheckResult.success(sessions);
    } catch (_) {
      return ApiHealthCheckResult.networkFailure(status);
    }
  }

  static String _dashboardEndpoint(String endpoint) {
    var path = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    if (path.startsWith('v1/')) {
      throw DashboardUnsupportedException('The API-server route /$path');
    }
    if (path.startsWith('api/')) path = path.substring(4);
    return path;
  }

  @override
  Future<Map<String, dynamic>> apiGet(String endpoint) {
    final parsed = Uri.parse(_dashboardEndpoint(endpoint));
    return dashboard.apiGet(
      parsed.path,
      queryParameters: parsed.queryParameters.isEmpty
          ? null
          : parsed.queryParameters,
    );
  }

  @override
  Future<List<dynamic>> apiGetList(String endpoint) {
    final parsed = Uri.parse(_dashboardEndpoint(endpoint));
    return dashboard.apiGetList(
      parsed.path,
      queryParameters: parsed.queryParameters.isEmpty
          ? null
          : parsed.queryParameters,
    );
  }

  @override
  Future<Map<String, dynamic>> apiPost(
    String endpoint, {
    Map<String, dynamic>? body,
  }) => dashboard.apiPost(_dashboardEndpoint(endpoint), body: body);

  @override
  Future<void> apiDelete(String endpoint) =>
      dashboard.apiDelete(_dashboardEndpoint(endpoint));

  @override
  Future<void> respondToRunApproval({
    required String runId,
    required String choice,
    String? requestId,
    Object? executionGeneration,
    bool canonicalControl = false,
    bool Function()? isCurrent,
  }) async {
    throw const DashboardUnsupportedException('A REST run approval');
  }

  @override
  Future<Map<String, dynamic>> getModelInfo() => dashboard.getModelInfo();

  @override
  Future<Map<String, dynamic>> getModelOptions({bool explicitOnly = false}) =>
      dashboard.getModelOptions(explicitOnly: explicitOnly);

  @override
  Future<bool> confirmsExplicitModelOptions() =>
      dashboard.confirmsExplicitModelOptions();

  @override
  Future<Map<String, dynamic>> setSessionModel({
    required String sessionId,
    required String provider,
    required String model,
    bool createSessionIfMissing = false,
  }) async {
    // A dashboard chat switches its model on the live session (`config.set`
    // over /api/ws); there is no REST lock to write.
    throw const DashboardUnsupportedException('A REST model lock');
  }

  @override
  Future<List<Map<String, dynamic>>> getSkills() => dashboard.getSkills();

  @override
  Future<Map<String, dynamic>> setModel(
    String scope,
    String provider,
    String model,
  ) => dashboard.setModel(scope, provider, model);

  @override
  void close() {
    dashboard.close();
    super.close();
  }
}

/// The profile to select for a multiplexed gateway when [counts] (chats per
/// profile) show that only one non-default profile holds any chats; null when
/// the choice is not clear, so the server default stays.
String? profileOwningAllChats(Map<String, int> counts) {
  final owners = [
    for (final e in counts.entries)
      if (e.value > 0) e.key,
  ];
  if (owners.length != 1 || owners.single == 'default') return null;
  return owners.single;
}

/// The profile to select when [counts] (visible chats per profile) show that
/// the default profile has none and exactly one other profile has some; null
/// when the choice is not clear, so the server default stays.
String? profileHoldingVisibleChats(Map<String, int> counts) {
  if ((counts['default'] ?? 0) > 0) return null;
  final owners = [
    for (final e in counts.entries)
      if (e.key != 'default' && e.value > 0) e.key,
  ];
  return owners.length == 1 ? owners.single : null;
}
