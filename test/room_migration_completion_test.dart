// Bounded multi-peer "Start again without peer" migration completion tests:
// three real loopback gateways validated against strictAuthorityRefusal,
// durable account-namespaced provenance, fresh authoritative readiness and
// source-drift fencing, lost create/disband idempotency, and BotRoomScreen
// 320px/2x UI verification.
//
// Wire contracts pinned to Hermes Agent v1.0.0:
// - `hermes-agent/gateway/session_group_controls.py:16-62,281-325`
// - `hermes-agent/tui_gateway/contracts/groups_bot_relay.py:152-391,554-596`
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/client_certificate.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/cross_machine_rooms.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'support/bots_review_fixture.dart';
import 'support/room_conversation_scroll.dart';
import 'support/strict_authority_gateway.dart';

const _digestB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _digestC =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
const _digestD =
    'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';

Map<String, dynamic> _peerCatalog({
  required String installId,
  required String profile,
  required String endpointUrl,
  required String digest,
  String transportSecurity = 'loopback',
}) => {
  'installation_id': installId,
  'protocol_versions': [2],
  'link_modes': ['direct'],
  'persistent_process': true,
  'text': true,
  'attachments': false,
  'execution_policy': {
    'version': 1,
    'target_profile': profile,
    'enabled_toolsets': ['terminal'],
    'approval_mode': 'manual',
    'max_iterations': 25,
    'policy_digest':
        '1111111111111111111111111111111111111111111111111111111111111111',
  },
  'catalog_digest': digest,
  'endpoint': {
    'available': true,
    'url': endpointUrl,
    'transport_security': transportSecurity,
  },
};

class _StrictLoopbackGateway {
  _StrictLoopbackGateway._(
    this._server,
    this.token,
    this.expectedCustomHeader,
    this.handler,
  );

  final HttpServer _server;
  final String token;
  final String expectedCustomHeader;
  FutureOr<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  handler;

  final List<Map<String, String>> observedHeaders = [];
  final List<({String method, Map<String, dynamic> params})> calls = [];
  final List<({String method, Map<String, dynamic> refusal})> contractRefusals =
      [];
  final List<WebSocket> _sockets = [];

  int get port => _server.port;
  String get baseUrl => 'http://127.0.0.1:$port';

  static Future<_StrictLoopbackGateway> start({
    required String token,
    required String expectedCustomHeader,
    required FutureOr<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    )
    handler,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final gw = _StrictLoopbackGateway._(
      server,
      token,
      expectedCustomHeader,
      handler,
    );
    server.listen(gw._serve);
    return gw;
  }

  SavedConnection savedConnection({
    required String id,
    required String label,
    String? profile,
    String? username,
  }) => SavedConnection(
    id: id,
    label: label,
    host: '127.0.0.1',
    port: port,
    dashboardPortOverride: port,
    apiKey: 'secret-api-key-$id',
    dashboardUsername: username,
    dashboardPassword: username == null ? null : 'secret-pass-$username',
    desktopGatewayUrl: baseUrl,
    singleLogin: true,
    signInMethod: 'token',
    deploymentToken: token,
    customHeaders: {'X-Origin-Secret': expectedCustomHeader},
    gatewayProfile: profile,
  );

  Future<void> _serve(HttpRequest request) async {
    final headers = <String, String>{};
    request.headers.forEach((name, values) {
      headers[name.toLowerCase()] = values.join(', ');
    });
    observedHeaders.add(headers);

    if (request.uri.path == '/api/ws' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      final offered = request.headers.value('sec-websocket-protocol');
      final ws = await WebSocketTransformer.upgrade(
        request,
        protocolSelector: offered == null ? null : (_) => 'hermes-gateway-v1',
      );
      _sockets.add(ws);
      ws.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': {
            'type': 'gateway.ready',
            'payload': {
              'change_events': true,
              'heartbeat': true,
              'replay_epoch': 'strict-epoch',
              'session_authority': true,
            },
          },
        }),
      );
      ws.listen((raw) async {
        final frame = jsonDecode(raw as String) as Map<String, dynamic>;
        final id = frame['id'];
        final method = frame['method'] as String? ?? '';
        final params = frame['params'] is Map
            ? Map<String, dynamic>.from(frame['params'] as Map)
            : <String, dynamic>{};
        if (method == 'gateway.ping') {
          ws.add(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'ok': true},
            }),
          );
          return;
        }
        calls.add((method: method, params: params));
        final refusal = strictAuthorityRefusal(method, params);
        if (refusal != null) {
          contractRefusals.add((method: method, refusal: refusal));
          ws.add(jsonEncode({'jsonrpc': '2.0', 'id': id, 'error': refusal}));
          return;
        }
        final answer = await handler(method, params);
        if (answer['__drop_connection__'] == true) {
          await ws.close();
          return;
        }
        if (answer.containsKey('error')) {
          ws.add(
            jsonEncode({'jsonrpc': '2.0', 'id': id, 'error': answer['error']}),
          );
        } else {
          ws.add(jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': answer}));
        }
      });
      return;
    }

    if (request.uri.path == '/api/webapp/socket-ticket') {
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ticket': 'ticket-$token'}));
      await request.response.close();
      return;
    }

    request.response
      ..statusCode = 404
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'detail': 'Not Found'}));
    await request.response.close();
  }

  Future<void> close() async {
    for (final s in _sockets) {
      await s.close();
    }
    _sockets.clear();
    await _server.close(force: true);
  }
}

class _FakeWidgetPeerSession implements PeerGatewaySession {
  _FakeWidgetPeerSession(this.connection, this.gateway)
    : _owner = botsReviewOwner(gateway);

  @override
  final SavedConnection connection;
  final BotsReviewGateway gateway;
  final RemoteWorkspaceOwner _owner;
  WorkspacePane? _pane;

  @override
  Future<WorkspaceTarget> bindTarget() {
    _pane?.close();
    final pane = _pane = _owner.pane();
    return pane.bind(_owner.route());
  }

  @override
  void close() {
    _pane?.close();
    _owner.close();
  }
}

Widget _sizedApp(Widget home, {double textScale = 1.0}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: home,
);

Map<String, dynamic> _roomPayload({
  required String roomId,
  required String name,
  required String authorityGatewayId,
  required int authorityEpoch,
  required int revision,
  required List<Map<String, dynamic>> members,
  double? disbandedAt,
}) => {
  'room_id': roomId,
  'name': name,
  'authority_gateway_id': authorityGatewayId,
  'authority_epoch': authorityEpoch,
  'revision': revision,
  'members': members,
  'created_at': 1750000000.0,
  'updated_at': 1750000000.0,
  'disbanded_at': ?disbandedAt,
};

List<Map<String, dynamic>> _multiPeerOriginalMembers() => [
  {
    'member_id': 'workbot',
    'profile': 'workbot',
    'handle': 'workbot',
    'display_name': 'WorkBot',
    'target': {'kind': 'local', 'profile': 'workbot'},
  },
  {
    'member_id': 'beta-b',
    'profile': 'beta',
    'handle': 'beta-b',
    'display_name': 'Beta · Node B',
    'target': {
      'kind': 'peer',
      'peer_id': 'install:peer-b',
      'installation_id': 'install:peer-b',
      'profile': 'beta',
      'capability_digest': _digestB,
    },
  },
  {
    'member_id': 'gamma-c',
    'profile': 'gamma',
    'handle': 'gamma-c',
    'display_name': 'Gamma · Node C',
    'target': {
      'kind': 'peer',
      'peer_id': 'install:peer-c',
      'installation_id': 'install:peer-c',
      'profile': 'gamma',
      'capability_digest': _digestC,
    },
  },
  {
    'member_id': 'delta-d',
    'profile': 'delta',
    'handle': 'delta-d',
    'display_name': 'Delta · Node D',
    'target': {
      'kind': 'peer',
      'peer_id': 'install:peer-d',
      'installation_id': 'install:peer-d',
      'profile': 'delta',
      'capability_digest': _digestD,
    },
  },
];

