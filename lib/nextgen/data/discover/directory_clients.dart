// Public community skill directory clients (ClawHub and browse.sh).
// HTTPS only, bounded responses, plain User-Agent, no cookies or credentials.
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'discover_categories.dart';
import 'discover_models.dart';
import 'plugin_catalog_client.dart';

const clawHubBaseUrl = 'https://clawhub.ai/api/v1/skills';
const browseShCatalogUrl = 'https://browse.sh/api/skills';

const _directoryMaxRedirects = 3;
const _clawHubMaxBytes = 2 * 1024 * 1024;
const _browseShMaxBytes = 4 * 1024 * 1024;
const _defaultTimeout = Duration(seconds: 12);

/// Performs an HTTPS-only bounded GET sending only `User-Agent: Ares` and
/// `Accept: application/json`. Never attaches cookies or auth headers.
Future<Object?> _fetchBoundedJson(
  http.Client client,
  Uri initialUri, {
  required int maxBytes,
  required Duration timeout,
}) async {
  var current = initialUri;
  for (var hop = 0; hop <= _directoryMaxRedirects; hop++) {
    if (current.scheme.toLowerCase() != 'https' || current.host.isEmpty) {
      throw DiscoverDirectoryException(
        'Refused non-HTTPS directory URL: $current',
      );
    }
    final request = http.Request('GET', current)
      ..followRedirects = false
      ..headers['User-Agent'] = discoverUserAgent
      ..headers['Accept'] = 'application/json';
    final streamed = await client.send(request).timeout(timeout);
    final status = streamed.statusCode;
    if (status == 301 ||
        status == 302 ||
        status == 303 ||
        status == 307 ||
        status == 308) {
      await streamed.stream.drain<void>();
      final location = streamed.headers['location']?.trim();
      if (location == null || location.isEmpty) {
        throw const DiscoverDirectoryException('Redirect missing Location.');
      }
      final next = current.resolve(location);
      if (next.scheme.toLowerCase() != 'https') {
        throw DiscoverDirectoryException(
          'Refused redirect to non-HTTPS URL: $next',
        );
      }
      current = next;
      continue;
    }
    if (status != 200) {
      await streamed.stream.drain<void>();
      throw DiscoverDirectoryException(
        'Directory request failed (HTTP $status).',
        statusCode: status,
      );
    }
    final bytes = await readCappedBytes(
      streamed,
      maxBytes: maxBytes,
      timeout: timeout,
    );
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException catch (e) {
      throw DiscoverDirectoryException(
        'Invalid JSON from directory: ${e.message}',
      );
    }
  }
  throw const DiscoverDirectoryException('Too many directory redirects.');
}

/// Client for the public ClawHub skill directory (`clawhub.ai`).
class ClawHubClient {
  ClawHubClient({required this.client, this.timeout = _defaultTimeout});

  final http.Client client;
  final Duration timeout;

  static const maxLimit = 50;

