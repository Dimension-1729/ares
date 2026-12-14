// Wire-shape, older-gateway, security and widget tests for Hermes Cloud
// machines (`lib/core/services/cloud_machines_service.dart` and
// `lib/core/screens/fleet_webapp_screen.dart`).
//
// Wire contracts pinned against Hermes Agent v1.0.0:
//   - hermes-agent/hermes_cli/web_routers/cloud.py (lines 36-79)
//   - hermes-agent/hermes_cli/cloud_agents/machines.py (lines 138-276)
//   - hermes-agent/hermes_cli/cloud_agents/portal.py (lines 139-215)
//   - hermes-agent/hermes_cli/cloud_agents/passes.py (lines 117-130)
//   - hermes-agent/hermes_cli/web_models.py (lines 642-652)
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/fleet_webapp_screen.dart';
import 'package:hermes_android/core/services/cloud_machines_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/gateway_fleet.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard_origin_test.dart' show MemoryCredentials;

Map<String, dynamic> _snapshotJson({
  String? selfMachineId,
  List<Map<String, dynamic>>? machines,
  bool canCreate = true,
  bool canConnect = true,
  String? errorCode,
  String state = 'ready',
}) => {
  'portalBaseUrl': 'https://portal.nousresearch.com',
  'canDisconnect': true,
  'self': {'machineId': selfMachineId},
  'accounts': [
    {
      'account': {
        'id': 'acct_1',
        'userId': 'usr_1',
        'label': 'sam@example.test',
        'source': 'install',
        'canCreate': canCreate,
        'canConnect': canConnect,
        'org': {
          'id': 'org_1',
          'slug': 'nous-lab',
          'name': 'Nous Lab',
          'isPersonal': false,
          'role': 'ADMIN',
        },
      },
      'state': state,
      'error': errorCode != null ? 'Scope needed' : null,
      'errorCode': errorCode,
      'listedAt': 1770000000000,
      'machines':
          machines ??
          [
            {
              'id': 'agt_run',
              'name': 'Atlas Runner',
              'status': 'RUNNING',
              'isSleeping': false,
              'asleep': false,
              'dashboardUrl': 'https://atlas.cloud.example',
              'dashboardGatewayState': 'ready',
              'health': 'HEALTHY',
              'accountId': 'acct_1',
              'connectionId': null,
              'missing': false,
              'self': false,
              'disconnected': false,
            },
            {
              'id': 'agt_sleep',
              'name': 'Sleepy Worker',
              'status': 'RUNNING',
              'isSleeping': true,
              'asleep': true,
              'dashboardUrl': 'https://sleepy.cloud.example',
              'dashboardGatewayState': 'stopped',
              'health': 'HEALTHY',
              'accountId': 'acct_1',
              'connectionId': null,
              'missing': false,
              'self': false,
              'disconnected': false,
            },
            {
              'id': 'agt_disc',
              'name': 'Detached Box',
              'status': 'RUNNING',
              'isSleeping': false,
              'asleep': false,
              'dashboardUrl': 'https://detached.cloud.example',
              'dashboardGatewayState': 'ready',
              'health': 'DEGRADED',
              'accountId': 'acct_1',
              'connectionId': null,
              'missing': false,
              'self': false,
              'disconnected': true,
            },
          ],
    },
  ],
};

DashboardClient _dashboard(
  MockClient mock, {
  Map<String, String> customHeaders = const {},
}) => DashboardClient(
  host: '127.0.0.1',
  port: 9119,
  proxied: true,
  deploymentToken: 'discovery-token',
  customHeaders: customHeaders,
  httpClient: mock,
);

