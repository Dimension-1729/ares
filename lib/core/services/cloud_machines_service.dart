// Gateway-backed Hermes Cloud machines and agent lifecycle client.
//
// Wire contracts:
//   - hermes-agent/hermes_cli/web_routers/cloud.py
//   - hermes-agent/hermes_cli/cloud_agents/machines.py
//   - hermes-agent/hermes_cli/cloud_agents/portal.py
//   - hermes-agent/hermes_cli/cloud_agents/passes.py
//   - hermes-agent/hermes_cli/web_models.py (CloudMachinesRefresh,
//     CloudAgentTokenRequest)
//   - hermes-agent/apps/desktop/src/lib/cloud-machines-client.ts
//   - hermes-agent/apps/desktop/electron/portal-oauth.ts
//
// Reuses the authenticated DashboardClient the caller already owns; never
// dials a separate socket or forwards gateway custom headers to a discovered
// Cloud machine. Never triggers automatic starts when listing or reconnecting.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'connection_manager.dart';
import 'hermes_sign_in.dart';

/// Matches `hermes_cli/cloud_agents/portal.py::_AGENT_ID`.
final RegExp _cloudAgentIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Matches `apps/desktop/src/lib/cloud-machines-client.ts::ROUTE_MISSING_CODE`.
const cloudRouteMissingCode = 'route_missing';

/// Matches `apps/desktop/src/app/settings/cloud-machines-panel.tsx::SCOPE_REQUIRED`.
const cloudScopeRequiredCode = 'cloud_scope_required';

/// Default fallback TTL when a token response omits `expires_in` and the
/// token is not a readable JWT (`portal-oauth.ts:38`).
const _fallbackTokenTtlSeconds = 300;

/// Conservative rate-limit backoff bounds (`portal-oauth.ts:181-182`).
const _defaultRetryAfterSeconds = 60;
const _maxRetryAfterSeconds = 15 * 60;

/// Lifecycle state buckets (`cloud-machines-state.ts:92-110`).
enum CloudMachineStatusKind {
  running,
  sleeping,
  starting,
  stopped,
  error,
  unknown,
}

/// Validates a Cloud machine dashboard URL.
///
/// Mirrors `cloud-agent-auth.ts::cloudDashboardUrlAllowed` and Ares's strict
/// URL hygiene: `https://` everywhere, `http://` only on loopback (for local
/// development and tests), and never userinfo, query, fragment or path
/// traversal.
Uri? parseAllowedCloudDashboardUrl(Object? raw) {
  if (raw is! String) return null;
  final text = raw.trim();
  if (text.isEmpty || text.length > 2048) return null;
  if (RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(text)) {
    return null;
  }
  final uri = Uri.tryParse(text);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  final loopback = host == '127.0.0.1' || host == 'localhost' || host == '::1';
  if (scheme != 'https' && !(scheme == 'http' && loopback)) return null;
  if (uri.userInfo.isNotEmpty ||
      uri.authority.contains('@') ||
      uri.hasQuery ||
      uri.hasFragment ||
      text.contains('\\') ||
      text.contains('%') ||
      text.split('/').any((segment) => segment == '.' || segment == '..')) {
    return null;
  }
  return uri;
}

/// Normalises a Cloud dashboard URL for equality comparisons.
String? canonicalCloudDashboardUrl(Object? raw) {
  final uri = parseAllowedCloudDashboardUrl(raw);
  if (uri == null) return null;
  return GatewayUrl.tryParse(uri.toString())?.canonical;
}

/// Validates a Cloud agent id before building any route path.
String checkedCloudAgentId(String agentId) {
  final trimmed = agentId.trim();
  if (!_cloudAgentIdPattern.hasMatch(trimmed)) {
    throw const CloudMachinesException(
      code: 'invalid_agent_id',
      statusCode: 400,
      message: 'Not a Hermes Cloud agent id.',
    );
  }
  return trimmed;
}

/// Error returned by a gateway `/api/cloud/*` route.
///
/// Never carries tokens or raw credentials in [message] or [toString].
class CloudMachinesException implements Exception {
  final String code;
  final int statusCode;
  final String message;
  final double? minBalanceUsd;
  final int? retryAfterSeconds;

