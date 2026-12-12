import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_install_registry.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';
import 'package:hermes_android/nextgen/data/discover/plugin_catalog_client.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _shaAlpha = '1111111111111111111111111111111111111111';
const _shaBeta = '2222222222222222222222222222222222222222';

Future<void> _loadLocalFont(String family, String path) async {
  final file = File(path);
  if (!await file.exists()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _loadFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
  final cacheFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await _loadLocalFont('Roboto', '$cacheFonts/Roboto-Regular.ttf');
  await _loadLocalFont('Roboto', '$cacheFonts/Roboto-Medium.ttf');
  await _loadLocalFont('Roboto', '$cacheFonts/Roboto-Bold.ttf');
  await _loadLocalFont(
    'MaterialIcons',
    '$cacheFonts/MaterialIcons-Regular.otf',
  );
  await _loadLocalFont('Geist', 'assets/fonts/geist/Geist-Regular.ttf');
  await _loadLocalFont('Geist', 'assets/fonts/geist/Geist-Medium.ttf');
  await _loadLocalFont('Geist', 'assets/fonts/geist/Geist-SemiBold.ttf');
  await _loadLocalFont('GeistMono', 'assets/fonts/geist/GeistMono-Regular.ttf');
  await _loadLocalFont('GeistMono', 'assets/fonts/geist/GeistMono-Medium.ttf');
  await _loadLocalFont('monospace', 'assets/fonts/geist/GeistMono-Regular.ttf');
}

String _artifactsDir() {
  final sibling = Directory('../../artifacts/discover-reconciled');
  if (Directory('../..').existsSync()) {
    return sibling.path;
  }
  return '/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-reconciled';
}

Future<void> _captureBoundary(
  WidgetTester tester,
  GlobalKey captureKey,
  String filename,
) async {
  final dir = Directory(_artifactsDir());
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  await tester.runAsync(() async {
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
  });
}

class _FakeRasterHttpClient implements HttpClient {
  _FakeRasterHttpClient(this.pngBytes);
  final Uint8List pngBytes;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _FakeRasterRequest(url, pngBytes);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRasterRequest(url, pngBytes);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRasterRequest implements HttpClientRequest {
  _FakeRasterRequest(this.uri, this.pngBytes);

  @override
  final Uri uri;
  final Uint8List pngBytes;
  final _FakeHeaders _headers = _FakeHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  bool bufferOutput = true;

  @override
  Future<HttpClientResponse> close() async =>
      _FakeRasterResponse(uri.host == 'assets.example' ? pngBytes : null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRasterResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeRasterResponse(this.bytes);

  final Uint8List? bytes;

  @override
  int get statusCode => bytes == null ? 404 : 200;

  @override
  String get reasonPhrase => bytes == null ? 'Not Found' : 'OK';

  @override
  int get contentLength => bytes?.length ?? 0;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => false;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.fromIterable([?bytes]).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  List<String>? operator [](String name) => null;

  @override
  String? value(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SyntheticDirectoryHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    late final String body;
    if (request.url.host == 'clawhub.ai') {
      final sort = request.url.queryParameters['sort'] ?? '';
      body = jsonEncode({
        'items': sort == 'newest'
            ? [
                {
                  'ownerHandle': 'nous',
                  'slug': 'prompt-lint',
                  'displayName': 'Prompt Lint',
                  'summary': 'Static checks for prompt safety and clarity.',
                  'categories': ['coding'],
                  'stats': {'downloads': 1420},
                  'createdAt': 1762000000000,
                },
              ]
            : [
                {
                  'ownerHandle': 'alice',
                  'slug': 'blog-writer',
                  'displayName': 'Blog Writer',
                  'summary': 'Write structured engineering notes & posts.',
                  'categories': ['writing'],
                  'stats': {'downloads': 18400, 'stars': 320},
                  'imageUrl': 'https://assets.example/icon.png',
                },
              ],
      });
    } else if (request.url.host == 'browse.sh') {
      body = jsonEncode({
        'skills': [
          {
            'slug': 'github.com/triage',
            'name': 'github-triage',
            'title': 'GitHub Triage',
            'description': 'Prioritize issues and pull requests cleanly.',
            'hostname': 'github.com',
            'verified': true,
            'installCount': 940,
          },
        ],
      });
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
  ) async => Map<String, DiscoverInstallRecord>.from(_data[ownerKey] ?? {});

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) async {
    (_data[ownerKey] ??= {})[record.keyId] = record;
  }

  @override
  Future<void> remove(String ownerKey, String keyId) async {
    _data[ownerKey]?.remove(keyId);
  }
}

SavedConnection _fixtureConn() => SavedConnection(
  id: 'fixture-gw',
  label: 'Fixture Gateway',
  host: '127.0.0.1',
  port: 8642,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:8642',
  dashboardUsername: 'fixture',
  dashboardPassword: 'fixture',
  gatewayProfile: 'work',
);

CapabilityAdmin _fixtureAdmin({
  bool kanbanInstalled = false,
  bool cautionScan = false,
}) {
  var kanbanStatus = 'enabled';
  var kanbanVersion = '1.2.0';
  var kanbanUpdateAvailable = true;
  return CapabilityAdmin(
    profile: 'work',
    rest: (method, path, {query, body, timeout}) async {
      if (path == 'skills/hub/scan') {
        return CapabilityResponse(
          200,
          cautionScan
              ? '{"verdict":"caution","policy":"ask","findings":[{"description":"Network fetch pattern flagged"}]}'
              : '{"verdict":"safe","policy":"allow","findings":[]}',
        );
      }
      if (path == 'skills') {
        return const CapabilityResponse(
          200,
          '[{"name":"repo-triage","description":"Summarize PRs and diffs safely.","enabled":true,"locked":false,"provenance":"hub"}]',
        );
      }
      if (path == 'skills/hub/official') {
        return const CapabilityResponse(
          200,
          '{"skills":['
          '{"name":"git-review","description":"Structured local diff & patch review.","source":"official","identifier":"official/dev/git-review","trust_level":"builtin","category":"coding","installed":false},'
          '{"name":"repo-triage","description":"Summarize PRs and diffs safely.","source":"official","identifier":"official/dev/repo-triage","trust_level":"builtin","category":"coding","installed":true}'
          ']}',
        );
      }
      if (path == 'skills/hub/sources') {
        return const CapabilityResponse(
          200,
          '{"sources":['
          '{"id":"official","label":"Official catalog","searchable":true},'
          '{"id":"hermes-index","label":"Hermes Index","available":true,"searchable":true}'
          '],"index_available":true,"featured":['
          '{"name":"web-research","description":"Multi-source read-only research skill.","source":"hermes-index","identifier":"nous/skills/web-research","trust_level":"trusted","repo":"nous/skills","category":"research"}'
          '],"installed":{"official/dev/repo-triage":{}}}',
        );
      }
      if (path == 'skills/hub/preview') {
        return const CapabilityResponse(
          200,
          '{"name":"git-review","description":"Structured local diff & patch review.","source":"official","identifier":"official/dev/git-review","trust_level":"builtin","repo":"NousResearch/hermes-agent","tags":["git","review"],"skill_md":"# Git Review\\n\\nInspect local changes and tests without pushing automatically.\\n\\n## Workflow\\n1. Read `git diff --stat`.\\n2. Highlight regressions or missing tests.\\n3. Report actionable review notes.","files":["SKILL.md","scripts/check.py"]}',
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
                'description':
                    'Visual kanban boards and task handoff inside Hermes.',
                'repo': 'https://github.com/NousResearch/hermes-plugin-kanban',
                'sha': _shaAlpha,
                'tier': 'official',
                'category': 'tools',
                'maintainer': 'Nous Research',
                'version': '1.2.0',
                'requires_hermes': '>=0.20.0',
                'platforms': ['linux', 'darwin'],
                'image': 'https://assets.example/icon.png',
                'screenshots': ['https://assets.example/shot1.png'],
                'videos': ['https://assets.example/kanban-demo.mp4'],
                'capabilities': {
                  'provides_tools': ['kanban_board'],
                  'provides_hooks': ['on_turn'],
                  'provides_middleware': [],
                  'requires_env': ['KANBAN_TOKEN'],
                },
                'known_issues': [
                  'Configure KANBAN_TOKEN before enabling board sync.',
                ],
                'docs_url':
                    'https://hermes-agent.nousresearch.com/docs/plugins/kanban',
              },
              {
                'name': 'memory-palace',
                'title': 'Memory Palace',
                'description': 'Structured long-horizon recall indexes.',
                'repo': 'https://github.com/example/memory-palace',
                'sha': _shaBeta,
                'subdir': 'plugin',
                'tier': 'community',
                'category': 'memory',
                'maintainer': 'Community Author',
                'version': '0.9.1',
                'platforms': ['linux'],
                'image': 'https://assets.example/icon.png',
                'capabilities': {
                  'provides_tools': ['palace_recall'],
                  'provides_hooks': [],
                  'provides_middleware': [],
                  'requires_env': [],
                },
                'known_issues': [],
              },
            ],
            'removed': [],
          }),
        );
      }
      return const CapabilityResponse(200, '{"ok":true}');
    },
    rpc: (method, params) async {
      final action = params['action'];
      if (action == 'list') {
        return {
          'plugins': [
            if (kanbanInstalled)
              {
                'name': 'kanban',
                'key': 'kanban',
                'version': kanbanVersion,
                'description':
                    'Visual kanban boards and task handoff inside Hermes.',
                'source': 'user',
                'status': kanbanStatus,
                'has_desktop_half': false,
                'catalog_name': 'kanban',
                'catalog_tier': 'official',
                'installed_sha': _shaAlpha,
                'update_available': kanbanUpdateAvailable,
                'settings_schema': [
                  {
                    'key': 'KANBAN_TOKEN',
                    'label': 'KANBAN_TOKEN',
                    'type': 'secret',
                    'required': true,
                    'has_value': false,
                  },
                ],
                'tools': ['kanban_board'],
              },
            {
              'name': 'paused-helper',
              'key': 'paused-helper',
              'version': '0.4.0',
              'description': 'Local workspace helper plugin.',
              'source': 'user',
              'status': 'disabled',
              'has_desktop_half': false,
              'tools': ['helper_run'],
            },
          ],
        };
      }
      if (action == 'install') {
        return {
          'ok': true,
          'plugin_name': 'kanban',
          'enabled': true,
          'restart_required': true,
          'gateway_reloaded': false,
          'missing_env': ['KANBAN_TOKEN'],
          'warnings': const <String>[],
          'known_issues': const <String>[],
        };
      }
      if (action == 'toggle') {
        if ('${params['key']}' == 'kanban') {
          kanbanStatus = params['enable'] == true ? 'enabled' : 'disabled';
        }
        return {
          'ok': true,
          'name': '${params['key']}',
          'restart_required': true,
          'gateway_reloaded': false,
        };
      }
      if (action == 'update') {
        kanbanVersion = '2.0.0';
        kanbanUpdateAvailable = false;
        return {
          'ok': true,
          'unchanged': false,
          'name': 'kanban',
          'sha': _shaBeta,
          'warnings': const <String>[],
          'gateway_reloaded': false,
          'restart_required': true,
          'activation': {
            'name': 'kanban',
            'key': 'kanban',
            'activated_now': const <String, Object?>{},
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Uint8List bundledRasterBytes;

  setUpAll(() async {
    await _loadFonts();
    bundledRasterBytes = await File('assets/icon/icon.png').readAsBytes();
  });

  testWidgets('Render Discover reconciled PNG screenshots', (tester) async {
    await HttpOverrides.runZoned(() async {
      final captureKey = GlobalKey();
      final owner = DiscoverOwnerSnapshot.fromConnection(_fixtureConn());
      final dirHttp = _SyntheticDirectoryHttpClient();

      // 1. Mobile Dark — Privacy Consent Gate (0 external calls, monogram artwork)
      SharedPreferences.setMockInitialValues({});
      nextGenDiscoverNoticeAccepted.value = false;
      final prefsConsent = await SharedPreferences.getInstance();
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final consentController = DiscoverController(
        admin: _fixtureAdmin(),
        owner: owner,
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefsConsent,
        catalogClient: PluginCatalogClient(
          client: dirHttp,
          cacheDirectoryProvider: () async => null,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: dirHttp),
        browseShClient: BrowseShClient(client: dirHttp),
      );
      addTearDown(consentController.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            key: const ValueKey('app-consent'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: DiscoverCatalogueScreen(
              admin: _fixtureAdmin(),
              owner: owner,
              initialKindFilter: DiscoverKindFilter.all,
              controllerForTesting: consentController,
              prefs: prefsConsent,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        captureKey,
        '01_mobile_dark_consent_gate.png',
      );

      // 2. Mobile Dark — Rich Discover Home (For you, Popular, Official & Verified, 14 category chips, raster artwork)
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.discoverNoticeAcceptedKey: true,
      });
      nextGenDiscoverNoticeAccepted.value = true;
      final prefsRich = await SharedPreferences.getInstance();
      final homeController = DiscoverController(
        admin: _fixtureAdmin(kanbanInstalled: true),
        owner: owner,
        initialKindFilter: DiscoverKindFilter.all,
        installRegistry: _MemoryInstallStore(),
        prefs: prefsRich,
        catalogClient: PluginCatalogClient(
          client: dirHttp,
          cacheDirectoryProvider: () async => null,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: dirHttp),
        browseShClient: BrowseShClient(client: dirHttp),
      );
      addTearDown(homeController.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            key: const ValueKey('app-rich-home'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: DiscoverCatalogueScreen(
              key: const ValueKey('rich-home'),
              admin: _fixtureAdmin(kanbanInstalled: true),
              owner: owner,
              initialKindFilter: DiscoverKindFilter.all,
              controllerForTesting: homeController,
              prefs: prefsRich,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        captureKey,
        '02_mobile_dark_home_rich.png',
      );

      // 3. Mobile Light — Tools Kind Filter + raster artwork
      final toolsController = DiscoverController(
        admin: _fixtureAdmin(),
        owner: owner,
        initialKindFilter: DiscoverKindFilter.tools,
        installRegistry: _MemoryInstallStore(),
        prefs: prefsRich,
        catalogClient: PluginCatalogClient(
          client: dirHttp,
          cacheDirectoryProvider: () async => null,
          useCompute: false,
        ),
        clawHubClient: ClawHubClient(client: dirHttp),
        browseShClient: BrowseShClient(client: dirHttp),
      );
      addTearDown(toolsController.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            key: const ValueKey('app-tools'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            home: DiscoverCatalogueScreen(
              key: const ValueKey('tools-filter'),
              admin: _fixtureAdmin(),
              owner: owner,
              initialKindFilter: DiscoverKindFilter.tools,
              controllerForTesting: toolsController,
              prefs: prefsRich,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        captureKey,
        '03_mobile_light_tools_filter.png',
      );

      // 4. Mobile Light — Plugin details + bundled raster screenshot fixture + video Play control
      await tester.tap(find.byKey(const Key('discover-plugin-details-kanban')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('discover-play-demo')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        captureKey,
        '04_mobile_light_details_media_fixture.png',
      );
      await tester.ensureVisible(
        find.byKey(const Key('discover-detail-close')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-detail-close')));
      await tester.pumpAndSettle();

      // 5. Mobile Dark — Community plugin confirm dialog with 40-char SHA + community/code warnings
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            key: const ValueKey('app-confirm'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: DiscoverCatalogueScreen(
              key: const ValueKey('dark-plugin-confirm'),
              admin: _fixtureAdmin(),
              owner: owner,
              initialCategory: DiscoverCategory.plugins,
              prefs: prefsRich,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('discover-plugin-install-memory-palace')),
        120,
        scrollable: find.descendant(
          of: find.byKey(const Key('discover-list')),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        ),
      );
      await tester.tap(
        find.byKey(const Key('discover-plugin-install-memory-palace')),
      );
      // Preparation intentionally animates until consent. Wait for the actual
      // confirmation, not pumpAndSettle on an indeterminate progress bar.
      final confirmation = find.byKey(const Key('discover-confirm-cancel'));
      final deadline = Stopwatch()..start();
      while (confirmation.evaluate().isEmpty &&
          deadline.elapsed < const Duration(seconds: 6)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(confirmation, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await _captureBoundary(
        tester,
        captureKey,
        '05_mobile_dark_install_confirmation.png',
      );
      await tester.tap(find.byKey(const Key('discover-confirm-cancel')));
      await tester.pumpAndSettle();

      // 6. Desktop 1280x800 Dark — Disabled still-running + update missing_dependencies
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            key: const ValueKey('app-desktop'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: DiscoverCatalogueScreen(
              key: const ValueKey('desktop-disable-missing-deps'),
              admin: _fixtureAdmin(kanbanInstalled: true),
              owner: owner,
              initialCategory: DiscoverCategory.plugins,
              onOpenHost: () {},
              prefs: prefsRich,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-plugin-toggle-kanban')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discover-plugin-update-kanban')));
      final updateConsent = find.byKey(const Key('discover-confirm-update'));
      final updateDeadline = Stopwatch()..start();
      while (updateConsent.evaluate().isEmpty &&
          updateDeadline.elapsed < const Duration(seconds: 6)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(updateConsent, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(updateConsent);
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        captureKey,
        '06_desktop_dark_disable_still_running_missing_deps.png',
      );
    }, createHttpClient: (_) => _FakeRasterHttpClient(bundledRasterBytes));
  });
}
