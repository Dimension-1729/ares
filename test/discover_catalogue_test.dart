import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/widgets/markdown_file_preview.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mtls_fixture.dart';

const _shaAlpha = '1111111111111111111111111111111111111111';
const _shaBeta = '2222222222222222222222222222222222222222';
const _shaGitResolved = 'abcdef1234567890abcdef1234567890abcdef12';

class _SyntheticGatewayServer {
  _SyntheticGatewayServer._(this.server);

  final HttpServer server;
  final List<WebSocket> sockets = [];
  final List<
    ({String method, String path, Map<String, String> query, Object? body})
  >
  restRequests = [];
  final List<({String method, Map<String, dynamic> params})> rpcRequests = [];

  int get port => server.port;

  // Mutable synthetic server state
  List<Map<String, Object?>> installedSkills = [];
  List<Map<String, Object?>> officialSkills = [
    {
      'name': 'git-review',
      'description': 'Review local git diffs cleanly.',
      'source': 'official',
      'identifier': 'official/dev/git-review',
      'trust_level': 'builtin',
      'repo': null,
      'tags': ['git', 'review'],
      'category': 'dev',
      'installed': false,
    },
  ];
  List<Map<String, Object?>> featuredSkills = [
    {
      'name': 'web-research',
      'description': 'Structured web research workflow.',
      'source': 'hermes-index',
      'identifier': 'nous/skills/web-research',
      'trust_level': 'trusted',
      'repo': 'nous/skills',
      'tags': ['web'],
    },
  ];
  List<Map<String, Object?>> searchResults = [
    {
      'name': 'csv-clean',
      'description': 'Clean and normalise CSV datasets.',
      'source': 'hermes-index',
      'identifier': 'community/data/csv-clean',
      'trust_level': 'community',
      'repo': 'community/data',
      'tags': ['csv'],
    },
  ];
  List<Map<String, Object?>> skillUpdates = [];
  int skillUpdatesStatusCode = 200;
  int skillSourcesStatusCode = 200;
  int officialSkillsStatusCode = 200;

  List<Map<String, Object?>> installedPlugins = [];
  List<Map<String, Object?>> pluginCatalogEntries = [
    {
      'name': 'kanban',
      'title': 'Kanban Board',
      'description': 'Visual kanban task boards for Hermes.',
      'repo': 'https://github.com/NousResearch/hermes-plugin-kanban',
      'sha': _shaAlpha,
      'subdir': '',
      'tier': 'official',
      'category': 'tools',
      'maintainer': 'Nous Research',
      'version': '1.2.0',
      'requires_hermes': '>=0.20.0',
      'platforms': ['linux', 'darwin'],
      'capabilities': {
        'provides_tools': ['kanban_board'],
        'provides_hooks': ['on_turn'],
        'provides_middleware': [],
        'requires_env': ['KANBAN_TOKEN'],
      },
      'known_issues': ['Requires KANBAN_TOKEN in .env after install.'],
      'docs_url': 'https://hermes-agent.nousresearch.com/docs/plugins/kanban',
    },
    {
      'name': 'memory-palace',
      'title': 'Memory Palace',
      'description': 'Spatial memory indexing plugin.',
      'repo': 'https://github.com/example/memory-palace',
      'sha': _shaBeta,
      'subdir': 'plugin',
      'tier': 'community',
      'category': 'memory',
      'maintainer': 'Community Author',
      'version': '0.9.1',
      'platforms': ['linux'],
      'capabilities': {
        'provides_tools': ['palace_recall'],
        'provides_hooks': [],
        'provides_middleware': [],
        'requires_env': [],
      },
      'known_issues': [],
    },
  ];
  int pluginCatalogStatusCode = 200;
  bool pluginRestartOnInstall = true;
  bool pluginMissingEnvOnInstall = true;
  bool dropNextPluginInstall = false;
  Completer<void>? holdPluginInstall;

