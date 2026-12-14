import 'dart:convert';
import 'dart:io' show Directory;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_install_registry.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart'
    hide DiscoverInstallStatus;
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';
import 'package:hermes_android/nextgen/data/discover/plugin_catalog_client.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/discover_detail_page.dart';
import 'package:hermes_android/nextgen/ui/discover_page.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _shaOne = '1111111111111111111111111111111111111111';
const _shaTwo = '2222222222222222222222222222222222222222';
const _shaThree = '3333333333333333333333333333333333333333';

class _FixtureHttpClient extends http.BaseClient {
  _FixtureHttpClient({
    required this.catalogueEntries,
    required this.clawHubItems,
    required this.browseShSkills,
  });

  final List<Map<String, Object?>> catalogueEntries;
  final List<Map<String, Object?>> clawHubItems;
  final List<Map<String, Object?>> browseShSkills;
  final List<Uri> requestedUris = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedUris.add(request.url);
    late final String body;
    if (request.url.host == 'hermes-agent.nousresearch.com') {
      body = jsonEncode({
        'generated_at': '2026-12-10T00:00:00Z',
        'entries': catalogueEntries,
      });
    } else if (request.url.host == 'clawhub.ai') {
      final q = request.url.queryParameters['search']?.toLowerCase();
      final filtered = q == null || q.isEmpty
          ? clawHubItems
          : clawHubItems
                .where(
                  (i) => '${i['slug']} ${i['displayName']} ${i['summary']}'
                      .toLowerCase()
                      .contains(q),
                )
                .toList();
      body = jsonEncode({'items': filtered});
    } else if (request.url.host == 'browse.sh') {
      body = jsonEncode({'skills': browseShSkills});
    } else {
      return http.StreamedResponse(const Stream.empty(), 404);
    }
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([bytes]),
      200,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/json'},
    );
  }
}

class _MemoryInstallStore implements DiscoverInstallRegistryStore {
  final Map<String, Map<String, DiscoverInstallRecord>> _data = {};

  @override
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(
    String ownerKey,
  ) async => Map<String, DiscoverInstallRecord>.from(
    _data[ownerKey] ?? const {},
  );

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) async {
    (_data[ownerKey] ??= {})[record.keyId] = record;
  }

  @override
  Future<void> remove(String ownerKey, String keyId) async {
    _data[ownerKey]?.remove(keyId);
  }
}

class _FakeGatewayBackend {
  _FakeGatewayBackend({
    List<Map<String, Object?>>? installedPlugins,
    this.pluginInstallHandler,
  }) : installedPlugins = List<Map<String, Object?>>.from(
         installedPlugins ?? const [],
       );

  List<Map<String, Object?>> installedPlugins;
  final List<String> installCalls = [];
  final Future<Map<String, dynamic>> Function(String name)?
  pluginInstallHandler;

  CapabilityAdmin buildAdmin() => CapabilityAdmin(
    profile: 'default',
    rest: (method, path, {query, body, timeout}) async {
      if (path == 'skills') return const CapabilityResponse(200, '[]');
      return const CapabilityResponse(404, '{"detail":"Not Found"}');
    },
    rpc: (method, params) async {
      final action = params['action'];
      if (action == 'list') {
        return {'plugins': installedPlugins};
      }
      if (action == 'install') {
        final rawTarget =
            (params['catalog_name'] ?? params['identifier'] ?? '').toString();
        final name = rawTarget.contains('demo-video-plugin')
            ? 'demo-video-plugin'
            : rawTarget.contains('browser-helper')
            ? 'browser-helper'
            : 'camofox';
        installCalls.add('plugin:$rawTarget');
        if (pluginInstallHandler != null) {
          final result = await pluginInstallHandler!(rawTarget);
          if (result['ok'] == true) {
            installedPlugins.add({
              'name': name,
              'key': name,
              'status': 'enabled',
              'has_desktop_half': false,
              'catalog_name': name,
            });
          }
          return result;
        }
        installedPlugins.add({
          'name': name,
          'key': name,
          'status': 'enabled',
          'has_desktop_half': false,
          'catalog_name': name,
        });
        return {
          'ok': true,
          'plugin_name': name,
          'enabled': true,
          'restart_required': false,
          'gateway_reloaded': true,
        };
      }
      return {'ok': true};
    },
  );
}

