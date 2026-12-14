// Typed wire models for the Hermes v1.0.0 folded reconnect handshake and
// capability discovery RPCs:
// - `client.hello`: `hermes-agent/tui_gateway/contracts/canonical_hello.py:30-88`
// - `runtime.describe`: `hermes-agent/tui_gateway/contracts/canonical.py:405-425`,
//   `hermes-agent/gateway/session_controls.py:629-644`
// - `gateway.capabilities` / `client.capabilities`:
//   `hermes-agent/tui_gateway/contracts/liveness.py:26-37,90-139`
import 'package:flutter/foundation.dart';

/// Maximum number of session replay watermarks one `client.hello` frame may
/// carry (`MAX_HELLO_SESSIONS` in `canonical_hello.py:27`).
const int kMaxHelloSessions = 256;

/// Parsed `ClientCapabilitiesResult` returned by `client.capabilities` and
/// embedded as `capabilities_result` in `client.hello`
/// (`hermes-agent/tui_gateway/contracts/liveness.py:112-135`).
@immutable
class ClientCapabilities {
  const ClientCapabilities({
    this.serverRequests = const <String>{},
    this.declinesNotShown = false,
    this.canonicalClarifyBatch = false,
    this.clientActivity = false,
    this.projectSessionsPaging = false,
    this.deviceBridge = false,
    this.clientToolsets = false,
  });

  final Set<String> serverRequests;
  final bool declinesNotShown;
  final bool canonicalClarifyBatch;
  final bool clientActivity;
  final bool projectSessionsPaging;
  final bool deviceBridge;
  final bool clientToolsets;

  static ClientCapabilities? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final rawMethods = raw['server_requests'];
    final methods = <String>{
      if (rawMethods is List)
        for (final entry in rawMethods)
          if (entry is String && entry.isNotEmpty) entry,
    };
    return ClientCapabilities(
      serverRequests: Set<String>.unmodifiable(methods),
      declinesNotShown: raw['declines_not_shown'] == true,
      canonicalClarifyBatch: raw['canonical_clarify_batch'] == true,
      clientActivity: raw['client_activity'] == true,
      projectSessionsPaging: raw['project_sessions_paging'] == true,
      deviceBridge: raw['device_bridge'] == true,
      clientToolsets: raw['client_toolsets'] == true,
    );
  }
}

/// Parsed `GatewayCapabilitiesResult` from `gateway.capabilities`
/// (`hermes-agent/tui_gateway/contracts/liveness.py:26-37`).
@immutable
class GatewayCapabilities {
  const GatewayCapabilities({
    required this.perSessionExclusiveSubmit,
    required this.resumedHandshake,
  });

  final bool perSessionExclusiveSubmit;
  final bool resumedHandshake;

  static GatewayCapabilities? tryParse(Object? raw) {
    if (raw is! Map) return null;
    if (!raw.containsKey('per_session_exclusive_submit') &&
        !raw.containsKey('resumed_handshake')) {
      return null;
    }
    return GatewayCapabilities(
      perSessionExclusiveSubmit: raw['per_session_exclusive_submit'] == true,
      resumedHandshake: raw['resumed_handshake'] == true,
    );
  }
}

/// Parsed `RuntimeDescribeResult` from `runtime.describe`
/// (`hermes-agent/tui_gateway/contracts/canonical.py:409-425`,
/// `hermes-agent/gateway/session_controls.py:629-644`).
@immutable
class RuntimeDescription {
  const RuntimeDescription({
    required this.instanceId,
    required this.profileId,
    required this.authorityEpoch,
    required this.capabilities,
    required this.sessionCreateSources,
    required this.sessionCreateParameters,
    this.skin,
  });

  final String instanceId;
  final String profileId;
  final int authorityEpoch;
  final Set<String> capabilities;
  final Set<String> sessionCreateSources;
  final Set<String> sessionCreateParameters;
  final Map<String, dynamic>? skin;

