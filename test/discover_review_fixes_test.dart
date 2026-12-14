import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/models/client_certificate.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/discover_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _shaSafe = '1111111111111111111111111111111111111111';
const _shaUpdated = '2222222222222222222222222222222222222222';

SavedConnection _conn({
  String id = 'gw-fix',
  int port = 8642,
  String? profile = 'work',
  Map<String, String> headers = const {},
  String? username = 'op',
  String? password = 'secret',
  ClientCertificateConfig? cert,
}) => SavedConnection(
  id: id,
  label: 'Fix Gateway',
  host: '127.0.0.1',
  port: port,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:$port',
  dashboardUsername: username,
  dashboardPassword: password,
  gatewayProfile: profile,
  customHeaders: headers,
  clientCertificate: cert,
);

Widget _app(Widget child, {Key? key}) => MaterialApp(
  key: key,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  // Security interleavings settle metadata/dialogs, not an intentionally
  // indefinite operation animation. Exercise the supported reduced-motion UI.
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  ),
  home: child,
);

Future<void> _showInCatalogue(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byKey(const Key('discover-list')),
        matching: find.byType(Scrollable),
      )
      .first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: scrollable,
    maxScrolls: 12,
  );
  await tester.pump();
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) return;
  }
  await tester.pumpAndSettle();
  expect(finder, findsWidgets);
}

class _FailingWritePrefsStore extends SharedPreferencesStorePlatform {
  @override
  Future<bool> clear() async => false;

  @override
  Future<Map<String, Object>> getAll() async => <String, Object>{};

  @override
  Future<bool> remove(String key) async => false;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      false;
}

class _ReconnectableGateway extends NextGenGateway {
  _ReconnectableGateway(
    super.connection, {
    required super.dashboard,
    required this.onConnected,
    required this.onCall,
  });

