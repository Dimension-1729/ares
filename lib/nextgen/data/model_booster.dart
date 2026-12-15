// Quota booster: read-only status of the gateway's `model-booster` plugin,
// plus pause and resume.
//
// The plugin runs on the Hermes host. When a subscription allowance resets
// within its horizon (24 hours) and still has quota left, it makes that
// subscription's model the default at high effort, then restores the previous
// default when the allowance runs out or resets. This file only reads what the
// plugin reports through the dashboard (`/api/plugins/model-booster/…`); it
// never decides anything itself.
import 'package:flutter/foundation.dart';

import '../../core/services/connection_manager.dart';

/// A finite number, or null. Missing or malformed values stay unknown.
double? _num(Object? v) =>
    v is num && !v.isNaN && v.isFinite ? v.toDouble() : null;

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

/// An ISO time with an explicit offset, or null. Times without an offset are
/// rejected rather than guessed as local or UTC.
DateTime? _time(Object? v) {
  if (v is! String) return null;
  if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(v)) return null;
  return DateTime.tryParse(v)?.toUtc();
}

double? _percent(Object? v) {
  final n = _num(v);
  return n?.clamp(0, 100).toDouble();
}

class NgBoosterRule {
  const NgBoosterRule({
    required this.id,
    required this.provider,
    required this.window,
    required this.target,
    required this.effort,
    required this.remainingPercent,
    required this.resetsAt,
    required this.eligible,
    required this.active,
    required this.reason,
  });

  final String id;
  final String provider;
  final String window;
  final String target;
  final String? effort;
  final double? remainingPercent;
  final DateTime? resetsAt;
  final bool eligible;
  final bool active;
  final String? reason;

  static NgBoosterRule? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final window = _str(json['window']);
    final target = _str(json['target']);
    if (id == null || window == null || target == null) return null;
    return NgBoosterRule(
      id: id,
      provider: _str(json['provider']) ?? '',
      window: window,
      target: target,
      effort: _str(json['effort']),
      remainingPercent: _percent(json['remaining_percent']),
      resetsAt: _time(json['resets_at']),
      eligible: json['eligible'] == true,
      active: json['active'] == true,
      reason: _str(json['reason']),
    );
  }
}

class NgBoosterActive {
  const NgBoosterActive({
    required this.ruleId,
    required this.target,
    required this.effort,
    required this.window,
    required this.resetsAt,
    required this.startedAt,
    required this.remainingPercent,
  });

  final String ruleId;

  /// `provider/model`, as the plugin reports it.
  final String target;
  final String? effort;

  /// The allowance that caused the boost (`provider|window label`).
  final String window;
  final DateTime? resetsAt;
  final DateTime? startedAt;
  final double? remainingPercent;

  /// The window label without the provider prefix.
  String get windowLabel {
    final i = window.indexOf('|');
    return i < 0 ? window : window.substring(i + 1);
  }

  static NgBoosterActive? fromJson(Object? json) {
    if (json is! Map) return null;
    final ruleId = _str(json['rule_id']);
    final target = _str(json['target']);
    if (ruleId == null || target == null) return null;
    return NgBoosterActive(
      ruleId: ruleId,
      target: target,
      effort: _str(json['effort']),
      window: _str(json['window_key']) ?? '',
      resetsAt: _time(json['reset_at']),
      startedAt: _time(json['started_at']),
      remainingPercent: _percent(json['remaining_percent']),
    );
  }
}

class NgBoosterEvent {
  const NgBoosterEvent({
    required this.action,
    required this.at,
    this.from,
    this.to,
    this.reason,
  });

  /// start, switch, revert, abandon, heal, would_start, would_switch, error.
  final String action;
  final DateTime? at;
  final String? from;
  final String? to;
  final String? reason;

  static NgBoosterEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final action = _str(json['action']);
    if (action == null) return null;
    return NgBoosterEvent(
      action: action,
      at: _time(json['ts']),
      from: _str(json['from']),
      to: _str(json['to']),
      reason: _str(json['reason']),
    );
  }
}

enum NgBoosterState { boosting, watching, observing, paused }