  bool hasCapability(String name) => capabilities.contains(name);

  bool get supportsPluginRpc => hasCapability('plugin-rpc-v1');
  bool get supportsSessionListCursor => hasCapability('session-list-cursor-v1');
  bool get supportsClientActivity => hasCapability('client-activity-v1');
  bool get supportsClarifyBatch => hasCapability('clarify-batch-v1');
  bool get supportsDurableAdmission => hasCapability('durable-admission-v1');
  bool get supportsEventReplay => hasCapability('event-replay-v1');

  static RuntimeDescription? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final rawCaps = raw['capabilities'];
    final rawCreate = raw['session_create'];
    final hasAnyField =
        raw.containsKey('instance_id') ||
        raw.containsKey('capabilities') ||
        raw.containsKey('session_create');
    if (!hasAnyField) return null;
    final caps = <String>{
      if (rawCaps is List)
        for (final entry in rawCaps)
          if (entry is String && entry.isNotEmpty) entry,
    };
    final sources = <String>{
      if (rawCreate is Map && rawCreate['sources'] is List)
        for (final entry in rawCreate['sources'] as List)
          if (entry is String && entry.isNotEmpty) entry,
    };
    final parameters = <String>{
      if (rawCreate is Map && rawCreate['parameters'] is List)
        for (final entry in rawCreate['parameters'] as List)
          if (entry is String && entry.isNotEmpty) entry,
    };
    final rawSkin = raw['skin'];
    return RuntimeDescription(
      instanceId: raw['instance_id']?.toString() ?? '',
      profileId: raw['profile_id']?.toString() ?? '',
      authorityEpoch: raw['authority_epoch'] is num
          ? (raw['authority_epoch'] as num).toInt()
          : 0,
      capabilities: Set<String>.unmodifiable(caps),
      sessionCreateSources: Set<String>.unmodifiable(sources),
      sessionCreateParameters: Set<String>.unmodifiable(parameters),
      skin: rawSkin is Map ? Map<String, dynamic>.from(rawSkin) : null,
    );
  }
}

/// One open chat's replay watermark contributed to a folded `client.hello`
/// handshake (`ClientHelloParams` in `canonical_hello.py:30-53`).
@immutable
class HelloReplayCursor {
  const HelloReplayCursor({
    required this.sessionId,
    required this.lastSeen,
    this.epoch,
    this.profile,
  });

  final String sessionId;
  final int lastSeen;
  final String? epoch;
  final String? profile;
}

/// Wire builder for `ClientHelloParams`
/// (`hermes-agent/tui_gateway/contracts/canonical_hello.py:30-53`).
@immutable
class ClientHelloRequest {
  const ClientHelloRequest({
    this.serverRequests = true,
    this.replayEpoch,
    this.cursors = const <HelloReplayCursor>[],
  });

  final bool serverRequests;
  final String? replayEpoch;
  final List<HelloReplayCursor> cursors;

  /// Encodes the exact closed `ClientHelloParams` map accepted by
  /// `gateway/session_hello.py::hello` (never includes `profile`, caps session
  /// maps at [kMaxHelloSessions], and omits empty optional maps).
  Map<String, dynamic> toParams() {
    final watermarks = <String, int>{};
    final sessionEpochs = <String, String>{};
    final sessionProfiles = <String, String>{};
    for (final cursor in cursors) {
      if (watermarks.length >= kMaxHelloSessions) break;
      final sid = cursor.sessionId.trim();
      if (sid.isEmpty || cursor.lastSeen < 0) continue;
      watermarks[sid] = cursor.lastSeen;
      final ep = cursor.epoch?.trim();
      if (ep != null && ep.isNotEmpty) {
        sessionEpochs[sid] = ep;
      }
      final prof = cursor.profile?.trim();
      if (prof != null && prof.isNotEmpty && prof != 'default') {
        sessionProfiles[sid] = prof;
      }
    }
    final procEpoch = replayEpoch?.trim();
    return <String, dynamic>{
      'capabilities': <String, dynamic>{'server_requests': serverRequests},
      'watermarks': watermarks,
      if (procEpoch != null && procEpoch.isNotEmpty) 'replay_epoch': procEpoch,
      if (sessionEpochs.isNotEmpty) 'session_epochs': sessionEpochs,
      if (sessionProfiles.isNotEmpty) 'session_profiles': sessionProfiles,
    };
  }
}

