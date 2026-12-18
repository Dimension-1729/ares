import 'dart:convert';

import '../../l10n/app_localizations.dart';
import '../l10n/service_strings.dart';
import 'connection_manager.dart';

/// All requests use the existing dashboard login/cookie/proxy/token ladder.
/// Subscriber keys come exclusively from the native connector, never VAPID.
class MobilePushApi {
  MobilePushApi(this.client, {this.localizations});
  final DashboardClient client;
  final AppLocalizations? localizations;
  AppLocalizations get strings => localizations ?? serviceStrings;
  static const prefix = 'plugins/mobile-push';

  static bool validIdentifier(Object? value, {int maxLength = 200}) =>
      value is String &&
      value.isNotEmpty &&
      value.length <= maxLength &&
      RegExp(r'[A-Za-z0-9_.:@-]+').stringMatch(value) == value;

  /// Missing scope is the legacy exact allowlist, never an implicit upgrade.
  static String sessionScope(Map<String, dynamic> state) {
    final rooms = state['group_rooms'];
    if (rooms != null &&
        (rooms is! List ||
            rooms.length > 128 ||
            rooms.toSet().length != rooms.length ||
            rooms.any((room) => !validIdentifier(room, maxLength: 128)) ||
            state['group_idle'] is! bool ||
            (state['group_idle'] == true && rooms.isEmpty))) {
      throw const FormatException('Invalid sealed room scope');
    }
    if (rooms == null && state.containsKey('group_idle')) {
      throw const FormatException('Invalid legacy room scope');
    }
    final scope = state['session_scope'] ?? 'explicit';
    final ids = state['sessions'];
    final valid =
        ids is List &&
        switch (scope) {
          'authorized' => ids.isEmpty,
          'explicit' =>
            ids.isNotEmpty && ids.length <= 128 && ids.every(validIdentifier),
          _ => false,
        };
    if (!valid) {
      throw const FormatException('Invalid sealed push session scope.');
    }
    return scope as String;
  }

  // Explicit on EVERY operation, including retries/revokes/event reads. Merely
  // constructing DashboardClient(gatewayProfile: ...) does not scope generic HTTP.
  Map<String, String> _query([Map<String, String> extra = const {}]) => {
    'profile': ?client.gatewayProfile,
    ...extra,
  };

  /// Validate every supplied token before deduplication; never trim/drop one.
  static List<String> validateSessionIds(
    List<String> sessions, {
    AppLocalizations? localizations,
  }) {
    if (sessions.isEmpty ||
        sessions.length > 128 ||
        sessions.any((id) => !validIdentifier(id))) {
      throw StateError(
        (localizations ?? serviceStrings).rel_svc_push_api_select_sessions,
      );
    }
    return sessions.toSet().toList();
  }

  Future<Map<String, dynamic>> capabilities({
    bool authorized = false,
    bool groups = false,
  }) async {
    final result = await client.apiGet(
      '$prefix/capabilities',
      queryParameters: _query(),
    );
    final key = result['vapid_public_key'];
    if (result['schema'] != 1 ||
        result['registration_fence'] != 1 ||
        result['enabled'] != true ||
        result['transports'] is! List ||
        !(result['transports'] as List).contains('webpush') ||
        key is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{87}$').hasMatch(key)) {
      throw FormatException(strings.rel_svc_push_api_unavailable);
    }
    final bytes = base64Url.decode(base64Url.normalize(key));
    if (bytes.length != 65 || bytes.first != 4) {
      throw FormatException(strings.rel_svc_push_api_invalid_vapid);
    }
    if (authorized &&
        (result['session_scope_modes'] is! List ||
            !(result['session_scope_modes'] as List).contains('authorized'))) {
      throw FormatException(strings.rel_svc_push_api_update_plugin);
    }
    if (groups) {
      final support = result['group_push'];
      if (support is! Map ||
          support['schema'] != 1 ||
          support['placement'] != 'profile' ||
          support['kinds'] is! List ||
          !(support['kinds'] as List).contains('group_message') ||
          !(support['kinds'] as List).contains('group_idle')) {
        throw FormatException(strings.rel_svc_push_api_update_plugin);
      }
    }
    return result;
  }

