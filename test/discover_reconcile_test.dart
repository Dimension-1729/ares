import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_install_registry.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';
import 'package:hermes_android/nextgen/data/discover/plugin_catalog_client.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _shaPluginA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _shaPluginB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

class _MemoryInstallStore implements DiscoverInstallRegistryStore {
  final Map<String, Map<String, DiscoverInstallRecord>> data = {};

  @override
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(
    String ownerKey,
  ) async => Map<String, DiscoverInstallRecord>.from(data[ownerKey] ?? {});

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) async {
    (data[ownerKey] ??= {})[record.keyId] = record;
  }

  @override
  Future<void> remove(String ownerKey, String keyId) async {
    data[ownerKey]?.remove(keyId);
  }
}

class _TrackingHttpClient extends http.BaseClient {
  _TrackingHttpClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  handler;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return handler(request);
  }
}

http.StreamedResponse _jsonResp(
  Object body, {
  int statusCode = 200,
  Map<String, String> headers = const {},
}) {
  final bytes = utf8.encode(body is String ? body : jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    statusCode,
    contentLength: bytes.length,
    headers: {'content-type': 'application/json', ...headers},
  );
}

SavedConnection _conn({
  String id = 'gw-1',
  String label = 'Work Gateway',
  String profile = 'work',
  Map<String, String> headers = const {},
}) => SavedConnection(
  id: id,
  label: label,
  host: '127.0.0.1',
  port: 8642,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:8642',
  gatewayProfile: profile,
  customHeaders: headers,
);

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  home: NgLocalizationScope(child: home),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    nextGenDiscoverNoticeAccepted.value = false;
  });

  group('Privacy gate & consent lifecycle', () {
    testWidgets(
      '404 gateway fallback + remote images + decline/revoke stop all external fetches and clear in-flight callbacks',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final clawCompleter = Completer<http.StreamedResponse>();
        final httpClient = _TrackingHttpClient((req) async {
          if (req.url.host == 'clawhub.ai') {
            if (req.url.queryParameters['sort'] == 'downloads') {
              return clawCompleter.future;
            }
            return _jsonResp({'items': const <Object?>[]});
          }
          if (req.url.host == 'browse.sh') {
            return _jsonResp({
              'skills': [
                {
                  'slug': 'site.com/notes',
                  'name': 'site-notes',
                  'title': 'Site Notes',
                  'description': 'Clip web notes',
                  'installCount': 42,
                },
              ],
            });
          }
          if (req.url.host == 'hermes-agent.nousresearch.com' ||
              req.url.host == 'nousresearch.github.io') {
            return _jsonResp({
              'entries': [
                {
                  'name': 'art-plugin',
                  'title': 'Art Plugin',
                  'description': 'Has external artwork URL',
                  'repo': 'https://github.com/NousResearch/art-plugin',
                  'sha': _shaPluginA,
                  'tier': 'official',
                  'category': 'media',
                  'image': 'https://cdn.example/art.png',
                  'screenshots': ['https://cdn.example/shot1.png'],
                },
              ],
            });
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        });

        final admin404 = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            return const CapabilityResponse(404, '{"detail":"Not Found"}');
          },
          rpc: (method, params) async => {'plugins': const <Object?>[]},
        );

        final controller = DiscoverController(
          admin: admin404,
          owner: DiscoverOwnerSnapshot.fromConnection(_conn()),
          initialKindFilter: DiscoverKindFilter.all,
          installRegistry: _MemoryInstallStore(),
          prefs: prefs,
          catalogClient: PluginCatalogClient(
            client: httpClient,
            cacheDirectoryProvider: () async => null,
            useCompute: false,
          ),
          cacheDirectoryProvider: () async => null,
          clawHubClient: ClawHubClient(client: httpClient),
          browseShClient: BrowseShClient(client: httpClient),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: admin404,
              controllerForTesting: controller,
              prefs: prefs,
            ),
          ),
        );
        await controller.loadAll();
        await tester.pumpAndSettle();

        // Zero external requests before consent! Notice card & Consent banner shown.
        expect(httpClient.requests, isEmpty);
        expect(
          find.byKey(const ValueKey('discover-notice-card')),
          findsOneWidget,
        );
        expect(find.byType(Image), findsNothing);

        // Tap Continue -> external directories load; revoke mid-flight -> late ClawHub ignored!
        await tester.tap(find.byKey(const ValueKey('discover-notice-continue')));
        await tester.pump();
        expect(
          httpClient.requests.any((r) => r.url.host == 'clawhub.ai'),
          isTrue,
        );
        expect(
          httpClient.requests.any(
            (r) => r.url.host == 'hermes-agent.nousresearch.com',
          ),
          isTrue,
        );

        // User declines/revokes before slow ClawHub response returns.
        await controller.revokeNotice();
        await tester.pumpAndSettle();
        expect(
          prefs.getBool(NextGenPreferences.discoverNoticeAcceptedKey),
          isFalse,
        );
        expect(controller.noticeAccepted, isFalse);
        expect(controller.browseShSkillItems, isEmpty);
        expect(controller.popularSkillsItems, isEmpty);
        expect(controller.buildPluginItems(), isEmpty);
        expect(find.byType(Image), findsNothing);

        // Now complete the in-flight ClawHub response -> MUST be dropped!
        clawCompleter.complete(
          _jsonResp({
            'items': [
              {
                'slug': 'late-skill',
                'displayName': 'Late Skill',
                'summary': 'Arrived after revoke',
              },
            ],
          }),
        );
        await tester.pumpAndSettle();
        expect(controller.popularSkillsItems, isEmpty);
        expect(find.text('Late Skill'), findsNothing);
      },
    );

    testWidgets(
      'Settings security toggle updates nextgen_discover_notice_accepted with zero gateway traffic',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        NextGenPreferences.load(prefs);
        final dash = DashboardClient(host: '127.0.0.1', port: 8642);
        addTearDown(dash.close);

        await tester.pumpWidget(
          _app(
            SettingsScreen(
              connection: _conn(),
              dashboardClient: dash,
              connectionManager: ConnectionManager(prefs),
              initialCategory: SettingsCategory.security,
              initialTarget: 'privacy.discover_directories',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleFinder = find.byKey(
          const ValueKey('settings-discover-directories-switch'),
        );
        await tester.ensureVisible(toggleFinder);
        expect(toggleFinder, findsOneWidget);
        expect(nextGenDiscoverNoticeAccepted.value, isFalse);

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(nextGenDiscoverNoticeAccepted.value, isTrue);
        expect(
          prefs.getBool(NextGenPreferences.discoverNoticeAcceptedKey),
          isTrue,
        );

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(nextGenDiscoverNoticeAccepted.value, isFalse);
        expect(
          prefs.getBool(NextGenPreferences.discoverNoticeAcceptedKey),
          isFalse,
        );
      },
    );
  });

  group('Gateway cache isolation, offline stale banner & 401/403 refusal', () {
    test(
      'gateway catalog cache is sanitized (no credentials), owner-namespaced, tracks new-since-last-visit, and 401/403 never uses public or stale cache',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final tempDir = await Directory.systemTemp.createTemp('disc_gw_cache_');
        addTearDown(() => tempDir.delete(recursive: true));

        var catalogHits = 0;
        var gatewayMode = 'v1'; // v1 -> v2 -> offline -> denied
        final httpClient = _TrackingHttpClient((req) async {
          return _jsonResp({
            'entries': [
              {
                'name': 'public-only',
                'title': 'Public Only',
                'description': 'Must NEVER appear on 401/403 or stale hit',
                'repo': 'https://github.com/NousResearch/public-only',
                'sha': _shaPluginB,
                'tier': 'official',
              },
            ],
          });
        });

        final adminWork = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'dashboard/plugins/catalog') {
              catalogHits++;
              if (gatewayMode == 'v1') {
                return CapabilityResponse(
                  200,
                  jsonEncode({
                    'generated_at': '2026-12-10T00:00:00Z',
                    'api_key': 'super-secret-do-not-cache',
                    'entries': [
                      {
                        'name': 'kanban',
                        'title': 'Kanban Board',
                        'description': 'Board plugin',
                        'repo': 'https://github.com/NousResearch/kanban',
                        'sha': _shaPluginA,
                        'tier': 'official',
                        'category': 'tools',
                        'capabilities': {
                          'provides_tools': ['kanban_board'],
                        },
                        'secret_token': 'gw-secret-value',
                      },
                    ],
                  }),
                );
              }
              if (gatewayMode == 'v2') {
                return CapabilityResponse(
                  200,
                  jsonEncode({
                    'generated_at': '2026-12-10T06:00:00Z',
                    'entries': [
                      {
                        'name': 'kanban',
                        'title': 'Kanban Board',
                        'description': 'Board plugin',
                        'repo': 'https://github.com/NousResearch/kanban',
                        'sha': _shaPluginA,
                        'tier': 'official',
                        'category': 'tools',
                      },
                      {
                        'name': 'fresh-plugin',
                        'title': 'Fresh Plugin',
                        'description': 'Newly added plugin',
                        'repo': 'https://github.com/NousResearch/fresh-plugin',
                        'sha': _shaPluginB,
                        'tier': 'verified',
                        'category': 'coding',
                      },
                    ],
                  }),
                );
              }
              if (gatewayMode == 'offline') {
                throw const SocketException('network down');
              }
              return const CapabilityResponse(401, '{"detail":"Unauthorized"}');
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async => {'plugins': const <Object?>[]},
        );

        await NextGenPreferences.setDiscoverNoticeAccepted(prefs, true);

        final controllerWork = DiscoverController(
          admin: adminWork,
          owner: DiscoverOwnerSnapshot.fromConnection(
            _conn(profile: 'work', headers: {'Authorization': 'Bearer secret'}),
          ),
          initialKindFilter: DiscoverKindFilter.all,
          installRegistry: _MemoryInstallStore(),
          prefs: prefs,
          catalogClient: PluginCatalogClient(
            client: httpClient,
            cacheDirectoryProvider: () async => tempDir,
            useCompute: false,
          ),
          cacheDirectoryProvider: () async => tempDir,
        );
        addTearDown(controllerWork.dispose);

        await controllerWork.loadPluginsCatalogue();
        expect(controllerWork.pluginCatalogIsStale, isFalse);
        expect(controllerWork.newSinceLastVisitNames, isEmpty);

        // Verify cached file never stored secret tokens or credentials.
        final cachedFiles = tempDir
            .listSync()
            .whereType<File>()
            .map((f) => f.readAsStringSync())
            .join('\n');
        expect(cachedFiles, isNotEmpty);
        expect(cachedFiles, isNot(contains('super-secret-do-not-cache')));
        expect(cachedFiles, isNot(contains('gw-secret-value')));
        expect(cachedFiles, isNot(contains('Bearer secret')));

        // Visit 2 adds fresh-plugin -> flagged in newSinceLastVisitNames!
        gatewayMode = 'v2';
        await controllerWork.loadPluginsCatalogue(forceRefresh: true);
        expect(controllerWork.newSinceLastVisitNames, {'fresh-plugin'});
        expect(
          controllerWork.newCataloguePluginItems.map((p) => p.name),
          ['fresh-plugin'],
        );

        // Offline gateway failure restores owner's stale cache cleanly.
        gatewayMode = 'offline';
        await controllerWork.loadPluginsCatalogue();
        expect(controllerWork.pluginCatalogIsStale, isTrue);
        expect(
          controllerWork.buildPluginItems().map((p) => p.name),
          containsAll(['kanban', 'fresh-plugin']),
        );

        // A DIFFERENT profile ("personal") must NOT see "work"'s cached plugins!
        final controllerPersonal = DiscoverController(
          admin: adminWork,
          owner: DiscoverOwnerSnapshot.fromConnection(_conn(profile: 'personal')),
          initialKindFilter: DiscoverKindFilter.all,
          installRegistry: _MemoryInstallStore(),
          prefs: prefs,
          cacheDirectoryProvider: () async => tempDir,
        );
        addTearDown(controllerPersonal.dispose);
        await controllerPersonal.loadPluginsCatalogue();
        expect(controllerPersonal.buildPluginItems(), isEmpty);

        // 401/403 permission denied must NEVER fall back to public feed or stale cache.
        gatewayMode = 'denied';
        await controllerWork.loadPluginsCatalogue();
        expect(
          controllerWork.pluginsCatalogueStatus,
          DiscoverLoadStatus.permissionDenied,
        );
        expect(httpClient.requests, isEmpty);
        expect(catalogHits, greaterThanOrEqualTo(4));
      },
    );
  });

  group('Community skills install & Tools kind & Automotive gating', () {
    test(
      'clawhub/<slug> and browse-sh/<slug> installs route through DiscoverInstallRegistry and prevent duplicates while pending',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await NextGenPreferences.setDiscoverNoticeAccepted(prefs, true);
        final installGate = Completer<void>();
        final installedIds = <String>[];

        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return const CapabilityResponse(200, '[]');
            if (path == 'skills/hub/scan') {
              return const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow"}',
              );
            }
            if (path == 'skills/hub/install' && method == 'POST') {
              await installGate.future;
              installedIds.add('${(body as Map)['identifier']}');
              return const CapabilityResponse(
                200,
                '{"ok":true,"pid":777,"name":"skills-install-community-1"}',
              );
            }
            if (path == 'actions/skills-install-community-1/status') {
              return const CapabilityResponse(
                200,
                '{"name":"skills-install-community-1","running":true,"exit_code":null,"pid":777,"lines":[]}',
              );
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        final httpClient = _TrackingHttpClient((req) async {
          if (req.url.host == 'clawhub.ai') {
            return _jsonResp({
              'items': [
                {
                  'ownerHandle': 'alice',
                  'slug': 'blog-writer',
                  'displayName': 'Blog Writer',
                  'summary': 'Draft technical articles',
                  'stats': {'downloads': 900},
                },
              ],
            });
          }
          if (req.url.host == 'browse.sh') {
            return _jsonResp({
              'skills': [
                {
                  'slug': 'github.com/triage',
                  'name': 'github-triage',
                  'title': 'GitHub Triage',
                  'description': 'Triage repo issues',
                },
              ],
            });
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        });

        final store = _MemoryInstallStore();
        final owner = DiscoverOwnerSnapshot.fromConnection(_conn());
        final c = DiscoverController(
          admin: admin,
          owner: owner,
          initialKindFilter: DiscoverKindFilter.all,
          installRegistry: store,
          prefs: prefs,
          clawHubClient: ClawHubClient(client: httpClient),
          browseShClient: BrowseShClient(client: httpClient),
          catalogClient: PluginCatalogClient(
            client: httpClient,
            cacheDirectoryProvider: () async => null,
            useCompute: false,
          ),
        );
        addTearDown(c.dispose);
        await c.loadExternalSkillsDirectories();

        final clawItem = c.popularSkillsItems.firstWhere(
          (s) => s.identifier == 'clawhub/blog-writer',
        );
        final browseItem = c.browseShSkillItems.firstWhere(
          (s) => s.identifier == 'browse-sh/github.com/triage',
        );
        expect(browseItem.name, 'github-triage');

        // Launch concurrent installs on clawhub/blog-writer -> only 1 admitted.
        final f1 = c.installSkill(clawItem);
        final f2 = c.installSkill(clawItem);
        expect(await f2, isNull);
        installGate.complete();
        await f1;
        expect(installedIds, ['clawhub/blog-writer']);

        // Durable spawned state blocks duplicate install on reopened controller.
        final c2 = DiscoverController(
          admin: admin,
          owner: owner,
          initialKindFilter: DiscoverKindFilter.all,
          installRegistry: store,
          prefs: prefs,
        );
        addTearDown(c2.dispose);
        await c2.loadSkills();
        expect(c2.isInstallBlocked('skill:clawhub/blog-writer'), isTrue);
        expect(await c2.installSkill(clawItem), isNull);
      },
    );

    testWidgets(
      'Tools filter isolates tool-providing items and !isParkedAutomotive gates Discover',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        await NextGenPreferences.setDiscoverNoticeAccepted(prefs, true);
        var restCalls = 0;
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            restCalls++;
            if (path == 'dashboard/plugins/catalog') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'entries': [
                    {
                      'name': 'kanban',
                      'title': 'Kanban Board',
                      'description': 'Board tools',
                      'repo': 'https://github.com/NousResearch/kanban',
                      'sha': _shaPluginA,
                      'tier': 'official',
                      'category': 'tools',
                      'capabilities': {
                        'provides_tools': ['kanban_board'],
                      },
                    },
                    {
                      'name': 'pure-hook',
                      'title': 'Pure Hook Plugin',
                      'description': 'Lifecycle hook only',
                      'repo': 'https://github.com/NousResearch/pure-hook',
                      'sha': _shaPluginB,
                      'tier': 'verified',
                      'category': 'hooks',
                      'capabilities': {
                        'provides_hooks': ['on_turn'],
                      },
                    },
                  ],
                }),
              );
            }
            return const CapabilityResponse(200, '[]');
          },
          rpc: (method, params) async => {'plugins': const <Object?>[]},
        );

        // 1. Parked automotive blocks loading & hides catalogue completely.
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              admin: admin,
              owner: DiscoverOwnerSnapshot.fromConnection(_conn()),
              automotiveOverride: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('discover-automotive-disabled')),
          findsOneWidget,
        );
        expect(restCalls, 0);

        // 2. Non-automotive shows Tools filter including tool-providing plugins only.
        await tester.pumpWidget(
          _app(
            DiscoverCatalogueScreen(
              key: const ValueKey('non-auto'),
              admin: admin,
              owner: DiscoverOwnerSnapshot.fromConnection(_conn()),
              initialKindFilter: DiscoverKindFilter.tools,
              automotiveOverride: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Kanban Board'), findsOneWidget);
        expect(find.text('Pure Hook Plugin'), findsNothing);

        // Automotive override in CapabilityAdminScreen hides Discover tab.
        await tester.pumpWidget(
          _app(
            CapabilityAdminScreen(
              admin: admin,
              automotiveOverride: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cap-tab-discover')), findsNothing);
      },
    );
  });
}
