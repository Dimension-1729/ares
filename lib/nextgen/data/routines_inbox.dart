// Routines / cron Inbox (`inbox.list`, `inbox.read`): lists scheduled-job runs
// delivered with `deliver=inbox`, newest first, with shared read state and
// live running status.
//
// Wire authority:
// - `hermes-agent/tui_gateway/contracts/canonical.py` (`InboxListParams`,
//   `InboxItem`, `InboxListResult`, `InboxReadParams`, `InboxReadResult`)
// - `hermes-agent/gateway/session_inbox.py` (`LIST_MAX = 200`, `list_items`,
//   `mark_read`)
// - `hermes-agent/apps/desktop/src/store/inbox.ts`
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/models/session.dart';
import '../../core/services/ws_client.dart';
import 'nextgen_gateway.dart';
import 'slash_exec.dart' show ngIsMethodNotFound;

/// One scheduled-job run filed into the profile's Inbox.
///
/// Mirrors `InboxItem` in `tui_gateway/contracts/canonical.py:521-531`.
@immutable
class RoutinesInboxItem {
  const RoutinesInboxItem({
    required this.sessionId,
    required this.jobId,
    required this.jobName,
    required this.deliveredAt,
    required this.preview,
    required this.unread,
    required this.running,
  });

  final String sessionId;
  final String jobId;
  final String jobName;

  /// Delivery timestamp in Unix seconds.
  final double deliveredAt;
  final String preview;
  final bool unread;
  final bool running;

  factory RoutinesInboxItem.fromJson(Map<String, dynamic> json) {
    final sessionId = (json['session_id'] ?? '').toString();
    final jobId = (json['job_id'] ?? '').toString();
    final rawJobName = (json['job_name'] ?? '').toString().trim();
    final deliveredRaw = json['delivered_at'];
    final deliveredAt = deliveredRaw is num
        ? deliveredRaw.toDouble()
        : double.tryParse('$deliveredRaw') ?? 0.0;
    return RoutinesInboxItem(
      sessionId: sessionId,
      jobId: jobId,
      jobName: rawJobName.isNotEmpty ? rawJobName : jobId,
      deliveredAt: deliveredAt,
      preview: (json['preview'] ?? '').toString(),
      unread: json['unread'] == true,
      running: json['running'] == true,
    );
  }

  RoutinesInboxItem copyWith({bool? unread, bool? running}) =>
      RoutinesInboxItem(
        sessionId: sessionId,
        jobId: jobId,
        jobName: jobName,
        deliveredAt: deliveredAt,
        preview: preview,
        unread: unread ?? this.unread,
        running: running ?? this.running,
      );

  /// Session-shaped handle for opening the run in NextGen chat.
  ///
  /// Matches Desktop's `inboxRun` (`apps/desktop/src/app/inbox/index.tsx:44`):
  /// a finished item is closed (continuable on reply), whilst a running item
  /// stays active with no `endedAt`.
  Session toSession() => Session(
    id: sessionId,
    title: jobName,
    model: '',
    source: 'cron',
    messageCount: 0,
    startedAt: deliveredAt,
    lastActive: deliveredAt,
    endedAt: running ? null : deliveredAt,
    isActive: running,
    preview: preview,
    unread: unread,
  );
}

/// Parsed response for `inbox.list` (`InboxListResult` in
/// `tui_gateway/contracts/canonical.py:533-536`).
@immutable
class RoutinesInboxListResult {
  const RoutinesInboxListResult({
    required this.items,
    required this.unreadCount,
  });

  final List<RoutinesInboxItem> items;
  final int unreadCount;

  factory RoutinesInboxListResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <RoutinesInboxItem>[
      if (rawItems is List)
        for (final entry in rawItems)
          if (entry is Map)
            RoutinesInboxItem.fromJson(Map<String, dynamic>.from(entry)),
    ];
    final rawCount = json['unread_count'];
    final unreadCount = rawCount is num
        ? rawCount.toInt()
        : items.where((item) => item.unread).length;
    return RoutinesInboxListResult(
      items: List.unmodifiable(items),
      unreadCount: unreadCount < 0 ? 0 : unreadCount,
    );
  }
}

