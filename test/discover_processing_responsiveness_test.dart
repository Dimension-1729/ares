import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hermes_android/nextgen/ui/discover_page.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _catalogue() => jsonEncode({
  'generated_at': '2026-12-12T00:00:00Z',
  'entries': List.generate(
    3000,
    (i) => {
      'name': 'realistic-$i',
      'title': 'Catalogue integration $i',
      'description': List.filled(
        3,
        'Integrates repository automation, browser research and data workflows. '
        'Supports authenticated tooling, documentation and project operations. ',
      ).join(),
      'repo': 'https://github.com/example/integration-$i',
      'sha': '1111111111111111111111111111111111111111',
      'tier': i.isEven ? 'official' : 'community',
      'category': 'tools',
      'tags': ['integration', 'automation'],
      'capabilities': {
        'provides_tools': ['integration_${i}_run'],
      },
      'screenshots': ['https://example.invalid/screenshot-$i.png'],
    },
  ),
});

class _ObservedAdmin extends CapabilityAdmin {
  _ObservedAdmin({required super.rest, super.rpc});
  PluginCatalogFeed? feed;

  @override
  Future<PluginCatalogFeed> dashboardPluginCatalog({
    CapabilityMaySend? maySend,
  }) async {
    return feed = await super.dashboardPluginCatalog(maySend: maySend);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('gateway catalogue processing yields to the UI event queue', () async {
    final payload = _catalogue();
    final admin = CapabilityAdmin(
      rest: (method, path, {query, body, timeout}) async =>
          CapabilityResponse(200, payload),
    );
    var eventDelivered = false;
    final turn = Timer(Duration.zero, () => eventDelivered = true);
    final watch = Stopwatch()..start();
    var lastTick = 0;
    var maxGap = 0;
    var ticks = 0;
    final heartbeat = Timer.periodic(const Duration(milliseconds: 1), (_) {
      final now = watch.elapsedMilliseconds;
      final gap = now - lastTick;
      if (gap > maxGap) maxGap = gap;
      lastTick = now;
      ticks++;
    });
    final result = await admin.dashboardPluginCatalog();
    watch.stop();
    heartbeat.cancel();
    turn.cancel();
    debugPrint('DISCOVER UI heartbeat ticks=$ticks maxGap=${maxGap}ms');
    expect(ticks, greaterThan(1));
    expect(result.entries.length, 3000);
    // A microtask/async keyword alone does not let Flutter deliver input.
    expect(
      eventDelivered,
      isTrue,
      reason: 'Decoding/validating the large response must yield a UI turn.',
    );
    debugPrint('DISCOVER gateway parse wall=${watch.elapsedMilliseconds}ms');
  });

  test(
    'warm projection invalidation does not reclassify the complete catalogue',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final payload = _catalogue();
      final admin = _ObservedAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            CapabilityResponse(
              200,
              path == 'dashboard/plugins/catalog' ? payload : '[]',
            ),
        rpc: (method, params) async => {'plugins': <Object>[]},
      );
      final controller = DiscoverController(
        admin: admin,
        owner: DiscoverOwnerSnapshot.fallback(gatewayIdentity: admin),
        prefs: prefs,
        cacheDirectoryProvider: () async => null,
      );
      addTearDown(controller.dispose);
      await controller.loadPlugins();
      // Warm Dart's debug-mode JIT before measuring the repeat-entry frame.
      controller.buildPluginItems();
      controller.setQuery('');
      controller.setFilter(DiscoverFilterMode.available);
      final watch = Stopwatch()..start();
      final entries = controller.buildPluginItems();
      watch.stop();
      debugPrint(
        'DISCOVER first projection=${watch.elapsedMilliseconds}ms rows=${entries.length}',
      );
      expect(entries.length, 3000);
      for (var i = 0; i < entries.length; i++) {
        expect(
          identical(
            entries[i].topicCategories,
            admin.feed!.entries[i].topicCategories,
          ),
          isTrue,
          reason:
              'A rebuild must reuse the prepared classification, not rescan it.',
        );
      }
      final categories = controller.availablePluginCategories;
      expect(
        identical(categories, controller.availablePluginCategories),
        isTrue,
      );
      controller.setQuery('realistic-2999');
      expect(controller.buildPluginItems().single.name, 'realistic-2999');
    },
  );
  test(
    'prepared empty categories stay empty instead of repeating classification',
    () {
      const item = DiscoverPluginItem(
        name: 'empty-prepared',
        title: 'Empty',
        tier: 'community',
        category: 'general',
        description: 'Browser automation',
        topicCategories: {},
      );
      expect(item.effectiveTopicCategories, isEmpty);
    },
  );

  test('large held response cannot publish after owner A to B to A', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final held = Completer<CapabilityResponse>();
    final started = Completer<void>();
    final payload = _catalogue();
    final admin = CapabilityAdmin(
      rest: (method, path, {query, body, timeout}) {
        if (!started.isCompleted) started.complete();
        return held.future;
      },
    );
    final replacement = CapabilityAdmin(
      rest: (method, path, {query, body, timeout}) async =>
          const CapabilityResponse(200, '{"entries":[]}'),
      rpc: (method, params) async => {'plugins': <Object>[]},
    );
    final identity = Object();
    DiscoverOwnerSnapshot owner(String profile) =>
        DiscoverOwnerSnapshot.fromConnection(
          SavedConnection(
            id: 'processing-fixture',
            label: 'Fixture',
            host: 'example.invalid',
            port: 8642,
            apiKey: 'fixture-not-secret',
            gatewayProfile: profile,
          ),
          gatewayIdentity: identity,
        );
    final a = owner('a');
    final controller = DiscoverController(
      admin: admin,
      owner: a,
      prefs: prefs,
      initialKindFilter: DiscoverKindFilter.plugins,
      cacheMetadata: true,
      cacheDirectoryProvider: () async => null,
    );
    addTearDown(controller.dispose);
    final loading = controller.loadPluginsCatalogue();
    await started.future;
    controller.updateBinding(admin: replacement, nextOwner: owner('b'));
    controller.updateBinding(admin: replacement, nextOwner: a);
    held.complete(CapabilityResponse(200, payload));
    await loading;
    await controller.loadInitial();
    expect(controller.owner.profile, 'a');
    expect(controller.buildPluginItems(), isEmpty);
    final reopened = DiscoverController(
      admin: replacement,
      owner: a,
      prefs: prefs,
      initialKindFilter: DiscoverKindFilter.plugins,
      cacheMetadata: true,
      cacheDirectoryProvider: () async => null,
    );
    addTearDown(reopened.dispose);
    expect(reopened.buildPluginItems(), isEmpty);
    DiscoverController.clearCatalogueMemoryCache();
  });
  testWidgets('NextGen back stays actionable during large gateway processing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final payload = _catalogue();
    final held = Completer<CapabilityResponse>();
    var requests = 0;
    final admin = CapabilityAdmin(
      rest: (method, path, {query, body, timeout}) async {
        if (path == 'dashboard/plugins/catalog') {
          requests++;
          return held.future;
        }
        return const CapabilityResponse(200, '[]');
      },
      rpc: (method, params) async => {'plugins': <Object>[]},
    );
    final controller = DiscoverController(
      admin: admin,
      owner: DiscoverOwnerSnapshot.fallback(gatewayIdentity: admin),
      prefs: prefs,
      initialKindFilter: DiscoverKindFilter.plugins,
      cacheDirectoryProvider: () async => null,
    );
    var disposed = false;
    addTearDown(() {
      if (!disposed) controller.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NgDiscoverPage(
                    controller: controller,
                    initialKindFilter: DiscoverKindFilter.plugins,
                  ),
                ),
              ),
              child: const Text('Open processing Discover'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open processing Discover'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final finishing = controller.loadInitial();
    expect(requests, 1);
    await tester.runAsync(() async {
      held.complete(CapabilityResponse(200, payload));
      await Future<void>.delayed(Duration.zero);
    });
    expect(controller.pluginsCatalogueStatus, DiscoverLoadStatus.loading);
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Open processing Discover'), findsOneWidget);
    controller.dispose();
    disposed = true;
    var finished = false;
    unawaited(finishing.whenComplete(() => finished = true));
    final join = Stopwatch()..start();
    while (!finished && join.elapsed.inSeconds < 10) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    expect(
      finished,
      isTrue,
      reason: 'Join the real worker after route disposal.',
    );
    expect(
      controller.buildPluginItems(),
      isEmpty,
      reason: 'A disposed route owner must not accept the held catalogue.',
    );
    await tester.pumpWidget(const SizedBox());
  });
}
