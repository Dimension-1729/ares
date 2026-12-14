import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'bots_review_fixture.dart';

Map<String, dynamic> cloneRoomJson(Object? value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

/// This file is a serialized production capture, not a permissive
/// fake schema: native admission, real card creation, normal authorized resume
/// and dashboard serializers were exercised by capture_room_contract.py.
class RoomContractFixture {
  RoomContractFixture()
    : data = cloneRoomJson(
        jsonDecode(
          File(
            'test/fixtures/room_observation_contract.json',
          ).readAsStringSync(),
        ),
      );
  final Map<String, dynamic> data;
  Map<String, dynamic> get active => cloneRoomJson(data['active']);
  Map<String, dynamic> get settled => cloneRoomJson(data['settled']);
  Map<String, dynamic> get capabilities => cloneRoomJson(data['capabilities']);
  Map<String, dynamic> get resume => cloneRoomJson(data['resume']);
  Map<String, dynamic> get activeLog => cloneRoomJson(data['log_active']);
  Map<String, dynamic> get settledLog => cloneRoomJson(data['log_settled']);
  Map<String, dynamic> get board => cloneRoomJson(data['board']);
  Map<String, dynamic> get detail => cloneRoomJson(data['task_detail']);
  Map<String, dynamic> get row =>
      cloneRoomJson((active['driver_status'] as Map)['member_activity'][0]);
  String get sessionId => row['session_id'] as String;
  String get profile => row['session_profile'] as String;
  String get memberId => row['member_id'] as String;
  String get taskId =>
      (active['kanban_tasks'] as List).first['task_id'] as String;
  String get boardName =>
      (active['kanban_tasks'] as List).first['board'] as String;
  String get roomId => (active['room'] as Map)['room_id'] as String;
  List<Map<String, dynamic>> get cards => [
    for (final column in board['columns'] as List)
      for (final card in column['tasks'] as List) cloneRoomJson(card),
  ];
}

class RoomContractGateway extends BotsReviewGateway {
  RoomContractGateway(this.fixture)
    : state = fixture.active,
      caps = fixture.capabilities,
      log = fixture.activeLog;
  final RoomContractFixture fixture;
  Map<String, dynamic> state;
  Map<String, dynamic> caps;
  Map<String, dynamic> log;
  Completer<Map<String, dynamic>>? resumeHold;
  bool denySession = false;
  Map<String, dynamic>? resumeOverride;
  final List<Map<String, dynamic>> publishedStates = [];

  void _keys(Map<String, dynamic> params, Set<String> keys) {
    if (params.keys.any((key) => !keys.contains(key))) {
      throw StateError('Unexpected wire keys: ${params.keys}');
    }
  }

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    switch (method) {
      case 'groups.capabilities':
        _keys(params, {});
        calls.add(BotsReviewCall(method, Map.of(params)));
        return {'result': cloneRoomJson(caps)};
      case 'groups.state':
        _keys(params, {'room_id', 'include_disbanded'});
        expect(params['room_id'], (state['room'] as Map)['room_id']);
        calls.add(BotsReviewCall(method, Map.of(params)));
        publishedStates.add(cloneRoomJson(state));
        return {'result': cloneRoomJson(state)};
      case 'groups.log':
        _keys(params, {'room_id', 'since_seq', 'limit'});
        expect(params['room_id'], (state['room'] as Map)['room_id']);
        calls.add(BotsReviewCall(method, Map.of(params)));
        final since = params['since_seq'] as int? ?? 0;
        final limit = params['limit'] as int? ?? 500;
        expect(limit, inInclusiveRange(1, 500));
        final events = (log['events'] as List)
            .where((event) => (event['seq'] as int) > since)
            .take(limit)
            .toList();
        final cursor = events.isEmpty ? since : events.last['seq'] as int;
        final latest = log['latest_seq'] as int? ?? log['cursor'] as int;
        return {
          'result': {
            ...log,
            'events': events,
            'cursor': cursor,
            'latest_seq': latest,
            'has_more': cursor < latest,
          },
        };
      case 'profiles.list':
        _keys(params, {'include_sessions'});
        calls.add(BotsReviewCall(method, Map.of(params)));
        // Do not synthesize an agent from a profile name. The room's own
        // member identity and attested session are sufficient for normal nav.
        return {
          'result': {'profiles': []},
        };
      case 'session.resume':
        _keys(params, {
          'session_id',
          'profile',
          'omit_messages',
          'defer_history',
          'source',
        });
        expect(params, {
          'session_id': fixture.sessionId,
          'profile': fixture.profile,
          'omit_messages': true,
          'defer_history': true,
          'source': 'desktop',
        });
        calls.add(BotsReviewCall(method, Map.of(params)));
        if (denySession) {
          return {
            'error': {'code': 403, 'message': 'PRIVATE_SESSION_DENIED'},
          };
        }
        if (resumeHold case final hold?) return hold.future;
        return {'result': resumeOverride ?? fixture.resume};
      default:
        // Refuse accidental canonical-chat creation/list fallback or spends.
        if (method.startsWith('session.') ||
            method == 'groups.send' ||
            method == 'groups.continue') {
          calls.add(BotsReviewCall(method, Map.of(params)));
          throw StateError('Unexpected action $method');
        }
        return super.handle(method, params);
    }
  }
}

