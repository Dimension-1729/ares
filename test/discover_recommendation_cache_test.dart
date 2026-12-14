import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CountingTags extends ListBase<String> {
  int reads = 0;
  @override
  int get length => 1;
  @override
  set length(int value) => throw UnsupportedError('immutable');
  @override
  String operator [](int index) {
    RangeError.checkValidIndex(index, this);
    reads++;
    return 'coding';
  }

  @override
  void operator []=(int index, String value) =>
      throw UnsupportedError('immutable');
}

class _PreparedAdmin extends CapabilityAdmin {
  _PreparedAdmin(this.tags)
    : super(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(200, '[]'),
        rpc: (method, params) async => {
          'plugins': [
            {'name': 'coding-installed', 'status': 'enabled', 'enabled': true},
          ],
        },
      );
  final _CountingTags tags;
  @override
  Future<PluginCatalogFeed> dashboardPluginCatalog({
    CapabilityMaySend? maySend,
  }) async => PluginCatalogFeed(
    fromGateway: true,
    entries: [
      for (final name in ['coding-installed', 'coding-recommended'])
        PluginCatalogEntry(
          name: name,
          title: name,
          description: 'Coding workflow',
          repo: 'https://example.invalid/repo',
          sha: '1' * 40,
          tier: 'official',
          category: 'coding',
          tags: tags,
          topicCategories: const {DiscoverTopicCategory.coding},
        ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'For-you ranking is reused for presentation and renewed for inventory',
    () async {
      SharedPreferences.setMockInitialValues({});
      final tags = _CountingTags();
      final admin = _PreparedAdmin(tags);
      final controller = DiscoverController(
        admin: admin,
        owner: DiscoverOwnerSnapshot.fallback(gatewayIdentity: admin),
        prefs: await SharedPreferences.getInstance(),
        cacheDirectoryProvider: () async => null,
      );
      addTearDown(controller.dispose);
      await controller.loadPlugins();
      expect(
        controller.forYouRecommendations.pluginsAndTools.single.name,
        'coding-recommended',
      );
      final initialReads = tags.reads;
      expect(initialReads, greaterThan(0));
      controller.setFilter(DiscoverFilterMode.available);
      expect(
        controller.forYouRecommendations.pluginsAndTools.single.name,
        'coding-recommended',
      );
      controller.setFilter(DiscoverFilterMode.installed);
      expect(controller.forYouRecommendations.pluginsAndTools, isEmpty);
      controller.setFilter(DiscoverFilterMode.available);
      expect(
        controller.forYouRecommendations.pluginsAndTools.single.name,
        'coding-recommended',
      );
      expect(
        tags.reads,
        initialReads,
        reason:
            'Rebuild/filter must not retokenize and sort the whole catalogue.',
      );
      controller.setQuery('');
      await controller.loadPluginsInventory();
      expect(
        controller.forYouRecommendations.pluginsAndTools.single.name,
        'coding-recommended',
      );
      expect(
        tags.reads,
        greaterThan(initialReads),
        reason:
            'A fresh inventory must invalidate the ranking input authority.',
      );
    },
  );
}