  Future<({List<DiscoverItem> items, String? nextCursor})> list({
    String sort = 'downloads',
    int limit = 25,
    String? search,
    String? cursor,
  }) async {
    final boundedLimit = limit.clamp(1, maxLimit);
    final query = <String, String>{
      'limit': '$boundedLimit',
      if (sort.trim().isNotEmpty) 'sort': sort.trim(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (cursor != null && cursor.trim().isNotEmpty) 'cursor': cursor.trim(),
    };
    final uri = Uri.parse(clawHubBaseUrl).replace(queryParameters: query);
    final decoded = await _fetchBoundedJson(
      client,
      uri,
      maxBytes: _clawHubMaxBytes,
      timeout: timeout,
    );
    return parseClawHubResponse(decoded, maxItems: boundedLimit);
  }
}

/// Parses a ClawHub `/api/v1/skills` JSON payload into [DiscoverItem]s.
({List<DiscoverItem> items, String? nextCursor}) parseClawHubResponse(
  Object? decoded, {
  int maxItems = 50,
}) {
  if (decoded is! Map) {
    throw const DiscoverDirectoryException('Unexpected ClawHub payload.');
  }
  final rawItems = decoded['items'];
  if (rawItems is! List) {
    return (items: const [], nextCursor: null);
  }
  final nextCursor =
      decoded['nextCursor'] is String &&
          (decoded['nextCursor'] as String).trim().isNotEmpty
      ? (decoded['nextCursor'] as String).trim()
      : null;

  final items = <DiscoverItem>[];
  final seen = <String>{};
  for (final raw in rawItems) {
    if (items.length >= maxItems) break;
    if (raw is! Map) continue;
    final slug = raw['slug'] is String ? (raw['slug'] as String).trim() : '';
    if (slug.isEmpty || !seen.add(slug.toLowerCase())) continue;

    final displayName = raw['displayName'] is String
        ? (raw['displayName'] as String).trim()
        : (raw['name'] is String ? (raw['name'] as String).trim() : '');
    final title = displayName.isNotEmpty
        ? displayName
        : humaniseDiscoverName(slug);
    final summary = raw['summary'] is String
        ? (raw['summary'] as String).trim()
        : '';
    final description = raw['description'] is String
        ? (raw['description'] as String).trim()
        : '';
    final effectiveSummary = summary.isNotEmpty ? summary : description;
    final effectiveDescription = description.isNotEmpty ? description : summary;

    final owner = _clawHubOwner(raw);
    final version = _clawHubVersion(raw);
    final stats = _clawHubStats(raw['stats']);
    final createdAt = _parseTimestampMs(raw['createdAt']);

    final rawCategories = _toStrings(raw['categories']);
    final tags = <String>[
      ..._toStrings(raw['topics']),
      ..._clawHubTags(raw['tags']),
    ];

    final meta = raw['metadata'] is Map ? raw['metadata'] as Map : const {};
    final rawImage = _firstString([raw['image'], raw['icon'], meta['image']]);
    final mediaCandidates = <String>[
      ..._toStrings(raw['screenshots']),
      ..._toStrings(raw['videos']),
      ..._toStrings(meta['screenshots']),
      ..._toStrings(meta['videos']),
      if (raw['video'] is String) raw['video'] as String,
      if (raw['demoVideo'] is String) raw['demoVideo'] as String,
      if (meta['video'] is String) meta['video'] as String,
    ];
    if (isStreamableVideoUrl(rawImage)) {
      mediaCandidates.add(rawImage!);
    }
    final partitioned = partitionMediaUrls(mediaCandidates);
    final imageUrl = isSafeRasterImageUrl(rawImage) ? rawImage : null;

    final rawDocs = _firstString([
      raw['docsUrl'],
      raw['homepage'],
      meta['homepage'],
      meta['sourceUrl'],
    ]);
    final docsUrl = isValidHttpsUrl(rawDocs)
        ? rawDocs
        : 'https://clawhub.ai/skills/${Uri.encodeComponent(slug)}';

    final categories = classifyDiscoverCategories(
      rawCategories: rawCategories,
      tags: tags,
      title: title,
      summary: effectiveSummary,
      description: effectiveDescription,
      directory: DiscoverDirectory.clawhub,
    );

    final identifier = 'clawhub/$slug';
    items.add(
      DiscoverItem(
        id: 'clawhub:$slug',
        name: slug,
        title: title,
        summary: effectiveSummary,
        description: effectiveDescription,
        kind: DiscoverKind.skill,
        directory: DiscoverDirectory.clawhub,
        tier: DiscoverTier.community,
        installRequest: DiscoverSkillInstallRequest(identifier),
        categories: categories,
        rawCategories: rawCategories,
        tags: tags,
        imageUrl: imageUrl,
        screenshots: partitioned.screenshots,
        videoUrls: partitioned.videos,
        docsUrl: docsUrl,
        maintainer: owner,
        version: version,
        stats: stats,
        createdAt: createdAt,
      ),
    );
  }
  return (items: items, nextCursor: nextCursor);
}

String? _clawHubOwner(Map raw) {
  final handle = raw['ownerHandle'];
  if (handle is String && handle.trim().isNotEmpty) return handle.trim();
  final owner = raw['owner'];
  if (owner is String && owner.trim().isNotEmpty) return owner.trim();
  if (owner is Map && owner['handle'] is String) {
    final h = (owner['handle'] as String).trim();
    if (h.isNotEmpty) return h;
  }
  return null;
}

String? _clawHubVersion(Map raw) {
  final latest = raw['latestVersion'];
  if (latest is String && latest.trim().isNotEmpty) return latest.trim();
  if (latest is Map && latest['version'] is String) {
    final v = (latest['version'] as String).trim();
    if (v.isNotEmpty) return v;
  }
  final tags = raw['tags'];
  if (tags is Map && tags['latest'] is String) {
    final v = (tags['latest'] as String).trim();
    if (v.isNotEmpty) return v;
  }
  return null;
}

DiscoverStats? _clawHubStats(Object? raw) {
  if (raw is! Map) return null;
  final downloads = _asInt(raw['downloads']);
  final installs = _asInt(raw['installs']);
  final stars = _asInt(raw['stars']);
  final stats = DiscoverStats(
    downloads: downloads,
    installs: installs,
    stars: stars,
  );
  return stats.isEmpty ? null : stats;
}

List<String> _clawHubTags(Object? raw) {
  if (raw is List) return _toStrings(raw);
  if (raw is Map) {
    return [
      for (final key in raw.keys)
        if (key is String && key.trim().isNotEmpty && key != 'latest')
          key.trim(),
    ];
  }
  return const [];
}

/// Client for the public browse.sh site-skill directory (`browse.sh`).
class BrowseShClient {
  BrowseShClient({
    required this.client,
    DateTime Function()? clock,
    this.timeout = _defaultTimeout,
  }) : _clock = clock ?? DateTime.now;

  final http.Client client;
  final DateTime Function() _clock;
  final Duration timeout;

  static const maxItems = 600;
  static const cacheTtl = Duration(hours: 6);

  List<DiscoverItem>? _cached;
  DateTime? _cachedAt;

  void clearCache() {
    _cached = null;
    _cachedAt = null;
  }

