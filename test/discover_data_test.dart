import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_install_registry.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart'
    show DiscoverInstallRecord, DiscoverKindFilter, DiscoverOwnerSnapshot;
import 'package:hermes_android/core/services/ws_client.dart' show JsonRpcError;
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';
import 'package:hermes_android/nextgen/data/discover/discover_categories.dart';
import 'package:hermes_android/nextgen/data/discover/discover_hub_client.dart'
    as ng_hub;
import 'package:hermes_android/nextgen/data/discover/discover_models.dart';
import 'package:hermes_android/nextgen/data/discover/discover_ranking.dart';
import 'package:hermes_android/nextgen/data/discover/plugin_catalog_client.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/ui/discover_video_player.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingClient extends http.BaseClient {
  _RecordingClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  handler;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return handler(request);
  }
}

http.StreamedResponse _jsonResponse(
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

class _MemoryInstallStore implements DiscoverInstallRegistryStore {
  final Map<String, Map<String, DiscoverInstallRecord>> _records = {};

  @override
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(
    String ownerKey,
  ) async =>
      Map<String, DiscoverInstallRecord>.from(_records[ownerKey] ?? const {});

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) async {
    (_records[ownerKey] ??= {})[record.keyId] = record;
  }

  @override
  Future<void> remove(String ownerKey, String keyId) async {
    _records[ownerKey]?.remove(keyId);
  }
}

CapabilityAdmin _noopAdmin() => CapabilityAdmin(
  profile: 'default',
  rest: (method, path, {query, body, timeout}) async =>
      const CapabilityResponse(404, '{"detail":"Not Found"}'),
  rpc: (method, params) async => {'plugins': const <Object?>[]},
);

