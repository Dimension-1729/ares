// Native chat.bridge v1. This is not the plugin RPC envelope or a submit API.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../core/services/ws_client.dart';

enum NgBotTurnMode { legacyLocal, serverShared }

enum NgBridgeFailure { unsupported, refused, invalid, unknown, stale }

final class NgBridgeException implements Exception {
  const NgBridgeException(this.kind, [this.reason]);
  final NgBridgeFailure kind;
  final String? reason;
}

final _bridgeId = RegExp(r'^[A-Za-z0-9_.:-]{1,160}$');
final _bridgeDigest = RegExp(r'^[0-9a-f]{64}$');
const _phases = {
  'staged',
  'waiting_source',
  'prepared',
  'creating',
  'ready',
  'admitting',
  'admitted',
  'terminal',
  'blocked',
  'held_unknown',
  'held_user',
  'tombstoned',
};
Never _invalid() => throw const NgBridgeException(NgBridgeFailure.invalid);
Map<String, dynamic> _map(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) _invalid();
  return Map<String, dynamic>.from(value);
}

String _string(Object? value, {int max = 4096}) {
  if (value is! String || value.isEmpty || value.length > max) _invalid();
  return value;
}

String _id(Object? value) {
  final result = _string(value, max: 160);
  if (!_bridgeId.hasMatch(result)) _invalid();
  return result;
}

int _integer(Object? value, {int min = 0, int max = 0x1fffffffffffff}) {
  if (value is! int || value < min || value > max) _invalid();
  return value;
}

bool _boolean(Object? value) => value is bool ? value : _invalid();
List<String> _strings(Object? value, {int max = 64, bool ids = false}) {
  if (value is! List || value.length > max) _invalid();
  final result = value.map((v) => ids ? _id(v) : _string(v)).toList();
  if (result.toSet().length != result.length) _invalid();
  return List.unmodifiable(result);
}

void _keys(Map<String, dynamic> value, Set<String> allowed) {
  if (value.keys.any((key) => !allowed.contains(key))) _invalid();
}

final class NgBridgeSettings {
  NgBridgeSettings.fromJson(Object? json) {
    final value = _map(json);
    _keys(value, {'enabled', 'targets'});
    enabled = _boolean(value['enabled']);
    targets = _strings(value['targets'], max: 8, ids: true);
  }
  late final bool enabled;
  late final List<String> targets;
}

final class NgBridgeDescription {
  NgBridgeDescription.fromJson(Object? json) {
    final value = _map(json);
    _keys(value, {
      'available',
      'enabled',
      'targets',
      'settings',
      'features',
      'limits',
      'documents',
    });
    available = _boolean(value['available']);
    enabled = _boolean(value['enabled']);
    targets = _strings(value['targets'], ids: true);
    settings = NgBridgeSettings.fromJson(value['settings']);
    if (settings.enabled != enabled) _invalid();
    features = _strings(value['features']);
    documents = _strings(value['documents']);
    final rawLimits = _map(value['limits']);
    _keys(rawLimits, {'targets', 'rows', 'bytes', 'estimated_tokens'});
    limits = Map.unmodifiable(
      rawLimits.map((k, v) => MapEntry(k, _integer(v, min: 1))),
    );
  }
  late final bool available, enabled;
  late final List<String> targets, features, documents;
  late final NgBridgeSettings settings;
  late final Map<String, int> limits;
  bool get supportsShared =>
      available &&
      features.toSet().containsAll({
        'attributed-public-history',
        'source-media',
        'durable-dispatch',
        'cross-device-links',
      });
}

final class NgBridgeAttachment {
  NgBridgeAttachment.fromJson(Object? json) {
    final value = _map(json);
    _keys(value, {'id', 'name', 'mime', 'sha256', 'size'});
    id = _id(value['id']);
    name = _string(value['name'], max: 255);
    mime = _string(value['mime'], max: 128);
    digest = _string(value['sha256'], max: 64);
    if (!_bridgeDigest.hasMatch(digest)) _invalid();
    size = _integer(value['size'], min: 1, max: 20 * 1024 * 1024);
  }
  late final String id, name, mime, digest;
  late final int size;
}