  const CloudMachinesException({
    required this.code,
    required this.statusCode,
    required this.message,
    this.minBalanceUsd,
    this.retryAfterSeconds,
  });

  /// True when an older gateway returned 404 without a Cloud error code.
  bool get isRouteMissing => statusCode == 404 && code == cloudRouteMissingCode;

  /// True when the gateway cannot mint an agent pass for this account and
  /// direct enrollment should be offered instead.
  bool get shouldFallbackToManualSignIn =>
      isRouteMissing ||
      code == 'exchange_unsupported' ||
      code == 'insufficient_scope' ||
      code == cloudScopeRequiredCode;

  @override
  String toString() => 'CloudMachinesException($statusCode, $code)';
}

@immutable
class CloudMachineOrg {
  final String id;
  final String? slug;
  final String name;
  final bool isPersonal;
  final String role;

  const CloudMachineOrg({
    required this.id,
    this.slug,
    required this.name,
    this.isPersonal = false,
    this.role = 'MEMBER',
  });

  factory CloudMachineOrg.fromJson(Map<String, dynamic> json) {
    final id = _str(json['id']) ?? '';
    return CloudMachineOrg(
      id: id,
      slug: _str(json['slug']),
      name: _str(json['name']) ?? id,
      isPersonal: json['isPersonal'] == true,
      role: _str(json['role']) ?? 'MEMBER',
    );
  }
}

@immutable
class CloudMachineAccount {
  final String id;
  final String userId;
  final String? label;
  final CloudMachineOrg? org;
  final String source;
  final bool canCreate;
  final bool canConnect;

  const CloudMachineAccount({
    required this.id,
    required this.userId,
    this.label,
    this.org,
    this.source = 'install',
    this.canCreate = false,
    this.canConnect = true,
  });

  String get teamDisplayName {
    final orgName = org?.name.trim() ?? '';
    if (orgName.isNotEmpty) return orgName;
    final slug = org?.slug?.trim() ?? '';
    if (slug.isNotEmpty) return slug;
    final orgId = org?.id.trim() ?? '';
    if (orgId.isNotEmpty) return orgId;
    return label?.trim().isNotEmpty == true ? label!.trim() : id;
  }

  factory CloudMachineAccount.fromJson(Map<String, dynamic> json) {
    final rawOrg = json['org'];
    return CloudMachineAccount(
      id: _str(json['id']) ?? '',
      userId: _str(json['userId']) ?? '',
      label: _str(json['label']),
      org: rawOrg is Map
          ? CloudMachineOrg.fromJson(Map<String, dynamic>.from(rawOrg))
          : null,
      source: _str(json['source']) ?? 'install',
      canCreate: json['canCreate'] == true,
      canConnect: json['canConnect'] != false,
    );
  }
}

@immutable
class CloudMachineItem {
  final String id;
  final String name;
  final String status;
  final Uri? dashboardUrl;
  final String dashboardGatewayState;
  final String accountId;
  final bool? isSleeping;
  final String health;
  final String? connectionId;
  final bool missing;
  final bool self;
  final bool disconnected;
  final bool asleep;
  final String? lastError;
  final String? statusChangedAt;

  const CloudMachineItem({
    required this.id,
    required this.name,
    required this.status,
    required this.dashboardUrl,
    required this.dashboardGatewayState,
    required this.accountId,
    required this.isSleeping,
    required this.health,
    required this.connectionId,
    required this.missing,
    required this.self,
    required this.disconnected,
    required this.asleep,
    this.lastError,
    this.statusChangedAt,
  });

  CloudMachineStatusKind get statusKind {
    final base = switch (status.toUpperCase()) {
      'CREATING' ||
      'PENDING' ||
      'PROVISIONING' ||
      'STARTING' => CloudMachineStatusKind.starting,
      'RUNNING' => CloudMachineStatusKind.running,
      'STOPPED' || 'STOPPING' => CloudMachineStatusKind.stopped,
      'ERROR' || 'FAILED' => CloudMachineStatusKind.error,
      _ => CloudMachineStatusKind.unknown,
    };
    if (base == CloudMachineStatusKind.running && isSleeping == true) {
      return CloudMachineStatusKind.sleeping;
    }
    return base;
  }