void main() {
  group('Plugin catalogue parsing and caching', () {
    test(
      'handles missing tier/category, hidden, removed, svg, gif, video and kind split',
      () {
        final raw = jsonEncode({
          'generated_at': '2026-12-10T00:00:00Z',
          'removed': [
            {'name': 'kill-listed', 'reason': 'malware'},
          ],
          'entries': [
            {
              'name': 'official-camofox',
              'title': 'Camofox Browser',
              'description': 'Stealth headless browser tool for Hermes.',
              'maintainer': 'NousResearch',
              'category': 'web',
              'tier': 'official',
              'version': '1.2.0',
              'docs_url': 'https://github.com/NousResearch/camofox',
              'image':
                  'https://raw.githubusercontent.com/NousResearch/camofox/abc/logo.png',
              'screenshots': [
                'https://raw.githubusercontent.com/NousResearch/camofox/abc/badge.svg',
                'https://raw.githubusercontent.com/NousResearch/camofox/abc/demo.gif',
                'https://raw.githubusercontent.com/NousResearch/camofox/abc/walkthrough.mp4',
                'http://insecure.example/shot.png',
              ],
              'capabilities': {
                'provides_tools': ['camofox_browse'],
                'provides_hooks': ['on_turn'],
                'requires_env': ['CAMOFOX_URL'],
              },
              'known_issues': ['Needs Docker on Linux'],
            },
            {
              'name': 'minimal-plugin',
              'description': 'A plugin with missing tier and category.',
              'maintainer': 'someone',
            },
            {
              'name': 'tools-category-only',
              'description': 'Categorised under tools without explicit list.',
              'category': 'tools',
              'tier': 'verified',
            },
            {
              'name': 'secret-hidden',
              'description': 'Should not appear.',
              'hidden': true,
            },
            {
              'name': 'kill-listed',
              'description': 'Should be dropped because it is in removed.',
              'tier': 'community',
            },
          ],
        });

        final parsed = parsePluginCatalogJson(raw);
        expect(parsed.generatedAt, '2026-12-10T00:00:00Z');
        expect(parsed.items.map((e) => e.name), [
          'official-camofox',
          'minimal-plugin',
          'tools-category-only',
        ]);

        final camofox = parsed.items[0];
        expect(camofox.kind, DiscoverKind.tool); // provides_tools non-empty
        expect(camofox.tier, DiscoverTier.official);
        expect(camofox.imageUrl, endsWith('logo.png'));
        // SVG and plain HTTP skipped; GIF kept; MP4 moved to videoUrls.
        expect(camofox.screenshots, [
          'https://raw.githubusercontent.com/NousResearch/camofox/abc/demo.gif',
        ]);
        expect(camofox.videoUrls, [
          'https://raw.githubusercontent.com/NousResearch/camofox/abc/walkthrough.mp4',
        ]);
        expect(camofox.capabilities.providesTools, ['camofox_browse']);
        expect(camofox.capabilities.requiresEnv, ['CAMOFOX_URL']);
        expect(camofox.capabilities.knownIssues, ['Needs Docker on Linux']);

        final minimal = parsed.items[1];
        expect(minimal.kind, DiscoverKind.plugin);
        expect(minimal.tier, DiscoverTier.unknown);
        expect(minimal.title, 'Minimal Plugin');

        final toolsCat = parsed.items[2];
        expect(toolsCat.kind, DiscoverKind.tool); // category == 'tools'
        expect(toolsCat.tier, DiscoverTier.verified);
      },
    );

    test(
      'follows redirect to nousresearch.github.io and refuses foreign host',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'discover_redir_',
        );
        addTearDown(() => tempDir.delete(recursive: true));

        // Allowed redirect: hermes-agent.nousresearch.com -> nousresearch.github.io
        final allowedClient = _RecordingClient((req) async {
          if (req.url.host == 'hermes-agent.nousresearch.com') {
            return http.StreamedResponse(
              const Stream.empty(),
              301,
              headers: {
                'location':
                    'https://nousresearch.github.io/hermes-agent/docs/api/plugin-catalog.json',
              },
            );
          }
          return _jsonResponse(
            {
              'entries': [
                {'name': 'ok-plugin', 'description': 'Loaded via GitHub Pages'},
              ],
            },
            headers: {'etag': 'W/"v1"'},
          );
        });

        final catalog = PluginCatalogClient(
          client: allowedClient,
          cacheDirectoryProvider: () async => tempDir,
          useCompute: false,
        );
        final snap = await catalog.load();
        expect(snap.items.single.name, 'ok-plugin');
        expect(allowedClient.requests, hasLength(2));

        // Refused redirect to foreign host.
        final foreignDir = await Directory.systemTemp.createTemp(
          'discover_foreign_',
        );
        addTearDown(() => foreignDir.delete(recursive: true));
        final evilClient = _RecordingClient((req) async {
          return http.StreamedResponse(
            const Stream.empty(),
            302,
            headers: {'location': 'https://evil.example/plugin-catalog.json'},
          );
        });
        final evilCatalog = PluginCatalogClient(
          client: evilClient,
          cacheDirectoryProvider: () async => foreignDir,
          useCompute: false,
        );
        await expectLater(
          evilCatalog.load(),
          throwsA(isA<DiscoverDirectoryException>()),
        );
      },
    );

    test('refuses oversized catalogue body (> 16 MiB)', () async {
      final tempDir = await Directory.systemTemp.createTemp('discover_big_');
      addTearDown(() => tempDir.delete(recursive: true));

      final bigClient = _RecordingClient((req) async {
        return http.StreamedResponse(
          const Stream.empty(),
          200,
          contentLength: pluginCatalogMaxBytes + 1,
        );
      });
      final catalog = PluginCatalogClient(
        client: bigClient,
        cacheDirectoryProvider: () async => tempDir,
        useCompute: false,
      );
      await expectLater(
        catalog.load(),
        throwsA(isA<DiscoverDirectoryException>()),
      );
    });

    test(
      'ETag 304 reuses cache, offline falls back to stale copy, and new-since-last-visit tracks additions',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('discover_etag_');
        addTearDown(() => tempDir.delete(recursive: true));

        var now = DateTime.utc(2026, 12, 10, 12, 0);
        var mode = 'initial';
        final client = _RecordingClient((req) async {
          if (mode == 'initial') {
            return _jsonResponse(
              {
                'entries': [
                  {
                    'name': 'alpha',
                    'description': 'First plugin',
                    'tier': 'official',
                  },
                ],
              },
              headers: {'etag': 'W/"tag-1"'},
            );
          }
          if (mode == '304') {
            expect(req.headers['If-None-Match'], 'W/"tag-1"');
            return http.StreamedResponse(
              const Stream.empty(),
              304,
              headers: {'etag': 'W/"tag-1"'},
            );
          }
          if (mode == 'updated') {
            return _jsonResponse(
              {
                'entries': [
                  {
                    'name': 'alpha',
                    'description': 'First plugin',
                    'tier': 'official',
                  },
                  {
                    'name': 'beta',
                    'description': 'Brand new plugin',
                    'tier': 'community',
                  },
                ],
              },
              headers: {'etag': 'W/"tag-2"'},
            );
          }
          throw const SocketException('offline');
        });

        final catalog = PluginCatalogClient(
          client: client,
          cacheDirectoryProvider: () async => tempDir,
          clock: () => now,
          useCompute: false,
        );

        // First run: no new-since-last-visit.
        final first = await catalog.load();
        expect(first.items.map((i) => i.name), ['alpha']);
        expect(first.newSinceLastVisit, isEmpty);
        expect(first.isStale, isFalse);

        // Advance past 6h TTL -> 304 uses cache.
        now = now.add(const Duration(hours: 7));
        mode = '304';
        final notModified = await catalog.load();
        expect(notModified.fromCache, isTrue);
        expect(notModified.isStale, isFalse);
        expect(notModified.items.map((i) => i.name), ['alpha']);

        // Advance again -> updated payload adds 'beta' -> shows in newSinceLastVisit.
        now = now.add(const Duration(hours: 7));
        mode = 'updated';
        final updated = await catalog.load();
        expect(updated.newSinceLastVisit.map((i) => i.name), ['beta']);

        // Advance again -> offline -> falls back to stale cache.
        now = now.add(const Duration(hours: 7));
        mode = 'offline';
        final offline = await catalog.load();
        expect(offline.isStale, isTrue);
        expect(offline.fromCache, isTrue);
        expect(offline.items.map((i) => i.name), ['alpha', 'beta']);
      },
    );
  });

  group('Category chip rule table', () {
    test('maps every one of the 14 category chips accurately', () {
      expect(
        classifyDiscoverCategories(rawCategories: const ['web']),
        contains(DiscoverCategory.browser),
      );
      expect(
        classifyDiscoverCategories(tags: const ['copywriting']),
        contains(DiscoverCategory.writing),
      );
      expect(
        classifyDiscoverCategories(title: 'Figma Wireframe Helper'),
        contains(DiscoverCategory.design),
      );
      expect(
        classifyDiscoverCategories(
          description: 'Automated pull request code review',
        ),
        contains(DiscoverCategory.coding),
      );
      expect(
        classifyDiscoverCategories(description: 'Search ArXiv academic papers'),
        contains(DiscoverCategory.research),
      );
      expect(
        classifyDiscoverCategories(tags: const ['postgresql']),
        contains(DiscoverCategory.data),
      );
      expect(
        classifyDiscoverCategories(
          description: 'Sync Notion and calendar tasks',
        ),
        contains(DiscoverCategory.productivity),
      );
      expect(
        classifyDiscoverCategories(description: 'Trim video clips with ffmpeg'),
        contains(DiscoverCategory.media),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['voice']),
        contains(DiscoverCategory.voice),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['memory']),
        contains(DiscoverCategory.memory),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['automation']),
        contains(DiscoverCategory.automation),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['models']),
        contains(DiscoverCategory.models),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['platform']),
        contains(DiscoverCategory.messaging),
      );
      expect(
        classifyDiscoverCategories(rawCategories: const ['desktop']),
        contains(DiscoverCategory.desktop),
      );
    });
  });

  group('For-you scoring and hiding', () {
    final cat = [
      DiscoverItem(
        id: 'catalog:browser-a',
        name: 'browser-a',
        title: 'Browser A',
        summary: 'Playwright browser control',
        description: 'Playwright browser control',
        kind: DiscoverKind.tool,
        directory: DiscoverDirectory.hermesCatalogue,
        tier: DiscoverTier.official,
        installRequest: const DiscoverPluginInstallRequest('browser-a'),
        categories: const {DiscoverCategory.browser},
        rawCategories: const ['web'],
        capabilities: const DiscoverCapabilities(providesTools: ['open_tab']),
      ),
      DiscoverItem(
        id: 'catalog:browser-b',
        name: 'browser-b',
        title: 'Browser B',
        summary: 'Playwright screenshot helper',
        description: 'Playwright screenshot helper',
        kind: DiscoverKind.tool,
        directory: DiscoverDirectory.hermesCatalogue,
        tier: DiscoverTier.verified,
        installRequest: const DiscoverPluginInstallRequest('browser-b'),
        categories: const {DiscoverCategory.browser},
        rawCategories: const ['web'],
      ),
      DiscoverItem(
        id: 'catalog:music-c',
        name: 'music-c',
        title: 'Music C',
        summary: 'Audio synth generator',
        description: 'Audio synth generator',
        kind: DiscoverKind.plugin,
        directory: DiscoverDirectory.hermesCatalogue,
        tier: DiscoverTier.community,
        installRequest: const DiscoverPluginInstallRequest('music-c'),
        categories: const {DiscoverCategory.media},
        rawCategories: const ['general'],
      ),
    ];

    test('hides For-you when no installs are known', () {
      final scored = scoreForYouCatalogue(
        catalogue: cat,
        installedPlugins: const [],
        installedSkills: const [],
      );
      expect(scored, isEmpty);
    });

    test(
      'scores overlapping category/keywords and excludes installed items',
      () {
        final scored = scoreForYouCatalogue(
          catalogue: cat,
          installedPlugins: const [
            InstalledPluginInfo(
              name: 'browser-a',
              key: 'browser-a',
              status: 'enabled',
              description: 'Playwright browser control',
            ),
          ],
          installedSkills: const [],
        );
        expect(scored.map((e) => e.name), ['browser-b']);
      },
    );
  });

  group(
    'ClawHub, browse.sh, request headers, failure isolation and search fencing',
    () {
      test(
        'parses ClawHub and browse.sh payloads and checks install identifiers',
        () {
          final clawhub = parseClawHubResponse({
            'items': [
              {
                'ownerHandle': 'alice',
                'slug': 'sql-analyst',
                'displayName': 'SQL Analyst',
                'summary': 'Analyse PostgreSQL tables',
                'tags': {'latest': '2.0.0', 'sql': '1'},
                'stats': {'downloads': 4200, 'stars': 120},
                'createdAt': 1760000000000,
                'latestVersion': {'version': '2.0.0'},
              },
            ],
            'nextCursor': 'cursor-2',
          });
          expect(clawhub.nextCursor, 'cursor-2');
          final ch = clawhub.items.single;
          expect(
            ch.installRequest,
            const DiscoverSkillInstallRequest('clawhub/sql-analyst'),
          );
          expect(ch.stats?.downloads, 4200);
          expect(ch.version, '2.0.0');
          expect(ch.maintainer, 'alice');
          expect(ch.categories, contains(DiscoverCategory.data));

          final browseSh = parseBrowseShResponse({
            'skills': [
              {
                'slug': 'airbnb.com/search-abc123',
                'name': 'airbnb-search',
                'title': 'Airbnb Search',
                'description': 'Search Airbnb listings',
                'hostname': 'airbnb.com',
                'verified': true,
                'installCount': 980,
                'screenshotUrls': [
                  'https://cdn.browse.sh/shot.png',
                  'https://cdn.browse.sh/icon.svg',
                ],
                'sourceUrl':
                    'https://browse.sh/skills/airbnb.com/search-abc123',
              },
              {
                'slug': 'old.com/removed-1',
                'name': 'old-removed',
                'status': 'removed',
                'installCount': 9999,
              },
            ],
          });
          expect(browseSh, hasLength(1));
          final bs = browseSh.single;
          expect(
            bs.installRequest,
            const DiscoverSkillInstallRequest(
              'browse-sh/airbnb.com/search-abc123',
            ),
          );
          expect(bs.tier, DiscoverTier.verified);
          expect(bs.screenshots, ['https://cdn.browse.sh/shot.png']);
          expect(bs.categories, contains(DiscoverCategory.browser));
        },
      );

      test(
        'never sends credentials, cookies or session headers to any directory',
        () async {
          final tempDir = await Directory.systemTemp.createTemp(
            'discover_hdrs_',
          );
          addTearDown(() => tempDir.delete(recursive: true));

          final client = _RecordingClient((req) async {
            // Every header must be strictly from the minimal allowlist.
            final keys = req.headers.keys.map((k) => k.toLowerCase()).toSet();
            expect(keys, isNot(contains('authorization')));
            expect(keys, isNot(contains('cookie')));
            expect(keys, isNot(contains('x-api-key')));
            expect(keys, isNot(contains('x-session-id')));
            expect(keys, isNot(contains('x-device-id')));
            expect(req.headers['User-Agent'], 'Ares');
            if (req.url.host == 'hermes-agent.nousresearch.com') {
              return _jsonResponse({'entries': []});
            }
            if (req.url.host == 'clawhub.ai') {
              return _jsonResponse({'items': []});
            }
            if (req.url.host == 'browse.sh') {
              return _jsonResponse({'skills': []});
            }
            fail('Unexpected host: ${req.url}');
          });

          await PluginCatalogClient(
            client: client,
            cacheDirectoryProvider: () async => tempDir,
            useCompute: false,
          ).load();
          await ClawHubClient(client: client).list(sort: 'downloads');
          await BrowseShClient(client: client).list();
          expect(client.requests, hasLength(3));
        },
      );

      test(
        'isolates directory failures so other sections still load',
        () async {
          SharedPreferences.setMockInitialValues({
            NextGenPreferences.discoverNoticeAcceptedKey: true,
          });
          final prefs = await SharedPreferences.getInstance();
          final tempDir = await Directory.systemTemp.createTemp(
            'discover_iso_',
          );
          addTearDown(() => tempDir.delete(recursive: true));

          final client = _RecordingClient((req) async {
            if (req.url.host == 'clawhub.ai') {
              return http.StreamedResponse(const Stream.empty(), 503);
            }
            if (req.url.host == 'hermes-agent.nousresearch.com') {
              return _jsonResponse({
                'entries': [
                  {
                    'name': 'good-plugin',
                    'description': 'Works fine',
                    'tier': 'official',
                  },
                ],
              });
            }
            if (req.url.host == 'browse.sh') {
              return _jsonResponse({
                'skills': [
                  {
                    'slug': 'site.com/task-1',
                    'name': 'site-task',
                    'description': 'Works fine',
                    'installCount': 50,
                  },
                ],
              });
            }
            return http.StreamedResponse(const Stream.empty(), 404);
          });

          final controller = DiscoverController(
            admin: _noopAdmin(),
            owner: DiscoverOwnerSnapshot.fallback(profile: 'default'),
            initialKindFilter: DiscoverKindFilter.all,
            installRegistry: _MemoryInstallStore(),
            prefs: prefs,
            catalogClient: PluginCatalogClient(
              client: client,
              cacheDirectoryProvider: () async => tempDir,
              useCompute: false,
            ),
            clawHubClient: ClawHubClient(client: client),
            browseShClient: BrowseShClient(client: client),
          );
          addTearDown(controller.dispose);

          await controller.loadAll();
          expect(controller.clawHubPopularState.error, isNotNull);
          expect(controller.officialAndVerifiedPluginItems.map((i) => i.name), [
            'good-plugin',
          ]);
          expect(controller.browseShSkillItems.map((i) => i.name), [
            'site-task',
          ]);
        },
      );

      test(
        'search merges/deduplicates skills and fences stale queries',
        () async {
          // 1. Pure merge & dedupe
          final hubDup = DiscoverItem(
            id: 'hub:clawhub/writer',
            name: 'writer',
            title: 'Writer',
            summary: 'Hub summary',
            description: 'Hub summary',
            kind: DiscoverKind.skill,
            directory: DiscoverDirectory.clawhub,
            tier: DiscoverTier.community,
            installRequest: const DiscoverSkillInstallRequest('clawhub/writer'),
          );
          final clawDup = DiscoverItem(
            id: 'clawhub:writer',
            name: 'writer',
            title: 'Writer Pro',
            summary: 'Detailed summary from ClawHub with stats and metadata.',
            description:
                'Detailed summary from ClawHub with stats and metadata.',
            kind: DiscoverKind.skill,
            directory: DiscoverDirectory.clawhub,
            tier: DiscoverTier.community,
            installRequest: const DiscoverSkillInstallRequest('clawhub/writer'),
            stats: const DiscoverStats(downloads: 500),
          );
          final merged = mergeSkillSearchResults(
            hubResults: [hubDup],
            clawhubResults: [clawDup],
          );
          expect(merged, hasLength(1));
          expect(merged.single.title, 'Writer Pro'); // richer metadata won

          // 2. Stale query fencing in controller
          SharedPreferences.setMockInitialValues({
            NextGenPreferences.discoverNoticeAcceptedKey: true,
          });
          final prefs = await SharedPreferences.getInstance();
          final tempDir = await Directory.systemTemp.createTemp(
            'discover_fence_',
          );
          addTearDown(() => tempDir.delete(recursive: true));

          final slowCompleter = Completer<http.StreamedResponse>();
          final client = _RecordingClient((req) async {
            final q = req.url.queryParameters['search'];
            if (q == 'old') return slowCompleter.future;
            return _jsonResponse({
              'items': [
                {
                  'slug': 'fresh-skill',
                  'displayName': 'Fresh Skill',
                  'summary': 'Matches new',
                },
              ],
            });
          });

          final controller = DiscoverController(
            admin: _noopAdmin(),
            owner: DiscoverOwnerSnapshot.fallback(profile: 'default'),
            initialKindFilter: DiscoverKindFilter.all,
            installRegistry: _MemoryInstallStore(),
            prefs: prefs,
            catalogClient: PluginCatalogClient(
              client: client,
              cacheDirectoryProvider: () async => tempDir,
              useCompute: false,
            ),
            clawHubClient: ClawHubClient(client: client),
            browseShClient: BrowseShClient(client: client),
            searchDebounce: const Duration(milliseconds: 10),
          );
          addTearDown(controller.dispose);

          controller.setQuery('old');
          expect(client.requests, isEmpty, reason: 'Typing is local only');
          final oldSearch = controller.searchExternalSkills();
          controller.setQuery('new');
          await controller.searchExternalSkills();

          expect(
            controller.combinedExternalSkillSearchResults.map((i) => i.name),
            ['fresh-skill'],
          );

          // Now complete the slow 'old' query: it MUST be ignored.
          slowCompleter.complete(
            _jsonResponse({
              'items': [
                {
                  'slug': 'stale-skill',
                  'displayName': 'Stale Skill',
                  'summary': 'Old',
                },
              ],
            }),
          );
          await oldSearch;
          expect(
            controller.combinedExternalSkillSearchResults.map((i) => i.name),
            ['fresh-skill'],
          );
        },
      );

      test('parses skills.manage list map and error 5031 log tail', () {
        final skills = ng_hub.parseInstalledSkillsPayload({
          'skills': {
            'coding': ['git-review', 'pytest-helper'],
            'writing': ['blog-draft'],
          },
        });
        expect(skills.map((s) => s.name), [
          'git-review',
          'pytest-helper',
          'blog-draft',
        ]);

        final rpcErr = JsonRpcError(
          'skills.manage',
          'Not installed: security scan found 2 high-risk pattern(s)',
          code: 5031,
          data: {
            'installed': false,
            'name': 'clawhub/bad',
            'log': 'Running security scan...\nFound suspicious curl | sh',
          },
        );
        final parsed = ng_hub.parseSkillInstallRpcError(rpcErr);
        expect(parsed.status, DiscoverInstallStatus.scanBlocked);
        expect(parsed.lines, [
          'Running security scan...',
          'Found suspicious curl | sh',
        ]);
      });

      test('builds strict CSP HTML5 video player document', () {
        final html = buildDiscoverVideoHtml('https://cdn.example/demo.mp4');
        expect(html, contains('<video controls playsinline'));
        expect(html, contains('media-src https:;'));
        expect(html, contains("script-src 'none'"));
        expect(html, contains('src="https://cdn.example/demo.mp4"'));
      });
    },
  );
}
