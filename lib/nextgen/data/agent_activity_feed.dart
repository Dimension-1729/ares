import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/bots/agent_activity.dart';
import '../../core/services/connection_mutation_barrier.dart';
import '../../core/services/connection_manager.dart' show SavedConnection;
import 'nextgen_gateway.dart';

/// One foreground poll per gateway object, shared by sidebar/Agents consumers.
/// Never merges a remote gateway's ids into another connection's global board.
class NgAgentActivityFeed extends ChangeNotifier with WidgetsBindingObserver {
  NgAgentActivityFeed._(this.gateway)
    : board = boardForConnection(gateway.connection),
      _account = ConnectionMutationBarrier.capture(gateway.connection.id) {
    board.addListener(_boardChanged);
  }

  static final _observed =
      Expando<({Object? account, AgentActivityBoard board})>();
  static AgentActivityBoard boardForConnection(SavedConnection connection) {
    final account = ConnectionMutationBarrier.capture(connection.id);
    final existing = _observed[connection];
    if (existing != null && identical(existing.account, account)) {
      return existing.board;
    }
    final board = AgentActivityBoard();
    _observed[connection] = (account: account, board: board);
    return board;
  }

  void _boardChanged() => notifyListeners();
  static final _feeds = Expando<NgAgentActivityFeed>();
  static NgAgentActivityFeed forGateway(NextGenGateway gateway) =>
      _feeds[gateway] ??= NgAgentActivityFeed._(gateway);

  final NextGenGateway gateway;
  AgentActivityBoard board;
  Object? _account;
  Timer? _timer;
  int _users = 0;
  int _generation = 0;
  int _failures = 0;
  bool _reading = false;
  bool _active = true;
  bool known = false;
  bool get foreground => _active;

  void retain() {
    if (++_users != 1) return;
    _active =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    ConnectionMutationBarrier.addListener(_accountChanged);
    unawaited(refresh());
  }

  void release() {
    if (_users == 0 || --_users != 0) return;
    _generation++;
    _timer?.cancel();
    _timer = null;
    known = false;
    board.setLiveSessions(const {});
    WidgetsBinding.instance.removeObserver(this);
    ConnectionMutationBarrier.removeListener(_accountChanged);
  }

  void _accountChanged() {
    final account = ConnectionMutationBarrier.capture(gateway.connection.id);
    if (identical(account, _account)) return;
    _account = account;
    _generation++;
    known = false;
    board.removeListener(_boardChanged);
    board = boardForConnection(gateway.connection);
    board.addListener(_boardChanged);
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _generation++;
    _timer?.cancel();
    if (!_active) {
      known = false;
      board.setLiveSessions(const {});
      notifyListeners();
    }
    if (_active) unawaited(refresh());
  }

  Future<void> refresh() async {
    if (_users == 0 || !_active || _reading) return;
    _timer?.cancel();
    _reading = true;
    final generation = _generation;
    final profile = gateway.profile;
    final account = ConnectionMutationBarrier.capture(gateway.connection.id);
    bool current() =>
        _users > 0 &&
        _active &&
        generation == _generation &&
        profile == gateway.profile &&
        ConnectionMutationBarrier.isCurrent(gateway.connection.id, account);
    try {
      if (!gateway.state.isConnected ||
          ConnectionMutationBarrier.isPending(gateway.connection.id)) {
        throw StateError('unavailable');
      }
      final result = await gateway.call(
        'session.active_list',
        const {},
        timeout: const Duration(seconds: 5),
      );
      if (!current()) return;
      known = result['sessions'] is List;
      board.setLiveSessions(AgentActivityBoard.parseActiveList(result));
      _failures = 0;
      notifyListeners();
    } catch (_) {
      if (!current()) return;
      known = false;
      board.setLiveSessions(const {});
      _failures++;
      notifyListeners();
    } finally {
      _reading = false;
      if (_users > 0 && _active) {
        _timer = Timer(
          Duration(seconds: _failures >= 3 ? 60 : 3),
          () => unawaited(refresh()),
        );
      }
    }
  }
}