  bool get isAsleepOrStopped =>
      statusKind == CloudMachineStatusKind.sleeping ||
      statusKind == CloudMachineStatusKind.stopped;

  bool get isRunningAwake => statusKind == CloudMachineStatusKind.running;

  /// Whether this machine has a validated dashboard URL and is ready to dial
  /// without triggering an implicit start.
  bool get isConnectable =>
      !self &&
      !missing &&
      !disconnected &&
      dashboardUrl != null &&
      isRunningAwake;

  String? get canonicalUrl =>
      dashboardUrl == null ? null : canonicalCloudDashboardUrl('$dashboardUrl');

  factory CloudMachineItem.fromJson(
    Map<String, dynamic> raw, {
    String fallbackAccountId = '',
  }) {
    final nested = raw['agent'];
    final row = nested is Map
        ? Map<String, dynamic>.from(nested)
        : Map<String, dynamic>.from(raw);
    final id = _str(row['id']) ?? '';
    final status = _str(row['status']) ?? 'UNKNOWN';
    final isSleeping = row['isSleeping'] is bool
        ? row['isSleeping'] as bool
        : null;
    final asleep = row['asleep'] is bool
        ? row['asleep'] as bool
        : (isSleeping == true || status.toUpperCase() != 'RUNNING');
    return CloudMachineItem(
      id: id,
      name: _str(row['name']) ?? id,
      status: status,
      dashboardUrl: parseAllowedCloudDashboardUrl(row['dashboardUrl']),
      dashboardGatewayState: _str(row['dashboardGatewayState']) ?? 'unknown',
      accountId: _str(row['accountId']) ?? fallbackAccountId,
      isSleeping: isSleeping,
      health: _str(row['health']) ?? 'UNKNOWN',
      connectionId: _str(row['connectionId']),
      missing: row['missing'] == true,
      self: row['self'] == true,
      disconnected: row['disconnected'] == true,
      asleep: asleep,
      lastError: _str(row['lastError']),
      statusChangedAt: _str(row['statusChangedAt']),
    );
  }
}

@immutable
class CloudAccountMachinesSnapshot {
  final CloudMachineAccount account;
  final List<CloudMachineItem> machines;
  final String state;
  final String? error;
  final String? errorCode;
  final int? listedAt;

  const CloudAccountMachinesSnapshot({
    required this.account,
    required this.machines,
    required this.state,
    this.error,
    this.errorCode,
    this.listedAt,
  });

  bool get scopeRequired => errorCode == cloudScopeRequiredCode;
  bool get isStaleError => state == 'error' && !scopeRequired;

  factory CloudAccountMachinesSnapshot.fromJson(Map<String, dynamic> json) {
    final account = CloudMachineAccount.fromJson(
      json['account'] is Map
          ? Map<String, dynamic>.from(json['account'] as Map)
          : const <String, dynamic>{},
    );
    final rawMachines = json['machines'] is List
        ? json['machines'] as List
        : const <Object?>[];
    final machines = <CloudMachineItem>[];
    final seen = <String>{};
    for (final entry in rawMachines) {
      if (entry is! Map) continue;
      final item = CloudMachineItem.fromJson(
        Map<String, dynamic>.from(entry),
        fallbackAccountId: account.id,
      );
      if (item.id.isNotEmpty && seen.add(item.id)) {
        machines.add(item);
      }
    }
    const validStates = {'error', 'idle', 'loading', 'ready'};
    final rawState = _str(json['state']) ?? 'idle';
    final rawListedAt = json['listedAt'];
    return CloudAccountMachinesSnapshot(
      account: account,
      machines: List.unmodifiable(machines),
      state: validStates.contains(rawState) ? rawState : 'idle',
      error: _str(json['error']),
      errorCode: _str(json['errorCode']),
      listedAt: rawListedAt is int
          ? rawListedAt
          : rawListedAt is num
          ? rawListedAt.toInt()
          : null,
    );
  }
}