class NgBoosterStatus {
  const NgBoosterStatus({
    required this.paused,
    required this.observeOnly,
    required this.horizonHours,
    required this.mainModel,
    required this.baselineModel,
    required this.active,
    required this.usageFresh,
    required this.updatedAt,
    required this.error,
    required this.rules,
    required this.events,
  });

  final bool paused;
  final bool observeOnly;
  final int horizonHours;
  final String? mainModel;
  final String? baselineModel;
  final NgBoosterActive? active;
  final bool usageFresh;
  final DateTime? updatedAt;
  final String? error;
  final List<NgBoosterRule> rules;
  final List<NgBoosterEvent> events;

  /// Whether the plugin has run at least once (a status file exists).
  bool get hasRun => updatedAt != null;

  NgBoosterState get state {
    if (paused) return NgBoosterState.paused;
    if (active != null) return NgBoosterState.boosting;
    if (observeOnly) return NgBoosterState.observing;
    return NgBoosterState.watching;
  }

  /// Parses `GET /api/plugins/model-booster/status`. Throws [FormatException]
  /// when the answer is not the plugin's shape at all.
  factory NgBoosterStatus.fromJson(Map<String, dynamic> json) {
    if (json['installed'] != true) {
      throw const FormatException('Not a model-booster status');
    }
    final status = json['status'];
    final s = status is Map ? status : const <String, dynamic>{};
    final usage = s['usage'] is Map ? s['usage'] as Map : const {};
    final horizon = _num(s['horizon_hours']);
    return NgBoosterStatus(
      paused: json['paused'] == true,
      observeOnly: s['mode'] != 'active',
      horizonHours: horizon == null || horizon <= 0 ? 24 : horizon.round(),
      mainModel: _str(s['main_model']),
      baselineModel: _str(s['baseline_model']),
      active: NgBoosterActive.fromJson(s['active']),
      usageFresh: usage['fresh'] == true,
      updatedAt: _time(s['updated_at']),
      error: _str(s['error']),
      rules: [
        for (final r in (s['rules'] is List ? s['rules'] as List : const []))
          ?NgBoosterRule.fromJson(r),
      ],
      events: [
        for (final e
            in (json['events'] is List ? json['events'] as List : const []))
          ?NgBoosterEvent.fromJson(e),
      ],
    );
  }
}

/// Loads the booster status for one gateway. Answers for a gateway the page
/// has since left are dropped (the controller is disposed with it).
class NgModelBoosterController extends ChangeNotifier {
  NgModelBoosterController(this._client);

  static const _base = 'plugins/model-booster';

  final DashboardClient _client;
  int _generation = 0;
  bool _disposed = false;

  NgBoosterStatus? status;
  bool loading = false;
  bool failed = false;

  /// The gateway has no booster plugin (or it is not enabled). The section
  /// is hidden rather than shown as an error.
  bool notInstalled = false;
  bool changing = false;

  Future<void> load() async {
    if (loading || _disposed) return;
    final generation = ++_generation;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final json = await _client.apiGet('$_base/status');
      if (_disposed || generation != _generation) return;
      status = NgBoosterStatus.fromJson(json);
      notInstalled = false;
    } on DashboardHttpException catch (e) {
      if (_disposed || generation != _generation) return;
      if (e.statusCode == 404) {
        notInstalled = true;
        status = null;
      } else {
        failed = true;
      }
    } catch (_) {
      if (_disposed || generation != _generation) return;
      failed = true;
    }
    loading = false;
    notifyListeners();
  }

  /// Pauses or resumes. Returns whether the gateway accepted the change. A
  /// pause restores the previous default model on the host.
  Future<bool> setPaused(bool paused) async {
    if (changing || _disposed) return false;
    final generation = ++_generation;
    changing = true;
    notifyListeners();
    var ok = false;
    try {
      // The host applies the change before answering (it rewrites its
      // config), which can take a while on a cold quota read.
      final json = await _client.apiPost(
        '$_base/${paused ? 'pause' : 'resume'}',
        timeout: const Duration(seconds: 60),
      );
      if (_disposed || generation != _generation) return false;
      status = NgBoosterStatus.fromJson(json);
      ok = json['ok'] == true;
    } catch (_) {
      if (_disposed || generation != _generation) return false;
    }
    changing = false;
    // A load that was running when the change started was superseded.
    loading = false;
    notifyListeners();
    return ok;
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