/// Actual WorkspaceChatKanbanSource REST path, with production serialized
/// bodies. Unsupported ticket upgrades return 404 before any socket is opened.
class RoomContractHttp {
  RoomContractHttp(this.fixture) : board = fixture.board;
  final RoomContractFixture fixture;
  Map<String, dynamic> board;
  final List<http.Request> requests = [];
  late final http.Client client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/auth/password-login') {
      return http.Response(
        '{"ok":true}',
        200,
        headers: {'set-cookie': 'hermes_session_at=fixture-cookie'},
      );
    }
    if (request.method != 'GET') return http.Response('{}', 404);
    if (path.endsWith('/board')) {
      expect(request.url.queryParameters['board'], fixture.boardName);
      return http.Response(jsonEncode(board), 200);
    }
    if (path.endsWith('/boards')) {
      return http.Response(jsonEncode(fixture.data['boards']), 200);
    }
    if (path.endsWith('/tasks/${fixture.taskId}')) {
      return http.Response(jsonEncode(fixture.detail), 200);
    }
    return http.Response('{}', 404);
  });
  int get boardReads =>
      requests.where((request) => request.url.path.endsWith('/board')).length;

  void status(String status) {
    Map<String, dynamic>? linked;
    for (final column in board['columns'] as List) {
      final tasks = column['tasks'] as List;
      for (final task in tasks) {
        if (task['id'] == fixture.taskId) linked = cloneRoomJson(task);
      }
      tasks.removeWhere((task) => task['id'] == fixture.taskId);
    }
    if (linked == null) throw StateError('Missing captured card');
    linked['status'] = status;
    (board['columns'] as List)
        .firstWhere((column) => column['name'] == status)['tasks']
        .add(linked);
    board['latest_event_id'] = (board['latest_event_id'] as int) + 1;
  }
}

RemoteWorkspaceOwner roomContractOwner(
  RoomContractGateway gateway,
  RoomContractHttp http,
) {
  final dashboard = DashboardClient(
    host: '127.0.0.1',
    port: 9,
    username: 'fixture',
    password: 'fixture-password',
    gatewayProfile: 'work',
    httpClient: http.client,
  );
  final socket = BotsReviewSocket(dashboard.baseUrl, gateway);
  return RemoteWorkspaceOwner(
    connectionId: botsReviewConnection.id,
    expectedBaseUrl: dashboard.baseUrl,
    profile: 'work',
    dashboard: dashboard,
    connect: () async => socket,
    ownsSocket: (_) => true,
  );
}