@immutable
class CloudMachinesSnapshot {
  final String portalBaseUrl;
  final List<CloudAccountMachinesSnapshot> accounts;
  final bool canDisconnect;
  final String? selfMachineId;

  const CloudMachinesSnapshot({
    required this.portalBaseUrl,
    required this.accounts,
    required this.canDisconnect,
    required this.selfMachineId,
  });

  bool isSelf(CloudMachineItem machine) =>
      machine.self || (selfMachineId != null && machine.id == selfMachineId);

  /// Finds the machine matching [accountId] and [machineId] in this snapshot.
  CloudMachineItem? findMachine(String accountId, String machineId) {
    for (final entry in accounts) {
      if (entry.account.id != accountId) continue;
      for (final machine in entry.machines) {
        if (machine.id == machineId) return machine;
      }
    }
    return null;
  }

  factory CloudMachinesSnapshot.fromJson(Map<String, dynamic> json) {
    final rawAccounts = json['accounts'] is List
        ? json['accounts'] as List
        : const <Object?>[];
    final accounts = <CloudAccountMachinesSnapshot>[];
    for (final entry in rawAccounts) {
      if (entry is! Map) continue;
      final parsed = CloudAccountMachinesSnapshot.fromJson(
        Map<String, dynamic>.from(entry),
      );
      if (parsed.account.id.isNotEmpty) {
        accounts.add(parsed);
      }
    }
    final self = json['self'] is Map
        ? Map<String, dynamic>.from(json['self'] as Map)
        : const <String, dynamic>{};
    return CloudMachinesSnapshot(
      portalBaseUrl: _str(json['portalBaseUrl']) ?? '',
      accounts: List.unmodifiable(accounts),
      canDisconnect: json['canDisconnect'] == true,
      selfMachineId: _str(self['machineId']),
    );
  }
}

/// Agent-scoped bearer returned by `POST /api/cloud/agents/{id}/token`.
@immutable
class CloudAgentPass {
  final String accessToken;
  final int? expiresIn;
  final String scope;
  final String tokenType;
  final int expiresAt;

  const CloudAgentPass({
    required this.accessToken,
    required this.expiresIn,
    required this.scope,
    required this.tokenType,
    required this.expiresAt,
  });

  /// Parses `POST /api/cloud/agents/{id}/token` (`passes.py:129-130`,
  /// `portal-oauth.ts:122-171`).
  factory CloudAgentPass.fromJson(
    Map<String, dynamic> json, {
    required int nowSeconds,
  }) {
    final token = _str(json['access_token']);
    if (token == null) {
      throw const CloudMachinesException(
        code: 'portal_error',
        statusCode: 502,
        message: 'Nous Portal answered without a token.',
      );
    }
    final rawExpiresIn = json['expires_in'];
    final expiresIn = rawExpiresIn is num && rawExpiresIn.isFinite
        ? rawExpiresIn.floor()
        : null;
    final expiresAt = _expiresAtFrom(token, expiresIn, nowSeconds);
    return CloudAgentPass(
      accessToken: token,
      expiresIn: expiresIn,
      scope: _str(json['scope']) ?? '',
      tokenType: _str(json['token_type']) ?? 'Bearer',
      expiresAt: expiresAt,
    );
  }

  NativeSession toNativeSession(String agentId) => NativeSession(
    accessToken: accessToken,
    refreshToken: '',
    expiresAt: expiresAt,
    provider: cloudAgentTokenProvider,
    userId: agentId,
  );

  @override
  String toString() => 'CloudAgentPass(expiresAt: $expiresAt)';
}

/// Service driving `/api/cloud/machines*` and `/api/cloud/agents/{id}/*`
/// over an existing authenticated [DashboardClient].
class CloudMachinesService {
  CloudMachinesService(
    this._client, {
    int Function()? monotonicSeconds,
    int Function()? wallClockSeconds,
  }) : _monotonicSeconds = monotonicSeconds ?? _defaultMonotonicSeconds,
       _wallClockSeconds = wallClockSeconds ?? _defaultWallClockSeconds;

  final DashboardClient _client;
  final int Function() _monotonicSeconds;
  final int Function() _wallClockSeconds;

