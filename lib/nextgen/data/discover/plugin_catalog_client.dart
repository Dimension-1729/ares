// Official Hermes plugin catalogue client: conditional GET (If-None-Match),
// disk cache with 6 h freshness, offline stale fallback, 16 MiB cap,
// strict HTTPS redirect allow-list, off-isolate parsing, and new-since-last-visit.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'discover_categories.dart';
import 'discover_models.dart';

/// Official Hermes plugin catalogue endpoint (301 → GitHub Pages).
const pluginCatalogUrl =
    'https://hermes-agent.nousresearch.com/docs/api/plugin-catalog.json';

/// Desktop canonical static public plugin feed (`plugins.json`).
const desktopPluginsJsonUrl =
    'https://nousresearch.github.io/hermes-agent/docs/api/plugins.json';

/// Only these hosts may serve or receive redirects for the plugin catalogue,
/// mirroring `hermes_cli/plugin_catalog.py`.
const pluginCatalogAllowedHosts = <String>{
  'hermes-agent.nousresearch.com',
  'nousresearch.github.io',
};

/// Kill-list entry returned by the Hermes plugin catalogue.
@immutable
class RemovedCatalogEntry {
  const RemovedCatalogEntry({
    required this.name,
    this.repo = '',
    this.reason = '',
    this.date = '',
  });

  final String name;
  final String repo;
  final String reason;
  final String date;
}

const pluginCatalogMaxBytes = 16 * 1024 * 1024;
const pluginCatalogFreshness = Duration(hours: 6);
const pluginCatalogMaxRedirects = 5;
const pluginCatalogTimeout = Duration(seconds: 20);
const discoverUserAgent = 'Ares';

/// Error thrown when a directory request violates safety bounds or fails.
class DiscoverDirectoryException implements Exception {
  const DiscoverDirectoryException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Snapshot returned by [PluginCatalogClient.load].
@immutable
class PluginCatalogSnapshot {
  const PluginCatalogSnapshot({
    required this.items,
    required this.newSinceLastVisitNames,
    this.removed = const [],
    this.generatedAt,
    this.fromCache = false,
    this.isStale = false,
  });

  final List<DiscoverItem> items;

  /// Catalogue entry names absent from the previously cached catalogue.
  /// Always empty on first run.
  final Set<String> newSinceLastVisitNames;
  final List<RemovedCatalogEntry> removed;
  final String? generatedAt;
  final bool fromCache;
  final bool isStale;

  List<DiscoverItem> get officialAndVerified => items
      .where(
        (i) =>
            i.tier == DiscoverTier.official || i.tier == DiscoverTier.verified,
      )
      .toList(growable: false);