final class NgBridgeSnapshot {
  NgBridgeSnapshot.fromJson(Object? json) {
    final value = _map(json);
    _keys(value, {
      'digest',
      'anchor_row_id',
      'source_revision',
      'source_generation',
      'original_rows',
      'included_rows',
      'omitted_ranges',
      'public_messages_omitted',
      'truncated',
      'estimated_tokens',
      'accounting',
      'token_limit',
    });
    digest = _string(value['digest'], max: 64);
    if (!_bridgeDigest.hasMatch(digest)) _invalid();
    anchorRowId = _integer(value['anchor_row_id'], min: 1);
    _integer(value['source_revision']);
    _integer(value['source_generation']);
    originalRows = _integer(value['original_rows'], min: 1);
    includedRows = _integer(value['included_rows'], min: 1, max: 256);
    if (includedRows > originalRows) _invalid();
    estimatedTokens = _integer(value['estimated_tokens'], max: 16000);
    _integer(value['token_limit'], min: 1, max: 16000);
    publicMessagesOmitted = _integer(value['public_messages_omitted']);
    if (value['accounting'] != 'core_estimate_plus_normal_target_preflight') {
      _invalid();
    }
    truncated = _boolean(value['truncated']);
    final ranges = value['omitted_ranges'];
    if (ranges is! List || ranges.length > 256) _invalid();
    for (final range in ranges) {
      if (range is! List || range.length != 2) _invalid();
      if (_integer(range[0], min: 1) > _integer(range[1], min: 1)) _invalid();
    }
  }
  late final String digest;
  late final int anchorRowId,
      originalRows,
      includedRows,
      estimatedTokens,
      publicMessagesOmitted;
  late final bool truncated;
}

final class NgBridgeJob {
  NgBridgeJob.fromJson(Object? json) {
    final value = _map(json);
    _keys(value, {
      'job_id',
      'revision',
      'session_id',
      'submission_id',
      'admission_id',
      'target_profile_id',
      'phase',
      'snapshot_digest',
      'change_seq',
      'reason',
      'child_session_id',
      'child_submission_id',
      'child_admission_id',
      'terminal_outcome',
      'snapshot',
      'attachments',
    });
    id = _id(value['job_id']);
    revision = _integer(value['revision']);
    sourceSession = _id(value['session_id']);
    sourceSubmission = _id(value['submission_id']);
    sourceAdmission = _id(value['admission_id']);
    target = _id(value['target_profile_id']);
    phase = _string(value['phase'], max: 32);
    if (!_phases.contains(phase)) _invalid();
    changeSeq = _integer(value['change_seq']);
    final digest = value['snapshot_digest'];
    if (digest != null &&
        (digest is! String || !_bridgeDigest.hasMatch(digest))) {
      _invalid();
    }
    reason = value['reason'] == null ? null : _id(value['reason']);
    childSession = value['child_session_id'] == null
        ? null
        : _id(value['child_session_id']);
    childSubmission = value['child_submission_id'] == null
        ? null
        : _id(value['child_submission_id']);
    childAdmission = value['child_admission_id'] == null
        ? null
        : _id(value['child_admission_id']);
    outcome = value['terminal_outcome'] == null
        ? null
        : _id(value['terminal_outcome']);
    snapshot = value['snapshot'] == null
        ? null
        : NgBridgeSnapshot.fromJson(value['snapshot']);
    if (snapshot != null && digest != snapshot!.digest) _invalid();
    final rawAttachments = value['attachments'] ?? const [];
    if (rawAttachments is! List || rawAttachments.length > 18) _invalid();
    attachments = List.unmodifiable(
      rawAttachments.map(NgBridgeAttachment.fromJson),
    );
    if (attachments.map((a) => a.id).toSet().length != attachments.length) {
      _invalid();
    }
  }
  late final String id,
      sourceSession,
      sourceSubmission,
      sourceAdmission,
      target,
      phase;
  late final int revision, changeSeq;
  late final String? reason,
      childSession,
      childSubmission,
      childAdmission,
      outcome;
  late final NgBridgeSnapshot? snapshot;
  late final List<NgBridgeAttachment> attachments;
}