/// One session's batched replay window from `client.hello`
/// (`SessionReplaySnapshot` in `canonical_hello.py:55-67`).
@immutable
class SessionReplaySnapshot {
  const SessionReplaySnapshot({
    required this.sessionId,
    required this.raw,
    this.error,
    this.truncated = false,
    this.snapshotRequired = false,
    this.latestSeq = 0,
    this.replayEpoch = '',
  });

  final String sessionId;

  /// Full replay map (`events`, `replay_epoch`, `latest_seq`, `truncated`,
  /// `snapshot_required`, …), shaped verbatim like `session.events.since`.
  final Map<String, dynamic> raw;

  /// Per-session refusal (`not_found`, `permission_denied`, `profile_mismatch`,
  /// `invalid_params`), or null when answered.
  final String? error;
  final bool truncated;
  final bool snapshotRequired;
  final int latestSeq;
  final String replayEpoch;

  static SessionReplaySnapshot? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final sid = map['session_id']?.toString().trim() ?? '';
    if (sid.isEmpty) return null;
    final rawError = map['error'];
    final error = rawError is String && rawError.trim().isNotEmpty
        ? rawError.trim()
        : null;
    final latest = map['latest_seq'] ?? map['last_sequence'];
    final rawReplayEpoch = map['replay_epoch'];
    final rawLegacyEpoch = map['epoch'];
    final ep = rawReplayEpoch is String && rawReplayEpoch.isNotEmpty
        ? rawReplayEpoch
        : rawLegacyEpoch is String && rawLegacyEpoch.isNotEmpty
        ? rawLegacyEpoch
        : '';
    return SessionReplaySnapshot(
      sessionId: sid,
      raw: map,
      error: error,
      truncated: map['truncated'] == true,
      snapshotRequired: map['snapshot_required'] == true,
      latestSeq: latest is num ? latest.toInt() : 0,
      replayEpoch: ep,
    );
  }
}

/// Parsed `SessionResumedResult` from `client.hello`
/// (`hermes-agent/tui_gateway/contracts/canonical_hello.py:69-82`).
@immutable
class SessionResumedHandshake {
  const SessionResumedHandshake({
    this.capabilities,
    this.skinEtag = '',
    this.perSessionReplay = const <SessionReplaySnapshot>[],
    this.openRequests = const <dynamic>[],
  });

  final ClientCapabilities? capabilities;
  final String skinEtag;
  final List<SessionReplaySnapshot> perSessionReplay;
  final List<dynamic> openRequests;

  static SessionResumedHandshake fromResult(Object? raw) {
    if (raw is! Map) return const SessionResumedHandshake();
    final caps = ClientCapabilities.tryParse(raw['capabilities_result']);
    final etag = raw['skin_etag'] is String
        ? (raw['skin_etag'] as String).trim()
        : '';
    final rawReplays = raw['per_session_replay'];
    final replays = <SessionReplaySnapshot>[
      if (rawReplays is List)
        for (final entry in rawReplays) ?SessionReplaySnapshot.tryParse(entry),
    ];
    final rawOpen = raw['open_requests'];
    final open = rawOpen is List ? List<dynamic>.from(rawOpen) : const [];
    return SessionResumedHandshake(
      capabilities: caps,
      skinEtag: etag,
      perSessionReplay: List<SessionReplaySnapshot>.unmodifiable(replays),
      openRequests: List<dynamic>.unmodifiable(open),
    );
  }
}