  /// Opt-in reply previews (docs/push-previews.md). Older companions omit the
  /// flag; their hints stay activity-only and the app shows an update note.
  static bool supportsPreviews(Map<String, dynamic> capabilities) {
    final support = capabilities['previews'];
    return support is Map &&
        support['schema'] == 1 &&
        support['kinds'] is List &&
        (support['kinds'] as List).contains('turn_done');
  }

  /// Per-generation server opt-in; a new generation always starts off.
  Future<void> setPreviews(
    String installation,
    int generation,
    bool previews,
  ) async {
    final response = await client.apiPost(
      '$prefix/registrations/${Uri.encodeComponent(installation)}/previews',
      queryParameters: _query(),
      body: {'generation': generation, 'previews': previews},
    );
    if (response['generation'] != generation ||
        response['previews'] != previews) {
      throw const FormatException('Preview choice not confirmed.');
    }
  }

  Future<void> groupAccess(String room) async {
    if (!validIdentifier(room, maxLength: 128)) {
      throw const FormatException('Invalid room');
    }
    final response = await client.apiGet(
      '$prefix/groups/${Uri.encodeComponent(room)}',
      queryParameters: _query(),
    );
    if (response['schema'] != 1 ||
        response['room_id'] != room ||
        response['placement'] != 'profile' ||
        response['allowed'] != true) {
      throw const FormatException('Room push access unavailable');
    }
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> state) async {
    final scope = sessionScope(state);
    return client.apiPut(
      '$prefix/registrations/${Uri.encodeComponent(state['installation'] as String)}',
      queryParameters: _query(),
      body: {
        if ((state['group_rooms'] as List? ?? []).isNotEmpty) ...{
          'group_rooms': state['group_rooms'],
          'group_idle': state['group_idle'],
        },
        'endpoint': state['endpoint'],
        'keys': state['keys'],
        'registration_nonce': state['nonce'],
        'registration_revision': state['revision'],
        'event_kinds': const [
          'turn_done',
          'turn_error',
          'input',
          'input_resolved',
        ],
        if (scope == 'authorized')
          'session_scope': 'authorized'
        else
          'session_ids': state['sessions'],
      },
    );
  }

  Future<Map<String, dynamic>> confirm(
    String installation,
    int generation,
    String challenge,
  ) => client.apiPost(
    '$prefix/registrations/${Uri.encodeComponent(installation)}/confirm',
    queryParameters: _query(),
    body: {'generation': generation, 'challenge': challenge},
  );
  Future<void> revoke(String installation) => client.apiDelete(
    '$prefix/registrations/${Uri.encodeComponent(installation)}',
    queryParameters: _query(),
  );

  Future<Map<String, dynamic>> events(
    String cursor, {
    Map<String, dynamic>? state,
  }) async {
    final authorized =
        state != null &&
        (sessionScope(state) == 'authorized' ||
            (state['group_rooms'] as List? ?? []).isNotEmpty);
    final installation = state?['installation'];
    final generation = state?['generation'];
    if (authorized &&
        (installation is! String || generation is! int || generation <= 0)) {
      throw const FormatException('Invalid push event authority.');
    }
    final response = await client.apiGet(
      '$prefix/events',
      queryParameters: _query({
        'after': cursor,
        'limit': '100',
        if (authorized) ...{
          'installation_id': installation as String,
          'generation': '$generation',
        },
      }),
    );
    // Every page is checked before accepting its first event.
    if (authorized &&
        (response['installation_id'] != installation ||
            response['generation'] is! int ||
            response['generation'] != generation ||
            response['session_scope'] != sessionScope(state))) {
      throw const FormatException('Push event authority mismatch.');
    }
    return response;
  }
}