  List<DiscoverItem> get newSinceLastVisit => newSinceLastVisitNames.isEmpty
      ? const []
      : items
            .where((i) => newSinceLastVisitNames.contains(i.name))
            .toList(growable: false);
}

/// Full parsed catalogue payload suitable for `compute(...)`.
typedef PluginCatalogParsed = ({
  List<DiscoverItem> items,
  List<RemovedCatalogEntry> removed,
  String? generatedAt,
});

/// Top-level payload parser suitable for `compute(...)`.
/// Keeps only the fields Discover UI needs in memory.
({List<DiscoverItem> items, String? generatedAt}) parsePluginCatalogJson(
  String rawJson,
) {
  final full = parsePluginCatalogPayload(rawJson);
  return (items: full.items, generatedAt: full.generatedAt);
}

/// Parses either `plugin-catalog.json` / `/api/dashboard/plugins/catalog`
/// (`Map` with `entries` and `removed`) or Desktop's `plugins.json` (`List`).
PluginCatalogParsed parsePluginCatalogPayload(String rawJson) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(rawJson);
  } on FormatException catch (e) {
    throw DiscoverDirectoryException('Invalid catalogue JSON: ${e.message}');
  }

  final String? generatedAt;
  final List<dynamic> rawEntries;
  final removedEntries = <RemovedCatalogEntry>[];
  final removedNames = <String>{};
  final bool camelCase;

  if (decoded is List) {
    generatedAt = null;
    rawEntries = decoded;
    camelCase = true;
  } else if (decoded is Map) {
    camelCase = false;
    generatedAt = decoded['generated_at'] is String
        ? (decoded['generated_at'] as String).trim()
        : null;
    final rawRemoved = decoded['removed'];
    if (rawRemoved is List) {
      for (final entry in rawRemoved) {
        if (entry is Map && entry['name'] is String) {
          final name = (entry['name'] as String).trim();
          if (name.isNotEmpty) {
            removedNames.add(name.toLowerCase());
            removedEntries.add(
              RemovedCatalogEntry(
                name: name,
                repo: '${entry['repo'] ?? ''}'.trim(),
                reason: '${entry['reason'] ?? ''}'.trim(),
                date: '${entry['date'] ?? ''}'.trim(),
              ),
            );
          }
        } else if (entry is String && entry.trim().isNotEmpty) {
          final name = entry.trim();
          removedNames.add(name.toLowerCase());
          removedEntries.add(RemovedCatalogEntry(name: name));
        }
      }
    }
    final entries = decoded['entries'];
    if (entries is! List) {
      throw const DiscoverDirectoryException('Catalogue payload has no entries.');
    }
    rawEntries = entries;
  } else {
    throw const DiscoverDirectoryException('Unexpected catalogue payload.');
  }

  final items = <DiscoverItem>[];
  final seenNames = <String>{};
  for (final raw in rawEntries) {
    if (raw is! Map) continue;
    if (raw['hidden'] == true) continue;
    final name = raw['name'] is String ? (raw['name'] as String).trim() : '';
    if (name.isEmpty) continue;
    final lowerName = name.toLowerCase();
    if (removedNames.contains(lowerName) || !seenNames.add(lowerName)) {
      continue;
    }

    final rawCategory = raw['category'] is String
        ? (raw['category'] as String).trim().toLowerCase()
        : '';
    final rawTier = raw['tier'] is String
        ? (raw['tier'] as String).trim().toLowerCase()
        : '';
    final tier = switch (rawTier) {
      'official' => DiscoverTier.official,
      'verified' => DiscoverTier.verified,
      'community' => DiscoverTier.community,
      _ => DiscoverTier.unknown,
    };

    final capsMap = raw['capabilities'] is Map
        ? raw['capabilities'] as Map
        : const <Object?, Object?>{};
    final providesTools = _stringList(
      capsMap[camelCase ? 'providesTools' : 'provides_tools'] ??
          capsMap['provides_tools'],
    );
    final providesHooks = _stringList(
      capsMap[camelCase ? 'providesHooks' : 'provides_hooks'] ??
          capsMap['provides_hooks'],
    );
    final providesMiddleware = _stringList(
      capsMap[camelCase ? 'providesMiddleware' : 'provides_middleware'] ??
          capsMap['provides_middleware'],
    );
    final requiresEnv = _stringList(
      capsMap[camelCase ? 'requiresEnv' : 'requires_env'] ??
          capsMap['requires_env'],
    );
    final knownIssues = _stringList(
      raw[camelCase ? 'knownIssues' : 'known_issues'] ?? raw['known_issues'],
    );

    final capabilities = DiscoverCapabilities(
      providesTools: providesTools,
      providesHooks: providesHooks,
      providesMiddleware: providesMiddleware,
      requiresEnv: requiresEnv,
      knownIssues: knownIssues,
    );

    // Tools ship as catalogue plugins: category == 'tools' or provides_tools non-empty.
    final kind = (rawCategory == 'tools' || providesTools.isNotEmpty)
        ? DiscoverKind.tool
        : DiscoverKind.plugin;

    final rawTitle = raw['title'] is String
        ? (raw['title'] as String).trim()
        : '';
    final title = rawTitle.isNotEmpty ? rawTitle : humaniseDiscoverName(name);
    final description = raw['description'] is String
        ? (raw['description'] as String).trim()
        : '';
    final summary = _firstSentence(description);
    final maintainer = raw['maintainer'] is String
        ? (raw['maintainer'] as String).trim()
        : '';
    final version = raw['version'] is String
        ? (raw['version'] as String).trim()
        : '';
    final repo = raw['repo'] is String ? (raw['repo'] as String).trim() : '';
    final subdir = raw['subdir'] is String
        ? (raw['subdir'] as String).trim()
        : '';
    final sha = raw['sha'] is String
        ? (raw['sha'] as String).trim().toLowerCase()
        : '';
    final platforms = _stringList(raw['platforms']);
    final requiresHermes =
        (raw[camelCase ? 'requiresHermes' : 'requires_hermes'] ??
                raw['requires_hermes'] ??
                '')
            .toString()
            .trim();
    final rawDocsUrl =
        (raw[camelCase ? 'docsUrl' : 'docs_url'] ?? raw['docs_url'] ?? '')
            .toString()
            .trim();
    final docsUrl = isValidHttpsUrl(rawDocsUrl) ? rawDocsUrl : null;

    final rawImage = raw['image'] is String
        ? (raw['image'] as String).trim()
        : '';
    final mediaCandidates = <String>[
      ..._stringList(raw['screenshots']),
      ..._stringList(raw['videos']),
      if (raw['video'] is String) raw['video'] as String,
      if (raw['demo_video'] is String) raw['demo_video'] as String,
      if (raw['demoVideo'] is String) raw['demoVideo'] as String,
    ];
    if (isStreamableVideoUrl(rawImage)) {
      mediaCandidates.add(rawImage);
    }
    final partitioned = partitionMediaUrls(mediaCandidates);
    final imageUrl = isSafeRasterImageUrl(rawImage) ? rawImage : null;

    final rawCategories = <String>[if (rawCategory.isNotEmpty) rawCategory];
    final tags = _stringList(raw['tags']);
    final categories = classifyDiscoverCategories(
      rawCategories: rawCategories,
      tags: tags,
      title: title,
      summary: summary,
      description: description,
      tools: providesTools,
      directory: DiscoverDirectory.hermesCatalogue,
    );

    items.add(
      DiscoverItem(
        id: 'catalog:$name',
        name: name,
        title: title,
        summary: summary,
        description: description,
        kind: kind,
        directory: DiscoverDirectory.hermesCatalogue,
        tier: tier,
        installRequest: DiscoverPluginInstallRequest(name),
        categories: categories,
        rawCategories: rawCategories,
        tags: tags,
        imageUrl: imageUrl,
        screenshots: partitioned.screenshots,
        videoUrls: partitioned.videos,
        docsUrl: docsUrl,
        maintainer: maintainer.isEmpty ? null : maintainer,
        version: version.isEmpty ? null : version,
        capabilities: capabilities,
        repo: repo,
        subdir: subdir,
        sha: sha,
        platforms: platforms,
        requiresHermes: requiresHermes,
      ),
    );
  }

  return (items: items, removed: removedEntries, generatedAt: generatedAt);
}