void _assertNoSecretsInPrefs(
  SharedPreferences prefs,
  Iterable<String> forbiddenSecrets,
) {
  for (final key in prefs.getKeys()) {
    final val = prefs.get(key);
    final serialized = '$key::$val';
    for (final secret in forbiddenSecrets) {
      expect(
        serialized,
        isNot(contains(secret)),
        reason: 'Secret "$secret" leaked into SharedPreferences key $key',
      );
    }
    if (key.startsWith('ares.room_migration')) {
      expect(serialized, isNot(contains('"grant"')));
      expect(serialized, isNot(contains('deployment_token')));
      expect(serialized, isNot(contains('dashboard_password')));
      expect(serialized, isNot(contains('api_key')));
    }
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });

  tearDown(() {
    HermesSignInVault.resetForTesting();
  });

  group('Three-gateway contract & migration provenance service tests', () {
    HttpOverrides? oldHttp;

    setUp(() {
      // Allow real loopback sockets inside TestWidgetsFlutterBinding.
      oldHttp = HttpOverrides.current;
      HttpOverrides.global = null;
    });

    tearDown(() {
      HttpOverrides.global = oldHttp;
    });

    test(
      'multi-peer Start again without peer preserves original until all retained peers rejoin and explicit completion runs; zero secrets persisted',
      () async {
        final homeRooms = <String, Map<String, dynamic>>{
          'room-orig-3gw': _roomPayload(
            roomId: 'room-orig-3gw',
            name: 'Three-Node Ops',
            authorityGatewayId: 'install:home-a',
            authorityEpoch: 2,
            revision: 5,
            members: _multiPeerOriginalMembers(),
          ),
        };
        final peerRoutes = <String, List<Map<String, dynamic>>>{
          'room-orig-3gw': [
            {
              'room_id': 'room-orig-3gw',
              'member_id': 'beta-b',
              'status': 'ready',
            },
            {
              'room_id': 'room-orig-3gw',
              'member_id': 'gamma-c',
              'status': 'ready',
            },
            {
              'room_id': 'room-orig-3gw',
              'member_id': 'delta-d',
              'status': 'unavailable',
            },
          ],
        };
        final disbandCalls = <String>[];

        final gatewayHome = await _StrictLoopbackGateway.start(
          token: 'home-secret-token-a',
          expectedCustomHeader: 'home-hdr-a',
          handler: (method, params) {
            switch (method) {
              case 'groups.create':
                final roomId = params['room_id'] as String;
                final created = homeRooms.putIfAbsent(
                  roomId,
                  () => _roomPayload(
                    roomId: roomId,
                    name: params['name'] as String,
                    authorityGatewayId: 'install:home-a',
                    authorityEpoch: 2,
                    revision: 1,
                    members: (params['members'] as List)
                        .cast<Map<String, dynamic>>(),
                  ),
                );
                peerRoutes.putIfAbsent(roomId, () => []);
                return {'room': created};
              case 'groups.state':
                final roomId = params['room_id'] as String;
                final r = homeRooms[roomId];
                if (r == null) {
                  return {
                    'error': {
                      'code': 4113,
                      'message': 'Room not found',
                      'data': {'reason': 'room_not_found'},
                    },
                  };
                }
                if (r['disbanded_at'] != null &&
                    params['include_disbanded'] != true) {
                  return {
                    'error': {
                      'code': 4114,
                      'message': 'Room disbanded',
                      'data': {'reason': 'room_disbanded'},
                    },
                  };
                }
                return {
                  'room': r,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': peerRoutes[roomId] ?? const [],
                  },
                };
              case 'groups.peer.register':
                final roomId = params['room_id'] as String;
                final memberId = params['member_id'] as String;
                final list = peerRoutes.putIfAbsent(roomId, () => []);
                list.removeWhere((e) => e['member_id'] == memberId);
                list.add({
                  'room_id': roomId,
                  'member_id': memberId,
                  'status': 'ready',
                });
                return {
                  'registered': true,
                  'mode': 'direct',
                  'transport_security': 'loopback',
                  'target_install_id': params['catalog']['installation_id'],
                  'target_profile': params['target_profile'],
                };
              case 'groups.disband':
                final roomId = params['room_id'] as String;
                disbandCalls.add(roomId);
                final r = homeRooms[roomId]!;
                final already = r['disbanded_at'] != null;
                r['disbanded_at'] ??= 1750000500.0;
                return {
                  'tombstone': {
                    'room_id': roomId,
                    'disbanded_at': r['disbanded_at'],
                    'idempotent': already,
                  },
                };
              default:
                return {};
            }
          },
        );
        addTearDown(gatewayHome.close);

        late final _StrictLoopbackGateway gatewayPeerB;
        gatewayPeerB = await _StrictLoopbackGateway.start(
          token: 'peer-b-secret-token',
          expectedCustomHeader: 'peer-b-hdr',
          handler: (method, params) {
            final cat = _peerCatalog(
              installId: 'install:peer-b',
              profile: 'beta',
              endpointUrl: '${gatewayPeerB.baseUrl}/p/beta',
              digest: _digestB,
            );
            if (method == 'groups.capabilities') {
              return {
                'protocol_version': 2,
                'driver': true,
                'persistent_process': true,
                'authority_gateway_id': 'install:peer-b',
                'room_link': {
                  'enabled': true,
                  'profile': 'beta',
                  'catalog': cat,
                  'endpoint': cat['endpoint'],
                },
                'features': ['peer_renewal_horizon'],
                'methods': ['groups.peer.invite', 'groups.peer.revoke'],
                'max_log_limit': 500,
              };
            }
            if (method == 'groups.peer.invite') {
              return {
                'grant': 'grant-secret-for-beta-b',
                'target_profile': 'beta',
                'catalog': cat,
                'endpoint': cat['endpoint'],
              };
            }
            return {};
          },
        );
        addTearDown(gatewayPeerB.close);

        late final _StrictLoopbackGateway gatewayPeerC;
        gatewayPeerC = await _StrictLoopbackGateway.start(
          token: 'peer-c-secret-token',
          expectedCustomHeader: 'peer-c-hdr',
          handler: (method, params) {
            final cat = _peerCatalog(
              installId: 'install:peer-c',
              profile: 'gamma',
              endpointUrl: '${gatewayPeerC.baseUrl}/p/gamma',
              digest: _digestC,
            );
            if (method == 'groups.capabilities') {
              return {
                'protocol_version': 2,
                'driver': true,
                'persistent_process': true,
                'authority_gateway_id': 'install:peer-c',
                'room_link': {
                  'enabled': true,
                  'profile': 'gamma',
                  'catalog': cat,
                  'endpoint': cat['endpoint'],
                },
                'features': ['peer_renewal_horizon'],
                'methods': ['groups.peer.invite', 'groups.peer.revoke'],
                'max_log_limit': 500,
              };
            }
            if (method == 'groups.peer.invite') {
              return {
                'grant': 'grant-secret-for-gamma-c',
                'target_profile': 'gamma',
                'catalog': cat,
                'endpoint': cat['endpoint'],
              };
            }
            return {};
          },
        );
        addTearDown(gatewayPeerC.close);

        final homeConn = gatewayHome.savedConnection(
          id: 'conn-home-a',
          label: 'Home A',
          profile: 'workbot',
          username: 'alice',
        );
        final peerBConn = gatewayPeerB.savedConnection(
          id: 'conn-peer-b',
          label: 'Node B',
        );
        final peerCConn = gatewayPeerC.savedConnection(
          id: 'conn-peer-c',
          label: 'Node C',
        );

        final homeGw = NextGenGateway(homeConn);
        addTearDown(homeGw.dispose);
        final pane = homeGw.workspace.pane();
        addTearDown(pane.close);
        final homeTarget = await pane.bind(homeGw.workspace.route());

        final coordinator = CrossMachineRoomCoordinator(
          homeConnection: homeConn,
        );
        final origRoom = RoomSummary.fromJson(homeRooms['room-orig-3gw']!);

        // Step 1: Start again without delta-d (no implicit peer dials).
        final startRes = await coordinator.startAgainWithoutPeer(
          homeTarget: homeTarget,
          room: origRoom,
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        expect(startRes.originalDisbanded, isFalse);
        expect(startRes.unjoined, hasLength(2));
        expect(disbandCalls, isEmpty);
        expect(gatewayPeerB.calls, isEmpty);
        expect(gatewayPeerC.calls, isEmpty);

        // Provenance survived in SharedPreferences and holds zero secrets.
        final prefs = await SharedPreferences.getInstance();
        _assertNoSecretsInPrefs(prefs, [
          'home-secret-token-a',
          'peer-b-secret-token',
          'peer-c-secret-token',
          'secret-api-key-conn-home-a',
          'secret-pass-alice',
          'grant-secret-for-beta-b',
          'grant-secret-for-gamma-c',
        ]);

        // Reopen coordinator -> same owner sees record; other accounts do NOT.
        final coordinator2 = CrossMachineRoomCoordinator(
          homeConnection: homeConn,
        );
        final loadedSameOwner = await coordinator2
            .loadMigrationForReplacementRoom(
              homeTarget: homeTarget,
              replacementRoomId: startRes.replacementRoom.roomId,
            );
        expect(loadedSameOwner, isNotNull);
        expect(loadedSameOwner!.originalRoomId, 'room-orig-3gw');
        expect(loadedSameOwner.originalAuthorityGatewayId, 'install:home-a');
        expect(loadedSameOwner.originalAuthorityEpoch, 2);
        expect(loadedSameOwner.originalRevision, 5);
        expect(loadedSameOwner.removedMemberId, 'delta-d');
        expect(loadedSameOwner.requiredPeers.map((p) => p.memberId), [
          'beta-b',
          'gamma-c',
        ]);

        // Account isolation checks: different connection ID, profile, username, token.
        final otherIdConn = gatewayHome.savedConnection(
          id: 'conn-other-account',
          label: 'Other Account',
          profile: 'workbot',
          username: 'alice',
        );
        final otherProfileConn = gatewayHome.savedConnection(
          id: 'conn-home-a',
          label: 'Home A',
          profile: 'researchbot',
          username: 'alice',
        );
        final otherUserConn = gatewayHome.savedConnection(
          id: 'conn-home-a',
          label: 'Home A',
          profile: 'workbot',
          username: 'bob',
        );
        final otherTokenConn = SavedConnection(
          id: 'conn-home-a',
          label: 'Home A',
          host: '127.0.0.1',
          port: gatewayHome.port,
          dashboardPortOverride: gatewayHome.port,
          apiKey: 'secret-api-key-conn-home-a',
          dashboardUsername: 'alice',
          dashboardPassword: 'secret-pass-alice',
          desktopGatewayUrl: gatewayHome.baseUrl,
          singleLogin: true,
          signInMethod: 'token',
          deploymentToken: 'completely-different-token',
          gatewayProfile: 'workbot',
        );
        for (final alien in [
          otherIdConn,
          otherProfileConn,
          otherUserConn,
          otherTokenConn,
        ]) {
          final alienRecord = await RoomMigrationStore.readForReplacementRoom(
            homeConnection: alien,
            profile: alien.gatewayProfile,
            replacementRoomId: startRes.replacementRoom.roomId,
          );
          expect(alienRecord, isNull);
        }

        // Different HermesSignInVault userId on same connection URL is isolated.
        await HermesSignInVault.instance.setSession(
          gatewayHome.baseUrl,
          const NativeSession(
            accessToken: 'oauth-tok-other',
            refreshToken: 'ref-other',
            userId: 'user-other-portal',
            provider: 'nous-portal',
          ),
        );
        expect(
          await RoomMigrationStore.readForReplacementRoom(
            homeConnection: homeConn,
            profile: homeConn.gatewayProfile,
            replacementRoomId: startRes.replacementRoom.roomId,
          ),
          isNull,
        );
        await HermesSignInVault.instance.setSession(gatewayHome.baseUrl, null);

        // Step 2: Explicitly rejoin ONLY beta-b -> replacement still NOT ready.
        final betaMember = startRes.replacementRoom.members.firstWhere(
          (m) => m.memberId == 'beta-b',
        );
        await coordinator2.seatPeerMember(
          homeTarget: homeTarget,
          room: startRes.replacementRoom,
          member: betaMember,
          peerConnection: peerBConn,
        );
        expect(disbandCalls, isEmpty);

        final partialState = await homeTarget.roomState(
          startRes.replacementRoom.roomId,
        );
        final partialReadiness = evaluateReplacementReadiness(
          loadedSameOwner,
          partialState,
        );
        expect(partialReadiness.ready, isFalse);
        expect(partialReadiness.unreadyPeers.map((u) => u.peer.memberId), [
          'gamma-c',
        ]);

        final abortedPartial = await coordinator2.completeRoomMigration(
          homeTarget: homeTarget,
          record: loadedSameOwner,
        );
        expect(
          abortedPartial.status,
          MigrationCompletionStatus.abortedReplacementNotReady,
        );
        expect(disbandCalls, isEmpty);

        // Step 3: Explicitly rejoin gamma-c -> still NO automatic disband!
        final gammaMember = startRes.replacementRoom.members.firstWhere(
          (m) => m.memberId == 'gamma-c',
        );
        await coordinator2.seatPeerMember(
          homeTarget: homeTarget,
          room: startRes.replacementRoom,
          member: gammaMember,
          peerConnection: peerCConn,
        );
        expect(disbandCalls, isEmpty);
        _assertNoSecretsInPrefs(prefs, [
          'grant-secret-for-beta-b',
          'grant-secret-for-gamma-c',
        ]);

        // Step 4: Explicit completion disbands original & clears record.
        final completed = await coordinator2.completeRoomMigration(
          homeTarget: homeTarget,
          record: loadedSameOwner,
        );
        expect(completed.status, MigrationCompletionStatus.completed);
        expect(disbandCalls, ['room-orig-3gw']);
        expect(homeRooms['room-orig-3gw']!['disbanded_at'], isNotNull);

        final afterClear = await coordinator2.loadMigrationForReplacementRoom(
          homeTarget: homeTarget,
          replacementRoomId: startRes.replacementRoom.roomId,
        );
        expect(afterClear, isNull);
        expect(gatewayHome.contractRefusals, isEmpty);
        expect(gatewayPeerB.contractRefusals, isEmpty);
        expect(gatewayPeerC.contractRefusals, isEmpty);
      },
    );

    test(
      'lost create reply across restart reuses exact room_id/payload and lost disband reply reconciles idempotently via source read',
      () async {
        final createCalls = <Map<String, dynamic>>[];
        final disbandCalls = <Map<String, dynamic>>[];
        final rooms = <String, Map<String, dynamic>>{
          'room-orig-lost': _roomPayload(
            roomId: 'room-orig-lost',
            name: 'Lost Reply Room',
            authorityGatewayId: 'install:home-lost',
            authorityEpoch: 1,
            revision: 3,
            members: _multiPeerOriginalMembers(),
          ),
        };
        final routes = <String, List<Map<String, dynamic>>>{};
        var dropNextCreate = true;
        var dropNextDisband = true;

        final gateway = await _StrictLoopbackGateway.start(
          token: 'lost-tok',
          expectedCustomHeader: 'lost-hdr',
          handler: (method, params) {
            switch (method) {
              case 'groups.create':
                createCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                final r = rooms.putIfAbsent(
                  id,
                  () => _roomPayload(
                    roomId: id,
                    name: params['name'] as String,
                    authorityGatewayId: 'install:home-lost',
                    authorityEpoch: 1,
                    revision: 1,
                    members: (params['members'] as List)
                        .cast<Map<String, dynamic>>(),
                  ),
                );
                routes[id] = [
                  {'room_id': id, 'member_id': 'beta-b', 'status': 'ready'},
                  {'room_id': id, 'member_id': 'gamma-c', 'status': 'ready'},
                ];
                if (dropNextCreate) {
                  dropNextCreate = false;
                  return {'__drop_connection__': true};
                }
                return {'room': r};
              case 'groups.state':
                final id = params['room_id'] as String;
                final r = rooms[id]!;
                return {
                  'room': r,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': routes[id] ?? const [],
                  },
                };
              case 'groups.disband':
                disbandCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                rooms[id]!['disbanded_at'] ??= 1750000900.0;
                if (dropNextDisband) {
                  dropNextDisband = false;
                  return {'__drop_connection__': true};
                }
                return {
                  'tombstone': {
                    'room_id': id,
                    'disbanded_at': rooms[id]!['disbanded_at'],
                    'idempotent': false,
                  },
                };
              default:
                return {};
            }
          },
        );
        addTearDown(gateway.close);

        final homeConn = gateway.savedConnection(
          id: 'conn-lost',
          label: 'Home Lost',
          profile: 'workbot',
        );
        final gw1 = NextGenGateway(homeConn);
        addTearDown(gw1.dispose);
        final pane1 = gw1.workspace.pane();
        addTearDown(pane1.close);
        final target1 = await pane1.bind(gw1.workspace.route());
        final coord1 = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final origRoom = RoomSummary.fromJson(rooms['room-orig-lost']!);

        // Attempt 1: create committed on server, reply dropped.
        await expectLater(
          coord1.startAgainWithoutPeer(
            homeTarget: target1,
            room: origRoom,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
          ),
          throwsA(isA<WorkspaceException>()),
        );
        expect(rooms, hasLength(2));
        _assertNoSecretsInPrefs(await SharedPreferences.getInstance(), [
          'lost-tok',
          'lost-hdr',
          'secret-api-key-conn-lost',
        ]);

        // Simulate full app/memory wipe of in-memory intent cache, keeping SharedPreferences.
        CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
        final gw2 = NextGenGateway(homeConn);
        addTearDown(gw2.dispose);
        final pane2 = gw2.workspace.pane();
        addTearDown(pane2.close);
        final target2 = await pane2.bind(gw2.workspace.route());
        final coord2 = CrossMachineRoomCoordinator(homeConnection: homeConn);

        final startRes = await coord2.startAgainWithoutPeer(
          homeTarget: target2,
          room: origRoom,
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        expect(createCalls, hasLength(2));
        expect(createCalls[1]['room_id'], createCalls[0]['room_id']);
        expect(createCalls[1]['name'], createCalls[0]['name']);
        expect(
          jsonEncode(createCalls[1]['members']),
          jsonEncode(createCalls[0]['members']),
        );
        expect(rooms, hasLength(2)); // zero duplicate replacement rooms!

        final record = (await coord2.loadMigrationForReplacementRoom(
          homeTarget: target2,
          replacementRoomId: startRes.replacementRoom.roomId,
        ))!;

        // Complete migration while disband reply is dropped (server committed disband).
        final gw3 = NextGenGateway(homeConn);
        addTearDown(gw3.dispose);
        final pane3 = gw3.workspace.pane();
        addTearDown(pane3.close);
        final target3 = await pane3.bind(gw3.workspace.route());

        final result = await coord2.completeRoomMigration(
          homeTarget: target3,
          record: record,
        );
        expect(result.status, MigrationCompletionStatus.uncertain);
        expect(disbandCalls, hasLength(1));
        expect(disbandCalls.single['cancel_id'], record.cancelId);

        // Persisted record is retained as `disbandUncertain` across reconnect.
        final uncertainRecord = await coord2.loadMigrationForReplacementRoom(
          homeTarget: await pane3.bind(gw3.workspace.route()),
          replacementRoomId: startRes.replacementRoom.roomId,
        );
        expect(uncertainRecord, isNotNull);
        expect(uncertainRecord!.status, RoomMigrationStatus.disbandUncertain);

        // Reconnect / reopen reconciles idempotently via source read without
        // sending a duplicate `groups.disband`!
        final gw4 = NextGenGateway(homeConn);
        addTearDown(gw4.dispose);
        final pane4 = gw4.workspace.pane();
        addTearDown(pane4.close);
        final target4 = await pane4.bind(gw4.workspace.route());
        final replState4 = await target4.roomState(
          startRes.replacementRoom.roomId,
        );
        final reconciled = await coord2.reconcileMigrationOnLoad(
          homeTarget: target4,
          replacementState: replState4,
          record: uncertainRecord,
        );
        expect(reconciled.reconciledCompleted, isTrue);
        expect(disbandCalls, hasLength(1));
        expect(
          await coord2.loadMigrationForReplacementRoom(
            homeTarget: target4,
            replacementRoomId: startRes.replacementRoom.roomId,
          ),
          isNull,
        );

        // Also verify lost disband reply when server did NOT commit yet:
        // retry reuses same cancel_id and completes cleanly on retry.
        var dropUncommittedDisband = true;
        final rooms2 = <String, Map<String, dynamic>>{
          'room-orig-uncommitted': _roomPayload(
            roomId: 'room-orig-uncommitted',
            name: 'Uncommitted Disband Room',
            authorityGatewayId: 'install:home-lost',
            authorityEpoch: 1,
            revision: 2,
            members: _multiPeerOriginalMembers(),
          ),
          'room-repl-uncommitted': _roomPayload(
            roomId: 'room-repl-uncommitted',
            name: 'Uncommitted Disband Room (updated)',
            authorityGatewayId: 'install:home-lost',
            authorityEpoch: 1,
            revision: 1,
            members: _multiPeerOriginalMembers()
                .where((m) => m['member_id'] != 'delta-d')
                .toList(),
          ),
        };
        final uncommittedDisbands = <Map<String, dynamic>>[];
        final gwRetryDisband = await _StrictLoopbackGateway.start(
          token: 'retry-disband-tok',
          expectedCustomHeader: 'retry-disband-hdr',
          handler: (method, params) {
            if (method == 'groups.state') {
              final id = params['room_id'] as String;
              return {
                'room': rooms2[id]!,
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': const [],
                  'peer_routes': id == 'room-repl-uncommitted'
                      ? [
                          {
                            'room_id': id,
                            'member_id': 'beta-b',
                            'status': 'ready',
                          },
                          {
                            'room_id': id,
                            'member_id': 'gamma-c',
                            'status': 'ready',
                          },
                        ]
                      : const [],
                },
              };
            }
            if (method == 'groups.disband') {
              uncommittedDisbands.add(Map<String, dynamic>.from(params));
              if (dropUncommittedDisband) {
                dropUncommittedDisband = false;
                return {'__drop_connection__': true};
              }
              final id = params['room_id'] as String;
              rooms2[id]!['disbanded_at'] = 1750000950.0;
              return {
                'tombstone': {
                  'room_id': id,
                  'disbanded_at': 1750000950.0,
                  'idempotent': false,
                },
              };
            }
            return {};
          },
        );
        addTearDown(gwRetryDisband.close);
        final retryConn = gwRetryDisband.savedConnection(
          id: 'conn-retry-disband',
          label: 'Retry Disband Home',
          profile: 'workbot',
        );
        final retryNg = NextGenGateway(retryConn);
        addTearDown(retryNg.dispose);
        final retryPane = retryNg.workspace.pane();
        addTearDown(retryPane.close);
        final retryTarget1 = await retryPane.bind(retryNg.workspace.route());
        final retryCoord = CrossMachineRoomCoordinator(
          homeConnection: retryConn,
        );
        final origUncommitted = RoomSummary.fromJson(
          rooms2['room-orig-uncommitted']!,
        );
        final retryRecord = RoomMigrationRecord(
          ownerKey: RoomMigrationStore.ownerKeyFor(
            retryConn,
            profile: 'workbot',
          ),
          connectionId: retryConn.id,
          profile: 'workbot',
          homeOrigin: RoomMigrationStore.normalizedHomeOrigin(retryConn),
          originalRoomId: origUncommitted.roomId,
          originalRoomName: origUncommitted.name,
          originalAuthorityGatewayId: 'install:home-lost',
          originalAuthorityEpoch: 1,
          originalRevision: 2,
          originalMemberSignatures: canonicalRoomMemberSignatures(
            origUncommitted.members,
          ),
          replacementRoomId: 'room-repl-uncommitted',
          replacementRoomName: 'Uncommitted Disband Room (updated)',
          removedMemberId: 'delta-d',
          removedMemberLabel: 'Delta · Node D',
          requiredPeers: [
            for (final m in origUncommitted.members)
              if (m.isPeer && m.memberId != 'delta-d')
                MigrationPeerIdentity.fromRoomMember(m),
          ],
          cancelId: 'cancel-retry-same-id',
          status: RoomMigrationStatus.active,
          createdAtMs: 1000,
          updatedAtMs: 1000,
        );
        await RoomMigrationStore.save(retryRecord);

        final firstTry = await retryCoord.completeRoomMigration(
          homeTarget: retryTarget1,
          record: retryRecord,
        );
        expect(firstTry.status, MigrationCompletionStatus.uncertain);
        expect(rooms2['room-orig-uncommitted']!['disbanded_at'], isNull);

        final retryTarget2 = await retryPane.bind(retryNg.workspace.route());
        final reloaded = (await retryCoord.loadMigrationForReplacementRoom(
          homeTarget: retryTarget2,
          replacementRoomId: 'room-repl-uncommitted',
        ))!;
        expect(reloaded.status, RoomMigrationStatus.disbandUncertain);
        final secondTry = await retryCoord.completeRoomMigration(
          homeTarget: retryTarget2,
          record: reloaded,
        );
        expect(secondTry.status, MigrationCompletionStatus.completed);
        expect(uncommittedDisbands, hasLength(2));
        expect(uncommittedDisbands[0]['cancel_id'], 'cancel-retry-same-id');
        expect(uncommittedDisbands[1]['cancel_id'], 'cancel-retry-same-id');
        expect(gwRetryDisband.contractRefusals, isEmpty);
        expect(gateway.contractRefusals, isEmpty);
      },
    );

    test(
      'authority/epoch/revision/membership drift and replacement offline peer abort safely before groups.disband',
      () async {
        for (final driftKind in [
          'authority',
          'epoch',
          'revision',
          'membership',
          'already_disbanded',
          'replacement_offline',
          'replacement_missing_member',
        ]) {
          SharedPreferences.setMockInitialValues({});
          CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
          final homeGw = BotsReviewGateway();
          homeGw.roomMethods = [...homeGw.roomMethods, 'groups.peer.register'];

          final orig = _roomPayload(
            roomId: 'room-drift-$driftKind',
            name: 'Drift Room',
            authorityGatewayId: 'install:home-1',
            authorityEpoch: 1,
            revision: 4,
            members: _multiPeerOriginalMembers(),
          );
          final repl = _roomPayload(
            roomId: 'room-repl-$driftKind',
            name: 'Drift Room (updated)',
            authorityGatewayId: 'install:home-1',
            authorityEpoch: 1,
            revision: 1,
            members: _multiPeerOriginalMembers()
                .where((m) => m['member_id'] != 'delta-d')
                .toList(),
          );
          var replRoutes = <Map<String, dynamic>>[
            {
              'room_id': repl['room_id'],
              'member_id': 'beta-b',
              'status': 'ready',
            },
            {
              'room_id': repl['room_id'],
              'member_id': 'gamma-c',
              'status': 'ready',
            },
          ];
          var disbandCalls = 0;

          homeGw.roomOverride = (method, params) {
            if (method == 'groups.state') {
              final id = params['room_id'] as String;
              if (id == orig['room_id']) {
                return {
                  'result': {
                    'room': orig,
                    'driver_status': {
                      'running': true,
                      'working': false,
                      'blocked': false,
                      'counts': {},
                      'pending_actions': const [],
                      'peer_routes': const [],
                    },
                  },
                };
              }
              return {
                'result': {
                  'room': repl,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': replRoutes,
                  },
                },
              };
            }
            if (method == 'groups.disband') {
              disbandCalls += 1;
              return {
                'result': {
                  'tombstone': {
                    'room_id': params['room_id'],
                    'disbanded_at': 1750000100.0,
                    'idempotent': false,
                  },
                },
              };
            }
            return null;
          };

          final owner = botsReviewOwner(homeGw);
          final target = await owner.pane().bind(owner.route());
          final coordinator = CrossMachineRoomCoordinator(
            homeConnection: botsReviewConnection,
          );
          final origSummary = RoomSummary.fromJson(orig);
          final ownerKey = RoomMigrationStore.ownerKeyFor(
            botsReviewConnection,
            profile: RoomMigrationStore.normalizedProfile(
              botsReviewConnection,
              profile: target.effectiveProfile,
            ),
          );
          final record = RoomMigrationRecord(
            ownerKey: ownerKey,
            connectionId: botsReviewConnection.id,
            profile: RoomMigrationStore.normalizedProfile(
              botsReviewConnection,
              profile: target.effectiveProfile,
            ),
            homeOrigin: RoomMigrationStore.normalizedHomeOrigin(
              botsReviewConnection,
            ),
            originalRoomId: origSummary.roomId,
            originalRoomName: origSummary.name,
            originalAuthorityGatewayId: 'install:home-1',
            originalAuthorityEpoch: 1,
            originalRevision: 4,
            originalMemberSignatures: canonicalRoomMemberSignatures(
              origSummary.members,
            ),
            replacementRoomId: repl['room_id'] as String,
            replacementRoomName: repl['name'] as String,
            removedMemberId: 'delta-d',
            removedMemberLabel: 'Delta · Node D',
            requiredPeers: [
              for (final m in origSummary.members)
                if (m.isPeer && m.memberId != 'delta-d')
                  MigrationPeerIdentity.fromRoomMember(m),
            ],
            cancelId: 'cancel-$driftKind',
            status: RoomMigrationStatus.active,
            createdAtMs: 1000,
            updatedAtMs: 1000,
          );
          await RoomMigrationStore.save(record);

          switch (driftKind) {
            case 'authority':
              orig['authority_gateway_id'] = 'install:home-moved';
            case 'epoch':
              orig['authority_epoch'] = 2;
            case 'revision':
              orig['revision'] = 5;
            case 'membership':
              (orig['members'] as List).add({
                'member_id': 'extra-local',
                'profile': 'extra',
                'handle': 'extra',
                'target': {'kind': 'local', 'profile': 'extra'},
              });
            case 'already_disbanded':
              orig['disbanded_at'] = 1750000200.0;
            case 'replacement_offline':
              replRoutes = [
                {
                  'room_id': repl['room_id'],
                  'member_id': 'beta-b',
                  'status': 'ready',
                },
                {
                  'room_id': repl['room_id'],
                  'member_id': 'gamma-c',
                  'status': 'unavailable',
                },
              ];
            case 'replacement_missing_member':
              (repl['members'] as List).removeWhere(
                (m) => (m as Map)['member_id'] == 'gamma-c',
              );
          }

          final res = await coordinator.completeRoomMigration(
            homeTarget: target,
            record: record,
          );
          expect(
            disbandCalls,
            0,
            reason: 'Drift $driftKind must never disband',
          );
          expect(
            await RoomMigrationStore.readForReplacementRoom(
              homeConnection: botsReviewConnection,
              profile: target.effectiveProfile,
              replacementRoomId: record.replacementRoomId,
            ),
            isNotNull,
            reason: 'Aborted migration must preserve provenance for $driftKind',
          );

          switch (driftKind) {
            case 'authority':
              expect(
                res.status,
                MigrationCompletionStatus.abortedOriginalDrifted,
              );
              expect(
                res.originalCheck?.driftReasons,
                contains(MigrationDriftReason.authorityChanged),
              );
            case 'epoch':
              expect(
                res.status,
                MigrationCompletionStatus.abortedOriginalDrifted,
              );
              expect(
                res.originalCheck?.driftReasons,
                contains(MigrationDriftReason.epochChanged),
              );
            case 'revision':
              expect(
                res.status,
                MigrationCompletionStatus.abortedOriginalDrifted,
              );
              expect(
                res.originalCheck?.driftReasons,
                contains(MigrationDriftReason.revisionChanged),
              );
            case 'membership':
              expect(
                res.status,
                MigrationCompletionStatus.abortedOriginalDrifted,
              );
              expect(
                res.originalCheck?.driftReasons,
                contains(MigrationDriftReason.membershipChanged),
              );
            case 'already_disbanded':
              expect(
                res.status,
                MigrationCompletionStatus.abortedOriginalAlreadyDisbanded,
              );
            case 'replacement_offline':
            case 'replacement_missing_member':
              expect(
                res.status,
                MigrationCompletionStatus.abortedReplacementNotReady,
              );
          }
          await owner.close();
        }
      },
    );
  });

  group('BotRoomScreen UI migration completion at 320px / 2x text scale', () {
    testWidgets(
      'full multi-peer Start again without -> reopen -> rejoin all peers -> decline -> confirm Finish migration cleanly at 320px/2x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final homeGateway = BotsReviewGateway();
        homeGateway.roomMethods = [
          ...homeGateway.roomMethods,
          'groups.peer.register',
        ];
        final origRoomMap = _roomPayload(
          roomId: 'room-ui-multi',
          name: 'Multi Ops',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 3,
          members: _multiPeerOriginalMembers(),
        );
        final rooms = <String, Map<String, dynamic>>{
          'room-ui-multi': origRoomMap,
        };
        final routes = <String, List<Map<String, dynamic>>>{
          'room-ui-multi': [
            {
              'room_id': 'room-ui-multi',
              'member_id': 'beta-b',
              'status': 'ready',
            },
            {
              'room_id': 'room-ui-multi',
              'member_id': 'gamma-c',
              'status': 'ready',
            },
            {
              'room_id': 'room-ui-multi',
              'member_id': 'delta-d',
              'status': 'unavailable',
            },
          ],
        };
        final disbandedIds = <String>[];
        String? replacementRoomId;

        homeGateway.roomOverride = (method, params) {
          switch (method) {
            case 'groups.create':
              final id = params['room_id'] as String;
              replacementRoomId = id;
              final created = _roomPayload(
                roomId: id,
                name: params['name'] as String,
                authorityGatewayId: 'install:home-1',
                authorityEpoch: 1,
                revision: 1,
                members: (params['members'] as List)
                    .cast<Map<String, dynamic>>(),
              );
              rooms[id] = created;
              routes[id] = [];
              return {
                'result': {'room': created},
              };
            case 'groups.state':
              final id = params['room_id'] as String;
              final r = rooms[id]!;
              return {
                'result': {
                  'room': r,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': routes[id] ?? const [],
                  },
                },
              };
            case 'groups.peer.register':
              final id = params['room_id'] as String;
              final memberId = params['member_id'] as String;
              final list = routes.putIfAbsent(id, () => []);
              list.removeWhere((e) => e['member_id'] == memberId);
              list.add({
                'room_id': id,
                'member_id': memberId,
                'status': 'ready',
              });
              return {
                'result': {
                  'registered': true,
                  'mode': 'direct',
                  'transport_security': 'loopback',
                  'target_install_id': params['catalog']['installation_id'],
                  'target_profile': params['target_profile'],
                },
              };
            case 'groups.disband':
              final id = params['room_id'] as String;
              disbandedIds.add(id);
              rooms[id]!['disbanded_at'] = 1750000400.0;
              return {
                'result': {
                  'tombstone': {
                    'room_id': id,
                    'disbanded_at': 1750000400.0,
                    'idempotent': false,
                  },
                },
              };
            default:
              return null;
          }
        };

        final peerBGateway = BotsReviewGateway();
        peerBGateway.roomOverride = (method, params) {
          final cat = _peerCatalog(
            installId: 'install:peer-b',
            profile: 'beta',
            endpointUrl: 'https://peer-b.example.com/p/beta',
            digest: _digestB,
            transportSecurity: 'tls',
          );
          if (method == 'groups.capabilities') {
            return {
              'result': {
                'protocol_version': 2,
                'driver': true,
                'persistent_process': true,
                'authority_gateway_id': 'install:peer-b',
                'room_link': {
                  'enabled': true,
                  'profile': 'beta',
                  'catalog': cat,
                  'endpoint': cat['endpoint'],
                },
                'features': ['peer_renewal_horizon'],
                'methods': ['groups.peer.invite', 'groups.peer.revoke'],
                'max_log_limit': 500,
              },
            };
          }
          if (method == 'groups.peer.invite') {
            return {
              'result': {
                'grant': 'ui-grant-beta',
                'target_profile': 'beta',
                'catalog': cat,
                'endpoint': cat['endpoint'],
              },
            };
          }
          return null;
        };

        final peerCGateway = BotsReviewGateway();
        peerCGateway.roomOverride = (method, params) {
          final cat = _peerCatalog(
            installId: 'install:peer-c',
            profile: 'gamma',
            endpointUrl: 'https://peer-c.example.com/p/gamma',
            digest: _digestC,
            transportSecurity: 'tls',
          );
          if (method == 'groups.capabilities') {
            return {
              'result': {
                'protocol_version': 2,
                'driver': true,
                'persistent_process': true,
                'authority_gateway_id': 'install:peer-c',
                'room_link': {
                  'enabled': true,
                  'profile': 'gamma',
                  'catalog': cat,
                  'endpoint': cat['endpoint'],
                },
                'features': ['peer_renewal_horizon'],
                'methods': ['groups.peer.invite', 'groups.peer.revoke'],
                'max_log_limit': 500,
              },
            };
          }
          if (method == 'groups.peer.invite') {
            return {
              'result': {
                'grant': 'ui-grant-gamma',
                'target_profile': 'gamma',
                'catalog': cat,
                'endpoint': cat['endpoint'],
              },
            };
          }
          return null;
        };

        final peerBConn = SavedConnection(
          id: 'conn-ui-peer-b',
          label: 'Peer B Box',
          host: '127.0.0.1',
          port: 9301,
          dashboardPortOverride: 9301,
          apiKey: '',
          desktopGatewayUrl: 'http://127.0.0.1:9301',
          singleLogin: true,
          signInMethod: 'token',
          deploymentToken: 'tok-ui-b',
        );
        final peerCConn = SavedConnection(
          id: 'conn-ui-peer-c',
          label: 'Peer C Box',
          host: '127.0.0.1',
          port: 9302,
          dashboardPortOverride: 9302,
          apiKey: '',
          desktopGatewayUrl: 'http://127.0.0.1:9302',
          singleLogin: true,
          signInMethod: 'token',
          deploymentToken: 'tok-ui-c',
        );

        final owner1 = botsReviewOwner(homeGateway);
        addTearDown(owner1.close);

        PeerGatewaySession openSession(SavedConnection conn) =>
            _FakeWidgetPeerSession(
              conn,
              conn.id == peerBConn.id ? peerBGateway : peerCGateway,
            );

        // 1) Open original room and Start again without delta-d.
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              owner: owner1,
              route: owner1.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(origRoomMap),
              peerConnectionsLoader: () async => [peerBConn, peerCConn],
              openPeerSession: openSession,
            ),
            textScale: 2.0,
          ),
        );
        await tester.pumpAndSettle();

        final withoutBtn = find.byKey(const Key('room-peer-without-delta-d'));
        await scrollRoomTarget(
          tester,
          withoutBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(withoutBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('room-peer-without-confirm')));
        await tester.pumpAndSettle();

        expect(replacementRoomId, isNotNull);
        expect(disbandedIds, isEmpty);
        final migrationCard = find.byKey(const Key('room-migration-card'));
        await scrollRoomTarget(
          tester,
          migrationCard,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(migrationCard, findsOneWidget);
        expect(
          find.byKey(const Key('room-migration-finish-button')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        // 2) Close and reopen replacement room under the same owner.
        final owner2 = botsReviewOwner(homeGateway);
        addTearDown(owner2.close);
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              key: const ValueKey('reopened-replacement'),
              owner: owner2,
              route: owner2.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(rooms[replacementRoomId]!),
              peerConnectionsLoader: () async => [peerBConn, peerCConn],
              openPeerSession: openSession,
            ),
            textScale: 2.0,
          ),
        );
        await tester.pumpAndSettle();

        await scrollRoomTarget(
          tester,
          migrationCard,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(migrationCard, findsOneWidget);
        expect(
          find.byKey(const Key('room-migration-finish-button')),
          findsNothing,
        );

        // Open original room via link and navigate back.
        final openOrigBtn = find.byKey(
          const Key('room-migration-open-original'),
        );
        await scrollRoomTarget(
          tester,
          openOrigBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(openOrigBtn);
        await tester.pumpAndSettle();
        final outgoingBanner = find.byKey(
          const Key('room-migration-outgoing-banner'),
        );
        await scrollRoomTarget(
          tester,
          outgoingBanner,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(outgoingBanner, findsOneWidget);
        Navigator.of(tester.element(find.byType(BotRoomScreen))).pop();
        await tester.pumpAndSettle();

        // 3) Rejoin first peer (beta-b) -> Finish migration still NOT offered!
        final rejoinBeta = find.byKey(const Key('room-peer-rejoin-beta-b'));
        await scrollRoomTarget(
          tester,
          rejoinBeta,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(rejoinBeta);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-peer-select-gateway-continue')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('room-peer-grant-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('room-peer-error-beta-b')), findsNothing);
        expect(find.byKey(const Key('room-peer-rejoin-beta-b')), findsNothing);
        expect(disbandedIds, isEmpty);
        expect(
          find.byKey(const Key('room-migration-finish-button')),
          findsNothing,
        );

        // 4) Rejoin second peer (gamma-c) -> Finish migration NOW offered, still NO auto-disband!
        final rejoinGamma = find.byKey(const Key('room-peer-rejoin-gamma-c'));
        await scrollRoomTarget(
          tester,
          rejoinGamma,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(rejoinGamma);
        await tester.tap(rejoinGamma);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('room-peer-select-gateway-dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('room-peer-select-gateway-dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Peer C Box').last);
        await tester.tap(find.text('Peer C Box').last);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-peer-select-gateway-continue')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('room-peer-grant-confirm-dialog')),
          findsOneWidget,
        );
        expect(find.textContaining('Peer C Box'), findsWidgets);
        await tester.tap(find.byKey(const Key('room-peer-grant-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('room-peer-error-gamma-c')), findsNothing);
        expect(disbandedIds, isEmpty);
        expect(find.byKey(const Key('room-peer-join-section')), findsNothing);
        final finishBtn = find.byKey(const Key('room-migration-finish-button'));
        await scrollRoomTarget(
          tester,
          finishBtn,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(finishBtn, findsOneWidget);

        // 5) Decline Finish migration confirmation -> zero disband, record retained.
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        final dialogFinder = find.byKey(
          const Key('room-migration-finish-confirm-dialog'),
        );
        expect(dialogFinder, findsOneWidget);
        // Confirmation names BOTH original and replacement rooms.
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.textContaining('Multi Ops'),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.textContaining('Multi Ops (updated)'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('room-migration-finish-cancel')));
        await tester.pumpAndSettle();
        expect(disbandedIds, isEmpty);
        expect(finishBtn, findsOneWidget);

        // 6) Confirm Finish migration -> disbands original and clears card.
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();

        expect(disbandedIds, ['room-ui-multi']);
        expect(origRoomMap['disbanded_at'], isNotNull);
        expect(find.byKey(const Key('room-migration-card')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'BotRoomScreen stale saved peer selection during Rejoin rejects before dialing old peer origin',
      (tester) async {
        final homeGateway = BotsReviewGateway();
        homeGateway.roomMethods = [
          ...homeGateway.roomMethods,
          'groups.peer.register',
        ];
        final replRoom = _roomPayload(
          roomId: 'room-ui-stale-rejoin',
          name: 'Multi Ops (updated)',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers()
              .where((m) => m['member_id'] != 'delta-d')
              .toList(),
        );
        homeGateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': replRoom,
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': const [],
                  'peer_routes': [
                    {
                      'room_id': 'room-ui-stale-rejoin',
                      'member_id': 'beta-b',
                      'status': 'ready',
                    },
                    {
                      'room_id': 'room-ui-stale-rejoin',
                      'member_id': 'gamma-c',
                      'status': 'missing',
                    },
                  ],
                },
              },
            };
          }
          return null;
        };

        final stalePeerConn = SavedConnection(
          id: 'conn-stale-peer-c',
          label: 'Stale Peer C',
          host: '127.0.0.1',
          port: 9311,
          dashboardPortOverride: 9311,
          apiKey: '',
          desktopGatewayUrl: 'http://127.0.0.1:9311',
          singleLogin: true,
          signInMethod: 'token',
          deploymentToken: 'old-tok-c',
        );
        var peerOpens = 0;
        final owner = botsReviewOwner(homeGateway);
        addTearDown(owner.close);

        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              owner: owner,
              route: owner.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(replRoom),
              peerConnectionsLoader: () async => [stalePeerConn],
              openPeerSession: (conn) {
                peerOpens += 1;
                return _FakeWidgetPeerSession(conn, BotsReviewGateway());
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rejoinGamma = find.byKey(const Key('room-peer-rejoin-gamma-c'));
        await tester.ensureVisible(rejoinGamma);
        await tester.tap(rejoinGamma);
        await tester.pumpAndSettle();

        // Mutate saved peer connection while gateway selection dialog is open.
        final lease = ConnectionMutationBarrier.begin([stalePeerConn.id]);
        lease.release();

        await tester.tap(
          find.byKey(const Key('room-peer-select-gateway-continue')),
        );
        await tester.pumpAndSettle();

        expect(peerOpens, 0);
        expect(
          find.byKey(const Key('room-peer-grant-confirm-dialog')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('room-peer-error-gamma-c')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'BotRoomScreen Finish migration fails closed on owner switch, drift during dialog, and uncertain disband with explicit abandonment',
      (tester) async {
        final homeGateway = BotsReviewGateway();
        homeGateway.roomMethods = [
          ...homeGateway.roomMethods,
          'groups.peer.register',
        ];
        final origRoom = _roomPayload(
          roomId: 'room-ui-edge-orig',
          name: 'Edge Original',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 2,
          members: _multiPeerOriginalMembers(),
        );
        final replRoom = _roomPayload(
          roomId: 'room-ui-edge-repl',
          name: 'Edge Replacement',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers()
              .where((m) => m['member_id'] != 'delta-d')
              .toList(),
        );
        var disbandCalls = 0;
        var refuseDisband = true;

        homeGateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            final id = params['room_id'] as String;
            if (id == origRoom['room_id']) {
              return {
                'result': {
                  'room': origRoom,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': const [],
                  },
                },
              };
            }
            return {
              'result': {
                'room': replRoom,
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': const [],
                  'peer_routes': [
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'beta-b',
                      'status': 'ready',
                    },
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'gamma-c',
                      'status': 'ready',
                    },
                  ],
                },
              },
            };
          }
          if (method == 'groups.disband') {
            disbandCalls += 1;
            if (refuseDisband) {
              refuseDisband = false;
              return {
                'error': {
                  'code': 4120,
                  'message': 'Peer unreachable',
                  'data': {'reason': 'peer_unreachable'},
                },
              };
            }
            origRoom['disbanded_at'] = 1750000900.0;
            return {
              'result': {
                'tombstone': {
                  'room_id': params['room_id'],
                  'disbanded_at': 1750000900.0,
                  'idempotent': false,
                },
              },
            };
          }
          return null;
        };

        final origSummary = RoomSummary.fromJson(origRoom);
        final ownerKey = RoomMigrationStore.ownerKeyFor(
          botsReviewConnection,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
        );
        final record = RoomMigrationRecord(
          ownerKey: ownerKey,
          connectionId: botsReviewConnection.id,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
          homeOrigin: RoomMigrationStore.normalizedHomeOrigin(
            botsReviewConnection,
          ),
          originalRoomId: origSummary.roomId,
          originalRoomName: origSummary.name,
          originalAuthorityGatewayId: 'install:home-1',
          originalAuthorityEpoch: 1,
          originalRevision: 2,
          originalMemberSignatures: canonicalRoomMemberSignatures(
            origSummary.members,
          ),
          replacementRoomId: replRoom['room_id'] as String,
          replacementRoomName: replRoom['name'] as String,
          removedMemberId: 'delta-d',
          removedMemberLabel: 'Delta · Node D',
          requiredPeers: [
            for (final m in origSummary.members)
              if (m.isPeer && m.memberId != 'delta-d')
                MigrationPeerIdentity.fromRoomMember(m),
          ],
          cancelId: 'cancel-ui-edge',
          status: RoomMigrationStatus.active,
          createdAtMs: 1000,
          updatedAtMs: 1000,
        );
        await RoomMigrationStore.save(record);

        // Case A: Account isolation in UI — another connection never sees migration card.
        final alienOwner = botsReviewOwner(homeGateway);
        addTearDown(alienOwner.close);
        final alienConn = SavedConnection(
          id: 'c-other-account',
          label: 'Other Account',
          host: '127.0.0.1',
          port: 9,
          apiKey: 'other',
          desktopGatewayUrl: 'http://127.0.0.1:9',
          gatewayProfile: 'work',
        );
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              owner: alienOwner,
              route: alienOwner.route(),
              connection: alienConn,
              room: RoomSummary.fromJson(replRoom),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('room-migration-card')), findsNothing);

        // Case B: Owning account sees Finish migration; refusal preserves record & exposes retryable error.
        final owner1 = botsReviewOwner(homeGateway);
        addTearDown(owner1.close);
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              key: const ValueKey('owning-account'),
              owner: owner1,
              route: owner1.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(replRoom),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final finishBtn = find.byKey(const Key('room-migration-finish-button'));
        await scrollRoomTarget(
          tester,
          finishBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(finishBtn, findsOneWidget);
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();

        expect(disbandCalls, 1);
        expect(find.byKey(const Key('room-migration-card')), findsOneWidget);
        expect(find.byKey(const Key('room-migration-error')), findsOneWidget);

        // Case C: Original room revision drifts before retry confirm -> aborts safely, hides Finish migration, shows exact guidance.
        origRoom['revision'] = 3;
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();

        expect(disbandCalls, 1); // No disband sent on drifted source!
        expect(
          find.byKey(const Key('room-migration-finish-button')),
          findsNothing,
        );
        expect(find.byKey(const Key('room-migration-error')), findsOneWidget);

        // Case D: Explicit abandonment requires confirmation and clears tracking without ending original.
        await tester.tap(
          find.byKey(const Key('room-migration-abandon-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('room-migration-abandon-dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('room-migration-abandon-confirm')),
        );
        await tester.pumpAndSettle();

        expect(disbandCalls, 1);
        expect(origRoom['disbanded_at'], isNull);
        expect(find.byKey(const Key('room-migration-card')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'BotRoomScreen aborts Finish migration without calling groups.disband on owner switch during confirmation',
      (tester) async {
        final homeGateway = BotsReviewGateway();
        homeGateway.roomMethods = [
          ...homeGateway.roomMethods,
          'groups.peer.register',
        ];
        final origRoom = _roomPayload(
          roomId: 'room-ui-owner-orig',
          name: 'Owner Orig',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers(),
        );
        final replRoom = _roomPayload(
          roomId: 'room-ui-owner-repl',
          name: 'Owner Repl',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers()
              .where((m) => m['member_id'] != 'delta-d')
              .toList(),
        );
        var disbandCalls = 0;

        homeGateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            final id = params['room_id'] as String;
            if (id == origRoom['room_id']) {
              return {
                'result': {
                  'room': origRoom,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': const [],
                  },
                },
              };
            }
            return {
              'result': {
                'room': replRoom,
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': const [],
                  'peer_routes': [
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'beta-b',
                      'status': 'ready',
                    },
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'gamma-c',
                      'status': 'ready',
                    },
                  ],
                },
              },
            };
          }
          if (method == 'groups.disband') {
            disbandCalls += 1;
          }
          return null;
        };

        final origSummary = RoomSummary.fromJson(origRoom);
        final ownerKey = RoomMigrationStore.ownerKeyFor(
          botsReviewConnection,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
        );
        final record = RoomMigrationRecord(
          ownerKey: ownerKey,
          connectionId: botsReviewConnection.id,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
          homeOrigin: RoomMigrationStore.normalizedHomeOrigin(
            botsReviewConnection,
          ),
          originalRoomId: origSummary.roomId,
          originalRoomName: origSummary.name,
          originalAuthorityGatewayId: 'install:home-1',
          originalAuthorityEpoch: 1,
          originalRevision: 1,
          originalMemberSignatures: canonicalRoomMemberSignatures(
            origSummary.members,
          ),
          replacementRoomId: replRoom['room_id'] as String,
          replacementRoomName: replRoom['name'] as String,
          removedMemberId: 'delta-d',
          removedMemberLabel: 'Delta · Node D',
          requiredPeers: [
            for (final m in origSummary.members)
              if (m.isPeer && m.memberId != 'delta-d')
                MigrationPeerIdentity.fromRoomMember(m),
          ],
          cancelId: 'cancel-ui-owner',
          status: RoomMigrationStatus.active,
          createdAtMs: 1000,
          updatedAtMs: 1000,
        );
        await RoomMigrationStore.save(record);

        final owner = botsReviewOwner(homeGateway);
        addTearDown(owner.close);
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              owner: owner,
              route: owner.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(replRoom),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('room-migration-finish-button')));
        await tester.pumpAndSettle();

        // Owner/connection mutates while confirmation dialog is open.
        final lease = ConnectionMutationBarrier.begin([
          botsReviewConnection.id,
        ]);
        lease.release();

        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();

        expect(disbandCalls, 0);
        // Record remains safely preserved for the original owner.
        expect(
          await RoomMigrationStore.readForReplacementRoom(
            homeConnection: botsReviewConnection,
            profile: botsReviewConnection.gatewayProfile,
            replacementRoomId: record.replacementRoomId,
          ),
          isNotNull,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Review regression fixes (Findings 1-4)', () {
    HttpOverrides? oldHttp;

    setUp(() {
      oldHttp = HttpOverrides.current;
      HttpOverrides.global = null;
    });

    tearDown(() {
      HttpOverrides.global = oldHttp;
    });

    test(
      'Finding 1 (HIGH): committed lost create followed by source local member and revision drift preserves first snapshot and blocks disband on retry',
      () async {
        final createCalls = <Map<String, dynamic>>[];
        final disbandCalls = <Map<String, dynamic>>[];
        final rooms = <String, Map<String, dynamic>>{
          'room-orig-f1': _roomPayload(
            roomId: 'room-orig-f1',
            name: 'F1 Source Room',
            authorityGatewayId: 'install:home-f1',
            authorityEpoch: 1,
            revision: 3,
            members: _multiPeerOriginalMembers(),
          ),
          'room-orig-f1-local': _roomPayload(
            roomId: 'room-orig-f1-local',
            name: 'F1 Local-Only Source',
            authorityGatewayId: 'install:home-f1',
            authorityEpoch: 1,
            revision: 3,
            members: [
              _multiPeerOriginalMembers()[0],
              {
                'member_id': 'local-b',
                'profile': 'localb',
                'handle': 'localb',
                'target': {'kind': 'local', 'profile': 'localb'},
              },
              _multiPeerOriginalMembers()[3], // delta-d to remove
            ],
          ),
        };
        final routes = <String, List<Map<String, dynamic>>>{};
        var dropNextCreate = true;

        final gateway = await _StrictLoopbackGateway.start(
          token: 'f1-tok',
          expectedCustomHeader: 'f1-hdr',
          handler: (method, params) {
            switch (method) {
              case 'groups.create':
                createCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                final r = rooms.putIfAbsent(
                  id,
                  () => _roomPayload(
                    roomId: id,
                    name: params['name'] as String,
                    authorityGatewayId: 'install:home-f1',
                    authorityEpoch: 1,
                    revision: 1,
                    members: (params['members'] as List)
                        .cast<Map<String, dynamic>>(),
                  ),
                );
                routes[id] = [
                  {'room_id': id, 'member_id': 'beta-b', 'status': 'ready'},
                  {'room_id': id, 'member_id': 'gamma-c', 'status': 'ready'},
                ];
                if (dropNextCreate) {
                  dropNextCreate = false;
                  return {'__drop_connection__': true};
                }
                return {'room': r};
              case 'groups.state':
                final id = params['room_id'] as String;
                final r = rooms[id]!;
                return {
                  'room': r,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': routes[id] ?? const [],
                  },
                };
              case 'groups.disband':
                disbandCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                rooms[id]!['disbanded_at'] = 1750000900.0;
                return {
                  'tombstone': {
                    'room_id': id,
                    'disbanded_at': 1750000900.0,
                    'idempotent': false,
                  },
                };
              default:
                return {};
            }
          },
        );
        addTearDown(gateway.close);

        final homeConn = gateway.savedConnection(
          id: 'conn-f1',
          label: 'Home F1',
          profile: 'workbot',
        );
        final gw1 = NextGenGateway(homeConn);
        addTearDown(gw1.dispose);
        final pane1 = gw1.workspace.pane();
        addTearDown(pane1.close);
        final target1 = await pane1.bind(gw1.workspace.route());
        final coord1 = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final origRev3 = RoomSummary.fromJson(rooms['room-orig-f1']!);

        // Attempt 1: server commits replacement for rev 3, drops reply.
        await expectLater(
          coord1.startAgainWithoutPeer(
            homeTarget: target1,
            room: origRev3,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
          ),
          throwsA(isA<WorkspaceException>()),
        );
        expect(rooms.containsKey(createCalls.single['room_id']), isTrue);

        // Source gains a local member and bumps to revision 4 before retry.
        rooms['room-orig-f1']!['revision'] = 4;
        (rooms['room-orig-f1']!['members'] as List).add({
          'member_id': 'epsilon-e',
          'profile': 'epsilon',
          'handle': 'epsilon',
          'target': {'kind': 'local', 'profile': 'epsilon'},
        });

        // Restart and pass freshly loaded rev-4 source into retry.
        CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
        final gw2 = NextGenGateway(homeConn);
        addTearDown(gw2.dispose);
        final pane2 = gw2.workspace.pane();
        addTearDown(pane2.close);
        final target2 = await pane2.bind(gw2.workspace.route());
        final coord2 = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final freshOrigRev4 = RoomSummary.fromJson(rooms['room-orig-f1']!);

        final retryRes = await coord2.startAgainWithoutPeer(
          homeTarget: target2,
          room: freshOrigRev4,
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        expect(createCalls, hasLength(2));
        expect(createCalls[1]['room_id'], createCalls[0]['room_id']);
        expect(
          jsonEncode(createCalls[1]['members']),
          jsonEncode(createCalls[0]['members']),
        );
        expect(retryRes.originalDisbanded, isFalse);

        // Preserved migration record must reflect rev 3 (never rebased to rev 4).
        final record = (await coord2.loadMigrationForReplacementRoom(
          homeTarget: target2,
          replacementRoomId: retryRes.replacementRoom.roomId,
        ))!;
        expect(record.originalRevision, 3);
        expect(
          record.originalMemberSignatures,
          canonicalRoomMemberSignatures(origRev3.members),
        );

        // Explicit completion must detect drift from rev 3 and block disband.
        final completion = await coord2.completeRoomMigration(
          homeTarget: target2,
          record: record,
        );
        expect(
          completion.status,
          MigrationCompletionStatus.abortedOriginalDrifted,
        );
        expect(
          completion.originalCheck?.driftReasons,
          containsAll([
            MigrationDriftReason.revisionChanged,
            MigrationDriftReason.membershipChanged,
          ]),
        );
        expect(disbandCalls, isEmpty);
        expect(rooms['room-orig-f1']!['disbanded_at'], isNull);

        // Also verify unjoined.isEmpty retry branch: when local-only source gains
        // a member/revision after lost create, retry must NOT disband source.
        dropNextCreate = true;
        final localOrigRev3 = RoomSummary.fromJson(
          rooms['room-orig-f1-local']!,
        );
        await expectLater(
          coord2.startAgainWithoutPeer(
            homeTarget: target2,
            room: localOrigRev3,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
          ),
          throwsA(isA<WorkspaceException>()),
        );
        rooms['room-orig-f1-local']!['revision'] = 4;
        (rooms['room-orig-f1-local']!['members'] as List).add({
          'member_id': 'epsilon-e',
          'profile': 'epsilon',
          'handle': 'epsilon',
          'target': {'kind': 'local', 'profile': 'epsilon'},
        });
        CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
        final gw3 = NextGenGateway(homeConn);
        addTearDown(gw3.dispose);
        final pane3 = gw3.workspace.pane();
        addTearDown(pane3.close);
        final target3 = await pane3.bind(gw3.workspace.route());
        final coord3 = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final freshLocalRev4 = RoomSummary.fromJson(
          rooms['room-orig-f1-local']!,
        );
        final localRetryRes = await coord3.startAgainWithoutPeer(
          homeTarget: target3,
          room: freshLocalRev4,
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        expect(localRetryRes.originalDisbanded, isFalse);
        expect(disbandCalls, isEmpty);
        expect(rooms['room-orig-f1-local']!['disbanded_at'], isNull);
        expect(localRetryRes.migrationRecord?.originalRevision, 3);
      },
    );

    test(
      'Finding 2 (MEDIUM): direct replacement reopen after dropped create and failure at successful create handoff recover exact replacement ID once',
      () async {
        // Case A: Dropped create reply followed by restart and direct reopen of
        // replacement room (never retrying startAgainWithoutPeer first).
        final createCalls = <Map<String, dynamic>>[];
        final disbandCalls = <Map<String, dynamic>>[];
        final rooms = <String, Map<String, dynamic>>{
          'room-orig-f2': _roomPayload(
            roomId: 'room-orig-f2',
            name: 'F2 Source Room',
            authorityGatewayId: 'install:home-f2',
            authorityEpoch: 1,
            revision: 3,
            members: _multiPeerOriginalMembers(),
          ),
        };
        final routes = <String, List<Map<String, dynamic>>>{};
        var dropNextCreate = true;

        final gateway = await _StrictLoopbackGateway.start(
          token: 'f2-tok',
          expectedCustomHeader: 'f2-hdr',
          handler: (method, params) {
            switch (method) {
              case 'groups.create':
                createCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                final r = rooms.putIfAbsent(
                  id,
                  () => _roomPayload(
                    roomId: id,
                    name: params['name'] as String,
                    authorityGatewayId: 'install:home-f2',
                    authorityEpoch: 1,
                    revision: 1,
                    members: (params['members'] as List)
                        .cast<Map<String, dynamic>>(),
                  ),
                );
                routes[id] = [
                  {'room_id': id, 'member_id': 'beta-b', 'status': 'ready'},
                  {'room_id': id, 'member_id': 'gamma-c', 'status': 'ready'},
                ];
                if (dropNextCreate) {
                  dropNextCreate = false;
                  return {'__drop_connection__': true};
                }
                return {'room': r};
              case 'groups.state':
                final id = params['room_id'] as String;
                return {
                  'room': rooms[id]!,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': routes[id] ?? const [],
                  },
                };
              case 'groups.log':
                return {'events': const []};
              case 'groups.capabilities':
                return {
                  'features': ['groups', 'groups.create', 'groups.disband'],
                };
              case 'bots.roster':
                return {'profiles': const []};
              case 'groups.disband':
                disbandCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                rooms[id]!['disbanded_at'] = 1750000950.0;
                return {
                  'tombstone': {
                    'room_id': id,
                    'disbanded_at': 1750000950.0,
                    'idempotent': false,
                  },
                };
              default:
                return {};
            }
          },
        );
        addTearDown(gateway.close);

        final homeConn = gateway.savedConnection(
          id: 'conn-f2',
          label: 'Home F2',
          profile: 'workbot',
        );
        final gw1 = NextGenGateway(homeConn);
        addTearDown(gw1.dispose);
        final pane1 = gw1.workspace.pane();
        addTearDown(pane1.close);
        final target1 = await pane1.bind(gw1.workspace.route());
        final coord1 = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final origRoom = RoomSummary.fromJson(rooms['room-orig-f2']!);

        await expectLater(
          coord1.startAgainWithoutPeer(
            homeTarget: target1,
            room: origRoom,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
          ),
          throwsA(isA<WorkspaceException>()),
        );
        expect(createCalls, hasLength(1));
        final droppedReplId = createCalls.single['room_id'] as String;

        // Restart and directly open the replacement room without retrying create.
        CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
        final gw2 = NextGenGateway(homeConn);
        addTearDown(gw2.dispose);
        final pane2 = gw2.workspace.pane();
        addTearDown(pane2.close);
        final target2 = await pane2.bind(gw2.workspace.route());
        final coord2 = CrossMachineRoomCoordinator(homeConnection: homeConn);

        final discovered = await coord2.loadMigrationForReplacementRoom(
          homeTarget: target2,
          replacementRoomId: droppedReplId,
        );
        expect(discovered, isNotNull);
        expect(discovered!.status.name, 'createUncertain');
        expect(discovered.originalRoomId, 'room-orig-f2');
        expect(discovered.originalRevision, 3);
        expect(discovered.replacementRoomId, droppedReplId);

        // Reconcile & complete directly from replacement room without ever
        // calling groups.create again.
        final replState2 = await target2.roomState(droppedReplId);
        final onLoad2 = await coord2.reconcileMigrationOnLoad(
          homeTarget: target2,
          replacementState: replState2,
          record: discovered,
        );
        expect(onLoad2.reconciledCompleted, isFalse);
        expect(onLoad2.readiness.ready, isTrue);
        final finished = await coord2.completeRoomMigration(
          homeTarget: target2,
          record: discovered,
        );
        expect(finished.status, MigrationCompletionStatus.completed);
        expect(createCalls, hasLength(1)); // Exact replacement ID once!
        expect(disbandCalls, hasLength(1));

        // Case B: Successful groups.create reply followed immediately by target
        // invalidation (connection mutation barrier before handoff completes).
        createCalls.clear();
        disbandCalls.clear();
        rooms['room-orig-f2b'] = _roomPayload(
          roomId: 'room-orig-f2b',
          name: 'F2B Source',
          authorityGatewayId: 'install:home-f2',
          authorityEpoch: 1,
          revision: 2,
          members: _multiPeerOriginalMembers(),
        );
        var invalidateAfterCreate = true;
        final connB = gateway.savedConnection(
          id: 'conn-f2b',
          label: 'Home F2B',
          profile: 'workbot',
        );
        final gwB1 = NextGenGateway(connB);
        addTearDown(gwB1.dispose);
        final paneB1 = gwB1.workspace.pane();
        addTearDown(paneB1.close);
        final targetB1 = await paneB1.bind(gwB1.workspace.route());
        final prevHandler = gateway.handler;
        gateway.handler = (method, params) {
          final res = prevHandler(method, params);
          if (method == 'groups.create' && invalidateAfterCreate) {
            invalidateAfterCreate = false;
            final lease = ConnectionMutationBarrier.begin([connB.id]);
            lease.release();
          }
          return res;
        };

        final coordB1 = CrossMachineRoomCoordinator(homeConnection: connB);
        await expectLater(
          coordB1.startAgainWithoutPeer(
            homeTarget: targetB1,
            room: RoomSummary.fromJson(rooms['room-orig-f2b']!),
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
          ),
          throwsA(isA<WorkspaceException>()),
        );
        expect(createCalls, hasLength(1));
        final handoffReplId = createCalls.single['room_id'] as String;

        // Restart after target invalidation: replacement-indexed record MUST
        // survive, and retrying startAgainWithoutPeer MUST reuse exact ID once.
        CrossMachineRoomCoordinator.clearStartWithoutPeerIntents();
        final connB2 = gateway.savedConnection(
          id: 'conn-f2b',
          label: 'Home F2B',
          profile: 'workbot',
        );
        final gwB2 = NextGenGateway(connB2);
        addTearDown(gwB2.dispose);
        final paneB2 = gwB2.workspace.pane();
        addTearDown(paneB2.close);
        final targetB2 = await paneB2.bind(gwB2.workspace.route());
        final coordB2 = CrossMachineRoomCoordinator(homeConnection: connB2);

        final recoveredOnHandoffDrop = await coordB2
            .loadMigrationForReplacementRoom(
              homeTarget: targetB2,
              replacementRoomId: handoffReplId,
            );
        expect(recoveredOnHandoffDrop, isNotNull);
        expect(recoveredOnHandoffDrop!.replacementRoomId, handoffReplId);
        expect(recoveredOnHandoffDrop.originalRoomId, 'room-orig-f2b');

        final retriedB = await coordB2.startAgainWithoutPeer(
          homeTarget: targetB2,
          room: RoomSummary.fromJson(rooms['room-orig-f2b']!),
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        expect(retriedB.replacementRoom.roomId, handoffReplId);
        expect(createCalls, hasLength(2));
        expect(createCalls[1]['room_id'], handoffReplId);
        expect(
          rooms.keys.where(
            (k) =>
                k != 'room-orig-f2' &&
                k != 'room-orig-f2b' &&
                k != droppedReplId,
          ),
          [handoffReplId],
        );
      },
    );

    test(
      'Finding 3 (MEDIUM): owner namespace binds canonical effective custom headers, vault access headers, and mTLS authenticated cert identity and fails closed when unresolvable',
      () async {
        // 1. Same-ID connections differing ONLY in custom header credentials.
        final baseConn = SavedConnection(
          id: 'conn-iso-f3',
          label: 'GW',
          host: 'gw.example.com',
          port: 8443,
          dashboardPortOverride: 8443,
          useHttps: true,
          apiKey: 'shared-api-key',
          desktopGatewayUrl: 'https://gw.example.com:8443',
          singleLogin: true,
          signInMethod: 'token',
          deploymentToken: 'shared-tok',
          gatewayProfile: 'work',
          customHeaders: const {'X-Proxy-Auth': 'proxy-secret-a'},
        );
        final otherHeaderConn = baseConn.copyWith(
          customHeaders: const {'X-Proxy-Auth': 'proxy-secret-b'},
        );
        final keyA = RoomMigrationStore.ownerKeyFor(baseConn, profile: 'work');
        final keyB = RoomMigrationStore.ownerKeyFor(
          otherHeaderConn,
          profile: 'work',
        );
        expect(keyA, isNot(keyB));

        // Canonical header order / case normalization yields the same owner key.
        final multiHeader1 = baseConn.copyWith(
          customHeaders: const {
            'X-Proxy-Auth': 'proxy-secret-a',
            'X-Tenant-Id': 'tenant-1',
          },
        );
        final multiHeader2 = baseConn.copyWith(
          customHeaders: const {
            'x-tenant-id': 'tenant-1',
            'x-proxy-auth': 'proxy-secret-a',
          },
        );
        expect(
          RoomMigrationStore.ownerKeyFor(multiHeader1, profile: 'work'),
          RoomMigrationStore.ownerKeyFor(multiHeader2, profile: 'work'),
        );

        // Saving record and creation intent under header A is isolated from header B.
        final recA = RoomMigrationRecord(
          ownerKey: keyA,
          connectionId: baseConn.id,
          profile: 'work',
          homeOrigin: RoomMigrationStore.normalizedHomeOrigin(baseConn),
          originalRoomId: 'orig-h',
          originalRoomName: 'Orig H',
          originalAuthorityGatewayId: 'install:home',
          originalAuthorityEpoch: 1,
          originalRevision: 1,
          originalMemberSignatures: const ['sig1'],
          replacementRoomId: 'repl-h',
          replacementRoomName: 'Repl H',
          removedMemberId: 'delta-d',
          removedMemberLabel: 'Delta',
          requiredPeers: const [],
          cancelId: 'cancel-h',
          status: RoomMigrationStatus.active,
          createdAtMs: 1000,
          updatedAtMs: 1000,
        );
        await RoomMigrationStore.save(recA);
        await RoomMigrationStore.saveCreationIntent(
          ownerKey: keyA,
          attemptKey: 'attempt-h',
          payload: CrossMachineRoomCreationPayload(
            roomId: 'repl-h',
            name: 'Repl H',
            members: [
              RoomMember(memberId: 'a', profile: 'a', handle: 'a'),
              RoomMember(memberId: 'b', profile: 'b', handle: 'b'),
            ],
          ),
        );
        expect(
          await RoomMigrationStore.readForReplacementRoom(
            homeConnection: otherHeaderConn,
            profile: 'work',
            replacementRoomId: 'repl-h',
          ),
          isNull,
        );
        expect(
          await RoomMigrationStore.readCreationIntent(
            ownerKey: keyB,
            attemptKey: 'attempt-h',
          ),
          isNull,
        );

        // 2. Vault Cloudflare Access headers bind host-scoped HTTPS namespace
        // without cross-host leakage.
        await HermesSignInVault.instance.setAccessToken(
          'other-host.example.com',
          const AccessToken('cf-other', 'sec-other'),
        );
        expect(RoomMigrationStore.ownerKeyFor(baseConn, profile: 'work'), keyA);
        await HermesSignInVault.instance.setAccessToken(
          'gw.example.com',
          const AccessToken('cf-1', 'sec-1'),
        );
        final keyCf1 = RoomMigrationStore.ownerKeyFor(
          baseConn,
          profile: 'work',
        );
        expect(keyCf1, isNot(keyA));
        await HermesSignInVault.instance.setAccessToken(
          'gw.example.com',
          const AccessToken('cf-1', 'sec-2'),
        );
        final keyCf2 = RoomMigrationStore.ownerKeyFor(
          baseConn,
          profile: 'work',
        );
        expect(keyCf2, isNot(keyCf1));
        await HermesSignInVault.instance.setAccessToken('gw.example.com', null);
        await HermesSignInVault.instance.setAccessToken(
          'other-host.example.com',
          null,
        );

        // 3. Same-ID connections differing ONLY in unencrypted client cert
        // (both with null privateKeyPassword) must have distinct namespaces.
        final connCert1 = baseConn.copyWith(
          clientCertificate: const ClientCertificateConfig(
            label: 'cert-1',
            certificatePemPath: 'test/fixtures/client-cert.pem',
            privateKeyPemPath: 'test/fixtures/client-key.pem',
          ),
        );
        final connCert2 = baseConn.copyWith(
          clientCertificate: const ClientCertificateConfig(
            label: 'cert-2',
            certificatePemPath: 'test/fixtures/mtls-client-cert.pem',
            privateKeyPemPath: 'test/fixtures/mtls-client-key.pem',
          ),
        );
        final certKey1 = RoomMigrationStore.ownerKeyFor(
          connCert1,
          profile: 'work',
        );
        final certKey2 = RoomMigrationStore.ownerKeyFor(
          connCert2,
          profile: 'work',
        );
        expect(certKey1, isNot(certKey2));
        expect(certKey1, isNot(keyA));

        await RoomMigrationStore.save(
          RoomMigrationRecord(
            ownerKey: certKey1,
            connectionId: connCert1.id,
            profile: 'work',
            homeOrigin: RoomMigrationStore.normalizedHomeOrigin(connCert1),
            originalRoomId: 'orig-cert',
            originalRoomName: 'Orig Cert',
            originalAuthorityGatewayId: 'install:home',
            originalAuthorityEpoch: 1,
            originalRevision: 1,
            originalMemberSignatures: const ['sig1'],
            replacementRoomId: 'repl-cert',
            replacementRoomName: 'Repl Cert',
            removedMemberId: 'delta-d',
            removedMemberLabel: 'Delta',
            requiredPeers: const [],
            cancelId: 'cancel-cert',
            status: RoomMigrationStatus.active,
            createdAtMs: 1000,
            updatedAtMs: 1000,
          ),
        );
        expect(
          await RoomMigrationStore.readForReplacementRoom(
            homeConnection: connCert2,
            profile: 'work',
            replacementRoomId: 'repl-cert',
          ),
          isNull,
        );

        // 4. Same-path certificate content mutation changes owner namespace.
        final tempDir = Directory.systemTemp.createTempSync('ares-cert-ns-');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final tempCert = File('${tempDir.path}/client.pem');
        final tempKey = File('${tempDir.path}/key.pem');
        tempCert.writeAsBytesSync(
          File('test/fixtures/client-cert.pem').readAsBytesSync(),
        );
        tempKey.writeAsBytesSync(
          File('test/fixtures/client-key.pem').readAsBytesSync(),
        );
        final samePathConn = baseConn.copyWith(
          clientCertificate: ClientCertificateConfig(
            label: 'mutable-path',
            certificatePemPath: tempCert.path,
            privateKeyPemPath: tempKey.path,
          ),
        );
        final beforeMutateKey = RoomMigrationStore.ownerKeyFor(
          samePathConn,
          profile: 'work',
        );
        tempCert.writeAsBytesSync(
          File('test/fixtures/mtls-client-cert.pem').readAsBytesSync(),
        );
        tempKey.writeAsBytesSync(
          File('test/fixtures/mtls-client-key.pem').readAsBytesSync(),
        );
        final afterMutateKey = RoomMigrationStore.ownerKeyFor(
          samePathConn,
          profile: 'work',
        );
        expect(afterMutateKey, isNot(beforeMutateKey));

        // 5. Unresolvable certificate identity fails closed safely instead of
        // sharing a fallback namespace.
        final missingCertConn = baseConn.copyWith(
          clientCertificate: const ClientCertificateConfig(
            label: 'missing',
            certificatePemPath: 'test/fixtures/does-not-exist-cert.pem',
            privateKeyPemPath: 'test/fixtures/does-not-exist-key.pem',
          ),
        );
        expect(
          () =>
              RoomMigrationStore.ownerKeyFor(missingCertConn, profile: 'work'),
          throwsA(isA<Exception>()),
        );
        final wrongPassCertConn = baseConn.copyWith(
          clientCertificate: const ClientCertificateConfig(
            label: 'wrong-pass',
            certificatePemPath: 'test/fixtures/client-cert.pem',
            privateKeyPemPath: 'test/fixtures/client-key-encrypted.pem',
            privateKeyPassword: 'wrong-password',
          ),
        );
        expect(
          () => RoomMigrationStore.ownerKeyFor(
            wrongPassCertConn,
            profile: 'work',
          ),
          throwsA(isA<Exception>()),
        );

        _assertNoSecretsInPrefs(await SharedPreferences.getInstance(), const [
          'proxy-secret-a',
          'proxy-secret-b',
          'sec-1',
          'sec-2',
          'wrong-password',
        ]);
      },
    );

    test(
      'Finding 4 (MEDIUM): write-ahead and read failures fail closed on thrown and false SharedPreferences calls, preserve state, and recover on retry',
      () async {
        final originalStore = SharedPreferencesStorePlatform.instance;
        final rejectingPrefs = _RejectingMigrationPrefs();
        SharedPreferencesStorePlatform.instance = rejectingPrefs;
        addTearDown(
          () => SharedPreferencesStorePlatform.instance = originalStore,
        );

        final createCalls = <Map<String, dynamic>>[];
        final disbandCalls = <Map<String, dynamic>>[];
        final rooms = <String, Map<String, dynamic>>{
          'room-orig-f4': _roomPayload(
            roomId: 'room-orig-f4',
            name: 'F4 Room',
            authorityGatewayId: 'install:home-f4',
            authorityEpoch: 1,
            revision: 2,
            members: _multiPeerOriginalMembers(),
          ),
        };
        final routes = <String, List<Map<String, dynamic>>>{};

        final gateway = await _StrictLoopbackGateway.start(
          token: 'f4-tok',
          expectedCustomHeader: 'f4-hdr',
          handler: (method, params) {
            switch (method) {
              case 'groups.create':
                createCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                final r = rooms.putIfAbsent(
                  id,
                  () => _roomPayload(
                    roomId: id,
                    name: params['name'] as String,
                    authorityGatewayId: 'install:home-f4',
                    authorityEpoch: 1,
                    revision: 1,
                    members: (params['members'] as List)
                        .cast<Map<String, dynamic>>(),
                  ),
                );
                routes[id] = [
                  {'room_id': id, 'member_id': 'beta-b', 'status': 'ready'},
                  {'room_id': id, 'member_id': 'gamma-c', 'status': 'ready'},
                ];
                return {'room': r};
              case 'groups.state':
                final id = params['room_id'] as String;
                return {
                  'room': rooms[id]!,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': routes[id] ?? const [],
                  },
                };
              case 'groups.log':
                return {'events': const []};
              case 'groups.capabilities':
                return {
                  'features': ['groups', 'groups.create', 'groups.disband'],
                };
              case 'bots.roster':
                return {'profiles': const []};
              case 'groups.disband':
                disbandCalls.add(Map<String, dynamic>.from(params));
                final id = params['room_id'] as String;
                rooms[id]!['disbanded_at'] = 1750000990.0;
                return {
                  'tombstone': {
                    'room_id': id,
                    'disbanded_at': 1750000990.0,
                    'idempotent': false,
                  },
                };
              default:
                return {};
            }
          },
        );
        addTearDown(gateway.close);

        final homeConn = gateway.savedConnection(
          id: 'conn-f4',
          label: 'Home F4',
          profile: 'workbot',
        );
        final gw = NextGenGateway(homeConn);
        addTearDown(gw.dispose);
        final pane = gw.workspace.pane();
        addTearDown(pane.close);
        final target = await pane.bind(gw.workspace.route());
        final coord = CrossMachineRoomCoordinator(homeConnection: homeConn);
        final origRoom = RoomSummary.fromJson(rooms['room-orig-f4']!);

        // 1. Pre-create intent write failure (false ack, thrown write, and read
        // failure) MUST block groups.create even when explicit intent is passed.
        final explicitIntent = CrossMachineRoomCreationIntent();
        for (final mode in ['false', 'throw']) {
          rejectingPrefs
            ..failReads = false
            ..rejectWrites = true
            ..throwWrites = mode == 'throw';
          await expectLater(
            coord.startAgainWithoutPeer(
              homeTarget: target,
              room: origRoom,
              removedMemberId: 'delta-d',
              peerConnectionsByInstallation: const {},
              intent: explicitIntent,
            ),
            throwsA(isA<Exception>()),
          );
          expect(createCalls, isEmpty);
          expect(rooms, hasLength(1));
        }

        // Read failure (getString exception and null preferences) MUST fail
        // closed and never treat read failure as absent intent.
        final readFailCoord = CrossMachineRoomCoordinator(
          homeConnection: homeConn,
          preferences: () async =>
              _ThrowingReadPrefs(await SharedPreferences.getInstance()),
        );
        await expectLater(
          readFailCoord.startAgainWithoutPeer(
            homeTarget: target,
            room: origRoom,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
            intent: explicitIntent,
          ),
          throwsA(isA<Exception>()),
        );
        final nullPrefsCoord = CrossMachineRoomCoordinator(
          homeConnection: homeConn,
          preferences: () async => null,
        );
        await expectLater(
          nullPrefsCoord.startAgainWithoutPeer(
            homeTarget: target,
            room: origRoom,
            removedMemberId: 'delta-d',
            peerConnectionsByInstallation: const {},
            intent: explicitIntent,
          ),
          throwsA(isA<Exception>()),
        );
        expect(createCalls, isEmpty);
        expect(rooms, hasLength(1));

        // Recover storage -> retry succeeds cleanly.
        rejectingPrefs
          ..failReads = false
          ..rejectWrites = false
          ..throwWrites = false;
        final createdRes = await coord.startAgainWithoutPeer(
          homeTarget: target,
          room: origRoom,
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
          intent: explicitIntent,
        );
        expect(createCalls, hasLength(1));
        final replId = createdRes.replacementRoom.roomId;

        final activeBeforeDisband = (await coord
            .loadMigrationForReplacementRoom(
              homeTarget: target,
              replacementRoomId: replId,
            ))!;
        expect(activeBeforeDisband.status, RoomMigrationStatus.active);

        // 2. Pre-disband write-ahead failure (both false ack and thrown write)
        // MUST block groups.disband and leave record unchanged (active).
        for (final throwWrite in [false, true]) {
          rejectingPrefs
            ..rejectWrites = true
            ..throwWrites = throwWrite;
          final failedCompletion = await coord.completeRoomMigration(
            homeTarget: target,
            record: activeBeforeDisband,
          );
          expect(failedCompletion.isCompleted, isFalse);
          expect(failedCompletion.status.name, 'abortedPersistenceFailed');
          expect(disbandCalls, isEmpty);
          expect(rooms['room-orig-f4']!['disbanded_at'], isNull);

          // Verify durable record remained `active` (not mutated to disbandUncertain).
          rejectingPrefs
            ..rejectWrites = false
            ..throwWrites = false;
          final reloaded = (await coord.loadMigrationForReplacementRoom(
            homeTarget: target,
            replacementRoomId: replId,
          ))!;
          expect(reloaded.status, RoomMigrationStatus.active);
        }

        // Complete room-orig-f4 now that storage is healthy so only cleanup
        // record remains in the owner's map.
        final recoveredCompletion = await coord.completeRoomMigration(
          homeTarget: target,
          record: activeBeforeDisband,
        );
        expect(recoveredCompletion.status, MigrationCompletionStatus.completed);
        expect(disbandCalls, hasLength(1));

        // 3. Cleanup (remove) failure after abandonRoomMigration or disband
        // must NOT swallow false/thrown removal and must preserve recovery.
        final origCleanupRoom = _roomPayload(
          roomId: 'room-orig-cleanup',
          name: 'Cleanup Room',
          authorityGatewayId: 'install:home-f4',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers(),
        );
        rooms['room-orig-cleanup'] = origCleanupRoom;
        final cleanupRes = await coord.startAgainWithoutPeer(
          homeTarget: target,
          room: RoomSummary.fromJson(origCleanupRoom),
          removedMemberId: 'delta-d',
          peerConnectionsByInstallation: const {},
        );
        final cleanupRec = (await coord.loadMigrationForReplacementRoom(
          homeTarget: target,
          replacementRoomId: cleanupRes.replacementRoom.roomId,
        ))!;

        rejectingPrefs
          ..rejectWrites = true
          ..throwWrites = false;
        await expectLater(
          coord.abandonRoomMigration(homeTarget: target, record: cleanupRec),
          throwsA(isA<Exception>()),
        );
        rejectingPrefs.rejectWrites = false;
        expect(
          await coord.loadMigrationForReplacementRoom(
            homeTarget: target,
            replacementRoomId: cleanupRes.replacementRoom.roomId,
          ),
          isNotNull,
        );

        // Now complete migration with false remove after disband: record must
        // stay preserved as disbandUncertain and error surfaced, then reconcile
        // cleanly when storage recovers.
        rejectingPrefs
          ..rejectWrites = false
          ..throwWrites = false;
        // Let pre-disband save succeed, then fail the post-disband remove.
        rejectingPrefs.failOnRemoveOnly = true;
        final cleanupFailCompletion = await coord.completeRoomMigration(
          homeTarget: target,
          record: cleanupRec,
        );
        expect(cleanupFailCompletion.isCompleted, isFalse);
        expect(cleanupFailCompletion.error, isA<Exception>());
        rejectingPrefs.failOnRemoveOnly = false;
        final preservedUncertain = (await coord.loadMigrationForReplacementRoom(
          homeTarget: target,
          replacementRoomId: cleanupRes.replacementRoom.roomId,
        ))!;
        expect(preservedUncertain.status, RoomMigrationStatus.disbandUncertain);

        final replStateAfter = await target.roomState(
          cleanupRes.replacementRoom.roomId,
        );
        final reconciled = await coord.reconcileMigrationOnLoad(
          homeTarget: target,
          replacementState: replStateAfter,
          record: preservedUncertain,
        );
        expect(reconciled.reconciledCompleted, isTrue);
        expect(
          await coord.loadMigrationForReplacementRoom(
            homeTarget: target,
            replacementRoomId: cleanupRes.replacementRoom.roomId,
          ),
          isNull,
        );
      },
    );

    testWidgets(
      'Finding 4 (MEDIUM) UI: BotRoomScreen blocks disband and displays retryable error on false SharedPreferences write, then completes on retry',
      (tester) async {
        final originalStore = SharedPreferencesStorePlatform.instance;
        final rejectingPrefs = _RejectingMigrationPrefs();
        SharedPreferencesStorePlatform.instance = rejectingPrefs;
        addTearDown(
          () => SharedPreferencesStorePlatform.instance = originalStore,
        );

        final homeGateway = BotsReviewGateway();
        homeGateway.roomMethods = [
          ...homeGateway.roomMethods,
          'groups.peer.register',
        ];
        final origRoom = _roomPayload(
          roomId: 'room-ui-f4-orig',
          name: 'UI F4 Orig',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers(),
        );
        final replRoom = _roomPayload(
          roomId: 'room-ui-f4-repl',
          name: 'UI F4 Repl',
          authorityGatewayId: 'install:home-1',
          authorityEpoch: 1,
          revision: 1,
          members: _multiPeerOriginalMembers()
              .where((m) => m['member_id'] != 'delta-d')
              .toList(),
        );
        var disbandCalls = 0;

        homeGateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            final id = params['room_id'] as String;
            if (id == origRoom['room_id']) {
              return {
                'result': {
                  'room': origRoom,
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'pending_actions': const [],
                    'peer_routes': const [],
                  },
                },
              };
            }
            return {
              'result': {
                'room': replRoom,
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': const [],
                  'peer_routes': [
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'beta-b',
                      'status': 'ready',
                    },
                    {
                      'room_id': replRoom['room_id'],
                      'member_id': 'gamma-c',
                      'status': 'ready',
                    },
                  ],
                },
              },
            };
          }
          if (method == 'groups.disband') {
            disbandCalls += 1;
            origRoom['disbanded_at'] = 1750000999.0;
            return {
              'result': {
                'tombstone': {
                  'room_id': origRoom['room_id'],
                  'disbanded_at': 1750000999.0,
                  'idempotent': false,
                },
              },
            };
          }
          return null;
        };

        final origSummary = RoomSummary.fromJson(origRoom);
        final ownerKey = RoomMigrationStore.ownerKeyFor(
          botsReviewConnection,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
        );
        final record = RoomMigrationRecord(
          ownerKey: ownerKey,
          connectionId: botsReviewConnection.id,
          profile: RoomMigrationStore.normalizedProfile(botsReviewConnection),
          homeOrigin: RoomMigrationStore.normalizedHomeOrigin(
            botsReviewConnection,
          ),
          originalRoomId: origSummary.roomId,
          originalRoomName: origSummary.name,
          originalAuthorityGatewayId: 'install:home-1',
          originalAuthorityEpoch: 1,
          originalRevision: 1,
          originalMemberSignatures: canonicalRoomMemberSignatures(
            origSummary.members,
          ),
          replacementRoomId: replRoom['room_id'] as String,
          replacementRoomName: replRoom['name'] as String,
          removedMemberId: 'delta-d',
          removedMemberLabel: 'Delta · Node D',
          requiredPeers: [
            for (final m in origSummary.members)
              if (m.isPeer && m.memberId != 'delta-d')
                MigrationPeerIdentity.fromRoomMember(m),
          ],
          cancelId: 'cancel-ui-f4',
          status: RoomMigrationStatus.active,
          createdAtMs: 1000,
          updatedAtMs: 1000,
        );
        await RoomMigrationStore.save(record);

        final owner = botsReviewOwner(homeGateway);
        addTearDown(owner.close);
        await tester.pumpWidget(
          _sizedApp(
            BotRoomScreen(
              owner: owner,
              route: owner.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(replRoom),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final finishBtn = find.byKey(const Key('room-migration-finish-button'));
        await scrollRoomTarget(
          tester,
          finishBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        rejectingPrefs
          ..rejectWrites = true
          ..throwWrites = false;
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();
        expect(disbandCalls, 0);
        expect(find.byKey(const Key('room-migration-card')), findsOneWidget);
        expect(find.byKey(const Key('room-migration-error')), findsOneWidget);

        // Recover storage -> retry Finish migration from UI succeeds cleanly.
        rejectingPrefs
          ..rejectWrites = false
          ..throwWrites = false;
        await tester.tap(finishBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('room-migration-finish-confirm')),
        );
        await tester.pumpAndSettle();
        expect(disbandCalls, 1);
        expect(origRoom['disbanded_at'], isNotNull);
        expect(find.byKey(const Key('room-migration-card')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _RejectingMigrationPrefs extends InMemorySharedPreferencesStore {
  _RejectingMigrationPrefs() : super.withData({});

  bool failReads = false;
  bool rejectWrites = false;
  bool throwWrites = false;
  bool failOnRemoveOnly = false;

  @override
  Future<Map<String, Object>> getAll() async {
    if (failReads) {
      throw PlatformException(code: 'prefs-read-failed');
    }
    return super.getAll();
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key.contains('ares.room_migration') && rejectWrites) {
      if (throwWrites) {
        throw PlatformException(code: 'prefs-write-failed');
      }
      return false;
    }
    return super.setValue(valueType, key, value);
  }

  @override
  Future<bool> remove(String key) async {
    if (key.contains('ares.room_migration') &&
        (rejectWrites || failOnRemoveOnly)) {
      if (throwWrites) {
        throw PlatformException(code: 'prefs-remove-failed');
      }
      return false;
    }
    return super.remove(key);
  }
}

class _ThrowingReadPrefs implements SharedPreferences {
  _ThrowingReadPrefs(this._inner);
  final SharedPreferences _inner;

  @override
  String? getString(String key) {
    if (key.contains('ares.room_migration')) {
      throw PlatformException(code: 'prefs-getstring-failed');
    }
    return _inner.getString(key);
  }

  @override
  Future<bool> setString(String key, String value) =>
      _inner.setString(key, value);

  @override
  Future<bool> remove(String key) => _inner.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