final class NgBridgePage {
  NgBridgePage.fromJson(Object? json, {bool stage = false}) {
    final value = _map(json);
    _keys(value, {'jobs', 'change_seq', if (!stage) 'next_cursor'});
    changeSeq = _integer(value['change_seq']);
    final rows = value['jobs'];
    if (rows is! List || rows.length > 50) _invalid();
    jobs = List.unmodifiable(rows.map(NgBridgeJob.fromJson));
    if (jobs.map((j) => j.id).toSet().length != jobs.length) _invalid();
    cursor = value['next_cursor'] == null
        ? null
        : _string(value['next_cursor']);
  }
  late final List<NgBridgeJob> jobs;
  late final int changeSeq;
  late final String? cursor;
}

typedef NgBridgeCall =
    Future<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    );

final class NgSharedChatBridge {
  NgSharedChatBridge(this.call, this.session, {required this.owns});
  final NgBridgeCall call;
  final String session;
  final bool Function() owns;

  Future<Map<String, dynamic>> _call(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    try {
      final result = await call('chat.bridge.$method', {
        'session_id': session,
        'protocol': 1,
        ...params,
      });
      if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
      _keys(result, {'protocol', 'value'});
      if (result['protocol'] is! int || result['protocol'] != 1) _invalid();
      return _map(result['value']);
    } on JsonRpcError catch (e) {
      if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
      final reason = e.reason;
      throw NgBridgeException(
        e.code == -32601
            ? NgBridgeFailure.unsupported
            : NgBridgeFailure.refused,
        reason != null && _bridgeId.hasMatch(reason) ? reason : null,
      );
    } on NgBridgeException {
      rethrow;
    } catch (_) {
      if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
      throw const NgBridgeException(NgBridgeFailure.unknown);
    }
  }

  Future<NgBridgeDescription> describe() async =>
      NgBridgeDescription.fromJson(await _call('describe', {}));
  Future<NgBridgeSettings> configure(
    List<String> targets, {
    required bool enabled,
  }) async => NgBridgeSettings.fromJson(
    await _call('settings', {'enabled': enabled, 'targets': targets}),
  );
  Future<NgBridgePage> stage(
    String sourceSubmission,
    String stageKey,
    List<String> targets,
  ) async => NgBridgePage.fromJson(
    await _call('stage', {
      'stage_key': stageKey,
      'source_submission_id': sourceSubmission,
      'targets': [
        for (final target in targets) {'profile_id': target},
      ],
      'consent': {
        'share_history': true,
        'share_attachments': true,
        'extra_model_usage': true,
      },
    }),
    stage: true,
  );
  Future<NgBridgePage> list({String? cursor}) async => NgBridgePage.fromJson(
    await _call('list', {'cursor': cursor, 'limit': 50}),
  );
  NgBridgeJob _job(Map<String, dynamic> value) {
    _keys(value, {'job'});
    return NgBridgeJob.fromJson(value['job']);
  }

  Future<NgBridgeJob> get(String job) async =>
      _job(await _call('get', {'job_id': job}));
  Future<NgBridgeJob> hold(String job, int revision, String requestId) async =>
      _job(
        await _call('hold', {
          'job_id': job,
          'expected_job_revision': revision,
          'request_id': requestId,
        }),
      );

  Future<Uint8List> attachment(String job, NgBridgeAttachment manifest) async {
    final builder = BytesBuilder(copy: false);
    var offset = 0;
    while (offset < manifest.size) {
      final value = await _call('attachment', {
        'job_id': job,
        'attachment_id': manifest.id,
        'offset': offset,
        'limit': 65536,
      });
      _keys(value, {
        'attachment_id',
        'offset',
        'total_size',
        'next_offset',
        'content_base64',
      });
      if (value['attachment_id'] != manifest.id ||
          value['offset'] != offset ||
          value['total_size'] != manifest.size) {
        _invalid();
      }
      final encoded = _string(value['content_base64'], max: 87384);
      final data = base64Decode(encoded);
      if (data.isEmpty ||
          data.length > 65536 ||
          offset + data.length > manifest.size) {
        _invalid();
      }
      builder.add(data);
      offset += data.length;
      if (value['next_offset'] != (offset == manifest.size ? null : offset)) {
        _invalid();
      }
    }
    final bytes = builder.takeBytes();
    if (!owns()) throw const NgBridgeException(NgBridgeFailure.stale);
    if (sha256.convert(bytes).toString() != manifest.digest) _invalid();
    return bytes;
  }
}