List<String> _stringList(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final value in raw)
      if (value is String && value.trim().isNotEmpty) value.trim(),
  ];
}

String _firstSentence(String text) {
  if (text.isEmpty) return '';
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= 140) return singleLine;
  final period = singleLine.indexOf('. ');
  if (period > 20 && period <= 140) {
    return singleLine.substring(0, period + 1);
  }
  return '${singleLine.substring(0, 137)}…';
}

/// Fetches, caches and parses the official Hermes plugin catalogue.
class PluginCatalogClient {
  PluginCatalogClient({
    required this.client,
    Future<Directory?> Function()? cacheDirectoryProvider,
    DateTime Function()? clock,
    this.useCompute = true,
    this.timeout = pluginCatalogTimeout,
    this.cacheNamespace = 'public',
  }) : _cacheDirectoryProvider =
           cacheDirectoryProvider ?? _defaultCacheDirectory,
       _clock = clock ?? DateTime.now;

  static Future<Directory?> _defaultCacheDirectory() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return null;
    }
    return getApplicationCacheDirectory();
  }

  final http.Client client;
  final Future<Directory?> Function() _cacheDirectoryProvider;
  final DateTime Function() _clock;
  final bool useCompute;
  final Duration timeout;
  final String cacheNamespace;

  String get _safeNs {
    final clean = cacheNamespace.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return clean.isEmpty ? 'public' : clean;
  }

  String get _bodyFileName => _safeNs == 'public'
      ? 'discover_plugin_catalog.json'
      : 'discover_plugin_catalog_$_safeNs.json';

  String get _metaFileName => _safeNs == 'public'
      ? 'discover_plugin_catalog_meta.json'
      : 'discover_plugin_catalog_${_safeNs}_meta.json';

  Future<void> clearCache() async {
    final dir = await _cacheDir();
    if (dir == null) return;
    for (final name in [_bodyFileName, _metaFileName, '$_bodyFileName.tmp']) {
      try {
        final file = File('${dir.path}${Platform.pathSeparator}$name');
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  /// Records a sanitized (secret-free) gateway catalogue snapshot into this
  /// namespace's disk cache and computes `newSinceLastVisitNames`.
  Future<PluginCatalogSnapshot> recordSanitizedCatalog(
    String sanitizedJson, {
    String? etag,
    Set<String>? knownNames,
    String? generatedAt,
  }) async {
    final cache = await _readCache();
    final now = _clock();
    final Set<String> currentNames;
    final List<DiscoverItem> parsedItems;
    final List<RemovedCatalogEntry> parsedRemoved;
    final String? parsedGeneratedAt;
    if (knownNames != null) {
      currentNames = knownNames;
      parsedItems = const [];
      parsedRemoved = const [];
      parsedGeneratedAt = generatedAt;
    } else {
      final parsed = await _parse(sanitizedJson);
      parsedItems = parsed.items;
      parsedRemoved = parsed.removed;
      parsedGeneratedAt = parsed.generatedAt;
      currentNames = {for (final item in parsed.items) item.name};
    }
    final previousNames = cache?.knownNames;
    final newNames = previousNames == null || previousNames.isEmpty
        ? const <String>{}
        : currentNames.difference(previousNames);
    if (utf8.encode(sanitizedJson).length <= pluginCatalogMaxBytes) {
      await _writeCache(
        body: sanitizedJson,
        etag: etag,
        fetchedAt: now,
        knownNames: currentNames,
        newNames: newNames,
      );
    }
    return PluginCatalogSnapshot(
      items: parsedItems,
      removed: parsedRemoved,
      newSinceLastVisitNames: newNames,
      generatedAt: parsedGeneratedAt,
    );
  }

  /// Reads the cached snapshot for offline stale fallback without making any
  /// network call.
  Future<PluginCatalogSnapshot?> readCachedSnapshot({
    bool stale = true,
  }) async {
    final cache = await _readCache();
    if (cache == null) return null;
    final parsed = await _parse(cache.body);
    return PluginCatalogSnapshot(
      items: parsed.items,
      removed: parsed.removed,
      newSinceLastVisitNames: cache.newNames,
      generatedAt: parsed.generatedAt,
      fromCache: true,
      isStale: stale,
    );
  }

  Future<PluginCatalogSnapshot> load({
    bool forceRefresh = false,
    bool fallbackToPluginsJson = false,
  }) async {
    final cache = await _readCache();
    final now = _clock();

    if (!forceRefresh &&
        cache != null &&
        cache.fetchedAt != null &&
        now.difference(cache.fetchedAt!) < pluginCatalogFreshness) {
      final parsed = await _parse(cache.body);
      return PluginCatalogSnapshot(
        items: parsed.items,
        removed: parsed.removed,
        newSinceLastVisitNames: cache.newNames,
        generatedAt: parsed.generatedAt,
        fromCache: true,
      );
    }

    try {
      ({bool notModified, String? body, String? etag}) response;
      try {
        response = await _fetchWithAllowList(
          Uri.parse(pluginCatalogUrl),
          etag: cache?.etag,
        );
      } on DiscoverDirectoryException catch (e) {
        if (!fallbackToPluginsJson ||
            (e.statusCode != 404 &&
                e.statusCode != 405 &&
                e.statusCode != 501)) {
          rethrow;
        }
        response = await _fetchWithAllowList(
          Uri.parse(desktopPluginsJsonUrl),
          etag: cache?.etag,
        );
      }
      if (response.notModified && cache != null) {
        await _writeMeta(
          etag: response.etag ?? cache.etag,
          fetchedAt: now,
          knownNames: cache.knownNames,
          newNames: cache.newNames,
        );
        final parsed = await _parse(cache.body);
        return PluginCatalogSnapshot(
          items: parsed.items,
          removed: parsed.removed,
          newSinceLastVisitNames: cache.newNames,
          generatedAt: parsed.generatedAt,
          fromCache: true,
        );
      }

      final body = response.body;
      if (body == null) {
        throw const DiscoverDirectoryException(
          'Catalogue returned 304 without a cached copy.',
        );
      }
      final parsed = await _parse(body);
      final currentNames = {for (final item in parsed.items) item.name};
      final previousNames = cache?.knownNames;
      final newNames = previousNames == null || previousNames.isEmpty
          ? const <String>{}
          : currentNames.difference(previousNames);

      await _writeCache(
        body: body,
        etag: response.etag,
        fetchedAt: now,
        knownNames: currentNames,
        newNames: newNames,
      );
      return PluginCatalogSnapshot(
        items: parsed.items,
        removed: parsed.removed,
        newSinceLastVisitNames: newNames,
        generatedAt: parsed.generatedAt,
      );
    } catch (error) {
      if (cache != null) {
        final parsed = await _parse(cache.body);
        return PluginCatalogSnapshot(
          items: parsed.items,
          removed: parsed.removed,
          newSinceLastVisitNames: cache.newNames,
          generatedAt: parsed.generatedAt,
          fromCache: true,
          isStale: true,
        );
      }
      rethrow;
    }
  }

  Future<PluginCatalogParsed> _parse(String raw) {
    if (useCompute) {
      return compute(parsePluginCatalogPayload, raw);
    }
    return Future.value(parsePluginCatalogPayload(raw));
  }

  Future<({bool notModified, String? body, String? etag})> _fetchWithAllowList(
    Uri initialUri, {
    String? etag,
  }) async {
    var current = initialUri;
    for (var hop = 0; hop <= pluginCatalogMaxRedirects; hop++) {
      if (current.scheme.toLowerCase() != 'https' ||
          !pluginCatalogAllowedHosts.contains(current.host.toLowerCase())) {
        throw DiscoverDirectoryException(
          'Refused catalogue host: ${current.scheme}://${current.host}',
        );
      }
      final request = http.Request('GET', current)
        ..followRedirects = false
        ..headers['User-Agent'] = discoverUserAgent
        ..headers['Accept'] = 'application/json';
      if (etag != null && etag.isNotEmpty) {
        request.headers['If-None-Match'] = etag;
      }

      final streamed = await client.send(request).timeout(timeout);
      final status = streamed.statusCode;
      if (status == 301 ||
          status == 302 ||
          status == 303 ||
          status == 307 ||
          status == 308) {
        // Drain body so connection can be reused cleanly.
        await streamed.stream.drain<void>();
        final location = streamed.headers['location']?.trim();
        if (location == null || location.isEmpty) {
          throw const DiscoverDirectoryException(
            'Catalogue redirect missing Location header.',
          );
        }
        final next = current.resolve(location);
        if (next.scheme.toLowerCase() != 'https' ||
            !pluginCatalogAllowedHosts.contains(next.host.toLowerCase())) {
          throw DiscoverDirectoryException(
            'Refused redirect off allowed catalogue hosts: $next',
          );
        }
        current = next;
        continue;
      }

      final responseEtag = streamed.headers['etag']?.trim();
      if (status == 304) {
        await streamed.stream.drain<void>();
        return (notModified: true, body: null, etag: responseEtag);
      }

      if (status != 200) {
        await streamed.stream.drain<void>();
        throw DiscoverDirectoryException(
          'Catalogue request failed (HTTP $status).',
          statusCode: status,
        );
      }

      final bytes = await readCappedBytes(
        streamed,
        maxBytes: pluginCatalogMaxBytes,
        timeout: timeout,
      );
      return (notModified: false, body: utf8.decode(bytes), etag: responseEtag);
    }
    throw const DiscoverDirectoryException('Too many catalogue redirects.');
  }

  Future<Directory?> _cacheDir() async {
    try {
      final dir = await _cacheDirectoryProvider();
      if (dir == null) return null;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<_CachedCatalog?> _readCache() async {
    final dir = await _cacheDir();
    if (dir == null) return null;
    final bodyFile = File('${dir.path}${Platform.pathSeparator}$_bodyFileName');
    if (!await bodyFile.exists()) return null;
    try {
      final body = await bodyFile.readAsString();
      if (body.trim().isEmpty) return null;
      final metaFile = File(
        '${dir.path}${Platform.pathSeparator}$_metaFileName',
      );
      String? etag;
      DateTime? fetchedAt;
      var knownNames = <String>{};
      var newNames = <String>{};
      if (await metaFile.exists()) {
        final rawMeta = jsonDecode(await metaFile.readAsString());
        if (rawMeta is Map) {
          if (rawMeta['etag'] is String) etag = rawMeta['etag'] as String;
          if (rawMeta['fetched_at_ms'] is int) {
            fetchedAt = DateTime.fromMillisecondsSinceEpoch(
              rawMeta['fetched_at_ms'] as int,
            );
          }
          if (rawMeta['known_names'] is List) {
            knownNames = {
              for (final n in rawMeta['known_names'] as List)
                if (n is String && n.isNotEmpty) n,
            };
          }
          if (rawMeta['new_names'] is List) {
            newNames = {
              for (final n in rawMeta['new_names'] as List)
                if (n is String && n.isNotEmpty) n,
            };
          }
        }
      }
      return _CachedCatalog(
        body: body,
        etag: etag,
        fetchedAt: fetchedAt,
        knownNames: knownNames,
        newNames: newNames,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache({
    required String body,
    required String? etag,
    required DateTime fetchedAt,
    required Set<String> knownNames,
    required Set<String> newNames,
  }) async {
    final dir = await _cacheDir();
    if (dir == null) return;
    try {
      final bodyFile = File(
        '${dir.path}${Platform.pathSeparator}$_bodyFileName',
      );
      final tmp = File(
        '${dir.path}${Platform.pathSeparator}$_bodyFileName.tmp',
      );
      await tmp.writeAsString(body, flush: true);
      await tmp.rename(bodyFile.path);
      await _writeMeta(
        etag: etag,
        fetchedAt: fetchedAt,
        knownNames: knownNames,
        newNames: newNames,
      );
    } catch (_) {
      // Cache persistence is best-effort.
    }
  }

  Future<void> _writeMeta({
    required String? etag,
    required DateTime fetchedAt,
    required Set<String> knownNames,
    required Set<String> newNames,
  }) async {
    final dir = await _cacheDir();
    if (dir == null) return;
    try {
      final metaFile = File(
        '${dir.path}${Platform.pathSeparator}$_metaFileName',
      );
      final payload = jsonEncode({
        if (etag != null && etag.isNotEmpty) 'etag': etag,
        'fetched_at_ms': fetchedAt.millisecondsSinceEpoch,
        'known_names': knownNames.toList()..sort(),
        'new_names': newNames.toList()..sort(),
      });
      await metaFile.writeAsString(payload, flush: true);
    } catch (_) {
      // Best-effort metadata update.
    }
  }
}

class _CachedCatalog {
  const _CachedCatalog({
    required this.body,
    required this.etag,
    required this.fetchedAt,
    required this.knownNames,
    required this.newNames,
  });

  final String body;
  final String? etag;
  final DateTime? fetchedAt;
  final Set<String> knownNames;
  final Set<String> newNames;
}

/// Reads an HTTP response stream enforcing a hard [maxBytes] cap and [timeout].
Future<Uint8List> readCappedBytes(
  http.StreamedResponse response, {
  required int maxBytes,
  required Duration timeout,
}) async {
  final declared = response.contentLength;
  if (declared != null && declared > maxBytes) {
    await response.stream.drain<void>();
    throw DiscoverDirectoryException(
      'Response exceeded maximum allowed size ($maxBytes bytes).',
    );
  }
  final builder = BytesBuilder(copy: false);
  final completer = Completer<Uint8List>();
  var total = 0;
  StreamSubscription<List<int>>? sub;
  Timer? timer;

  void finishError(Object error, [StackTrace? stackTrace]) {
    timer?.cancel();
    if (!completer.isCompleted) {
      completer.completeError(error, stackTrace);
    }
    unawaited(sub?.cancel());
  }

  timer = Timer(timeout, () {
    finishError(
      TimeoutException('Response stream timed out after $timeout', timeout),
    );
  });

  sub = response.stream.listen(
    (chunk) {
      total += chunk.length;
      if (total > maxBytes) {
        finishError(
          DiscoverDirectoryException(
            'Response exceeded maximum allowed size ($maxBytes bytes).',
          ),
        );
        return;
      }
      builder.add(chunk);
    },
    onError: finishError,
    onDone: () {
      timer?.cancel();
      if (!completer.isCompleted) {
        completer.complete(builder.takeBytes());
      }
    },
    cancelOnError: true,
  );

  return completer.future;
}
