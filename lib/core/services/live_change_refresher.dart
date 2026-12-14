// Shared helpers for live gateway change-event watchers and session lifecycle
// events (`hermes-agent/tui_gateway/contracts/events.py` and `display.py`).
//
// Each open view binds a [LiveChangeRefresher] to the existing socket or
// gateway event stream so bursts coalesce, at most one read is in flight at a
// time, and backgrounded or covered views never poll.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/widgets.dart';

import 'ws_client.dart';

/// Debounced, single-in-flight, visibility-gated refresh scheduler for open
/// views reacting to gateway change-watcher events (`cron.changed`,
/// `groups.changed`, `projects.changed`, `skills.changed`, `platforms.changed`,
/// `pairing.changed`, `display.status`, `display.lease`).
class LiveChangeRefresher {
  LiveChangeRefresher({
    required this.refresh,
    this.debounce = const Duration(milliseconds: 300),
    this.isVisible,
  });

  final Future<void> Function() refresh;
  final Duration debounce;
  final bool Function()? isVisible;

  Timer? _timer;
  bool _inFlight = false;
  bool _pendingAfterFlight = false;
  bool _disposed = false;

  bool get isDisposed => _disposed;
  bool get isRefreshing => _inFlight;

  bool _canRun() {
    if (_disposed) return false;
    final check = isVisible;
    return check == null || check();
  }

  /// Schedules a debounced refresh when the owning view is visible.
  ///
  /// Repeated calls inside [debounce] coalesce into one trailing read. An
  /// event that arrives while a read is already in flight sets a pending flag
  /// so one follow-up read runs once the current read settles, ensuring updates
  /// that landed mid-read are never dropped.
  void notify() {
    if (!_canRun()) return;
    if (_inFlight) {
      _pendingAfterFlight = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(debounce, _run);
  }

  Future<void> _run() async {
    _timer = null;
    if (!_canRun()) return;
    if (_inFlight) {
      _pendingAfterFlight = true;
      return;
    }
    _inFlight = true;
    _pendingAfterFlight = false;
    try {
      await refresh();
    } catch (_) {
      // Background refreshes must never surface unhandled errors on the event
      // loop; the view owns its own error state inside `_refresh`.
    } finally {
      _inFlight = false;
      if (_pendingAfterFlight && _canRun()) {
        _pendingAfterFlight = false;
        _timer?.cancel();
        _timer = Timer(debounce, _run);
      } else {
        _pendingAfterFlight = false;
      }
    }
  }

  /// Cancels any scheduled or queued refresh without disposing the refresher.
  void cancelPending() {
    _timer?.cancel();
    _timer = null;
    _pendingAfterFlight = false;
  }

  /// Stops all timers and prevents any further refreshes.
  void dispose() {
    _disposed = true;
    cancelPending();
  }
}

/// Returns whether a [State] whose [BuildContext] is mounted is currently on
/// screen (its route is current, tickers are active, and the app is not
/// backgrounded).
bool isWidgetRouteVisible(
  BuildContext context, {
  required bool mounted,
  bool appActive = true,
}) {
  if (!mounted || !appActive || !context.mounted) return false;
  try {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    return TickerMode.valuesOf(context).enabled;
  } on FlutterError {
    // Called before initState finished or while the element is inactive.
    return false;
  }
}

/// Bounded LRU deduplicator for `broadcast_id` values carried on watcher
/// broadcasts (`groups.changed`, `projects.changed`, `sessions.changed`),
/// matching Hermes Desktop's `SEEN_BROADCAST_IDS_MAX = 256`
/// (`apps/desktop/src/store/live-sync.ts`).
class BroadcastIdDeduper {
  BroadcastIdDeduper({this.maxEntries = 256});

  final int maxEntries;
  final LinkedHashSet<String> _seen = LinkedHashSet<String>();

  /// Returns true if [broadcastId] is absent/empty or has not been observed
  /// yet, false when it is a duplicate copy of an earlier broadcast.
  bool accept(Object? broadcastId) {
    final id = broadcastId is String ? broadcastId.trim() : '';
    if (id.isEmpty) return true;
    if (!_seen.add(id)) return false;
    while (_seen.length > maxEntries) {
      _seen.remove(_seen.first);
    }
    return true;
  }

