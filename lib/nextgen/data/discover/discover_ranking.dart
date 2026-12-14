// Pure filtering, search merging/deduplication, and For-You scoring helpers.
import 'discover_categories.dart';
import 'discover_models.dart';

/// True when [item] passes the active kind and category chip filters.
bool matchesDiscoverFilter(
  DiscoverItem item, {
  DiscoverKind? kind,
  Set<DiscoverCategory> categories = const {},
}) {
  if (kind != null && item.kind != kind) return false;
  if (categories.isNotEmpty && !categories.any(item.categories.contains)) {
    return false;
  }
  return true;
}

/// Local search across the cached plugin catalogue (or browse.sh):
/// every whitespace-separated word in [query] must match across name, title,
/// description, summary, maintainer, tags or declared tools.
List<DiscoverItem> filterDiscoverItemsLocally(
  List<DiscoverItem> items,
  String query,
) {
  final words = _queryWords(query);
  if (words.isEmpty) return items;
  final matches = <DiscoverItem>[];
  for (final item in items) {
    final haystack = [
      item.name,
      item.title,
      item.summary,
      item.description,
      item.maintainer ?? '',
      ...item.tags,
      ...item.rawCategories,
      ...item.capabilities.providesTools,
    ].join(' ').toLowerCase();
    if (words.every(haystack.contains)) {
      matches.add(item);
    }
  }
  return matches;
}

/// Normalised install-identifier key for de-duplicating skills across
/// Hermes Hub, ClawHub and browse.sh.
String canonicalSkillKey(DiscoverItem item) {
  final req = item.installRequest;
  if (req is DiscoverSkillInstallRequest) {
    final raw = req.identifier.trim().toLowerCase();
    if (item.directory == DiscoverDirectory.clawhub &&
        !raw.startsWith('clawhub/')) {
      return 'clawhub/$raw';
    }
    if (item.directory == DiscoverDirectory.browseSh &&
        !raw.startsWith('browse-sh/')) {
      return 'browse-sh/$raw';
    }
    return raw;
  }
  return item.id.toLowerCase();
}

int _tierRank(DiscoverTier tier) => switch (tier) {
  DiscoverTier.official => 3,
  DiscoverTier.verified => 2,
  DiscoverTier.community => 1,
  DiscoverTier.unknown => 0,
};

int _richnessScore(DiscoverItem item) =>
    (item.imageUrl != null ? 4 : 0) +
    (item.stats != null ? 3 : 0) +
    (item.description.length > 40 ? 2 : 0) +
    (item.docsUrl != null ? 1 : 0);

/// Merges skill search results from Hermes Hub, ClawHub and browse.sh,
/// de-duplicating by canonical install identifier (preferring higher trust,
/// then richer metadata).
List<DiscoverItem> mergeSkillSearchResults({
  List<DiscoverItem> hubResults = const [],
  List<DiscoverItem> clawhubResults = const [],
  List<DiscoverItem> browseShResults = const [],
}) {
  final byKey = <String, DiscoverItem>{};
  final order = <String>[];

  void absorb(List<DiscoverItem> list) {
    for (final item in list) {
      final key = canonicalSkillKey(item);
      final existing = byKey[key];
      if (existing == null) {
        byKey[key] = item;
        order.add(key);
        continue;
      }
      final newRank = _tierRank(item.tier);
      final oldRank = _tierRank(existing.tier);
      if (newRank > oldRank ||
          (newRank == oldRank &&
              _richnessScore(item) > _richnessScore(existing))) {
        byKey[key] = item;
      }
    }
  }

  absorb(hubResults);
  absorb(clawhubResults);
  absorb(browseShResults);
  return [for (final key in order) byKey[key]!];
}

/// Checks whether [item] is already installed on the connected Hermes.
bool isDiscoverItemInstalled(
  DiscoverItem item, {
  required Set<String> installedPluginNames,
  required Set<String> installedSkillNames,
}) {
  final req = item.installRequest;
  if (req is DiscoverPluginInstallRequest) {
    return installedPluginNames.contains(req.catalogName.toLowerCase()) ||
        installedPluginNames.contains(item.name.toLowerCase());
  }
  if (req is DiscoverSkillInstallRequest) {
    final ident = req.identifier.toLowerCase();
    final leaf = ident.contains('/') ? ident.split('/').last : ident;
    return installedSkillNames.contains(item.name.toLowerCase()) ||
        installedSkillNames.contains(ident) ||
        installedSkillNames.contains(leaf);
  }
  return false;
}

const _stopWords = <String>{
  'the',
  'and',
  'for',
  'with',
  'from',
  'that',
  'this',
  'into',
  'your',
  'using',
  'used',
  'hermes',
  'plugin',
  'plugins',
  'skill',
  'skills',
  'tool',
  'tools',
  'agent',
  'server',
  'client',
  'general',
  'default',
  'official',
  'community',
  'enable',
  'enabled',
  'disabled',
  'install',
  'support',
  'provides',
  'allows',
};

