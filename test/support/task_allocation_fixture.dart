import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'bots_review_fixture.dart';
import 'room_contract_fixture.dart';

/// UI-only mutation double, based on captured native task DTOs. Native write
/// admission is separately exercised by validate_task_allocation.py.
class TaskAllocationGateway extends RoomContractGateway {
  TaskAllocationGateway(super.fixture) {
    (state['room'] as Map)['members'] = [
      {'member_id': 'local-work', 'profile': 'workbot'},
      {'member_id': 'local-research', 'profile': 'researchbot'},
      {
        'member_id': 'remote-work',
        'profile': 'outsider',
        'target': {'kind': 'peer', 'profile': 'outsider'},
      },
    ];
  }
  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'profiles.list') {
      calls.add(BotsReviewCall(method, Map.of(params)));
      return {
        'result': {
          'profiles': [
            for (final name in ['workbot', 'researchbot', 'outsider'])
              {'name': name, 'path': '/fixture/$name', 'is_default': false},
          ],
        },
      };
    }
    return super.handle(method, params);
  }
}

class TaskAllocationHttp extends RoomContractHttp {
  TaskAllocationHttp(super.fixture) : detail = fixture.detail;
  Map<String, dynamic> detail;
  final writes = <http.Request>[];
  final wire = <String, dynamic>{};
  Completer<void>? profilesHold;
  bool failWrite = false;
  bool failVerification = false;
  bool denyReads = false;

  @override
  http.Client get client => _client;

  late final http.Client _client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    http.Response reply(Object value, [int status = 200]) =>
        http.Response(jsonEncode(value), status);
    if (path == '/auth/password-login') {
      return http.Response(
        '{"ok":true}',
        200,
        headers: {'set-cookie': 'hermes_session_at=fixture-cookie'},
      );
    }
    if (path.endsWith('/profiles')) {
      if (profilesHold case final hold?) await hold.future;
      if (denyReads) return reply({}, 403);
      return reply({
        'profiles': [
          for (final name in ['workbot', 'researchbot', 'outsider'])
            {'name': name},
        ],
      });
    }
    if (path.endsWith('/boards')) return reply(fixture.data['boards']);
    if (path.endsWith('/board')) return reply(board);
    if (request.method == 'POST' && path.endsWith('/tasks')) {
      writes.add(request);
      wire['create'] = {
        'board': request.url.queryParameters['board'],
        'body': jsonDecode(request.body),
      };
      if (failWrite) return reply({'detail': 'refused'}, 409);
      final body = jsonDecode(request.body) as Map;
      (detail['task'] as Map).addAll(<String, dynamic>{
        'title': body['title'],
        'body': body['body'],
        'assignee': body['assignee'],
      });
      return reply({'task': detail['task']});
    }
    if (request.method == 'POST' && path.endsWith('/reassign')) {
      writes.add(request);
      wire['reassign'] = {
        'board': request.url.queryParameters['board'],
        'task_id': fixture.taskId,
        'body': jsonDecode(request.body),
      };
      if (failWrite) return reply({'detail': 'refused'}, 409);
      final body = jsonDecode(request.body) as Map;
      (detail['task'] as Map)['assignee'] = body['profile'];
      return reply({
        'ok': true,
        'task_id': fixture.taskId,
        'assignee': body['profile'],
      });
    }
    if (path.endsWith('/tasks/${fixture.taskId}')) {
      if (failVerification && writes.isNotEmpty) return reply({}, 503);
      return reply(detail);
    }
    return reply({}, 404);
  });
}