  Future<List<DiscoverItem>> list({bool forceRefresh = false}) async {
    final now = _clock();
    if (!forceRefresh &&
        _cached != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < cacheTtl) {
      return _cached!;
    }
    final decoded = await _fetchBoundedJson(
      client,
      Uri.parse(browseShCatalogUrl),
      maxBytes: _browseShMaxBytes,
      timeout: timeout,
    );
    final parsed = parseBrowseShResponse(decoded, maxItems: maxItems);
    _cached = parsed;
    _cachedAt = now;
    return parsed;
  }
}

/// Parses a browse.sh `/api/skills` JSON payload into [DiscoverItem]s sorted by
/// install count descending.
List<DiscoverItem> parseBrowseShResponse(
  Object? decoded, {
  int maxItems = 600,
}) {
  if (decoded is! Map) {
    throw const DiscoverDirectoryException('Unexpected browse.sh payload.');
  }
  final rawSkills = decoded['skills'];
  if (rawSkills is! List) return const [];

  final items = <DiscoverItem>[];
  final seen = <String>{};
  for (final raw in rawSkills) {
    if (items.length >= maxItems) break;
    if (raw is! Map) continue;
    final status = raw['status'] is String
        ? (raw['status'] as String).trim().toLowerCase()
        : '';
    if (status == 'removed' || status == 'disabled' || status == 'archived') {
      continue;
    }
    final slug = raw['slug'] is String ? (raw['slug'] as String).trim() : '';
    final name = raw['name'] is String ? (raw['name'] as String).trim() : '';
    if (slug.isEmpty || name.isEmpty) continue;
    if (!seen.add(slug.toLowerCase())) continue;

    final rawTitle = raw['title'] is String
        ? (raw['title'] as String).trim()
        : '';
    final title = rawTitle.isNotEmpty ? rawTitle : humaniseDiscoverName(name);
    final description = raw['description'] is String
        ? (raw['description'] as String).trim()
        : '';
    final rawCategory = raw['category'] is String
        ? (raw['category'] as String).trim()
        : '';
    final hostname = raw['hostname'] is String
        ? (raw['hostname'] as String).trim()
        : '';
    final tags = <String>[
      ..._toStrings(raw['tags']),
      if (hostname.isNotEmpty) hostname,
    ];
    final installCount = _asInt(raw['installCount']);
    final verified = raw['verified'] == true;
    final updated = _parseIsoDate(raw['updated']);

    final mediaCandidates = <String>[
      ..._toStrings(raw['screenshotUrls']),
      ..._toStrings(raw['videos']),
      if (raw['videoUrl'] is String) raw['videoUrl'] as String,
    ];
    final partitioned = partitionMediaUrls(mediaCandidates);
    final imageUrl = partitioned.screenshots.isNotEmpty
        ? partitioned.screenshots.first
        : null;

    final rawDocs = _firstString([raw['sourceUrl']]);
    final docsUrl = isValidHttpsUrl(rawDocs)
        ? rawDocs
        : 'https://browse.sh/skills/$slug';

    final categories = classifyDiscoverCategories(
      rawCategories: [if (rawCategory.isNotEmpty) rawCategory],
      tags: tags,
      title: title,
      summary: description,
      description: description,
      directory: DiscoverDirectory.browseSh,
    );

    // Verified against hermes-agent tools/skills_hub_sources.py (BrowseShSource):
    // identifier format is `browse-sh/<slug>`.
    final identifier = 'browse-sh/$slug';
    items.add(
      DiscoverItem(
        id: 'browse-sh:$slug',
        name: name,
        title: title,
        summary: description,
        description: description,
        kind: DiscoverKind.skill,
        directory: DiscoverDirectory.browseSh,
        tier: verified ? DiscoverTier.verified : DiscoverTier.community,
        installRequest: DiscoverSkillInstallRequest(identifier),
        categories: categories,
        rawCategories: [if (rawCategory.isNotEmpty) rawCategory],
        tags: tags,
        imageUrl: imageUrl,
        screenshots: partitioned.screenshots,
        videoUrls: partitioned.videos,
        docsUrl: docsUrl,
        maintainer: hostname.isNotEmpty ? hostname : 'browse.sh',
        stats: installCount != null
            ? DiscoverStats(installs: installCount)
            : null,
        createdAt: updated,
      ),
    );
  }

  items.sort((a, b) {
    final cmp = (b.stats?.installs ?? 0).compareTo(a.stats?.installs ?? 0);
    if (cmp != 0) return cmp;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return items;
}

List<String> _toStrings(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final v in raw)
      if (v is String && v.trim().isNotEmpty) v.trim(),
  ];
}

String? _firstString(List<Object?> candidates) {
  for (final c in candidates) {
    if (c is String && c.trim().isNotEmpty) return c.trim();
  }
  return null;
}

int? _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

DateTime? _parseTimestampMs(Object? raw) {
  final ms = _asInt(raw);
  if (ms == null || ms <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
}

DateTime? _parseIsoDate(Object? raw) {
  if (raw is int) return _parseTimestampMs(raw);
  if (raw is! String || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim());
}