/// Parsed response for `inbox.read` (`InboxReadResult` in
/// `tui_gateway/contracts/canonical.py:547-550`).
@immutable
class RoutinesInboxReadResult {
  const RoutinesInboxReadResult({
    required this.sessionId,
    required this.unread,
  });

  final String sessionId;
  final bool unread;

  factory RoutinesInboxReadResult.fromJson(Map<String, dynamic> json) =>
      RoutinesInboxReadResult(
        sessionId: (json['session_id'] ?? '').toString(),
        unread: json['unread'] == true,
      );
}

/// Live state for the active gateway connection's Routines Inbox.
///
/// Reuses the [NextGenGateway] socket already owned by the app; never dials on
/// its own. Stays hidden (`available == false`) on gateways older than Hermes
/// 1.0 that answer `inbox.list` with JSON-RPC `-32601`.
class NgRoutinesInboxModel extends ChangeNotifier {
  NgRoutinesInboxModel(
    this.gateway, {
    Duration tickCoalesce = const Duration(milliseconds: 1500),
  }) : tickCoalesceDuration = tickCoalesce {
    _reconnectedSub = gateway.reconnected.listen(_onReconnected);
    _eventsSub = gateway.events.listen(_onEvent);
    if (gateway.state.isConnected) {
      unawaited(refresh());
    }
  }

  /// Whole server window (`LIST_MAX = 200` in `gateway/session_inbox.py:33`).
  static const int listLimit = 200;

  final NextGenGateway gateway;
  final Duration tickCoalesceDuration;

  List<RoutinesInboxItem> _items = const [];
  List<RoutinesInboxItem> get items => _items;

  int _unreadCount = 0;
  int get unreadCount => _unreadCount;

  /// False until the connected gateway answers `inbox.list`; false again on
  /// `-32601` so older gateways hide the destination cleanly.
  bool _available = false;
  bool get available => _available;

  /// True once the first `inbox.list` has landed on this connection.
  bool _loaded = false;
  bool get loaded => _loaded;

  bool _loading = false;
  bool get loading => _loading;

  /// Non-null only when the initial load failed (excluding `-32601`).
  String? _loadError;
  String? get loadError => _loadError;

  /// Optimistic `session_id -> unread` writes awaiting server confirmation so
  /// an in-flight `inbox.list` cannot repaint the stale state over a tap.
  final Map<String, bool> _pendingWrites = {};

  bool _unsupportedOnSocket = false;
  bool _disposed = false;
  Future<void>? _inFlight;
  bool _rerunRequested = false;
  Timer? _tickTimer;
  StreamSubscription<void>? _reconnectedSub;
  StreamSubscription<StreamEvent>? _eventsSub;

  void _onReconnected(void _) {
    if (_disposed) return;
    _unsupportedOnSocket = false;
    unawaited(refresh());
  }

  void _onEvent(StreamEvent event) {
    if (_disposed || _unsupportedOnSocket) return;
    if (event.type != 'sessions.changed') return;
    if (!gateway.state.isConnected) return;
    _tickTimer ??= Timer(tickCoalesceDuration, () {
      _tickTimer = null;
      if (!_disposed && !_unsupportedOnSocket && gateway.state.isConnected) {
        unawaited(refresh());
      }
    });
  }

  /// Fetches `inbox.list` over the already-open gateway socket.
  ///
  /// Coalesced: concurrent calls collapse into at most one trailing fetch.
  Future<void> refresh() {
    if (_disposed || !gateway.state.isConnected) {
      return Future<void>.value();
    }
    final active = _inFlight;
    if (active != null) {
      _rerunRequested = true;
      return active;
    }
    final run = _drainRefresh();
    _inFlight = run;
    return run;
  }

  Future<void> _drainRefresh() async {
    try {
      do {
        _rerunRequested = false;
        await _fetchOnce();
      } while (_rerunRequested && !_disposed && gateway.state.isConnected);
    } finally {
      _inFlight = null;
    }
  }