DiscoverOwnerSnapshot _localOwner() => const DiscoverOwnerSnapshot(
  connectionId: 'local-hermes',
  label: 'Local Hermes',
  baseUrl: 'http://127.0.0.1:8642',
  profile: 'default',
  authFingerprint: 'local',
  gatewayIdentity: null,
  barrierEpoch: null,
);

Widget _app({
  required Widget home,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: NgLocalizationScope(child: child!),
    ),
    home: home,
  );
}

List<Map<String, Object?>> _sampleCatalogue() => [
  {
    'name': 'camofox',
    'title': 'Camofox Browser',
    'description': 'Headless browser automation tool.',
    'maintainer': 'NousResearch',
    'category': 'web',
    'tier': 'official',
    'version': '1.0.0',
    'repo': 'https://github.com/NousResearch/camofox',
    'sha': _shaOne,
    'docs_url': 'https://github.com/NousResearch/camofox',
    'capabilities': {
      'provides_tools': ['browse_page'],
      'provides_hooks': ['before_turn'],
      'requires_env': ['CAMOFOX_URL'],
    },
    'known_issues': ['Requires Camofox daemon'],
  },
  {
    'name': 'demo-video-plugin',
    'title': 'Demo Video Plugin',
    'description': 'Community plugin with a demo video.',
    'maintainer': 'alice',
    'category': 'desktop',
    'tier': 'community',
    'repo': 'https://github.com/example/demo-video-plugin',
    'sha': _shaTwo,
    'videos': ['https://cdn.example/demo.mp4'],
  },
  {
    'name': 'browser-helper',
    'title': 'Browser Helper',
    'description': 'Extra Playwright browser helper tool.',
    'maintainer': 'NousResearch',
    'category': 'web',
    'tier': 'verified',
    'repo': 'https://github.com/NousResearch/browser-helper',
    'sha': _shaThree,
    'capabilities': {
      'provides_tools': ['capture_dom'],
    },
  },
];

List<Map<String, Object?>> _sampleClawHub() => [
  {
    'ownerHandle': 'bob',
    'slug': 'blog-writer',
    'displayName': 'Blog Writer',
    'summary': 'Write crisp technical essays and blog posts.',
    'categories': ['writing'],
    'stats': {'downloads': 12300},
    'createdAt': 1760000000000,
  },
];

List<Map<String, Object?>> _sampleBrowseSh() => [
  {
    'slug': 'github.com/triage-abc123',
    'name': 'github-triage',
    'title': 'GitHub Triage',
    'description': 'Triage issues on GitHub.',
    'hostname': 'github.com',
    'verified': true,
    'installCount': 410,
  },
];

Future<void> _scrollListTo(WidgetTester tester, Finder target) async {
  final scrollable = find.descendant(
    of: find.byKey(const Key('discover-list')),
    matching: find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );
  await tester.scrollUntilVisible(target, 200, scrollable: scrollable);
}

Future<Directory?> _noDiskCache() async => null;