  static final Stopwatch _clock = Stopwatch()..start();
  static int _defaultMonotonicSeconds() => _clock.elapsed.inSeconds;
  static int _defaultWallClockSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;

  int _issuedSeq = 0;
  int _publishedSeq = 0;
  CloudMachinesSnapshot? _latest;

  final Map<String, Future<CloudMachinesSnapshot>> _refreshFlights = {};
  final Set<String> _startingMachines = {};
  int _startNotBefore = 0;
  int _tokenNotBefore = 0;

  /// Remaining seconds of rate-limit backoff for machine starts, or 0.
  int get startBackoffRemainingSeconds {
    final remaining = _startNotBefore - _monotonicSeconds();
    return remaining > 0 ? remaining : 0;
  }

  /// Remaining seconds of rate-limit backoff for token mints, or 0.
  int get tokenBackoffRemainingSeconds {
    final remaining = _tokenNotBefore - _monotonicSeconds();
    return remaining > 0 ? remaining : 0;
  }

  bool isStarting(String machineId) => _startingMachines.contains(machineId);

  CloudMachinesSnapshot _publish(int seq, CloudMachinesSnapshot snapshot) {
    if (_latest != null && seq < _publishedSeq) {
      return _latest!;
    }
    _publishedSeq = seq;
    _latest = snapshot;
    return snapshot;
  }

  Future<http.Response> _request(
    String method,
    String endpoint, {
    Object? body,
    Map<String, String>? queryParameters,
    required Duration timeout,
    bool retried = false,
    bool Function()? isCurrent,
  }) async {
    if (isCurrent != null && !isCurrent()) {
      throw const CloudMachinesException(
        code: 'cancelled',
        statusCode: 499,
        message: 'Cancelled.',
      );
    }
    try {
      final response = await _client.apiRequest(
        method,
        endpoint,
        body: body,
        queryParameters: queryParameters,
        timeout: timeout,
        retried: retried,
        maySend: isCurrent,
      );
      if (isCurrent != null && !isCurrent()) {
        throw const CloudMachinesException(
          code: 'cancelled',
          statusCode: 499,
          message: 'Cancelled.',
        );
      }
      return response;
    } on StateError {
      if (isCurrent != null && !isCurrent()) {
        throw const CloudMachinesException(
          code: 'cancelled',
          statusCode: 499,
          message: 'Cancelled.',
        );
      }
      rethrow;
    }
  }

  /// `GET /api/cloud/machines` — cached listing, never wakes sleeping agents.
  Future<CloudMachinesSnapshot> snapshot({bool Function()? isCurrent}) async {
    final seq = ++_issuedSeq;
    final response = await _request(
      'GET',
      'cloud/machines',
      timeout: const Duration(seconds: 15),
      isCurrent: isCurrent,
    );
    final decoded = _decodeJsonResponse(response);
    return _publish(seq, CloudMachinesSnapshot.fromJson(decoded));
  }

  /// `POST /api/cloud/machines/refresh` — single-flight re-list per account.
  ///
  /// Body matches `CloudMachinesRefresh` (`extra="forbid"`): `{}` or
  /// `{"accountId": accountId}`.
  Future<CloudMachinesSnapshot> refresh({
    String? accountId,
    bool Function()? isCurrent,
  }) {
    final normalized = accountId?.trim();
    final flightKey = (normalized != null && normalized.isNotEmpty)
        ? normalized
        : '*';
    final existing = _refreshFlights[flightKey];
    if (existing != null) return existing;
    final seq = ++_issuedSeq;
    final future = () async {
      final response = await _request(
        'POST',
        'cloud/machines/refresh',
        body: flightKey == '*'
            ? const <String, Object?>{}
            : <String, Object?>{'accountId': flightKey},
        timeout: const Duration(seconds: 30),
        retried: true,
        isCurrent: isCurrent,
      );
      final decoded = _decodeJsonResponse(response);
      return _publish(seq, CloudMachinesSnapshot.fromJson(decoded));
    }();
    _refreshFlights[flightKey] = future;
    future.whenComplete(() => _refreshFlights.remove(flightKey)).ignore();
    return future;
  }