/// Scores uninstalled catalogue entries against the user's installed plugins
/// and skills by shared category, capability and keyword overlap.
/// Returns an empty list when no installed plugins or skills are known.
List<DiscoverItem> scoreForYouCatalogue({
  required List<DiscoverItem> catalogue,
  required List<InstalledPluginInfo> installedPlugins,
  required List<InstalledSkillInfo> installedSkills,
  int limit = 20,
}) {
  if (installedPlugins.isEmpty && installedSkills.isEmpty) {
    return const [];
  }

  final installedPluginNames = <String>{
    for (final p in installedPlugins) ...[
      if (p.name.isNotEmpty) p.name.toLowerCase(),
      if (p.catalogName != null && p.catalogName!.isNotEmpty)
        p.catalogName!.toLowerCase(),
    ],
  };
  final installedSkillNames = <String>{
    for (final s in installedSkills)
      if (s.name.isNotEmpty) s.name.toLowerCase(),
  };

  final profileCategories = <DiscoverCategory>{};
  final profileRawCategories = <String>{};
  final profileKeywords = <String>{};
  final profileTools = <String>{};

  for (final item in catalogue) {
    if (installedPluginNames.contains(item.name.toLowerCase())) {
      profileCategories.addAll(item.categories);
      profileRawCategories.addAll(item.rawCategories);
      profileTools.addAll(
        item.capabilities.providesTools.map((t) => t.toLowerCase()),
      );
      profileKeywords.addAll(_extractTokens(item.title));
      profileKeywords.addAll(_extractTokens(item.description));
      profileKeywords.addAll(item.tags.map((t) => t.toLowerCase()));
    }
  }

  for (final p in installedPlugins) {
    profileKeywords.addAll(_extractTokens(p.name));
    profileKeywords.addAll(_extractTokens(p.description));
    profileCategories.addAll(
      classifyDiscoverCategories(title: p.name, description: p.description),
    );
  }
  for (final s in installedSkills) {
    profileKeywords.addAll(_extractTokens(s.name));
    if (s.category.isNotEmpty) {
      profileRawCategories.add(s.category.toLowerCase());
      profileKeywords.addAll(_extractTokens(s.category));
    }
    profileCategories.addAll(
      classifyDiscoverCategories(
        rawCategories: [if (s.category.isNotEmpty) s.category],
        title: s.name,
      ),
    );
  }

  if (profileCategories.isEmpty &&
      profileRawCategories.isEmpty &&
      profileKeywords.isEmpty) {
    return const [];
  }

  final scored = <({DiscoverItem item, double score})>[];
  for (final candidate in catalogue) {
    if (isDiscoverItemInstalled(
      candidate,
      installedPluginNames: installedPluginNames,
      installedSkillNames: installedSkillNames,
    )) {
      continue;
    }

    var score = 0.0;
    for (final cat in candidate.categories) {
      if (profileCategories.contains(cat)) score += 3.0;
    }
    for (final rawCat in candidate.rawCategories) {
      if (rawCat != 'general' && profileRawCategories.contains(rawCat)) {
        score += 2.0;
      }
    }
    for (final tool in candidate.capabilities.providesTools) {
      final toolTokens = _extractTokens(tool);
      if (profileTools.contains(tool.toLowerCase()) ||
          toolTokens.any(profileKeywords.contains)) {
        score += 2.0;
      }
    }
    final candidateTokens = {
      ..._extractTokens(candidate.name),
      ..._extractTokens(candidate.title),
      ..._extractTokens(candidate.description),
      ...candidate.tags.map((t) => t.toLowerCase()),
    };
    var keywordHits = 0;
    for (final token in candidateTokens) {
      if (profileKeywords.contains(token)) {
        keywordHits++;
        if (keywordHits >= 5) break;
      }
    }
    score += keywordHits * 1.0;

    if (score <= 0) continue;
    // Small tie-breaker for reviewed tiers without overriding relevance.
    if (candidate.tier == DiscoverTier.official) {
      score += 0.4;
    } else if (candidate.tier == DiscoverTier.verified) {
      score += 0.2;
    }
    scored.add((item: candidate, score: score));
  }

  scored.sort((a, b) {
    final cmp = b.score.compareTo(a.score);
    if (cmp != 0) return cmp;
    return a.item.title.toLowerCase().compareTo(b.item.title.toLowerCase());
  });
  return [for (final s in scored.take(limit)) s.item];
}

/// Top keywords derived from the user's installed plugins and skills, used to
/// fetch personalised ClawHub skill recommendations.
List<String> topForYouKeywords({
  required List<DiscoverItem> catalogue,
  required List<InstalledPluginInfo> installedPlugins,
  required List<InstalledSkillInfo> installedSkills,
  int maxKeywords = 3,
}) {
  if (installedPlugins.isEmpty && installedSkills.isEmpty) return const [];
  final freq = <String, int>{};
  void count(Iterable<String> tokens, [int weight = 1]) {
    for (final token in tokens) {
      freq[token] = (freq[token] ?? 0) + weight;
    }
  }

  final installedPluginNames = {
    for (final p in installedPlugins) ...[
      p.name.toLowerCase(),
      if (p.catalogName != null) p.catalogName!.toLowerCase(),
    ],
  };

  for (final item in catalogue) {
    if (installedPluginNames.contains(item.name.toLowerCase())) {
      count(item.categories.map((c) => c.name), 3);
      count(_extractTokens(item.name), 2);
      count(
        item.tags.map((t) => t.toLowerCase()).where((t) => t.length >= 3),
        2,
      );
    }
  }
  for (final p in installedPlugins) {
    count(_extractTokens(p.name), 2);
    count(_extractTokens(p.description), 1);
  }
  for (final s in installedSkills) {
    count(_extractTokens(s.name), 2);
    if (s.category.isNotEmpty) count(_extractTokens(s.category), 3);
  }

  final entries = freq.entries.toList()
    ..sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
  return [for (final e in entries.take(maxKeywords)) e.key];
}

List<String> _queryWords(String query) => query
    .trim()
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

Set<String> _extractTokens(String text) {
  final out = <String>{};
  for (final match in RegExp(r'[a-z0-9]{3,}').allMatches(text.toLowerCase())) {
    final token = match.group(0)!;
    if (!_stopWords.contains(token)) out.add(token);
  }
  return out;
}
