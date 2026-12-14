import 'dart:async';
import 'dart:convert';
import 'support/discover_cache_capture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';

class _Rig {
  _Rig(
    this.prefs, {
    SavedConnection? connection,
    Object? identity,
    this.kind = DiscoverKindFilter.plugins,
    this.entries = 20,
    this.publicSources = false,
  }) {
    this.connection =
        connection ??
        SavedConnection(
          id: 'cache-fixture',
          label: 'Cache fixture',
          host: 'fixture.invalid',
          port: 8642,
          apiKey: 'not-a-real-key',
          gatewayProfile: 'work',
        );
    this.identity = identity ?? Object();
    owner = DiscoverOwnerSnapshot.fromConnection(
      this.connection,
      gatewayIdentity: this.identity,
    );
    directoryHttp = MockClient((request) async {
      publicRequests++;
      return http.Response(
        request.url.host == 'browse.sh' ? '{"skills":[]}' : '{"items":[]}',
        200,
      );
    });
    clawHub = ClawHubClient(client: directoryHttp);
    browse = BrowseShClient(client: directoryHttp);
    addTearDown(directoryHttp.close);
    admin = CapabilityAdmin(
      profile: owner.profile,
      rest: (method, path, {query, body, timeout}) async {
        requests.add('$method $path');
        if (path == 'dashboard/plugins/catalog') {
          final version = generation;
          final failure = catalogueFailure;
          final pending = hold;
          if (pending != null) await pending.future;
          if (failure != null) {
            return CapabilityResponse(failure, '{"detail":"fixture failure"}');
          }
          return CapabilityResponse(
            200,
            jsonEncode({
              'entries': List.generate(
                entries,
                (i) => {
                  'name': 'cached-$i',
                  'title': 'Cached plugin $i · v$version',
                  'tags': ['catalogue'],
                  'description': 'Synthetic warm catalogue fixture',
                  'repo': 'https://example.invalid/plugin',
                  'sha': '1111111111111111111111111111111111111111',
                  'tier': 'community',
                  'category': 'tools',
                },
              ),
            }),
          );
        }
        if (path == 'skills/toggle') return const CapabilityResponse(200, '{}');
        if (path == 'skills/hub/updates') {
          if (skillCheckFailure != null) {
            return CapabilityResponse(
              skillCheckFailure!,
              '{"detail":"Update check failed"}',
            );
          }
          return const CapabilityResponse(200, '{"updates":[]}');
        }
        if (path == 'skills') {
          return const CapabilityResponse(
            200,
            '[{"name":"fixture-skill","description":"Fixture skill","enabled":true}]',
          );
        }
        if (path == 'skills/hub/official') {
          return const CapabilityResponse(200, '{"skills":[]}');
        }
        if (path == 'skills/hub/sources') {
          return const CapabilityResponse(200, '{"sources":[],"featured":[]}');
        }
        throw StateError('Unexpected fixture metadata read');
      },
      rpc: (method, params) async {
        requests.add('$method ${params['action']}');
        expect(['list', 'check', 'toggle'], contains(params['action']));
        if (params['action'] == 'check') {
          if (checkHold != null) return checkHold!.future;
          return {
            'check_results': [
              {'name': 'cached-0', 'update_available': false},
            ],
          };
        }
        if (params['action'] == 'toggle') {
          return {'ok': true, 'name': 'cached-0', 'unchanged': false};
        }
        return {'plugins': <Object>[]};
      },
    );
  }
  final SharedPreferences prefs;
  final DiscoverKindFilter kind;
  final int entries;
  final bool publicSources;
  late final http.Client directoryHttp;
  late final ClawHubClient clawHub;
  late final BrowseShClient browse;
  int publicRequests = 0;
  late final SavedConnection connection;
  late final Object identity;
  late final DiscoverOwnerSnapshot owner;
  DateTime now = DateTime.utc(2026, 12, 11);
  DateTime clock() => now;
  int generation = 0;
  int? catalogueFailure;
  int? skillCheckFailure;
  Completer<Map<String, dynamic>>? checkHold;
  final captureKey = GlobalKey();