  /// `POST /api/cloud/agents/{id}/connect?account={accountId}` — clears
  /// disconnect suppression on the gateway without waking an asleep machine.
  Future<CloudMachinesSnapshot> reconnectMachine({
    required String accountId,
    required String machineId,
    bool Function()? isCurrent,
  }) async {
    final id = checkedCloudAgentId(machineId);
    final seq = ++_issuedSeq;
    final response = await _request(
      'POST',
      'cloud/agents/${Uri.encodeComponent(id)}/connect',
      queryParameters: _accountQuery(accountId),
      body: const <String, Object?>{},
      timeout: const Duration(seconds: 30),
      retried: true,
      isCurrent: isCurrent,
    );
    final decoded = _decodeJsonResponse(response);
    return _publish(seq, CloudMachinesSnapshot.fromJson(decoded));
  }

  /// `POST /api/cloud/agents/{id}/start?account={accountId}` — explicitly
  /// starts a sleeping or stopped Cloud machine.
  ///
  /// Accepts HTTP 200 (running) and HTTP 202 (still starting). Honours
  /// monotonic rate-limit backoff and rejects overlapping starts for the same
  /// machine. Callers MUST obtain explicit user confirmation first.
  Future<({int statusCode, CloudMachineItem agent})> startMachine({
    required String accountId,
    required String machineId,
    bool Function()? isCurrent,
  }) async {
    final id = checkedCloudAgentId(machineId);
    final backoff = startBackoffRemainingSeconds;
    if (backoff > 0) {
      throw CloudMachinesException(
        code: 'rate_limited',
        statusCode: 429,
        message: 'Too many requests to Hermes Cloud.',
        retryAfterSeconds: backoff,
      );
    }
    if (!_startingMachines.add(id)) {
      throw const CloudMachinesException(
        code: 'busy',
        statusCode: 409,
        message: 'This machine is already starting.',
      );
    }
    try {
      final response = await _request(
        'POST',
        'cloud/agents/${Uri.encodeComponent(id)}/start',
        queryParameters: _accountQuery(accountId),
        body: const <String, Object?>{},
        timeout: const Duration(seconds: 30),
        retried: true,
        isCurrent: isCurrent,
      );
      if (response.statusCode == 429 || response.statusCode == 503) {
        final error = _parseErrorResponse(response);
        final wait = _clampRetryAfter(
          error.retryAfterSeconds ??
              _parseRetryAfterHeader(
                response.headers['retry-after'],
                _wallClockSeconds(),
              ),
        );
        _startNotBefore = _monotonicSeconds() + wait;
        throw CloudMachinesException(
          code: error.code,
          statusCode: error.statusCode,
          message: error.message,
          minBalanceUsd: error.minBalanceUsd,
          retryAfterSeconds: wait,
        );
      }
      final decoded = _decodeJsonResponse(
        response,
        acceptedStatuses: const {200, 202},
      );
      final agent = CloudMachineItem.fromJson(
        decoded,
        fallbackAccountId: accountId,
      );
      if (agent.id.isEmpty) {
        throw const CloudMachinesException(
          code: 'portal_error',
          statusCode: 502,
          message: 'Nous Portal answered without the agent.',
        );
      }
      return (statusCode: response.statusCode, agent: agent);
    } finally {
      _startingMachines.remove(id);
    }
  }