  void clear() => _seen.clear();
}

/// Matches a `projects.changed` payload against the active [profile]
/// (`hermes-agent/tui_gateway/contracts/events.py:930-945`).
///
/// Legacy empty `{}` payloads (no `profiles` list) always match so older
/// gateways keep refreshing.
bool matchesProjectsChanged(Map<String, dynamic> payload, {String? profile}) {
  final raw = payload['profiles'];
  if (raw is! List || raw.isEmpty) return true;
  final target = (profile?.trim().isNotEmpty == true)
      ? profile!.trim()
      : 'default';
  for (final entry in raw) {
    if (entry is String && entry.trim() == target) return true;
  }
  return false;
}

/// Matches a `groups.changed` payload against an open [roomId]
/// (`hermes-agent/tui_gateway/contracts/events.py:955-965`).
///
/// When [roomId] is null/empty (rooms list view), every broadcast matches.
/// When `room_ids` is absent/null (process-wide change), every open room
/// matches. When `room_ids` is present, only listed rooms match.
bool matchesGroupsChanged(Map<String, dynamic> payload, {String? roomId}) {
  final target = roomId?.trim() ?? '';
  if (target.isEmpty) return true;
  final raw = payload['room_ids'];
  if (raw == null) return true;
  if (raw is! List) return true;
  for (final entry in raw) {
    if (entry is String && entry == target) return true;
  }
  return false;
}

/// Matches a `display.status` or `display.lease` payload against the selected
/// profile key (`hermes-agent/tui_gateway/contracts/display.py:174-187`).
bool matchesDisplayProfile(Map<String, dynamic> payload, {String? profileKey}) {
  final target = profileKey?.trim() ?? '';
  if (target.isEmpty) return true;
  final raw = payload['profile_key'];
  if (raw is! String || raw.trim().isEmpty) return true;
  return raw.trim() == target;
}

/// Parsed `approval.cancelled` broadcast payload
/// (`hermes-agent/tui_gateway/contracts/events.py:605-622`).
@immutable
class ApprovalCancelledEvent {
  const ApprovalCancelledEvent({
    required this.sessionId,
    required this.storedSessionId,
    required this.reason,
    required this.cancelledCount,
    required this.requestIds,
  });

  final String sessionId;
  final String storedSessionId;
  final String reason;
  final int cancelledCount;
  final List<String> requestIds;

  static ApprovalCancelledEvent? fromEvent(StreamEvent event) {
    if (event.type != 'approval.cancelled') return null;
    final p = event.data;
    final sid = _nonEmptyStr(p['session_id']) ?? _nonEmptyStr(event.sessionId);
    final stored = _nonEmptyStr(p['stored_session_id']) ?? '';
    final reason = _nonEmptyStr(p['reason']) ?? '';
    final count = p['cancelled_count'] is num
        ? (p['cancelled_count'] as num).toInt()
        : 0;
    final rawIds = p['request_ids'];
    final ids = <String>[
      if (rawIds is List)
        for (final entry in rawIds)
          if (entry != null && entry.toString().trim().isNotEmpty)
            entry.toString().trim(),
    ];
    if (sid == null && stored.isEmpty && ids.isEmpty) return null;
    return ApprovalCancelledEvent(
      sessionId: sid ?? '',
      storedSessionId: stored,
      reason: reason,
      cancelledCount: count,
      requestIds: List<String>.unmodifiable(ids),
    );
  }
}

/// Parsed `session.reclaimed` broadcast payload
/// (`hermes-agent/tui_gateway/contracts/events.py:594-602`).
@immutable
class SessionReclaimedEvent {
  const SessionReclaimedEvent({
    required this.sessionId,
    required this.storedSessionId,
    required this.reason,
  });

  final String sessionId;
  final String storedSessionId;
  final String reason;

  static SessionReclaimedEvent? fromEvent(StreamEvent event) {
    if (event.type != 'session.reclaimed') return null;
    final p = event.data;
    final sid = _nonEmptyStr(p['session_id']) ?? _nonEmptyStr(event.sessionId);
    final stored = _nonEmptyStr(p['stored_session_id']) ?? '';
    final reason = _nonEmptyStr(p['reason']) ?? '';
    if (sid == null && stored.isEmpty) return null;
    return SessionReclaimedEvent(
      sessionId: sid ?? '',
      storedSessionId: stored,
      reason: reason,
    );
  }
}

/// Status values of `session.resume_progress`
/// (`hermes-agent/tui_gateway/contracts/events.py:576-591`).
enum ResumePhaseStatus { loading, complete, failed }

/// Parsed `session.resume_progress` event payload
/// (`hermes-agent/tui_gateway/contracts/events.py:582-591`).
@immutable
class SessionResumeProgressEvent {
  const SessionResumeProgressEvent({
    required this.phase,
    required this.status,
    this.messageCount,
    this.message,
  });

  final String phase;
  final ResumePhaseStatus status;
  final int? messageCount;
  final String? message;

  static SessionResumeProgressEvent? fromEvent(StreamEvent event) {
    if (event.type != 'session.resume_progress') return null;
    final p = event.data;
    final phase = _nonEmptyStr(p['phase']) ?? 'history';
    final status = switch (_nonEmptyStr(p['status'])) {
      'loading' => ResumePhaseStatus.loading,
      'complete' => ResumePhaseStatus.complete,
      'failed' => ResumePhaseStatus.failed,
      _ => null,
    };
    if (status == null) return null;
    final rawCount = p['message_count'];
    return SessionResumeProgressEvent(
      phase: phase,
      status: status,
      messageCount: rawCount is num ? rawCount.toInt() : null,
      message: _nonEmptyStr(p['message']),
    );
  }
}

String? _nonEmptyStr(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