  late final CapabilityAdmin admin;
  final requests = <String>[];
  Completer<void>? hold;
}

Widget _navigation(_Rig rig) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        key: const Key('open-discover'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RepaintBoundary(
              key: rig.captureKey,
              child: Scaffold(
                appBar: AppBar(title: const Text('Fixture Discover')),
                body: DiscoverCatalogueView(
                  admin: rig.admin,
                  owner: rig.owner,
                  prefs: rig.prefs,
                  initialKindFilter: rig.kind,
                  cacheClock: rig.clock,
                  clawHubClient: rig.publicSources ? rig.clawHub : null,
                  browseShClient: rig.publicSources ? rig.browse : null,
                ),
              ),
            ),
          ),
        ),
        child: const Text('Open fixture Discover'),
      ),
    ),
  ),
);
DiscoverController _controller(_Rig rig, {bool connected = true}) =>
    DiscoverController(
      admin: rig.admin,
      owner: rig.owner,
      prefs: rig.prefs,
      initialKindFilter: rig.kind,
      cacheMetadata: true,
      cacheClock: rig.clock,
      cacheDirectoryProvider: () async => null,
      isGatewayConnected: connected,
      clawHubClient: rig.publicSources ? rig.clawHub : null,
      browseShClient: rig.publicSources ? rig.browse : null,
    );