  /// `POST /api/cloud/agents/{id}/token?account={accountId}` — mints a
  /// machine-scoped bearer token from the gateway's RFC 8693 pass cache.
  ///
  /// Body matches `CloudAgentTokenRequest` (`extra="forbid"`): `{}` or
  /// `{"rejectedToken": rejectedToken}`.
  Future<CloudAgentPass> mintAgentToken({
    required String accountId,
    required String machineId,
    String? rejectedToken,
    bool Function()? isCurrent,
  }) async {
    final id = checkedCloudAgentId(machineId);
    final backoff = tokenBackoffRemainingSeconds;
    if (backoff > 0) {
      throw CloudMachinesException(
        code: 'rate_limited',
        statusCode: 429,
        message: 'Hermes Cloud is rate-limiting agent sign-ins.',
        retryAfterSeconds: backoff,
      );
    }
    final rejected = rejectedToken?.trim() ?? '';
    final response = await _request(
      'POST',
      'cloud/agents/${Uri.encodeComponent(id)}/token',
      queryParameters: _accountQuery(accountId),
      body: rejected.isEmpty
          ? const <String, Object?>{}
          : <String, Object?>{'rejectedToken': rejected},
      timeout: const Duration(seconds: 20),
      retried: true,
      isCurrent: isCurrent,
    );
    if (response.statusCode == 429 || response.statusCode == 503) {
      final error = _parseErrorResponse(response);
      final wait = _clampRetryAfter(
        error.retryAfterSeconds ??
            _parseRetryAfterHeader(
              response.headers['retry-after'],
              _wallClockSeconds(),
            ),
      );
      _tokenNotBefore = _monotonicSeconds() + wait;
      throw CloudMachinesException(
        code: error.code,
        statusCode: error.statusCode,
        message: error.message,
        retryAfterSeconds: wait,
      );
    }
    final decoded = _decodeJsonResponse(response);
    return CloudAgentPass.fromJson(decoded, nowSeconds: _wallClockSeconds());
  }

  /// Mints an agent-scoped bearer for a running, portal-confirmed Cloud
  /// machine, stores it isolated in [HermesSignInVault] under the machine's
  /// canonical dashboard origin, and saves the connection through
  /// [ConnectionManager.saveSingleLoginConnection] with no gateway custom
  /// headers copied over.
  ///
  /// Refuses sleeping/stopped/missing/self machines and refuses any URL not
  /// confirmed by a fresh snapshot. Leaves existing connections untouched on
  /// failure or cancellation.
  Future<SavedConnection> connectWithAgentPass({
    required CloudMachineItem machine,
    required ConnectionManager connectionManager,
    required bool Function() isCurrent,
    HermesSignInVault? vault,
  }) async {
    final expectedCanonical = machine.canonicalUrl;
    if (expectedCanonical == null || machine.dashboardUrl == null) {
      throw const CloudMachinesException(
        code: 'not_connectable',
        statusCode: 409,
        message: 'This machine does not have a secure dashboard address.',
      );
    }
    // Re-confirm the binding against a live listing before minting a bearer
    // so an outdated row can never redirect a token to another origin.
    final latest = await snapshot(isCurrent: isCurrent);
    if (!isCurrent()) {
      throw const CloudMachinesException(
        code: 'cancelled',
        statusCode: 499,
        message: 'Cancelled.',
      );
    }
    final confirmed = latest.findMachine(machine.accountId, machine.id);
    if (confirmed == null || confirmed.missing || latest.isSelf(confirmed)) {
      throw const CloudMachinesException(
        code: 'agent_not_found',
        statusCode: 404,
        message: 'This machine is no longer in this team.',
      );
    }
    if (!confirmed.isConnectable ||
        confirmed.canonicalUrl != expectedCanonical) {
      throw const CloudMachinesException(
        code: 'not_connectable',
        statusCode: 409,
        message: 'This machine is not ready to connect yet.',
      );
    }
    final targetUrl = GatewayUrl.parse(confirmed.dashboardUrl.toString());
    final pass = await mintAgentToken(
      accountId: confirmed.accountId,
      machineId: confirmed.id,
      isCurrent: isCurrent,
    );
    if (!isCurrent()) {
      throw const CloudMachinesException(
        code: 'cancelled',
        statusCode: 499,
        message: 'Cancelled.',
      );
    }
    final store = vault ?? HermesSignInVault.instance;
    final previousSession = store.sessionFor(targetUrl.canonical);
    await store.setSession(
      targetUrl.canonical,
      pass.toNativeSession(confirmed.id),
    );
    try {
      if (!isCurrent()) {
        throw const CloudMachinesException(
          code: 'cancelled',
          statusCode: 499,
          message: 'Cancelled.',
        );
      }
      return await connectionManager.saveSingleLoginConnection(
        url: targetUrl,
        signInMethod: 'browser',
        fleetKind: 'cloud',
        label: confirmed.name,
        customHeaders: const <String, String>{},
        clearCustomHeaders: true,
        clearDeploymentToken: true,
        clearClientCertificate: true,
      );
    } catch (_) {
      await store.setSession(targetUrl.canonical, previousSession);
      rethrow;
    }
  }