  final Future<WsClient> Function() onConnected;
  final Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  onCall;
  final List<({String method, Map<String, dynamic> params})> calls = [];

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) => onConnected();

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method: method, params: Map<String, dynamic>.from(params)));
    return onCall(method, params);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Finding 1: dispatch fencing across scan, auth refresh, and reconnect', () {
    test(
      'held preinstall scan -> barrier invalidation/dispose sends zero POST skills/hub/install',
      () async {
        final scanGate = Completer<CapabilityResponse>();
        var postInstallCount = 0;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"git-review","description":"Review","source":"official","identifier":"official/dev/git-review","trust_level":"builtin"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[],"installed":{}}',
              );
            }
            if (path == 'skills/hub/scan') {
              return scanGate.future;
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              postInstallCount++;
              return const CapabilityResponse(
                200,
                '{"ok":true,"pid":101,"name":"skills-install-git-review"}',
              );
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        final owner = DiscoverOwnerSnapshot.fromConnection(
          _conn(id: 'f1-scan', headers: {'X-Acct': 'A'}),
        );
        final controller = DiscoverController(admin: admin, owner: owner);
        await controller.loadSkills();
        final item = controller.buildSkillItems().single;

        final installFuture = controller.installSkill(item);
        await Future<void>.delayed(Duration.zero);

        // Invalidate via ConnectionMutationBarrier while scan is in flight
        final lease = ConnectionMutationBarrier.begin(['f1-scan']);
        addTearDown(lease.release);
        scanGate.complete(
          const CapabilityResponse(200, '{"verdict":"safe","policy":"allow"}'),
        );

        final result = await installFuture;
        expect(result, isNull);
        expect(postInstallCount, 0);
        controller.dispose();

        // Also verify controller.dispose() while scan is awaited sends zero install
        final scanGate2 = Completer<CapabilityResponse>();
        var postInstallCount2 = 0;
        final admin2 = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"git-review","description":"Review","source":"official","identifier":"official/dev/git-review","trust_level":"builtin"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[],"installed":{}}',
              );
            }
            if (path == 'skills/hub/scan') return scanGate2.future;
            if (path == 'skills/hub/install' && method == 'POST') {
              postInstallCount2++;
            }
            return const CapabilityResponse(200, '{}');
          },
        );
        final owner2 = DiscoverOwnerSnapshot.fromConnection(
          _conn(id: 'f1-dispose'),
        );
        final controller2 = DiscoverController(admin: admin2, owner: owner2);
        await controller2.loadSkills();
        final item2 = controller2.buildSkillItems().single;

        final installFuture2 = controller2.installSkill(item2);
        await Future<void>.delayed(Duration.zero);
        controller2.dispose();
        scanGate2.complete(
          const CapabilityResponse(200, '{"verdict":"safe","policy":"allow"}'),
        );
        await expectLater(installFuture2, completion(isNull));
        expect(postInstallCount2, 0);
      },
    );

    test(
      'held DashboardClient auth/401 refresh then same-ID header change sends zero mutation bytes',
      () async {
        final authRefreshGate = Completer<http.Response>();
        var installBytesSent = 0;
        var loginCalls = 0;

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/auth/password-login') {
            loginCalls++;
            if (loginCalls == 1) {
              return http.Response(
                '{}',
                200,
                headers: {'set-cookie': 'hermes_session_at=tok1; Path=/'},
              );
            }
            return authRefreshGate.future;
          }
          if (request.url.path == '/api/skills/hub/scan') {
            return http.Response(
              '{"verdict":"safe","policy":"allow"}',
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/skills/hub/install') {
            if (request.headers['cookie'] == 'hermes_session_at=tok1') {
              // Trigger 401 auth refresh before dispatching to new token
              return http.Response('{"detail":"expired"}', 401);
            }
            installBytesSent++;
            return http.Response('{"ok":true,"installed":true}', 200);
          }
          return http.Response('[]', 200);
        });

        final connA = _conn(id: 'same-id-auth', headers: {'X-User': 'alice'});
        final dash = DashboardClient.fromConnection(
          connA,
          httpClient: mockHttp,
        );
        addTearDown(dash.close);

        final controller = DiscoverController(
          admin: CapabilityAdmin.fromDashboard(dash, profile: 'work'),
          owner: DiscoverOwnerSnapshot.fromConnection(connA),
        );
        addTearDown(controller.dispose);
        await controller.loadSkills();

        final skill = const DiscoverSkillItem(
          name: 'git-review',
          description: 'Review',
          source: 'official',
          identifier: 'official/dev/git-review',
          trustLevel: 'builtin',
        );

        final installFuture = controller.installSkill(skill);
        // Let scan + initial 401 complete so 401 retry is now awaiting authRefreshGate
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(loginCalls, 2);

        // Switch same-ID owner headers while auth refresh is held
        final connB = _conn(id: 'same-id-auth', headers: {'X-User': 'bob'});
        controller.updateBinding(
          admin: CapabilityAdmin.fromDashboard(dash, profile: 'work'),
          nextOwner: DiscoverOwnerSnapshot.fromConnection(connB),
        );

        authRefreshGate.complete(
          http.Response(
            '{}',
            200,
            headers: {'set-cookie': 'hermes_session_at=tok2; Path=/'},
          ),
        );

        final outcome = await installFuture;
        expect(outcome, isNull);
        expect(installBytesSent, 0);
      },
    );

    testWidgets(
      'held gateway.connected() socket reconnect then barrier/account change sends zero RPC',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final conn = SavedConnection(
          id: 'reconnect-id',
          label: 'Fix Gateway',
          host: '127.0.0.1',
          port: 8642,
          apiKey: '',
          deploymentToken: 'secret-tok',
          desktopGatewayUrl: 'http://127.0.0.1:8642',
          gatewayProfile: 'work',
          customHeaders: const {'X-Acct': 'one'},
        );
        final dash = DashboardClient.fromConnection(
          conn,
          httpClient: MockClient((request) async {
            if (request.url.path == '/api/dashboard/plugins/catalog') {
              return http.Response(
                jsonEncode({
                  'entries': [
                    {
                      'name': 'kanban',
                      'title': 'Kanban Board',
                      'description': 'Boards',
                      'repo': 'https://github.com/NousResearch/kanban',
                      'sha': _shaSafe,
                      'tier': 'official',
                      'category': 'tools',
                    },
                  ],
                  'removed': const <Object?>[],
                }),
                200,
              );
            }
            return http.Response('[]', 200);
          }),
        );
        addTearDown(dash.close);

        final initialSocket = WsClient('http://127.0.0.1:8642', token: 't');
        addTearDown(initialSocket.close);
        final connectCompleter = Completer<WsClient>();
        var holdReconnect = false;
        final gateway = _ReconnectableGateway(
          conn,
          dashboard: dash,
          onConnected: () async =>
              holdReconnect ? connectCompleter.future : initialSocket,
          onCall: (method, params) async => {'plugins': const <Object?>[]},
        );
        addTearDown(gateway.dispose);

        await tester.pumpWidget(
          _app(
            NgScope(
              connManager: ConnectionManager(prefs),
              gateway: gateway,
              connections: [conn],
              switchTo: (_) async {},
              addGateway: () async {},
              signOut: (_) async {},
              reload: () async {},
              signInAgain: () async {},
              child: const NgDiscoverPage(
                initialCategory: DiscoverCategory.plugins,
              ),
            ),
          ),
        );
        await tester.pump();
        await _waitFor(tester, find.text('Kanban Board'));

        holdReconnect = true;
        await tester.tap(
          find.byKey(const Key('discover-plugin-install-kanban')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('discover-confirm-install')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pump();

        // Owner barrier invalidates while gateway.connected() is still awaiting!
        final lease = ConnectionMutationBarrier.begin(['reconnect-id']);
        addTearDown(lease.release);
        await tester.pump();

        // Even if reconnect completes with a fake socket, zero install RPC fires
        final fakeSocket = WsClient('http://127.0.0.1:8642', token: 't');
        addTearDown(fakeSocket.close);
        connectCompleter.complete(fakeSocket);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          gateway.calls.where(
            (c) =>
                c.method == 'plugins.manage' && c.params['action'] == 'install',
          ),
          isEmpty,
        );
      },
    );

    test(
      'already-dispatched mutation timeout preserves outcomeUnknown reconciliation',
      () async {
        var installedOnServer = false;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async =>
              const CapabilityResponse(200, '[]'),
          rpc: (method, params) async {
            if (params['action'] == 'list') {
              return {
                'plugins': installedOnServer
                    ? [
                        {
                          'name': 'kanban',
                          'key': 'kanban',
                          'status': 'enabled',
                          'has_desktop_half': false,
                        },
                      ]
                    : const <Object?>[],
              };
            }
            if (params['action'] == 'install') {
              installedOnServer = true;
              throw TimeoutException('reply lost after dispatch');
            }
            return {'ok': true};
          },
        );
        final controller = DiscoverController(
          admin: admin,
          owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'disp-ok')),
        );
        addTearDown(controller.dispose);
        await controller.loadPlugins();

        await expectLater(
          controller.installPlugin(
            identifier: 'https://github.com/NousResearch/kanban',
            catalogName: 'kanban',
            ref: _shaSafe,
          ),
          throwsA(
            isA<CapabilityException>().having(
              (e) => e.outcomeUnknown,
              'outcomeUnknown',
              true,
            ),
          ),
        );
        expect(controller.uncertainMessageFor('plugin:kanban'), isNotNull);
        await controller.loadPluginsInventory();
        expect(controller.uncertainMessageFor('plugin:kanban'), isNull);
        expect(controller.installedPlugins.single.name, 'kanban');
      },
    );
  });

  group('Finding 2: duplicate install pending/unknown & spawned reconciliation', () {
    testWidgets(
      'lost reply + empty inventory refresh + route close/reopen keeps 1 mutation and isolates owners',
      (tester) async {
        var installRpcCount = 0;
        var installedOnServer = false;
        CapabilityAdmin buildAdmin() => CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'dashboard/plugins/catalog') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'entries': [
                    {
                      'name': 'kanban',
                      'title': 'Kanban Board',
                      'description': 'Boards',
                      'repo': 'https://github.com/NousResearch/kanban',
                      'sha': _shaSafe,
                      'tier': 'official',
                      'category': 'tools',
                    },
                  ],
                  'removed': const <Object?>[],
                }),
              );
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async {
            if (params['action'] == 'list') {
              return {
                'plugins': installedOnServer
                    ? [
                        {
                          'name': 'kanban',
                          'key': 'kanban',
                          'status': 'enabled',
                          'has_desktop_half': false,
                          'catalog_name': 'kanban',
                        },
                      ]
                    : const <Object?>[],
              };
            }
            if (params['action'] == 'install') {
              installRpcCount++;
              throw TimeoutException('connection lost');
            }
            return {'ok': true};
          },
        );

        final ownerA = DiscoverOwnerSnapshot.fromConnection(
          _conn(id: 'acct-persist', headers: {'X-Acct': 'A'}),
        );

        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: buildAdmin(),
              owner: ownerA,
              initialCategory: DiscoverCategory.plugins,
            ),
          ),
        );
        await _waitFor(tester, find.text('Kanban Board'));

        await tester.tap(
          find.byKey(const Key('discover-plugin-install-kanban')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();

        expect(installRpcCount, 1);
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-uncertain-kanban')),
        );
        expect(
          find.byKey(const Key('discover-uncertain-kanban')),
          findsOneWidget,
        );

        // Refresh while server inventory is STILL empty -> must stay blocked!
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-refresh-button')),
        );
        await tester.tap(find.byKey(const Key('discover-refresh-button')));
        await tester.pumpAndSettle();
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-uncertain-kanban')),
        );
        expect(
          find.byKey(const Key('discover-uncertain-kanban')),
          findsOneWidget,
        );
        final btnAfterRefresh = tester.widget<FilledButton>(
          find.byKey(const Key('discover-plugin-install-kanban')),
        );
        expect(btnAfterRefresh.onPressed, isNull);

        // Close and reopen the route with the SAME owner -> still blocked!
        await tester.pumpWidget(
          _app(const SizedBox.shrink(), key: const ValueKey('closed')),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              key: const ValueKey('reopened'),
              admin: buildAdmin(),
              owner: DiscoverOwnerSnapshot.fromConnection(
                _conn(id: 'acct-persist', headers: {'X-Acct': 'A'}),
              ),
              initialCategory: DiscoverCategory.plugins,
            ),
            key: const ValueKey('reopened-app'),
          ),
        );
        await _waitFor(tester, find.text('Kanban Board'));
        await tester.pumpAndSettle();
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-uncertain-kanban')),
        );
        expect(
          find.byKey(const Key('discover-uncertain-kanban')),
          findsOneWidget,
        );
        final btnReopened = tester.widget<FilledButton>(
          find.byKey(const Key('discover-plugin-install-kanban')),
        );
        expect(btnReopened.onPressed, isNull);
        expect(installRpcCount, 1);

        // Switch to owner B (same ID, different header/auth namespace) -> no stale leak!
        final ownerB = DiscoverOwnerSnapshot.fromConnection(
          _conn(id: 'acct-persist', headers: {'X-Acct': 'B'}),
        );
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              key: const ValueKey('owner-b'),
              admin: buildAdmin(),
              owner: ownerB,
              initialCategory: DiscoverCategory.plugins,
            ),
            key: const ValueKey('owner-b-app'),
          ),
        );
        await _waitFor(tester, find.text('Kanban Board'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('discover-uncertain-kanban')),
          findsNothing,
        );
        final btnOwnerB = tester.widget<FilledButton>(
          find.byKey(const Key('discover-plugin-install-kanban')),
        );
        expect(btnOwnerB.onPressed, isNotNull);

        // Reopen owner A and simulate authoritative inventory completion -> clears cleanly
        installedOnServer = true;
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              key: const ValueKey('owner-a-reconciled'),
              admin: buildAdmin(),
              owner: DiscoverOwnerSnapshot.fromConnection(
                _conn(id: 'acct-persist', headers: {'X-Acct': 'A'}),
              ),
              initialCategory: DiscoverCategory.plugins,
            ),
            key: const ValueKey('owner-a-reconciled-app'),
          ),
        );
        await _showInCatalogue(tester, find.text('Enabled'));
        await _waitFor(tester, find.text('Enabled'));
        expect(
          find.byKey(const Key('discover-uncertain-kanban')),
          findsNothing,
        );
        expect(installRpcCount, 1);
      },
    );

    testWidgets(
      'skill spawn {ok:true,pid,name} stays pending across empty refresh/reopen, then reconciles on action status',
      (tester) async {
        var skillSpawnCount = 0;
        var installedOnServer = false;
        var actionStatusPayload = <String, Object?>{
          'name': 'skills-install-git-review-1234',
          'running': true,
          'exit_code': null,
          'pid': 4242,
          'lines': <String>[],
        };

        CapabilityAdmin buildAdmin() => CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') {
              return CapabilityResponse(
                200,
                jsonEncode(
                  installedOnServer
                      ? [
                          {
                            'name': 'git-review',
                            'description': 'Review',
                            'enabled': true,
                            'locked': false,
                            'provenance': 'hub',
                          },
                        ]
                      : const <Object?>[],
                ),
              );
            }
            if (path == 'skills/hub/official') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'skills': [
                    {
                      'name': 'git-review',
                      'description': 'Review',
                      'source': 'official',
                      'identifier': 'official/dev/git-review',
                      'trust_level': 'builtin',
                      'installed': installedOnServer,
                    },
                  ],
                }),
              );
            }
            if (path == 'skills/hub/sources') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'sources': const <Object?>[],
                  'featured': const <Object?>[],
                  'installed': installedOnServer
                      ? {'official/dev/git-review': {}}
                      : const <String, Object?>{},
                }),
              );
            }
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow"}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              skillSpawnCount++;
              return const CapabilityResponse(
                200,
                '{"ok":true,"pid":4242,"name":"skills-install-git-review-1234"}',
              );
            }
            if (path == 'actions/skills-install-git-review-1234/status') {
              return CapabilityResponse(200, jsonEncode(actionStatusPayload));
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        final owner = DiscoverOwnerSnapshot.fromConnection(
          _conn(id: 'spawn-1'),
        );
        await tester.pumpWidget(
          _app(DiscoverCatalogueScreen(admin: buildAdmin(), owner: owner)),
        );
        await _waitFor(tester, find.text('git-review'));

        await tester.tap(
          find.byKey(const Key('discover-skill-install-git-review')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();

        expect(skillSpawnCount, 1);
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-skill-install-git-review')),
        );
        final pendingBtn = tester.widget<FilledButton>(
          find.byKey(const Key('discover-skill-install-git-review')),
        );
        expect(pendingBtn.onPressed, isNull);

        // Close and reopen while child is still running & inventory empty
        await tester.pumpWidget(
          _app(const SizedBox.shrink(), key: const ValueKey('s-close')),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              key: const ValueKey('s-reopen'),
              admin: buildAdmin(),
              owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'spawn-1')),
            ),
            key: const ValueKey('s-reopen-app'),
          ),
        );
        await _waitFor(tester, find.text('git-review'));
        await tester.pumpAndSettle();
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-skill-install-git-review')),
        );
        final reopenedPendingBtn = tester.widget<FilledButton>(
          find.byKey(const Key('discover-skill-install-git-review')),
        );
        expect(reopenedPendingBtn.onPressed, isNull);
        expect(skillSpawnCount, 1);

        // Child completes on server -> /api/actions/.../status reports exit_code 0
        installedOnServer = true;
        actionStatusPayload = {
          'name': 'skills-install-git-review-1234',
          'running': false,
          'exit_code': 0,
          'pid': 4242,
          'lines': ['Installed: git-review'],
        };
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-refresh-button')),
        );
        await tester.tap(find.byKey(const Key('discover-refresh-button')));
        await _showInCatalogue(tester, find.text('Enabled'));
        await _waitFor(tester, find.text('Enabled'));
        expect(skillSpawnCount, 1);
      },
    );

    test(
      'skill spawn terminal failure from /api/actions/{name}/status surfaces real error',
      () async {
        var actionStatusPayload = <String, Object?>{
          'name': 'skills-install-git-review-fail',
          'running': true,
          'exit_code': null,
          'pid': 5001,
          'lines': <String>[],
        };
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"git-review","description":"Review","source":"official","identifier":"official/dev/git-review","trust_level":"builtin"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[],"installed":{}}',
              );
            }
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow"}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              return const CapabilityResponse(
                200,
                '{"ok":true,"pid":5001,"name":"skills-install-git-review-fail"}',
              );
            }
            if (path == 'actions/skills-install-git-review-fail/status') {
              return CapabilityResponse(200, jsonEncode(actionStatusPayload));
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        final controller = DiscoverController(
          admin: admin,
          owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'spawn-fail')),
        );
        addTearDown(controller.dispose);
        await controller.loadSkills();
        final item = controller.buildSkillItems().single;
        await controller.installSkill(item);
        expect(controller.isItemBusy(item.keyId), isTrue);

        // Child exits non-zero (e.g. scan blocked in CLI child)
        actionStatusPayload = {
          'name': 'skills-install-git-review-fail',
          'running': false,
          'exit_code': 1,
          'pid': 5001,
          'lines': [
            'Not installed: the security scan found 1 high-risk pattern(s) in official/dev/git-review.',
          ],
        };
        await controller.loadSkills();
        final updated = controller.buildSkillItems().single;
        expect(updated.installed, isFalse);
        expect(controller.isItemBusy(item.keyId), isFalse);
        expect(controller.uncertainMessageFor(item.keyId), isNull);
      },
    );

    test(
      '404 action status moves spawned skill to outcomeUnknown and mTLS cert change isolates owner',
      () async {
        var spawnCount = 0;
        var return404 = false;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"git-review","description":"Review","source":"official","identifier":"official/dev/git-review","trust_level":"builtin"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[],"installed":{}}',
              );
            }
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow"}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              spawnCount++;
              return const CapabilityResponse(
                200,
                '{"ok":true,"pid":6001,"name":"skills-install-git-review-gone"}',
              );
            }
            if (path == 'actions/skills-install-git-review-gone/status') {
              if (return404) {
                return const CapabilityResponse(404, '{"detail":"Not found"}');
              }
              return const CapabilityResponse(
                200,
                '{"name":"skills-install-git-review-gone","running":true,"exit_code":null,"pid":6001,"lines":[]}',
              );
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        final certA = DiscoverOwnerSnapshot.fromConnection(
          _conn(
            id: 'mtls-shared-id',
            cert: const ClientCertificateConfig(
              label: 'Cert A',
              certificatePemPath: '/tmp/cert-a.pem',
              privateKeyPemPath: '/tmp/key-a.pem',
            ),
          ),
        );
        final certB = DiscoverOwnerSnapshot.fromConnection(
          _conn(
            id: 'mtls-shared-id',
            cert: const ClientCertificateConfig(
              label: 'Cert B',
              certificatePemPath: '/tmp/cert-b.pem',
              privateKeyPemPath: '/tmp/key-b.pem',
            ),
          ),
        );

        final c1 = DiscoverController(admin: admin, owner: certA);
        addTearDown(c1.dispose);
        await c1.loadSkills();
        await c1.installSkill(c1.buildSkillItems().single);
        expect(spawnCount, 1);

        // Action job missing/404 with empty inventory -> outcomeUnknown (blocks duplicate)
        return404 = true;
        await c1.loadSkills();
        final after404 = c1.buildSkillItems().single;
        expect(c1.uncertainMessageFor(after404.keyId), isNotNull);
        expect(await c1.installSkill(after404), isNull);
        expect(spawnCount, 1);

        // A fresh controller on the same gateway ID with a different mTLS client
        // certificate must NOT inherit Cert A's stale pending/outcomeUnknown block.
        final c2 = DiscoverController(admin: admin, owner: certB);
        addTearDown(c2.dispose);
        await c2.loadSkills();
        final afterCertSwap = c2.buildSkillItems().single;
        expect(c2.uncertainMessageFor(afterCertSwap.keyId), isNull);
        await c2.installSkill(afterCertSwap);
        expect(spawnCount, 2);
      },
    );

    test(
      'durable write failure fails closed BEFORE mutation with zero HTTP/RPC bytes',
      () async {
        final previous = SharedPreferencesStorePlatform.instance;
        SharedPreferencesStorePlatform.instance = _FailingWritePrefsStore();
        addTearDown(() => SharedPreferencesStorePlatform.instance = previous);

        var skillPosts = 0;
        var pluginInstalls = 0;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow"}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              skillPosts++;
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async {
            if (params['action'] == 'install') pluginInstalls++;
            return {'plugins': const <Object?>[]};
          },
        );

        final controller = DiscoverController(
          admin: admin,
          owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'fail-closed')),
        );
        addTearDown(controller.dispose);

        await expectLater(
          controller.installSkill(
            const DiscoverSkillItem(
              name: 'git-review',
              description: 'Review',
              source: 'official',
              identifier: 'official/dev/git-review',
              trustLevel: 'builtin',
            ),
          ),
          throwsA(anything),
        );
        await expectLater(
          controller.installPlugin(
            identifier: 'https://github.com/NousResearch/kanban',
            catalogName: 'kanban',
            ref: _shaSafe,
          ),
          throwsA(anything),
        );
        expect(skillPosts, 0);
        expect(pluginInstalls, 0);
      },
    );
  });

  group('Finding 3: caution skill override incompatible with gateway', () {
    testWidgets(
      'Discover skill caution shows gateway-unavailable + host CLI guidance with zero POST install',
      (tester) async {
        var skillInstallPosts = 0;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"risky-tool","description":"Caution skill","source":"official","identifier":"official/dev/risky-tool","trust_level":"builtin"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[],"installed":{}}',
              );
            }
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"caution","policy":"ask","findings":["Reads environment variables"]}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              skillInstallPosts++;
              return const CapabilityResponse(
                200,
                '{"ok":true,"installed":true}',
              );
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: admin,
              owner: DiscoverOwnerSnapshot.fromConnection(
                _conn(id: 'caution-ui'),
              ),
            ),
          ),
        );
        await _waitFor(tester, find.text('risky-tool'));

        await tester.tap(
          find.byKey(const Key('discover-skill-install-risky-tool')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('discover-skill-caution-confirm')),
          findsNothing,
        );
        expect(
          find.textContaining(
            'hermes skills install official/dev/risky-tool --force',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('Reads environment variables'),
          findsOneWidget,
        );
        expect(skillInstallPosts, 0);
      },
    );
  });

  group('Finding 4: catalogue source pinning & drift/kill-list enforcement', () {
    testWidgets(
      'catalogue drift safe->other at same SHA or kill-list removal between inspect/confirm and dispatch refuses with zero install RPC',
      (tester) async {
        final installCalls = <Map<String, dynamic>>[];
        var lookupResponse = <String, dynamic>{
          'status': 'found',
          'entry': {
            'name': 'mono-plug',
            'repo': 'https://github.com/example/mono',
            'subdir': 'safe',
            'sha': _shaSafe,
            'tier': 'community',
          },
        };

        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'dashboard/plugins/catalog') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'entries': [
                    {
                      'name': 'mono-plug',
                      'title': 'Mono Plugin',
                      'description': 'Monorepo plugin',
                      'repo': 'https://github.com/example/mono',
                      'subdir': 'safe',
                      'sha': _shaSafe,
                      'tier': 'community',
                      'category': 'tools',
                    },
                  ],
                  'removed': const <Object?>[],
                }),
              );
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async {
            if (method == 'plugins.catalog.lookup') {
              return lookupResponse;
            }
            if (params['action'] == 'list') {
              return {'plugins': const <Object?>[]};
            }
            if (params['action'] == 'install') {
              installCalls.add(Map<String, dynamic>.from(params));
              return {'ok': true, 'plugin_name': 'mono-plug', 'enabled': true};
            }
            return {'ok': true};
          },
        );

        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: admin,
              owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'drift-1')),
              initialCategory: DiscoverCategory.plugins,
            ),
          ),
        );
        await _waitFor(tester, find.text('Mono Plugin'));

        // Open confirmation showing safe subdir + SHA
        await tester.tap(
          find.byKey(const Key('discover-plugin-install-mono-plug')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.textContaining(
              'https://github.com/example/mono#safe',
            ),
          ),
          findsOneWidget,
        );

        // Drift catalogue on backend from safe -> other at SAME SHA while dialog is open
        lookupResponse = {
          'status': 'found',
          'entry': {
            'name': 'mono-plug',
            'repo': 'https://github.com/example/mono',
            'subdir': 'other',
            'sha': _shaSafe,
            'tier': 'community',
          },
        };
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();

        expect(installCalls, isEmpty);
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-action-banner')),
        );
        expect(find.byKey(const Key('discover-action-banner')), findsOneWidget);

        // Also verify kill-list removal (`status: unknown`) refuses with zero custom-install bypass
        lookupResponse = {'status': 'unknown', 'entry': null};
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-plugin-install-mono-plug')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('discover-plugin-install-mono-plug')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();
        expect(installCalls, isEmpty);

        // When stable, dispatch pins exact identifier repo#safe + SHA without catalog_name
        lookupResponse = {
          'status': 'found',
          'entry': {
            'name': 'mono-plug',
            'repo': 'https://github.com/example/mono',
            'subdir': 'safe',
            'sha': _shaSafe,
            'tier': 'community',
          },
        };
        await _showInCatalogue(
          tester,
          find.byKey(const Key('discover-plugin-install-mono-plug')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('discover-plugin-install-mono-plug')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pumpAndSettle();

        expect(installCalls, hasLength(1));
        expect(
          installCalls.single['identifier'],
          'https://github.com/example/mono#safe',
        );
        expect(installCalls.single['ref'], _shaSafe);
        expect(installCalls.single.containsKey('catalog_name'), isFalse);
      },
    );
  });

  group('Finding 5: disable restart warning & update activation parsing', () {
    testWidgets(
      'disable preserves restart_required & still-running notice; update surfaces missing_dependencies & restart without claiming active',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        var pluginsList = <Map<String, Object?>>[
          {
            'name': 'kanban',
            'key': 'kanban',
            'version': '1.0.0',
            'description': 'Board plugin',
            'source': 'user',
            'status': 'enabled',
            'has_desktop_half': false,
            'catalog_name': 'kanban',
            'update_available': true,
          },
        ];

        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'dashboard/plugins/catalog') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'entries': [
                    {
                      'name': 'kanban',
                      'title': 'Kanban Board',
                      'description': 'Board plugin',
                      'repo': 'https://github.com/NousResearch/kanban',
                      'sha': _shaSafe,
                      'tier': 'official',
                      'category': 'tools',
                      'version': '1.0.0',
                    },
                  ],
                  'removed': const <Object?>[],
                }),
              );
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async {
            final action = params['action'];
            if (action == 'list') {
              return {'plugins': pluginsList};
            }
            if (action == 'toggle') {
              final enable = params['enable'] == true;
              pluginsList = [
                {
                  ...pluginsList.single,
                  'status': enable ? 'enabled' : 'disabled',
                },
              ];
              return {
                'ok': true,
                'unchanged': false,
                'restart_required': true,
                'gateway_reloaded': false,
                'activation': null,
                'name': 'kanban',
              };
            }
            if (action == 'update') {
              pluginsList = [
                {
                  ...pluginsList.single,
                  'version': '2.0.0',
                  'update_available': false,
                },
              ];
              return {
                'ok': true,
                'unchanged': false,
                'name': 'kanban',
                'sha': _shaUpdated,
                'warnings': ['New optional env setting'],
                'gateway_reloaded': false,
                'restart_required': true,
                'activation': {
                  'name': 'kanban',
                  'key': 'kanban',
                  'activated_now': <String, Object?>{},
                  'live_now': null,
                  'deferred': {
                    'tools': ['kanban_board'],
                  },
                  'missing_dependencies': ['kanban-sdk'],
                  'missing_in': ['gateway'],
                  'load_error': null,
                },
              };
            }
            return {'ok': true};
          },
        );

        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: admin,
              owner: DiscoverOwnerSnapshot.fromConnection(_conn(id: 'act-5')),
              initialCategory: DiscoverCategory.plugins,
              onOpenHost: () {},
            ),
          ),
        );
        await _waitFor(tester, find.text('Kanban Board'));

        // 1. Disable plugin -> returns {ok:true, restart_required:true, gateway_reloaded:false}
        await tester.tap(
          find.byKey(const Key('discover-plugin-toggle-kanban')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Disabled'), findsWidgets);
        expect(find.text('Restart required'), findsWidgets);
        expect(
          find.byKey(const Key('discover-restart-banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('discover-disabled-still-running-kanban')),
          findsOneWidget,
        );

        // 2. Update plugin -> returns new version + activation.missing_dependencies + restart_required
        await tester.tap(
          find.byKey(const Key('discover-plugin-update-kanban')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-confirm-update')));
        await tester.pumpAndSettle();
        await _showInCatalogue(tester, find.text('v2.0.0'));

        expect(find.text('v2.0.0'), findsOneWidget);
        expect(
          find.byKey(const Key('discover-restart-banner')),
          findsOneWidget,
        );
        expect(find.textContaining('kanban-sdk'), findsWidgets);
        expect(find.textContaining('Needs setup'), findsWidgets);
      },
    );
  });
}