void main() {
  setUpAll(() async {
    HermesSignInVault.resetForTesting();
    await loadResponsiveCaptureFonts();
  });
  setUp(() {
    DiscoverController.clearCatalogueMemoryCache();
    SharedPreferences.setMockInitialValues({});
    nextGenDiscoverNoticeAccepted.value = false;
  });
  test(
    'fresh TTL, forced refresh and expired refresh use only needed reads',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      final count = rig.requests.length;
      final warm = _controller(rig);
      expect(warm.hasCachedMetadata, isTrue);
      expect(warm.buildPluginItems().length, 20);
      await warm.loadInitial();
      expect(rig.requests.length, count);
      rig.generation = 1;
      await warm.refreshCatalogue();
      expect(rig.requests.length, greaterThan(count));
      expect(warm.buildPluginItems().first.title, contains('v1'));
      warm.dispose();
      rig.now = rig.now.add(const Duration(minutes: 6));
      final stale = _controller(rig);
      expect(stale.buildPluginItems().first.title, contains('v1'));
      expect(stale.catalogueActionsEnabled, isFalse);
      rig.generation = 2;
      final beforeExpired = rig.requests.length;
      await stale.loadInitial();
      expect(rig.requests.length - beforeExpired, 2);
      expect(stale.catalogueActionsEnabled, isTrue);
      expect(stale.buildPluginItems().first.title, contains('v2'));
      stale.dispose();
    },
  );

  test(
    'failed refresh never overwrites last good data or grants stale mutation authority',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      rig.now = rig.now.add(const Duration(minutes: 6));
      rig.generation = 1;
      rig.catalogueFailure = 503;
      final failed = _controller(rig);
      expect(failed.buildPluginItems().first.title, contains('v0'));
      await failed.loadInitial();
      expect(failed.buildPluginItems().first.title, contains('v0'));
      expect(failed.catalogueActionsEnabled, isFalse);
      expect(
        failed.pluginManagementEnabled,
        isTrue,
        reason:
            'Fresh installed metadata remains manageable when upstream catalogue fails',
      );
      final beforeUpdate = rig.requests.length;
      await failed.updatePlugin(failed.buildPluginItems().first);
      expect(rig.requests.length, beforeUpdate);
      failed.dispose();
      final again = _controller(rig);
      expect(again.buildPluginItems().first.title, contains('v0'));
      expect(again.pluginUpdatesChecked, isFalse);
      expect(
        again.pluginUpdatesError,
        isNull,
        reason: 'Errors themselves are not stored in snapshots',
      );
      rig.catalogueFailure = null;
      await again.loadInitial();
      expect(again.buildPluginItems().first.title, contains('v1'));
      expect(again.catalogueActionsEnabled, isTrue);
      again.dispose();
    },
  );

  test(
    'pending reads coalesce across controller disposal and manual refresh',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      rig.hold = Completer<void>();
      final first = _controller(rig);
      final loadingFirst = first.loadInitial();
      await Future<void>.delayed(Duration.zero);
      expect(
        rig.requests.where((r) => r.contains('plugins/catalog')).length,
        1,
      );
      first.dispose();
      final next = _controller(rig);
      final loadingNext = next.loadInitial();
      final manual = next.refreshCatalogue();
      await Future<void>.delayed(Duration.zero);
      expect(
        rig.requests.where((r) => r.contains('plugins/catalog')).length,
        1,
      );
      rig.hold!.complete();
      await Future.wait([loadingFirst, loadingNext, manual]);
      expect(next.buildPluginItems().length, 20);
      expect(DiscoverController.catalogueMemoryStatistics['pending'], 0);
      next.dispose();
    },
  );

  test(
    'credential, profile, gateway identity and account epochs never share installed snapshots',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final a = _Rig(prefs);
      final first = _controller(a);
      await first.loadInitial();
      first.dispose();
      for (final variant in [
        _Rig(
          prefs,
          connection: a.connection.copyWith(apiKey: 'different-fixture-key'),
          identity: a.identity,
        ),
        _Rig(
          prefs,
          connection: a.connection.copyWith(gatewayProfile: 'other'),
          identity: a.identity,
        ),
        _Rig(prefs, connection: a.connection, identity: Object()),
      ]) {
        final separate = _controller(variant);
        expect(separate.hasCachedMetadata, isFalse);
        expect(separate.buildPluginItems(), isEmpty);
        await separate.loadInitial();
        expect(variant.requests.length, greaterThan(0));
        separate.dispose();
      }
      final lease = ConnectionMutationBarrier.begin([a.connection.id]);
      lease.release();
      final rebound = _Rig(
        prefs,
        connection: a.connection,
        identity: a.identity,
      );
      final fresh = _controller(rebound);
      expect(fresh.hasCachedMetadata, isFalse);
      await fresh.loadInitial();
      expect(rebound.requests.length, greaterThan(0));
      fresh.dispose();
    },
  );

  test('late pre-mutation responses cannot poison a new epoch', () async {
    final prefs = await SharedPreferences.getInstance();
    final a = _Rig(prefs);
    a.hold = Completer<void>();
    final old = _controller(a);
    final oldLoad = old.loadInitial();
    await Future<void>.delayed(Duration.zero);
    final lease = ConnectionMutationBarrier.begin([a.connection.id]);
    lease.release();
    final b = _Rig(prefs, connection: a.connection, identity: a.identity);
    b.generation = 1;
    final current = _controller(b);
    await current.loadInitial();
    current.dispose();
    a.hold!.complete();
    await oldLoad;
    old.dispose();
    final warm = _controller(b);
    expect(warm.buildPluginItems().first.title, contains('v1'));
    final requests = b.requests.length;
    await warm.loadInitial();
    expect(b.requests.length, requests);
    warm.dispose();
  });

  test(
    'metadata-only cache is deeply immutable and does not retain errors or check success',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final first = _controller(rig);
      await first.loadInitial();
      await first.checkPluginUpdates();
      expect(first.pluginUpdatesChecked, isTrue);
      first.buildPluginItems().first.tags.add('not-in-snapshot');
      first.dispose();
      final second = _controller(rig);
      expect(
        second.buildPluginItems().first.tags,
        isNot(contains('not-in-snapshot')),
      );
      expect(
        () => second.buildPluginItems().first.tags.add('x'),
        throwsUnsupportedError,
      );
      expect(second.pluginUpdatesChecked, isFalse);
      expect(second.pluginCheckRows, isEmpty);
      second.dispose();
    },
  );

  test(
    'mutations invalidate the affected sections and fresh checks are cleared by forced metadata refresh',
    () async {
      final rig = _Rig(
        await SharedPreferences.getInstance(),
        kind: DiscoverKindFilter.all,
      );
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      await rig.admin.setSkillEnabled('fixture-skill', false);
      final before = rig.requests.length;
      final again = _controller(rig);
      await again.loadInitial();
      final refreshed = rig.requests.skip(before).toList();
      expect(refreshed.where((r) => r.startsWith('GET skills')).length, 3);
      expect(refreshed.any((r) => r.startsWith('plugins.manage')), isFalse);
      await again.checkSkillUpdates();
      expect(again.skillUpdatesChecked, isTrue);
      await again.refreshCatalogue();
      expect(again.skillUpdatesChecked, isFalse);
      again.dispose();
    },
  );

  test(
    'same-owner disconnect retains safe content without HTTP or writable controls',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      final before = rig.requests.length;
      final offline = _controller(rig, connected: false);
      await offline.loadInitial();
      expect(offline.buildPluginItems().length, 20);
      expect(offline.catalogueActionsEnabled, isFalse);
      await offline.refreshCatalogue();
      expect(rig.requests.length, before);
      offline.dispose();
    },
  );

  test(
    'public consent snapshot is fresh on reopen and purged on revoke',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await NextGenPreferences.setDiscoverNoticeAccepted(prefs, true);
      final rig = _Rig(
        prefs,
        kind: DiscoverKindFilter.all,
        publicSources: true,
      );
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      expect(rig.publicRequests, greaterThan(0));
      final publicBefore = rig.publicRequests;
      final metadataBefore = rig.requests.length;
      final warm = _controller(rig);
      await warm.loadInitial();
      expect(rig.requests.length, metadataBefore);
      expect(rig.publicRequests, publicBefore);
      await warm.revokeNotice();
      warm.dispose();
      final revoked = _controller(rig);
      await revoked.loadInitial();
      expect(revoked.clawHubPopularState.items, isEmpty);
      expect(revoked.noticeAccepted, isFalse);
      expect(rig.publicRequests, publicBefore);
      revoked.dispose();
    },
  );

  test(
    'gateway mutation and reconnect streams invalidate cached metadata without retaining a controller',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final changes = StreamController<String>.broadcast(sync: true);
      final reconnects = StreamController<void>.broadcast(sync: true);
      DiscoverController.observeCatalogueChanges(
        rig.identity,
        changes.stream,
        reconnects.stream,
      );
      final first = _controller(rig);
      await first.loadInitial();
      first.dispose();
      changes.add('skills.changed');
      final before = rig.requests.length;
      final next = _controller(rig);
      expect(next.buildPluginItems().length, 20);
      await next.loadInitial();
      next.dispose();
      expect(rig.requests.length, greaterThan(before));
      reconnects.add(null);
      final again = _controller(rig);
      expect(again.catalogueActionsEnabled, isFalse);
      again.dispose();
      await changes.close();
      await reconnects.close();
    },
  );

  test(
    'logout removes all snapshots and an old pending callback cannot recreate one',
    () async {
      final prefs = await SharedPreferences.getInstance();
      const url = 'http://fixture.invalid:8642';
      await HermesSignInVault.instance.setSession(
        url,
        const NativeSession(
          accessToken: 'fixture-only',
          refreshToken: 'fixture-only-refresh',
          provider: 'fixture',
          userId: 'fixture-user',
        ),
      );
      final rig = _Rig(prefs);
      rig.hold = Completer<void>();
      final old = _controller(rig);
      final pending = old.loadInitial();
      await Future<void>.delayed(Duration.zero);
      await HermesSignInVault.instance.setSession(url, null);
      expect(DiscoverController.catalogueMemoryStatistics['owners'], 0);
      rig.hold!.complete();
      await pending;
      old.dispose();
      expect(DiscoverController.catalogueMemoryStatistics['owners'], 0);
      expect(DiscoverController.catalogueMemoryStatistics['pending'], 0);
    },
  );

  test(
    'bounded LRU evicts an old owner rather than truncating content',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final rigs = <_Rig>[];
      for (var i = 0; i < 5; i++) {
        final rig = _Rig(prefs);
        rigs.add(rig);
        final controller = _controller(rig);
        await controller.loadInitial();
        controller.dispose();
      }
      expect(
        DiscoverController.catalogueMemoryStatistics['owners'],
        lessThanOrEqualTo(4),
      );
      final before = rigs.first.requests.length;
      final old = _controller(rigs.first);
      await old.loadInitial();
      old.dispose();
      expect(rigs.first.requests.length, greaterThan(before));
    },
  );

  test(
    'literal backend HTTP 502 is an error, never an empty successful check, and Retry recovers',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final c = _controller(rig);
      await c.loadInitial();
      rig.skillCheckFailure = 502;
      await c.checkSkillUpdates();
      expect(c.skillUpdatesChecked, isFalse);
      expect(c.checkingSkillUpdates, isFalse);
      expect(c.skillUpdatesError, contains('HTTP 502'));
      rig.skillCheckFailure = null;
      await c.checkSkillUpdates();
      expect(c.skillUpdatesChecked, isTrue);
      expect(c.skillUpdatesError, isNull);
      c.dispose();
    },
  );

  test('manual metadata refresh fences an older held update check', () async {
    final rig = _Rig(await SharedPreferences.getInstance());
    final c = _controller(rig);
    await c.loadInitial();
    rig.checkHold = Completer<Map<String, dynamic>>();
    final pending = c.checkPluginUpdates();
    await Future<void>.delayed(Duration.zero);
    await c.refreshCatalogue();
    rig.checkHold!.complete({
      'check_results': [
        {'name': 'cached-0', 'update_available': true},
      ],
    });
    await pending;
    expect(c.pluginUpdatesChecked, isFalse);
    expect(c.checkingPluginUpdates, isFalse);
    expect(c.pluginCheckRows, isEmpty);
    c.dispose();
  });

  test(
    'active same-principal auth renewal can rebind and refetch without restoring revoked data',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final c = _controller(rig);
      await c.loadInitial();
      DiscoverController.clearCatalogueMemoryCache();
      expect(c.hasCachedMetadata, isFalse);
      await c.refreshCatalogue();
      expect(c.buildPluginItems(), isNotEmpty);
      expect(c.catalogueActionsEnabled, isTrue);
      c.dispose();
    },
  );

  testWidgets(
    'owned route reentry paints warm content and performs zero fresh metadata requests',
    (tester) async {
      final rig = _Rig(await SharedPreferences.getInstance(), entries: 2000);
      await tester.pumpWidget(_navigation(rig));
      await tester.tap(find.byKey(const Key('open-discover')));
      await tester.pump();
      // Real compute isolates are not driven by Flutter's fake clock. Join
      // semantic readiness through real I/O turns rather than pumpAndSettle.
      final ready = find.byKey(const Key('discover-plugin-card-cached-0'));
      final deadline = Stopwatch()..start();
      while (ready.evaluate().isEmpty && deadline.elapsed.inSeconds < 20) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(rig.requests.length, greaterThan(0));
      expect(
        find.byKey(const Key('discover-plugin-card-cached-0')),
        findsOneWidget,
      );
      await captureCacheWidget(tester, rig.captureKey, 'cold-loaded-2000');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      final before = rig.requests.length;
      rig.hold = Completer<void>();
      addTearDown(() {
        if (!rig.hold!.isCompleted) rig.hold!.complete();
      });
      debugPrint(
        'CACHE after first route: ${DiscoverController.catalogueMemoryStatistics}',
      );
      await tester.tap(find.byKey(const Key('open-discover')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        find.byKey(const Key('discover-plugin-card-cached-0')),
        findsOneWidget,
        reason: 'Cached metadata must be restored before the opening frame',
      );
      await tester.pumpAndSettle();
      expect(
        rig.requests.length,
        before,
        reason: 'Fresh reopen must not refetch inventory or catalogues',
      );
      expect(
        find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'discover-plugin-card-',
                  ),
            )
            .evaluate()
            .length,
        lessThan(30),
      );
      await captureCacheWidget(tester, rig.captureKey, 'warm-reopen-2000');
    },
  );
}