  static Future<_SyntheticGatewayServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fixture = _SyntheticGatewayServer._(server);
    server.listen(fixture._handleRequest);
    return fixture;
  }

  Future<void> _handleRequest(HttpRequest req) async {
    final response = req.response;
    final path = req.uri.path;
    if (path == '/auth/password-login') {
      response.cookies.add(Cookie('hermes_session_at', 'fixture-cookie'));
      response.write('{}');
      await response.close();
      return;
    }
    if (path == '/api/auth/ws-ticket') {
      response.write('{"ticket":"fixture-ticket"}');
      await response.close();
      return;
    }
    if (path == '/api/ws' && WebSocketTransformer.isUpgradeRequest(req)) {
      final ws = await WebSocketTransformer.upgrade(req);
      sockets.add(ws);
      ws.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'event',
          'params': {
            'type': 'gateway.ready',
            'payload': {'replay_epoch': 'fixture'},
          },
        }),
      );
      ws.listen((raw) async {
        final frame = jsonDecode(raw as String) as Map<String, dynamic>;
        final method = frame['method'] as String? ?? '';
        final params = (frame['params'] as Map?)?.cast<String, dynamic>() ?? {};
        rpcRequests.add((method: method, params: params));
        final result = await _handleRpc(method, params, ws);
        if (result == null) return;
        if (ws.readyState == WebSocket.open) {
          // Serialization failures remain real fixture failures. Dart's
          // Windows socket can close its sink before readyState changes when
          // this delayed reply races peer teardown.
          final encoded = jsonEncode({
            'jsonrpc': '2.0',
            'id': frame['id'],
            'result': result,
          });
          try {
            ws.add(encoded);
          } on StateError catch (error) {
            if (error.message != 'StreamSink is closed') rethrow;
          }
        }
      });
      return;
    }

    final rawBody = await utf8.decoder.bind(req).join();
    Object? decodedBody;
    if (rawBody.trim().isNotEmpty) {
      try {
        decodedBody = jsonDecode(rawBody);
      } catch (_) {
        decodedBody = rawBody;
      }
    }
    restRequests.add((
      method: req.method,
      path: path,
      query: req.uri.queryParameters,
      body: decodedBody,
    ));

    response.headers.contentType = ContentType.json;
    if (path == '/api/skills' && req.method == 'GET') {
      response.write(jsonEncode(installedSkills));
    } else if (path == '/api/skills/hub/official') {
      response.statusCode = officialSkillsStatusCode;
      response.write(
        officialSkillsStatusCode == 200
            ? jsonEncode({'skills': officialSkills})
            : jsonEncode({'detail': 'official error'}),
      );
    } else if (path == '/api/skills/hub/sources') {
      response.statusCode = skillSourcesStatusCode;
      if (skillSourcesStatusCode == 200) {
        response.write(
          jsonEncode({
            'sources': [
              {
                'id': 'official',
                'label': 'Official catalog',
                'searchable': true,
              },
              {
                'id': 'hermes-index',
                'label': 'Hermes Index',
                'available': true,
                'searchable': true,
              },
            ],
            'index_available': true,
            'featured': featuredSkills,
            'installed': {
              for (final s in installedSkills)
                if (s['provenance'] == 'hub') 'official/dev/${s['name']}': s,
            },
          }),
        );
      } else {
        response.write(jsonEncode({'detail': 'sources error'}));
      }
    } else if (path == '/api/skills/hub/search') {
      final q = (req.uri.queryParameters['q'] ?? '').toLowerCase();
      final filtered = searchResults
          .where(
            (r) => '${r['name']} ${r['description']}'.toLowerCase().contains(q),
          )
          .toList();
      response.write(
        jsonEncode({
          'results': filtered,
          'source_counts': {'hermes-index': filtered.length},
          'timed_out': const <String>[],
          'installed': const <String, Object?>{},
        }),
      );
    } else if (path == '/api/skills/hub/preview') {
      final id = req.uri.queryParameters['identifier'] ?? '';
      response.write(
        jsonEncode({
          'name': id.split('/').last,
          'description': 'Previewed skill instructions',
          'source': 'official',
          'identifier': id,
          'trust_level': 'builtin',
          'repo': 'NousResearch/hermes-agent',
          'tags': ['git'],
          'skill_md':
              '# Skill Instructions\n\nRead-only instructions.\n\n![img](https://evil.invalid/px.png)\n',
          'files': ['SKILL.md', 'scripts/check.py'],
        }),
      );
    } else if (path == '/api/skills/hub/scan') {
      response.write(jsonEncode({'verdict': 'safe', 'policy': 'allow'}));
    } else if (path == '/api/skills/hub/install') {
      final map = decodedBody as Map;
      final id = '${map['identifier']}';
      final name = id.split('/').last;
      installedSkills = [
        ...installedSkills.where((s) => s['name'] != name),
        {
          'name': name,
          'description': 'Installed from hub',
          'enabled': true,
          'locked': false,
          'provenance': 'hub',
        },
      ];
      officialSkills = [
        for (final s in officialSkills)
          if (s['identifier'] == id) {...s, 'installed': true} else s,
      ];
      response.write(jsonEncode({'ok': true, 'installed': true, 'name': name}));
    } else if (path == '/api/skills/hub/uninstall') {
      final map = decodedBody as Map;
      final name = '${map['name']}';
      installedSkills = installedSkills
          .where((s) => s['name'] != name)
          .toList();
      response.write(jsonEncode({'ok': true}));
    } else if (path == '/api/skills/toggle') {
      final map = decodedBody as Map;
      final name = '${map['name']}';
      final enabled = map['enabled'] == true;
      installedSkills = [
        for (final s in installedSkills)
          if (s['name'] == name) {...s, 'enabled': enabled} else s,
      ];
      response.write(jsonEncode({'ok': true}));
    } else if (path == '/api/skills/hub/updates') {
      response.statusCode = skillUpdatesStatusCode;
      response.write(
        skillUpdatesStatusCode == 200
            ? jsonEncode({'updates': skillUpdates})
            : jsonEncode({'detail': 'update check backend error'}),
      );
    } else if (path == '/api/dashboard/plugins/catalog') {
      response.statusCode = pluginCatalogStatusCode;
      response.write(
        pluginCatalogStatusCode == 200
            ? jsonEncode({
                'entries': pluginCatalogEntries,
                'removed': const <Object?>[],
              })
            : jsonEncode({'detail': 'catalog error'}),
      );
    } else if (path == '/api/mcp/servers') {
      response.write(jsonEncode({'servers': const <Object?>[]}));
    } else if (path == '/api/models') {
      response.write(jsonEncode({'models': const <Object?>[]}));
    } else {
      response.write('{}');
    }
    await response.close();
  }

  Future<Map<String, dynamic>?> _handleRpc(
    String method,
    Map<String, dynamic> params,
    WebSocket ws,
  ) async {
    if (method != 'plugins.manage') return <String, dynamic>{};
    final action = params['action'];
    if (action == 'list') {
      return {'plugins': installedPlugins};
    }
    if (action == 'inspect') {
      return {
        'ok': true,
        'agent': true,
        'desktop': false,
        'agent_name': 'git-sample-plugin',
        'sha': _shaGitResolved,
        'warnings': const <String>[],
        'insecure': false,
      };
    }
    if (action == 'install') {
      if (holdPluginInstall != null) {
        await holdPluginInstall!.future;
      }
      final cat = '${params['catalog_name'] ?? ''}'.trim();
      final ident = '${params['identifier'] ?? ''}'.trim();
      final matchedEntry = pluginCatalogEntries.where((e) {
        final repo = '${e['repo'] ?? ''}';
        final subdir = '${e['subdir'] ?? ''}';
        final entryId = subdir.isNotEmpty ? '$repo#$subdir' : repo;
        return entryId == ident || repo == ident;
      }).firstOrNull;
      final name = cat.isNotEmpty
          ? cat
          : matchedEntry != null
          ? '${matchedEntry['name']}'
          : ident.split('/').last.split('#').first;
      installedPlugins = [
        ...installedPlugins.where((p) => p['name'] != name),
        {
          'name': name,
          'key': name,
          'version': '1.2.0',
          'description': 'Installed plugin $name',
          'source': cat.isNotEmpty ? 'user' : 'git',
          'status': params['enable'] == false ? 'disabled' : 'enabled',
          'has_desktop_half': false,
          if (cat.isNotEmpty) 'catalog_name': cat,
          if (params['ref'] != null) 'installed_sha': params['ref'],
        },
      ];
      if (dropNextPluginInstall) {
        dropNextPluginInstall = false;
        await ws.close();
        return null;
      }
      return {
        'ok': true,
        'plugin_name': name,
        'enabled': params['enable'] != false,
        'restart_required': pluginRestartOnInstall,
        'gateway_reloaded': !pluginRestartOnInstall,
        'missing_env': pluginMissingEnvOnInstall
            ? const ['KANBAN_TOKEN']
            : const <String>[],
        'warnings': const <String>[],
        'known_issues': const <String>[],
      };
    }
    if (action == 'toggle') {
      final key = '${params['key']}';
      final enable = params['enable'] == true;
      installedPlugins = [
        for (final p in installedPlugins)
          if (p['key'] == key || p['name'] == key)
            {...p, 'status': enable ? 'enabled' : 'disabled'}
          else
            p,
      ];
      return {
        'ok': true,
        'name': key,
        'restart_required': enable,
        'gateway_reloaded': !enable,
      };
    }
    if (action == 'remove') {
      final name = '${params['name']}';
      installedPlugins = installedPlugins
          .where((p) => p['name'] != name)
          .toList();
      return {'ok': true, 'name': name};
    }
    if (action == 'check') {
      return {'check_results': const <Object?>[], 'plugins': installedPlugins};
    }
    return {'ok': true};
  }

  Future<void> close() async {
    for (final s in sockets) {
      await s.close();
    }
    await server.close(force: true);
  }
}