void main() {
  testWidgets(
    'notice gate blocks all directory requests until Continue is tapped',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final httpClient = _FixtureHttpClient(
        catalogueEntries: _sampleCatalogue(),
        clawHubItems: _sampleClawHub(),
        browseShSkills: _sampleBrowseSh(),
      );
      final gateway = _FakeGatewayBackend();
      final controller = DiscoverController(
        admin: gateway.buildAdmin(),
        owner: _localOwner(),
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefs,
        catalogClient: PluginCatalogClient(
          client: httpClient,
          cacheDirectoryProvider: _noDiskCache,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: httpClient),
        browseShClient: BrowseShClient(client: httpClient),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _app(home: NgDiscoverPage(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('discover-notice-card')),
        findsOneWidget,
      );
      expect(
        find.textContaining('hermes-agent.nousresearch.com'),
        findsOneWidget,
      );
      expect(
        find.textContaining('nousresearch.github.io'),
        findsOneWidget,
      );
      expect(find.textContaining('clawhub.ai'), findsOneWidget);
      expect(find.textContaining('browse.sh'), findsOneWidget);
      expect(httpClient.requestedUris, isEmpty);

      await tester.tap(find.byKey(const ValueKey('discover-notice-continue')));
      await tester.pumpAndSettle();

      expect(
        prefs.getBool(NextGenPreferences.discoverNoticeAcceptedKey),
        isTrue,
      );
      expect(httpClient.requestedUris, isNotEmpty);
      expect(find.textContaining('Local Hermes'), findsWidgets);
      expect(find.text('Blog Writer'), findsWidgets);
      expect(find.byType(DiscoverMonogram), findsWidgets);
      // No installs known -> For you section must be hidden.
      expect(
        find.byKey(const ValueKey('discover-section-for-you')),
        findsNothing,
      );
      await _scrollListTo(tester, find.text('Camofox Browser'));
      expect(find.text('Camofox Browser'), findsWidgets);
    },
  );

  testWidgets('sections, For-you, kind filter, category chips and search work', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.discoverNoticeAcceptedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();

    final httpClient = _FixtureHttpClient(
      catalogueEntries: _sampleCatalogue(),
      clawHubItems: _sampleClawHub(),
      browseShSkills: _sampleBrowseSh(),
    );
    final gateway = _FakeGatewayBackend(
      installedPlugins: const [
        {
          'name': 'camofox',
          'key': 'camofox',
          'status': 'enabled',
          'description': 'Headless browser automation tool',
          'has_desktop_half': false,
        },
      ],
    );
    final controller = DiscoverController(
      admin: gateway.buildAdmin(),
      owner: _localOwner(),
      initialKindFilter: DiscoverKindFilter.all,
      installRegistry: _MemoryInstallStore(),
      prefs: prefs,
      catalogClient: PluginCatalogClient(
        client: httpClient,
        cacheDirectoryProvider: _noDiskCache,
        useCompute: false,
      ),
      clawHubClient: ClawHubClient(client: httpClient),
      browseShClient: BrowseShClient(client: httpClient),
      searchDebounce: const Duration(milliseconds: 10),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(home: NgDiscoverPage(controller: controller)));
    await tester.pumpAndSettle();

    // For you appears because camofox is installed -> recommends Browser Helper.
    expect(
      find.byKey(const ValueKey('discover-section-for-you')),
      findsOneWidget,
    );
    expect(find.text('Browser Helper'), findsWidgets);

    // Filter to Tools -> only tool-providing items appear, Blog Writer does not.
    await tester.tap(find.byKey(const ValueKey('discover-kind-tool')));
    await tester.pumpAndSettle();
    expect(find.text('Camofox Browser'), findsWidgets);
    expect(find.text('Blog Writer'), findsNothing);

    // Filter to Skills only -> catalogue plugin sections disappear.
    await tester.tap(find.byKey(const ValueKey('discover-kind-skill')));
    await tester.pumpAndSettle();
    expect(find.text('Blog Writer'), findsWidgets);
    expect(find.text('Camofox Browser'), findsNothing);

    // Filter back to All and tap Writing category chip.
    await tester.tap(find.byKey(const ValueKey('discover-kind-all')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('discover-cat-writing')),
      100,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('discover-category-chips')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('discover-cat-writing')));
    await tester.pumpAndSettle();
    expect(find.text('Blog Writer'), findsWidgets);
    expect(find.text('Camofox Browser'), findsNothing);

    // Clear Writing chip and search.
    await tester.tap(find.byKey(const ValueKey('discover-cat-writing')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('discover-search-input')),
      'Camofox',
    );
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpAndSettle();
    expect(find.text('Camofox Browser'), findsOneWidget);
    expect(find.text('Blog Writer'), findsNothing);
  });

  testWidgets(
    'detail page shows video Play only for video URLs, confirms install and handles scan refusal',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.discoverNoticeAcceptedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final launched = <Uri>[];
      final httpClient = _FixtureHttpClient(
        catalogueEntries: _sampleCatalogue(),
        clawHubItems: _sampleClawHub(),
        browseShSkills: _sampleBrowseSh(),
      );
      final gateway = _FakeGatewayBackend(
        pluginInstallHandler: (idOrName) async {
          if (idOrName.contains('demo-video-plugin')) {
            return {
              'ok': false,
              'scan_blocked': true,
              'message': 'Blocked by scanner: high_risk_exec',
            };
          }
          return {
            'ok': true,
            'plugin_name': 'camofox',
            'enabled': true,
            'restart_required': false,
            'gateway_reloaded': true,
          };
        },
      );

      final controller = DiscoverController(
        admin: gateway.buildAdmin(),
        owner: _localOwner(),
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefs,
        catalogClient: PluginCatalogClient(
          client: httpClient,
          cacheDirectoryProvider: _noDiskCache,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: httpClient),
        browseShClient: BrowseShClient(client: httpClient),
      );
      addTearDown(controller.dispose);
      await controller.loadAll();

      final camofox = controller
          .buildPluginItems(applyFilters: false)
          .firstWhere((p) => p.name == 'camofox')
          .toDiscoverItem();
      final videoPlugin = controller
          .buildPluginItems(applyFilters: false)
          .firstWhere((p) => p.name == 'demo-video-plugin')
          .toDiscoverItem();

      // 1. Item WITHOUT video: Play demo is NOT shown; capabilities & docs are shown.
      await tester.pumpWidget(
        _app(
          home: NgDiscoverDetailPage(
            item: camofox,
            controller: controller,
            onLaunchUrl: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('discover-play-demo')), findsNothing);
      expect(find.text('browse_page'), findsOneWidget);
      expect(find.text('CAMOFOX_URL'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('discover-open-docs')));
      expect(launched, [Uri.parse('https://github.com/NousResearch/camofox')]);

      // Cancel install -> nothing called.
      await tester.tap(find.byKey(const ValueKey('discover-detail-install')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-confirm-install')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('discover-confirm-cancel')));
      await tester.pumpAndSettle();
      expect(gateway.installCalls, isEmpty);

      // Confirm install -> Installed via Gateway-pinned 40-char SHA!
      await tester.tap(find.byKey(const ValueKey('discover-detail-install')));
      await tester.pumpAndSettle();
      expect(find.textContaining(_shaOne), findsWidgets);
      await tester.tap(find.byKey(const Key('discover-confirm-install')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('discover-detail-installed')),
        findsOneWidget,
      );
      expect(gateway.installCalls, ['plugin:https://github.com/NousResearch/camofox']);

      // 2. Item WITH video + community warning + scan block refusal.
      await tester.pumpWidget(
        _app(
          home: NgDiscoverDetailPage(
            item: videoPlugin,
            controller: controller,
            debugInlineVideoSupported: false,
            onLaunchUrl: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('discover-play-demo')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('discover-play-demo')),
      );
      await tester.tap(find.byKey(const ValueKey('discover-play-demo')));
      expect(launched.last, Uri.parse('https://cdn.example/demo.mp4'));

      // Community warning appears in confirm dialog; confirming shows refusal.
      await tester.ensureVisible(
        find.byKey(const ValueKey('discover-detail-install')),
      );
      await tester.tap(find.byKey(const ValueKey('discover-detail-install')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-confirm-community-warning')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('discover-confirm-install')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('discover-install-refusal')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'disconnected state allows browsing and disables install with reason',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.discoverNoticeAcceptedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final httpClient = _FixtureHttpClient(
        catalogueEntries: _sampleCatalogue(),
        clawHubItems: _sampleClawHub(),
        browseShSkills: _sampleBrowseSh(),
      );
      final gateway = _FakeGatewayBackend();
      final controller = DiscoverController(
        admin: gateway.buildAdmin(),
        owner: _localOwner(),
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefs,
        catalogClient: PluginCatalogClient(
          client: httpClient,
          cacheDirectoryProvider: _noDiskCache,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: httpClient),
        browseShClient: BrowseShClient(client: httpClient),
        isGatewayConnected: false,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _app(
          home: NgDiscoverPage(
            controller: controller,
            isGatewayConnected: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('discover-disconnected-banner')),
        findsOneWidget,
      );
      expect(find.text('Blog Writer'), findsWidgets);

      await _scrollListTo(tester, find.text('Camofox Browser'));
      expect(find.text('Camofox Browser'), findsWidgets);
      await tester.tap(find.text('Camofox Browser').first);
      await tester.pumpAndSettle();
      final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('discover-detail-install')),
      );
      expect(button.onPressed, isNull);
      expect(
        find.byKey(const ValueKey('discover-detail-disconnected')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'renders cleanly at 320 px width, 2.0 text scale and Arabic RTL',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.discoverNoticeAcceptedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);

      final httpClient = _FixtureHttpClient(
        catalogueEntries: _sampleCatalogue(),
        clawHubItems: _sampleClawHub(),
        browseShSkills: _sampleBrowseSh(),
      );
      final gateway = _FakeGatewayBackend();
      final controller = DiscoverController(
        admin: gateway.buildAdmin(),
        owner: _localOwner(),
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefs,
        catalogClient: PluginCatalogClient(
          client: httpClient,
          cacheDirectoryProvider: _noDiskCache,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: httpClient),
        browseShClient: BrowseShClient(client: httpClient),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _app(
          locale: const Locale('ar'),
          textScale: 2.0,
          home: NgDiscoverPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await _scrollListTo(tester, find.text('Camofox Browser'));
      await tester.tap(find.text('Camofox Browser').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
