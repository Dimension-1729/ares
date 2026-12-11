part of 'discover_controller.dart';

// Keep the inline fast path bounded by total input, not just row count.
bool _gatewayCatalogueNeedsIsolate(PluginCatalogFeed feed) {
  var size = 0;
  for (final e in feed.entries) {
    for (final value in [
      e.name,
      e.title,
      e.description,
      e.repo,
      e.sha,
      e.subdir,
      e.tier,
      e.category,
      e.maintainer,
      e.version,
      e.requiresHermes,
      e.docsUrl,
      e.imageUrl ?? '',
      ...e.platforms,
      ...e.tags,
      ...e.screenshots,
      ...e.videoUrls,
      ...e.knownIssues,
      ...e.providesTools,
      ...e.providesHooks,
      ...e.providesMiddleware,
      ...e.requiresEnv,
    ]) {
      size += value.length + 32;
      if (size >= 32768) return true;
    }
  }
  for (final e in feed.removed) {
    size +=
        e.name.length + e.repo.length + e.reason.length + e.date.length + 128;
    if (size >= 32768) return true;
  }
  return false;
}

// Isolate input contains display-safe catalogue data only, no gateway owner.
String _encodeGatewayCatalogue(PluginCatalogFeed feed) {
  return jsonEncode({
    if (feed.generatedAt != null) 'generated_at': feed.generatedAt,
    'removed': [
      for (final r in feed.removed)
        {'name': r.name, 'repo': r.repo, 'reason': r.reason, 'date': r.date},
    ],
    'entries': [
      for (final e in feed.entries)
        {
          'name': e.name,
          'title': e.title,
          'description': e.description,
          'repo': e.repo,
          'sha': e.sha,
          'subdir': e.subdir,
          'tier': e.tier,
          'category': e.category,
          'maintainer': e.maintainer,
          'version': e.version,
          'requires_hermes': e.requiresHermes,
          'docs_url': e.docsUrl,
          'platforms': e.platforms,
          'tags': e.tags,
          if (e.imageUrl != null) 'image': e.imageUrl,
          if (e.screenshots.isNotEmpty) 'screenshots': e.screenshots,
          if (e.videoUrls.isNotEmpty) 'videos': e.videoUrls,
          'known_issues': e.knownIssues,
          'capabilities': {
            'provides_tools': e.providesTools,
            'provides_hooks': e.providesHooks,
            'provides_middleware': e.providesMiddleware,
            'requires_env': e.requiresEnv,
          },
        },
    ],
  });
}