SavedConnection _connFor(
  int port, {
  String id = 'gw-a',
  String label = 'Fixture Gateway',
  String profile = 'work',
  Map<String, String> headers = const {},
}) => SavedConnection(
  id: id,
  label: label,
  host: '127.0.0.1',
  port: port,
  apiKey: '',
  dashboardPortOverride: port,
  desktopGatewayUrl: 'http://127.0.0.1:$port',
  dashboardUsername: 'fixture',
  dashboardPassword: 'fixture',
  gatewayProfile: profile,
  customHeaders: headers,
);

Future<void> _scrollDiscoverTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('discover-list')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(finder);
  await tester.pump();
}

Future<void> _settleWithIo(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final clock = Stopwatch()..start();
  while (finder.evaluate().isEmpty &&
      clock.elapsed < const Duration(seconds: 6)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(
    finder,
    findsWidgets,
    reason: tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .join(' | '),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Reachable More -> Discover full skills & plugins flow (browse, search, preview, cancel, install, reopen, manage)',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 1200);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 1200);
      addTearDown(tester.view.reset);

      late _SyntheticGatewayServer server;
      await tester.runAsync(() async {
        server = await _SyntheticGatewayServer.start();
      });
      final conn = _connFor(server.port);
      final prefs = await SharedPreferences.getInstance();
      NextGenGateway? gateway;
      addTearDown(() async {
        gateway?.dispose();
        await server.close();
      });

      await withPlatformTrust(() async {
        gateway = NextGenGateway(conn);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            builder: (_, child) => NgLocalizationScope(
              child: NgScope(
                connManager: ConnectionManager(prefs),
                gateway: gateway!,
                connections: [conn],
                switchTo: (_) async {},
                addGateway: () async {},
                signOut: (_) async {},
                reload: () async {},
                signInAgain: () async {},
                child: child!,
              ),
            ),
            home: NgMorePage(onOpenSession: (_) {}),
          ),
        );
        await tester.pump();

        // 1. Entry from NgMorePage -> Discover
        await tester.ensureVisible(
          find.byKey(const ValueKey('ng-more-discover')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('ng-more-discover')));
        await tester.pump();
        await _waitFor(tester, find.text('git-review'));

        // Profile preserved on REST requests
        expect(
          server.restRequests.any(
            (r) =>
                r.path == '/api/skills/hub/official' &&
                r.query['profile'] == 'work',
          ),
          isTrue,
        );

        // 2. Open detail sheet -> preview markdown + files
        await tester.tap(
          find.byKey(const Key('discover-skill-details-git-review')),
        );
        await tester.pump();
        await _waitFor(
          tester,
          find.byKey(const Key('discover-detail-markdown')),
        );
        expect(find.byType(MarkdownFilePreview), findsOneWidget);
        expect(find.byKey(const Key('discover-detail-files')), findsOneWidget);
        expect(find.text('scripts/check.py'), findsOneWidget);

        // 3. Tap Install -> Cancel confirmation sends NO install request
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-install')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const Key('discover-detail-install')));
        await _waitFor(
          tester,
          find.byKey(const Key('discover-confirm-install')),
        );
        await _settleWithIo(tester);
        expect(find.textContaining('Fixture Gateway · work'), findsWidgets);
        await tester.tap(find.byKey(const Key('discover-confirm-cancel')));
        await _settleWithIo(tester);
        expect(
          server.restRequests.where((r) => r.path == '/api/skills/hub/install'),
          isEmpty,
        );

        // 4. Confirm Install -> refreshes fresh inventory -> no duplicate Install
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-install')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const Key('discover-detail-install')));
        await _waitFor(
          tester,
          find.byKey(const Key('discover-confirm-install')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pump();
        await _waitFor(tester, find.byKey(const Key('discover-detail-toggle')));
        expect(
          server.restRequests.where((r) => r.path == '/api/skills/hub/install'),
          hasLength(1),
        );
        expect(find.byKey(const Key('discover-detail-install')), findsNothing);

        // Close detail sheet & verify card shows Installed/Enabled
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-close')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const Key('discover-detail-close')));
        await _settleWithIo(tester);
        expect(
          find.byKey(const Key('discover-skill-install-git-review')),
          findsNothing,
        );

        // 5. Search skills hub & filter Installed
        await tester.enterText(
          find.byKey(const Key('discover-search-input')),
          'csv',
        );
        await tester.tap(find.byKey(const Key('discover-search-submit')));
        await tester.pump();
        await _waitFor(tester, find.text('csv-clean'));
        await tester.tap(find.byKey(const Key('discover-search-clear')));
        await tester.pump();

        await tester.tap(find.byKey(const Key('discover-filter-installed')));
        await _settleWithIo(tester);
        // The installed card remains unique; pinned/list receipts also name it.
        expect(
          find.byKey(const Key('discover-skill-details-git-review')),
          findsOneWidget,
        );

        // 6. Skill update checking: distinct no-updates vs error
        await tester.tap(find.byKey(const Key('discover-check-updates')));
        await tester.pump();
        await _waitFor(tester, find.byKey(const Key('discover-updates-empty')));
        expect(find.text('Everything is up to date.'), findsOneWidget);

        server.skillUpdatesStatusCode = 500;
        await tester.tap(find.byKey(const Key('discover-check-updates')));
        await tester.pump();
        await _waitFor(tester, find.byKey(const Key('discover-updates-error')));
        expect(find.byKey(const Key('discover-updates-empty')), findsNothing);

        // 7. Reopen screen -> installed state persists from server inventory
        await tester.pageBack();
        await _settleWithIo(tester);
        await tester.ensureVisible(
          find.byKey(const ValueKey('ng-more-discover')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const ValueKey('ng-more-discover')));
        await tester.pump();
        await _waitFor(tester, find.text('git-review'));
        expect(
          find.byKey(const Key('discover-skill-install-git-review')),
          findsNothing,
        );

        // 8. Switch to Plugins category -> browse, detail, cancel, install, setup/restart
        await tester.tap(find.byKey(const Key('discover-category-plugins')));
        await tester.pump();
        await _waitFor(tester, find.text('Kanban Board'));

        await _scrollDiscoverTo(
          tester,
          find.byKey(const Key('discover-plugin-details-kanban')),
        );
        await tester.tap(
          find.byKey(const Key('discover-plugin-details-kanban')),
        );
        await _settleWithIo(tester);
        expect(find.textContaining(_shaAlpha), findsWidgets);
        expect(find.textContaining('KANBAN_TOKEN'), findsWidgets);

        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-install')),
        );
        await _settleWithIo(tester);
        await tester.tap(find.byKey(const Key('discover-detail-install')));
        await _waitFor(
          tester,
          find.byKey(const Key('discover-confirm-install')),
        );
        await _settleWithIo(tester);
        expect(find.byKey(const Key('discover-confirm-sha')), findsOneWidget);
        expect(
          find.byKey(const Key('discover-confirm-code-warning')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('discover-confirm-install')));
        await tester.pump();
        await _waitFor(
          tester,
          find.byKey(const Key('discover-restart-banner')),
        );

        final pluginInstallRpc = server.rpcRequests.lastWhere(
          (r) =>
              r.method == 'plugins.manage' && r.params['action'] == 'install',
        );
        expect(
          pluginInstallRpc.params['identifier'],
          'https://github.com/NousResearch/hermes-plugin-kanban',
        );
        expect(pluginInstallRpc.params.containsKey('catalog_name'), isFalse);
        expect(pluginInstallRpc.params['ref'], _shaAlpha);
        expect(pluginInstallRpc.params['profile'], 'work');
        expect(find.textContaining('Needs setup'), findsWidgets);
        expect(find.textContaining('Restart required'), findsWidgets);

        // 9. Remove plugin confirmation names gateway & cancel sends no RPC.
        // The install receipt precedes its cache/inventory revalidation. Wait
        // for that real completion, not just the earlier restart banner.
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-remove')),
        );
        await tester.pumpAndSettle();
        await _waitFor(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is OutlinedButton &&
                widget.key == const Key('discover-detail-remove') &&
                widget.onPressed != null,
          ),
        );
        // Verifying receipts can resize the pinned area after the first scroll.
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-remove')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('discover-detail-remove')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Fixture Gateway · work'), findsWidgets);
        await tester.tap(find.byKey(const Key('discover-remove-cancel')));
        await tester.pumpAndSettle();
        expect(
          server.rpcRequests.where((r) => r.params['action'] == 'remove'),
          isEmpty,
        );

        // Confirm remove
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-remove')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-detail-remove')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-remove-confirm')));
        await tester.pump();
        await _waitFor(
          tester,
          find.byKey(const Key('discover-detail-install')),
        );
        expect(
          server.rpcRequests.where((r) => r.params['action'] == 'remove'),
          hasLength(1),
        );
        await tester.ensureVisible(
          find.byKey(const Key('discover-detail-close')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discover-detail-close')));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox());
        gateway?.dispose();
        gateway = null;
        await tester.runAsync(() => server.close());
        await tester.pump(const Duration(seconds: 6));
      });
    },
  );

  testWidgets(
    'Plugin Git install resolves 40-char SHA, rejects branch refs, and preserves installed-disabled -> enable -> restart',
    (tester) async {
      final rpcCalls = <Map<String, dynamic>>[];
      final installed = <Map<String, Object?>>[
        {
          'name': 'paused-plugin',
          'key': 'paused-plugin',
          'version': '1.0.0',
          'description': 'Disabled plugin ready to enable.',
          'source': 'user',
          'status': 'disabled',
          'has_desktop_half': false,
        },
        {
          'name': 'bundled-core',
          'key': 'bundled-core',
          'version': '1.0.0',
          'description': 'Bundled core plugin.',
          'source': 'bundled',
          'status': 'enabled',
          'has_desktop_half': false,
        },
      ];
      final admin = CapabilityAdmin(
        profile: 'dev',
        rest: (method, path, {query, body, timeout}) async {
          if (path == 'dashboard/plugins/catalog') {
            return const CapabilityResponse(404, '{"detail":"Not Found"}');
          }
          if (path == 'skills') {
            return const CapabilityResponse(200, '[]');
          }
          return const CapabilityResponse(404, '{"detail":"Not Found"}');
        },
        rpc: (method, params) async {
          rpcCalls.add({'method': method, ...params});
          final action = params['action'];
          if (action == 'list') return {'plugins': installed};
          if (action == 'inspect') {
            return {
              'ok': true,
              'agent': true,
              'desktop': false,
              'agent_name': 'git-plugin',
              'sha': _shaGitResolved,
              'warnings': const <String>[],
              'insecure': false,
            };
          }
          if (action == 'install') {
            return {
              'ok': true,
              'plugin_name': 'git-plugin',
              'enabled': true,
              'restart_required': false,
              'gateway_reloaded': true,
            };
          }
          if (action == 'toggle') {
            installed[0] = {...installed[0], 'status': 'enabled'};
            return {
              'ok': true,
              'name': 'paused-plugin',
              'restart_required': true,
              'gateway_reloaded': false,
            };
          }
          return {'ok': true};
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: DiscoverCatalogueScreen(
            admin: admin,
            initialCategory: DiscoverCategory.plugins,
            publicPluginFeedFetcher: () async =>
                const PluginCatalogFeed(entries: [], fromGateway: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enable installed-disabled plugin -> shows restart required banner
      await tester.tap(
        find.byKey(const Key('discover-plugin-toggle-paused-plugin')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-restart-banner')), findsOneWidget);

      // Bundled plugin never offers Remove in details
      await _scrollDiscoverTo(
        tester,
        find.byKey(const Key('discover-plugin-details-bundled-core')),
      );
      await tester.tap(
        find.byKey(const Key('discover-plugin-details-bundled-core')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-detail-remove')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('discover-detail-close')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-detail-close')));
      await tester.pumpAndSettle();

      // Git install rejects branch name and passes full 40-char resolved SHA
      await tester.scrollUntilVisible(
        find.byKey(const Key('discover-git-install-button')),
        -160,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('discover-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(
        find.byKey(const Key('discover-git-install-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-git-install-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('discover-git-source-field')),
        'owner/git-plugin',
      );
      await tester.enterText(
        find.byKey(const Key('discover-git-ref-field')),
        'main',
      );
      await tester.pump();
      expect(find.textContaining('full 40-character hex SHA'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('discover-git-inspect-button')),
            )
            .onPressed,
        isNull,
      );

      // Clear branch ref -> Inspect resolves 40-char SHA -> Install passes exact SHA
      await tester.enterText(
        find.byKey(const Key('discover-git-ref-field')),
        '',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('discover-git-inspect-button')));
      await tester.pumpAndSettle();
      expect(find.text(_shaGitResolved), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('discover-git-sheet-install-button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-confirm-sha')), findsOneWidget);
      await tester.tap(find.byKey(const Key('discover-confirm-install')));
      await tester.pumpAndSettle();

      final installCall = rpcCalls.lastWhere((c) => c['action'] == 'install');
      expect(installCall['identifier'], 'owner/git-plugin');
      expect(installCall['ref'], _shaGitResolved);
      expect(installCall['profile'], 'dev');
    },
  );

  testWidgets(
    'Desktop fallback feed used ONLY on gateway 404; permission denied 403 does NOT fall back; unsupported when both fail',
    (tester) async {
      var publicFetchCalls = 0;
      final admin403 = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(403, '{"detail":"Forbidden"}'),
        rpc: (method, params) async => {'plugins': const <Object?>[]},
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: DiscoverCatalogueScreen(
            admin: admin403,
            initialCategory: DiscoverCategory.plugins,
            publicPluginFeedFetcher: () async {
              publicFetchCalls++;
              return const PluginCatalogFeed(entries: [], fromGateway: false);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-permission-denied')),
        findsOneWidget,
      );
      expect(publicFetchCalls, 0);

      // 404 stops at privacy consent gate before any public fallback fetch,
      // then loads Desktop public feed ONLY after Continue is tapped.
      final admin404 = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(404, '{"detail":"Not Found"}'),
        rpc: (method, params) async => {'plugins': const <Object?>[]},
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: DiscoverCatalogueScreen(
            key: const ValueKey('cat-404'),
            admin: admin404,
            initialCategory: DiscoverCategory.plugins,
            publicPluginFeedFetcher: () async {
              publicFetchCalls++;
              return const PluginCatalogFeed(
                fromGateway: false,
                entries: [
                  PluginCatalogEntry(
                    name: 'desktop-feed-plugin',
                    title: 'Desktop Feed Plugin',
                    description: 'Loaded from canonical public feed.',
                    repo: 'https://github.com/NousResearch/desktop-feed-plugin',
                    sha: _shaAlpha,
                    tier: 'official',
                    category: 'tools',
                  ),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(publicFetchCalls, 0);
      expect(
        find.byKey(const ValueKey('discover-notice-card')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('discover-notice-continue')));
      await tester.pumpAndSettle();
      expect(publicFetchCalls, 1);
      expect(find.text('Desktop Feed Plugin'), findsOneWidget);
      expect(find.text('Official Hermes catalog'), findsOneWidget);

      // Both 404 & public feed unavailable -> unsupported state + installed still usable
      final adminBothDown = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(404, '{"detail":"Not Found"}'),
        rpc: (method, params) async => {
          'plugins': [
            {
              'name': 'local-installed',
              'key': 'local-installed',
              'description': 'Still manageable offline.',
              'source': 'user',
              'status': 'enabled',
              'has_desktop_half': false,
            },
          ],
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: DiscoverCatalogueScreen(
            admin: adminBothDown,
            initialCategory: DiscoverCategory.plugins,
            publicPluginFeedFetcher: () async {
              throw const SocketException('offline');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-unsupported')), findsOneWidget);
      await _scrollDiscoverTo(tester, find.text('local-installed'));
      expect(find.text('local-installed'), findsOneWidget);
    },
  );

  testWidgets(
    'Epoch fencing: same-ID account/header/barrier change closes pending modal and prevents mutation; stale async callbacks ignored; single-flight & lost response reconciliation',
    (tester) async {
      // 1. Single-flight + lost reply reconciliation
      final installGate = Completer<void>();
      var installCount = 0;
      var installedList = <Map<String, Object?>>[];
      final adminSingle = CapabilityAdmin(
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
                    'sha': _shaAlpha,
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
          if (params['action'] == 'list') return {'plugins': installedList};
          if (params['action'] == 'install') {
            installCount++;
            await installGate.future;
            // Server finished install, but reply was lost on client
            installedList = [
              {
                'name': 'kanban',
                'key': 'kanban',
                'description': 'Board plugin',
                'source': 'user',
                'status': 'enabled',
                'has_desktop_half': false,
              },
            ];
            throw TimeoutException('request timed out');
          }
          return {'ok': true};
        },
      );
      final controller = DiscoverController(
        admin: adminSingle,
        owner: DiscoverOwnerSnapshot.fallback(profile: 'work'),
      );
      await controller.loadPlugins();

      // Launch two concurrent installs on same item -> single-flight allows only 1 RPC
      final f1 = controller.installPlugin(
        catalogName: 'kanban',
        ref: _shaAlpha,
      );
      final f2 = controller.installPlugin(
        catalogName: 'kanban',
        ref: _shaAlpha,
      );
      expect(controller.isItemBusy('plugin:kanban'), isTrue);
      installGate.complete();
      await expectLater(
        f1,
        throwsA(
          isA<CapabilityException>().having(
            (e) => e.outcomeUnknown,
            'outcomeUnknown',
            true,
          ),
        ),
      );
      expect(await f2, isNull);
      expect(installCount, 1);

      // Reconciled from fresh inventory -> uncertain cleared, item is Installed!
      await tester.pump();
      await controller.loadPluginsInventory();
      expect(controller.uncertainMessageFor('plugin:kanban'), isNull);
      expect(controller.buildPluginItems().single.installed, isTrue);
      controller.dispose();

      // 2. Same-ID connection/header switch + stale callback fencing in widget
      final ownerA = DiscoverOwnerSnapshot.fromConnection(
        _connFor(8642, id: 'same-id', headers: {'X-Acct': 'A'}),
      );
      final staleCatalog = Completer<CapabilityResponse>();
      final callsB = <String>[];
      final adminA = CapabilityAdmin(
        profile: 'work',
        rest: (method, path, {query, body, timeout}) async {
          if (path == 'skills/hub/official') return staleCatalog.future;
          if (path == 'skills/hub/sources') {
            return const CapabilityResponse(
              200,
              '{"sources":[],"featured":[],"installed":{}}',
            );
          }
          if (path == 'skills') return const CapabilityResponse(200, '[]');
          return const CapabilityResponse(200, '{"ok":true}');
        },
      );
      final adminB = CapabilityAdmin(
        profile: 'work',
        rest: (method, path, {query, body, timeout}) async {
          callsB.add('$method $path');
          if (path == 'skills/hub/official') {
            return const CapabilityResponse(
              200,
              '{"skills":[{"name":"account-b-skill","description":"B","source":"official","identifier":"official/dev/account-b-skill","trust_level":"builtin"}]}',
            );
          }
          if (path == 'skills/hub/sources') {
            return const CapabilityResponse(
              200,
              '{"sources":[],"featured":[],"installed":{}}',
            );
          }
          return const CapabilityResponse(200, '[]');
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: DiscoverCatalogueScreen(admin: adminA, owner: ownerA),
        ),
      );
      await tester.pump();

      // Switch target with SAME connection id + different headers & barrier bump
      final lease = ConnectionMutationBarrier.begin(['same-id']);
      final ownerB = DiscoverOwnerSnapshot.fromConnection(
        _connFor(8642, id: 'same-id', headers: {'X-Acct': 'B'}),
      );
      lease.release();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: DiscoverCatalogueScreen(admin: adminB, owner: ownerB),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('account-b-skill'), findsOneWidget);

      // Late stale response from account A arrives -> must NOT overwrite account B
      staleCatalog.complete(
        const CapabilityResponse(
          200,
          '{"skills":[{"name":"stale-account-a-skill","description":"A","source":"official","identifier":"official/dev/stale-account-a-skill","trust_level":"builtin"}]}',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('stale-account-a-skill'), findsNothing);
      expect(find.text('account-b-skill'), findsOneWidget);
      expect(callsB.where((c) => c.contains('install')), isEmpty);
    },
  );

  testWidgets(
    '320px@2x RTL/Arabic layout renders without overflow and Settings makes zero eager model requests',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(640, 1280); // 320x640 logical @ 2x
      addTearDown(tester.view.reset);

      final modelRequests = <String>[];
      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async {
          if (path.contains('model')) modelRequests.add('$method $path');
          if (path == 'skills/hub/official') {
            return const CapabilityResponse(
              200,
              '{"skills":[{"name":"very-long-discoverable-skill-name-for-rtl-layout","description":"Long localized description text that wraps cleanly at 320px width and 2x text scale without overflowing.","source":"official","identifier":"official/dev/very-long","trust_level":"builtin","category":"dev"}]}',
            );
          }
          if (path == 'skills/hub/sources') {
            return const CapabilityResponse(
              200,
              '{"sources":[{"id":"official","label":"Official catalog"}],"featured":[],"installed":{}}',
            );
          }
          return const CapabilityResponse(200, '[]');
        },
        rpc: (method, params) async => {'plugins': const <Object?>[]},
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            home: DiscoverCatalogueScreen(admin: admin),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollDiscoverTo(
        tester,
        find.text('very-long-discoverable-skill-name-for-rtl-layout'),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('very-long-discoverable-skill-name-for-rtl-layout'),
        findsOneWidget,
      );

      // Verify SettingsScreen makes zero eager model requests
      final prefs = await SharedPreferences.getInstance();
      final conn = _connFor(8642);
      final dash = DashboardClient(host: '127.0.0.1', port: 8642);
      addTearDown(dash.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: SettingsScreen(
            connection: conn,
            dashboardClient: dash,
            connectionManager: ConnectionManager(prefs),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(modelRequests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Classic CapabilityAdminScreen keeps Skills/MCP/Plugins alongside Discover, and UI shows lost-reply warning and closes confirm on owner switch',
    (tester) async {
      var pluginInstallCount = 0;
      var skillInstallCount = 0;
      var installedOnServer = false;
      final admin = CapabilityAdmin(
        profile: 'work',
        rest: (method, path, {query, body, timeout}) async {
          if (path == 'skills') {
            return const CapabilityResponse(
              200,
              '[{"name":"existing-skill","description":"Editable skill","enabled":true,"locked":false,"provenance":"agent"}]',
            );
          }
          if (path == 'skills/hub/official') {
            return const CapabilityResponse(
              200,
              '{"skills":[{"name":"hub-skill","description":"Skill","source":"official","identifier":"official/dev/hub-skill","trust_level":"builtin"}]}',
            );
          }
          if (path == 'skills/hub/sources') {
            return const CapabilityResponse(
              200,
              '{"sources":[{"id":"official","label":"Official catalog"}],"featured":[],"installed":{}}',
            );
          }
          if (path == 'mcp/servers') {
            return const CapabilityResponse(
              200,
              '{"servers":[{"name":"docs-mcp","transport":"stdio","enabled":true,"source":"user","status":"connected","tools":["search_docs"]}]}',
            );
          }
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
                    'sha': _shaAlpha,
                    'tier': 'official',
                    'category': 'tools',
                  },
                ],
                'removed': const <Object?>[],
              }),
            );
          }
          if (path == 'skills/hub/install') skillInstallCount++;
          return const CapabilityResponse(200, '{"ok":true}');
        },
        rpc: (method, params) async {
          if (params['action'] == 'list') {
            return {
              'plugins': installedOnServer
                  ? [
                      {
                        'name': 'kanban',
                        'key': 'kanban',
                        'description': 'Board plugin',
                        'source': 'user',
                        'status': 'enabled',
                        'has_desktop_half': false,
                        'catalog_name': 'kanban',
                      },
                    ]
                  : const <Object?>[],
            };
          }
          if (params['action'] == 'install') {
            pluginInstallCount++;
            installedOnServer = true;
            throw TimeoutException('reply dropped');
          }
          return {'ok': true};
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: CapabilityAdminScreen(
            admin: admin,
            discoverOwner: DiscoverOwnerSnapshot.fromConnection(
              _connFor(8642, id: 'acct-1', headers: {'X-User': 'one'}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Existing Skills tab shows existing skill & Open Discover link
      expect(find.text('existing-skill'), findsOneWidget);
      expect(find.byKey(const Key('skills-open-discover')), findsOneWidget);

      // Existing MCP tab preserves MCP server list
      await tester.tap(find.text('Connectors').first);
      await tester.pumpAndSettle();
      expect(find.text('docs-mcp'), findsOneWidget);

      // Discover tab inside CapabilityAdminScreen works and handles lost reply UI
      await tester.tap(find.byKey(const Key('cap-tab-discover')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-category-plugins')));
      await tester.pumpAndSettle();

      // Lost reply during UI install -> shows 'outcome unknown; refresh first' banner
      await _scrollDiscoverTo(
        tester,
        find.byKey(const Key('discover-plugin-install-kanban')),
      );
      await tester.tap(find.byKey(const Key('discover-plugin-install-kanban')));
      await _waitFor(tester, find.byKey(const Key('discover-confirm-install')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('discover-confirm-install')));
      await tester.pumpAndSettle();
      expect(pluginInstallCount, 1);
      expect(find.byKey(const Key('discover-restart-banner')), findsNothing);
      // A lost reply stays explicit until a read confirms the requested ref.
      expect(
        find.text('Outcome unknown. Check the gateway before retrying.'),
        findsWidgets,
      );
      expect(pluginInstallCount, 1);

      // Open confirmation dialog on hub-skill then switch same-ID owner -> dialog closes cleanly
      await tester.tap(find.byKey(const Key('discover-category-skills')));
      await tester.pumpAndSettle();
      await _scrollDiscoverTo(
        tester,
        find.byKey(const Key('discover-skill-install-hub-skill')),
      );
      await tester.tap(
        find.byKey(const Key('discover-skill-install-hub-skill')),
      );
      await _waitFor(tester, find.byKey(const Key('discover-confirm-install')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('discover-confirm-install')), findsOneWidget);

      final ownerSwitched = DiscoverOwnerSnapshot.fromConnection(
        _connFor(8642, id: 'acct-1', headers: {'X-User': 'two'}),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: CapabilityAdminScreen(
            admin: admin,
            discoverOwner: ownerSwitched,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-confirm-install')), findsNothing);
      expect(
        find.byKey(const Key('discover-owner-changed-banner')),
        findsOneWidget,
      );
      expect(skillInstallCount, 0);
    },
  );
}