  Future<void> _fetchOnce() async {
    if (_disposed || !gateway.state.isConnected) return;
    _loading = true;
    notifyListeners();
    try {
      final raw = await gateway.call('inbox.list', const {'limit': listLimit});
      if (_disposed) return;
      _commit(RoutinesInboxListResult.fromJson(raw));
    } catch (e) {
      if (_disposed) return;
      if (_isMissingMethod(e)) {
        _unsupportedOnSocket = true;
        _available = false;
        _items = const [];
        _unreadCount = 0;
        _loaded = false;
        _loadError = null;
        _pendingWrites.clear();
      } else if (!_loaded) {
        _loadError = _cleanError(e);
      }
      // After a landed list a failure is transient: keep existing items.
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  void _commit(RoutinesInboxListResult response) {
    final merged = <RoutinesInboxItem>[];
    for (final item in response.items) {
      final written = _pendingWrites[item.sessionId];
      if (written == null) {
        merged.add(item);
        continue;
      }
      if (written == item.unread) {
        _pendingWrites.remove(item.sessionId);
      }
      merged.add(item.copyWith(unread: written));
    }
    var count = response.unreadCount;
    for (final entry in _pendingWrites.entries) {
      final listed = response.items
          .where((item) => item.sessionId == entry.key)
          .firstOrNull;
      if (listed != null && listed.unread != entry.value) {
        count += entry.value ? 1 : -1;
      }
    }
    _items = List.unmodifiable(merged);
    _unreadCount = count < 0 ? 0 : count;
    _available = true;
    _loaded = true;
    _loadError = null;
  }

  bool _paintUnread(String sessionId, bool unread) {
    final index = _items.indexWhere((item) => item.sessionId == sessionId);
    if (index < 0 || _items[index].unread == unread) return false;
    final next = List<RoutinesInboxItem>.of(_items);
    next[index] = next[index].copyWith(unread: unread);
    _items = List.unmodifiable(next);
    final updatedCount = _unreadCount + (unread ? 1 : -1);
    _unreadCount = updatedCount < 0 ? 0 : updatedCount;
    notifyListeners();
    return true;
  }

  /// Marks one Inbox run read (or unread) via `inbox.read`.
  ///
  /// Applies optimistically and rolls back if the gateway refuses.
  Future<void> markRead(String sessionId, {bool read = true}) async {
    if (_disposed || !gateway.state.isConnected) return;
    final targetUnread = !read;
    if (!_paintUnread(sessionId, targetUnread)) return;
    _pendingWrites[sessionId] = targetUnread;
    try {
      final raw = await gateway.call('inbox.read', {
        'session_id': sessionId,
        'read': read,
      });
      if (_disposed) return;
      final receipt = RoutinesInboxReadResult.fromJson(raw);
      if (_pendingWrites[sessionId] == targetUnread) {
        _pendingWrites.remove(sessionId);
      }
      if (receipt.unread != targetUnread) {
        _paintUnread(sessionId, receipt.unread);
      }
    } catch (e) {
      if (_disposed) return;
      if (_pendingWrites[sessionId] == targetUnread) {
        _pendingWrites.remove(sessionId);
      }
      _paintUnread(sessionId, read);
      if (_isMissingMethod(e)) {
        _unsupportedOnSocket = true;
        _available = false;
        _items = const [];
        _unreadCount = 0;
        _loaded = false;
        _loadError = null;
        notifyListeners();
        return;
      }
      rethrow;
    }
  }

  static bool _isMissingMethod(Object error) {
    if (error is JsonRpcError) {
      if (ngIsMethodNotFound(error)) return true;
      final lower = error.message.toLowerCase();
      return lower.contains('unknown method') ||
          lower.contains('method not found');
    }
    return false;
  }

  static String _cleanError(Object error) {
    if (error is JsonRpcError) return error.message;
    return '$error'.replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    _disposed = true;
    _tickTimer?.cancel();
    _reconnectedSub?.cancel();
    _eventsSub?.cancel();
    super.dispose();
  }
}