  Map<String, String>? _accountQuery(String accountId) {
    final trimmed = accountId.trim();
    if (trimmed.isEmpty) return null;
    return {'account': trimmed};
  }

  Map<String, dynamic> _decodeJsonResponse(
    http.Response response, {
    Set<int> acceptedStatuses = const {200},
  }) {
    if (!acceptedStatuses.contains(response.statusCode)) {
      throw _parseErrorResponse(response);
    }
    if (response.body.trim().isEmpty) {
      return const <String, dynamic>{};
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw CloudMachinesException(
        code: 'portal_error',
        statusCode: response.statusCode,
        message: 'Unreadable response from gateway.',
      );
    }
    if (decoded is! Map) {
      throw CloudMachinesException(
        code: 'portal_error',
        statusCode: response.statusCode,
        message: 'Unexpected response shape from gateway.',
      );
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  CloudMachinesException _parseErrorResponse(http.Response response) {
    Map<String, dynamic> body = const {};
    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          body = decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }
    final rawDetail = body['detail'];
    final detail = rawDetail is Map
        ? rawDetail.map((k, v) => MapEntry(k.toString(), v))
        : body;
    final namedCode = _str(detail['code']) ?? _str(detail['error']);
    final code =
        namedCode ??
        (response.statusCode == 404
            ? cloudRouteMissingCode
            : response.statusCode >= 500
            ? 'temporarily_unavailable'
            : 'refused');
    final message =
        _str(detail['message']) ??
        (rawDetail is String && rawDetail.trim().isNotEmpty
            ? rawDetail.trim()
            : 'Gateway answered HTTP ${response.statusCode}.');
    final rawMin = detail['minBalanceUsd'] ?? detail['min_balance_usd'];
    final minBalanceUsd = rawMin is num && rawMin.isFinite
        ? rawMin.toDouble()
        : null;
    final rawRetry =
        detail['retryAfterSeconds'] ?? detail['retry_after_seconds'];
    final retryAfterSeconds = rawRetry is num && rawRetry.isFinite
        ? rawRetry.ceil()
        : _parseRetryAfterHeader(
            response.headers['retry-after'],
            _wallClockSeconds(),
          );
    return CloudMachinesException(
      code: code,
      statusCode: response.statusCode,
      message: message,
      minBalanceUsd: minBalanceUsd,
      retryAfterSeconds: retryAfterSeconds,
    );
  }
}

String? _str(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _clampRetryAfter(int? seconds) {
  final raw = seconds ?? _defaultRetryAfterSeconds;
  if (raw < 1) return 1;
  if (raw > _maxRetryAfterSeconds) return _maxRetryAfterSeconds;
  return raw;
}

int? _parseRetryAfterHeader(String? raw, int nowSeconds) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  final asInt = int.tryParse(value);
  if (asInt != null) return asInt;
  try {
    final parsed = HttpDate.parse(value);
    return (parsed.millisecondsSinceEpoch ~/ 1000) - nowSeconds;
  } catch (_) {
    return null;
  }
}

int _expiresAtFrom(String token, int? expiresIn, int nowSeconds) {
  if (expiresIn != null && expiresIn > 0) {
    return nowSeconds + expiresIn;
  }
  final claims = _unverifiedJwtClaims(token);
  final exp = claims?['exp'];
  if (exp is num && exp.isFinite && exp > 0) {
    return exp.floor();
  }
  return nowSeconds + _fallbackTokenTtlSeconds;
}

/// Unverified JWT payload claims for expiry fallback only — never trusted for
/// authorisation decisions (`portal-oauth.ts:105-120`).
Map<String, dynamic>? _unverifiedJwtClaims(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final normalized = base64Url.normalize(parts[1]);
    final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry(k.toString(), v));
    }
  } catch (_) {}
  return null;
}