void main() {
  setUp(() {
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    SharedPreferences.setMockInitialValues({});
  });

  group('CloudMachinesService wire contracts', () {
    test('parses GET /api/cloud/machines and URL hygiene rules', () async {
      final requests = <http.Request>[];
      final service = CloudMachinesService(
        _dashboard(
          MockClient((req) async {
            requests.add(req);
            return http.Response(jsonEncode(_snapshotJson()), 200);
          }),
        ),
      );
      final snap = await service.snapshot();
      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/cloud/machines');
      expect(snap.portalBaseUrl, 'https://portal.nousresearch.com');
      expect(snap.accounts, hasLength(1));
      final acct = snap.accounts.single;
      expect(acct.account.teamDisplayName, 'Nous Lab');
      expect(acct.machines, hasLength(3));
      expect(acct.machines[0].statusKind, CloudMachineStatusKind.running);
      expect(acct.machines[0].isConnectable, isTrue);
      expect(acct.machines[1].statusKind, CloudMachineStatusKind.sleeping);
      expect(acct.machines[1].isConnectable, isFalse);
      expect(acct.machines[1].isAsleepOrStopped, isTrue);
      expect(acct.machines[2].disconnected, isTrue);

      // URL allowlist rejects plain non-loopback http, userinfo, query, traversal.
      expect(
        parseAllowedCloudDashboardUrl('https://ok.cloud.example'),
        isNotNull,
      );
      expect(parseAllowedCloudDashboardUrl('http://127.0.0.1:9119'), isNotNull);
      expect(parseAllowedCloudDashboardUrl('http://evil.example'), isNull);
      expect(parseAllowedCloudDashboardUrl('https://u:p@evil.example'), isNull);
      expect(
        parseAllowedCloudDashboardUrl('https://ok.example/?token=x'),
        isNull,
      );
      expect(
        parseAllowedCloudDashboardUrl('https://ok.example/../admin'),
        isNull,
      );
      expect(parseAllowedCloudDashboardUrl('javascript:alert(1)'), isNull);
    });

    test(
      'POST /api/cloud/machines/refresh enforces CloudMachinesRefresh schema and single-flight',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final completer = Completer<void>();
        final service = CloudMachinesService(
          _dashboard(
            MockClient((req) async {
              expect(req.method, 'POST');
              expect(req.url.path, '/api/cloud/machines/refresh');
              bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              await completer.future;
              return http.Response(jsonEncode(_snapshotJson()), 200);
            }),
          ),
        );
        final f1 = service.refresh(accountId: 'acct_1');
        final f2 = service.refresh(accountId: 'acct_1');
        completer.complete();
        await Future.wait([f1, f2]);
        expect(bodies, [
          {'accountId': 'acct_1'},
        ]);
      },
    );

    test(
      'POST /api/cloud/agents/{id}/start handles 200, 202, 402 minBalanceUsd, 429 backoff and invalid id',
      () async {
        var mono = 100;
        var nextStatus = 202;
        var nextBody = <String, dynamic>{
          'agent': {
            'id': 'agt_sleep',
            'name': 'Sleepy Worker',
            'status': 'STARTING',
            'isSleeping': false,
            'dashboardUrl': 'https://sleepy.cloud.example',
            'dashboardGatewayState': 'starting',
            'health': 'UNKNOWN',
          },
        };
        var nextHeaders = <String, String>{};
        var calls = 0;

        final service = CloudMachinesService(
          _dashboard(
            MockClient((req) async {
              calls++;
              expect(req.method, 'POST');
              expect(req.url.path, '/api/cloud/agents/agt_sleep/start');
              expect(req.url.queryParameters, {'account': 'acct_1'});
              expect(jsonDecode(req.body), isEmpty);
              return http.Response(
                jsonEncode(nextBody),
                nextStatus,
                headers: nextHeaders,
              );
            }),
          ),
          monotonicSeconds: () => mono,
          wallClockSeconds: () => 1700000000,
        );

        // Invalid agent id fails before any HTTP request leaves.
        await expectLater(
          service.startMachine(accountId: 'acct_1', machineId: '../evil'),
          throwsA(
            isA<CloudMachinesException>().having(
              (e) => e.code,
              'code',
              'invalid_agent_id',
            ),
          ),
        );
        expect(calls, 0);

        // HTTP 202 (starting) is accepted cleanly.
        final starting = await service.startMachine(
          accountId: 'acct_1',
          machineId: 'agt_sleep',
        );
        expect(starting.statusCode, 202);
        expect(starting.agent.statusKind, CloudMachineStatusKind.starting);

        // HTTP 402 preserves server-reported minBalanceUsd.
        nextStatus = 402;
        nextBody = {
          'detail': {
            'code': 'insufficient_balance',
            'message': 'Top up first',
            'minBalanceUsd': 5.0,
          },
        };
        await expectLater(
          service.startMachine(accountId: 'acct_1', machineId: 'agt_sleep'),
          throwsA(
            isA<CloudMachinesException>()
                .having((e) => e.code, 'code', 'insufficient_balance')
                .having((e) => e.minBalanceUsd, 'minBalanceUsd', 5.0),
          ),
        );

        // HTTP 429 triggers monotonic backoff; a second call during backoff does not hit the wire.
        nextStatus = 429;
        nextBody = {
          'detail': {'code': 'rate_limited', 'message': 'Slow down'},
        };
        nextHeaders = {'retry-after': '45'};
        await expectLater(
          service.startMachine(accountId: 'acct_1', machineId: 'agt_sleep'),
          throwsA(
            isA<CloudMachinesException>()
                .having((e) => e.code, 'code', 'rate_limited')
                .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 45),
          ),
        );
        final callsBeforeBackoff = calls;
        expect(service.startBackoffRemainingSeconds, 45);
        await expectLater(
          service.startMachine(accountId: 'acct_1', machineId: 'agt_sleep'),
          throwsA(
            isA<CloudMachinesException>().having(
              (e) => e.code,
              'code',
              'rate_limited',
            ),
          ),
        );
        expect(calls, callsBeforeBackoff);

        // Advancing monotonic clock clears backoff.
        mono += 45;
        expect(service.startBackoffRemainingSeconds, 0);
      },
    );

    test(
      'older gateway 404 without Cloud error code reports route_missing',
      () async {
        final service = CloudMachinesService(
          _dashboard(MockClient((_) async => http.Response('Not Found', 404))),
        );
        await expectLater(
          service.snapshot(),
          throwsA(
            isA<CloudMachinesException>()
                .having((e) => e.isRouteMissing, 'isRouteMissing', isTrue)
                .having((e) => e.statusCode, 'statusCode', 404),
          ),
        );
      },
    );

    test(
      'connectWithAgentPass mints isolated bearer and clears discovery gateway headers',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(
          prefs,
          credentialStore: MemoryCredentials(),
          nativePushSupported: false,
        );
        final tokenBodies = <Map<String, dynamic>>[];
        final service = CloudMachinesService(
          _dashboard(
            MockClient((req) async {
              if (req.method == 'GET' &&
                  req.url.path == '/api/cloud/machines') {
                return http.Response(jsonEncode(_snapshotJson()), 200);
              }
              if (req.method == 'POST' &&
                  req.url.path == '/api/cloud/agents/agt_run/token') {
                expect(req.url.queryParameters, {'account': 'acct_1'});
                tokenBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
                return http.Response(
                  jsonEncode({
                    'access_token': 'agent-pass-xyz',
                    'expires_in': 600,
                    'scope': 'agents:connect',
                    'token_type': 'Bearer',
                  }),
                  200,
                );
              }
              return http.Response('Not Found', 404);
            }),
            customHeaders: const {'X-Discovery-Proxy': 'must-not-leak'},
          ),
          wallClockSeconds: () => 1700000000,
        );

        final snap = await service.snapshot();
        final running = snap.accounts.single.machines.first;
        final saved = await service.connectWithAgentPass(
          machine: running,
          connectionManager: manager,
          isCurrent: () => true,
        );

        expect(tokenBodies, [const <String, dynamic>{}]);
        expect(saved.host, 'atlas.cloud.example');
        expect(saved.useHttps, isTrue);
        expect(saved.customHeaders, isEmpty);
        expect(saved.deploymentToken, isNull);
        final stored = HermesSignInVault.instance.sessionFor(
          'https://atlas.cloud.example:443',
        );
        expect(stored?.accessToken, 'agent-pass-xyz');
        expect(stored?.refreshToken, isEmpty);
        expect(stored?.provider, cloudAgentTokenProvider);
        expect(stored?.userId, 'agt_run');
        expect(stored?.expiresAt, 1700000600);
      },
    );

    test(
      'connectWithAgentPass refuses sleeping machine without minting token',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(
          prefs,
          credentialStore: MemoryCredentials(),
          nativePushSupported: false,
        );
        var tokenCalls = 0;
        final service = CloudMachinesService(
          _dashboard(
            MockClient((req) async {
              if (req.url.path == '/api/cloud/machines') {
                return http.Response(jsonEncode(_snapshotJson()), 200);
              }
              tokenCalls++;
              return http.Response('{}', 200);
            }),
          ),
        );
        final snap = await service.snapshot();
        final sleeping = snap.accounts.single.machines[1];
        await expectLater(
          service.connectWithAgentPass(
            machine: sleeping,
            connectionManager: manager,
            isCurrent: () => true,
          ),
          throwsA(
            isA<CloudMachinesException>().having(
              (e) => e.code,
              'code',
              'not_connectable',
            ),
          ),
        );
        expect(tokenCalls, 0);
      },
    );
  });

  group('FleetWebappScreen Cloud machines UI', () {
    Future<(RemoteWorkspaceOwner, GatewayFleet)> makeHost(
      DashboardClient client,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(
        prefs,
        credentialStore: MemoryCredentials(),
        nativePushSupported: false,
      );
      final fleet = GatewayFleet(manager);
      final owner = RemoteWorkspaceOwner(
        connectionId: 'conn-1',
        expectedBaseUrl: client.baseUrl,
        profile: null,
        dashboard: client,
        connect: () async =>
            throw StateError('Cloud machines must not dial a WebSocket'),
        ownsSocket: (_) => false,
      );
      return (owner, fleet);
    }

    Widget wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      home: child,
    );

    testWidgets(
      'hides Cloud machines cleanly with no error noise on older gateways (404)',
      (tester) async {
        final client = _dashboard(
          MockClient((_) async => http.Response('Not Found', 404)),
        );
        final (owner, fleet) = await makeHost(client);
        addTearDown(() {
          fleet.dispose();
          owner.close();
          client.close();
        });
        await tester.pumpWidget(
          wrap(FleetWebappScreen(owner: owner, label: 'Old Box', fleet: fleet)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cloud-machines-section')),
          findsNothing,
        );
        expect(find.byKey(const Key('cloud-machines-notice')), findsNothing);
        expect(find.text('Discover signed-in agents'), findsOneWidget);
      },
    );

    testWidgets(
      'lists machines, confirms before paid start, shows 402 balance and fits 320px @ 2.0x text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        var startCalls = 0;
        var reconnectCalls = 0;
        var failStartWith402 = true;
        final client = _dashboard(
          MockClient((req) async {
            if (req.method == 'GET' && req.url.path == '/api/cloud/machines') {
              return http.Response(jsonEncode(_snapshotJson()), 200);
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/cloud/machines/refresh') {
              return http.Response(jsonEncode(_snapshotJson()), 200);
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/cloud/agents/agt_disc/connect') {
              reconnectCalls++;
              return http.Response(jsonEncode(_snapshotJson()), 200);
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/cloud/agents/agt_sleep/start') {
              startCalls++;
              if (failStartWith402) {
                return http.Response(
                  jsonEncode({
                    'detail': {
                      'code': 'insufficient_balance',
                      'message': 'Balance too low',
                      'minBalanceUsd': 5.0,
                    },
                  }),
                  402,
                );
              }
              return http.Response(
                jsonEncode({
                  'agent': {
                    'id': 'agt_sleep',
                    'name': 'Sleepy Worker',
                    'status': 'STARTING',
                    'isSleeping': false,
                    'dashboardUrl': 'https://sleepy.cloud.example',
                    'dashboardGatewayState': 'starting',
                    'health': 'UNKNOWN',
                  },
                }),
                202,
              );
            }
            return http.Response('Not Found', 404);
          }),
        );
        final (owner, fleet) = await makeHost(client);
        addTearDown(() {
          fleet.dispose();
          owner.close();
          client.close();
        });

        await tester.pumpWidget(
          wrap(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 900),
                textScaler: TextScaler.linear(2.0),
              ),
              child: FleetWebappScreen(
                owner: owner,
                label: 'Gateway',
                fleet: fleet,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('cloud-machines-section')),
          findsOneWidget,
        );
        expect(find.text('Atlas Runner'), findsOneWidget);
        expect(find.text('Sleepy Worker'), findsOneWidget);
        expect(startCalls, 0);

        // Reconnect never triggers a start.
        final reconnectBtn = find.byKey(
          const Key('cloud-machine-reconnect-agt_disc'),
        );
        await tester.ensureVisible(reconnectBtn);
        await tester.pumpAndSettle();
        await tester.tap(reconnectBtn);
        await tester.pumpAndSettle();
        expect(reconnectCalls, 1);
        expect(startCalls, 0);

        // Cancel start dialog sends zero /start calls.
        final startBtn = find.byKey(const Key('cloud-machine-start-agt_sleep'));
        await tester.ensureVisible(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(startBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('cloud-start-confirm-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('cloud-start-confirm-cancel')));
        await tester.pumpAndSettle();
        expect(startCalls, 0);

        // Confirm start -> 402 shows server minimum balance ($5.00 USD).
        await tester.ensureVisible(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cloud-start-confirm-yes')));
        await tester.pumpAndSettle();
        expect(startCalls, 1);
        expect(find.textContaining(r'$5.00 USD'), findsOneWidget);

        // Next start confirmation surfaces that server-reported minimum balance.
        failStartWith402 = false;
        await tester.ensureVisible(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(startBtn);
        await tester.pumpAndSettle();
        final dialog = find.byKey(const Key('cloud-start-confirm-dialog'));
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining(r'$5.00 USD'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('cloud-start-confirm-yes')));
        await tester.pumpAndSettle();
        expect(startCalls, 2);
        expect(
          find.textContaining('Sleepy Worker is starting'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'disposing mid-flight cancels cleanly and never writes tokens',
      (tester) async {
        final gate = Completer<void>();
        final client = _dashboard(
          MockClient((req) async {
            if (req.url.path == '/api/cloud/machines') {
              return http.Response(jsonEncode(_snapshotJson()), 200);
            }
            if (req.url.path == '/api/cloud/agents/agt_run/token') {
              await gate.future;
              return http.Response(
                jsonEncode({
                  'access_token': 'should-not-be-stored',
                  'expires_in': 600,
                }),
                200,
              );
            }
            return http.Response('Not Found', 404);
          }),
        );
        final (owner, fleet) = await makeHost(client);
        addTearDown(() {
          fleet.dispose();
          owner.close();
          client.close();
        });

        await tester.pumpWidget(
          wrap(FleetWebappScreen(owner: owner, label: 'Gateway', fleet: fleet)),
        );
        await tester.pumpAndSettle();
        final connectBtn = find.byKey(
          const Key('cloud-machine-connect-agt_run'),
        );
        await tester.ensureVisible(connectBtn);
        await tester.pumpAndSettle();
        await tester.tap(connectBtn);
        await tester.pump();

        // Pop/dispose screen while token mint is in flight.
        await tester.pumpWidget(const SizedBox());
        gate.complete();
        await tester.pump();

        expect(
          HermesSignInVault.instance.sessionFor(
            'https://atlas.cloud.example:443',
          ),
          isNull,
        );
      },
    );
  });
}
