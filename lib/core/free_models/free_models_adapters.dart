import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'free_models_models.dart';
import 'free_models_pricing.dart';

/// Result of fetching one canonical provider's public catalog.
@immutable
class CatalogAdapterFetchResult {
  const CatalogAdapterFetchResult({
    required this.canonicalProvider,
    required this.sourceUrl,
    required this.status,
    required this.entries,
    this.explicitlyConfirmedEmpty = false,
    this.errorMessage,
    this.fetchedAtUtc,
  });

  final String canonicalProvider;
  final String sourceUrl;
  final CatalogFetchStatus status;
  final List<FreeModelEntry> entries;
  final bool explicitlyConfirmedEmpty;
  final String? errorMessage;
  final DateTime? fetchedAtUtc;

  bool get isComplete =>
      status == CatalogFetchStatus.complete &&
      (entries.isNotEmpty || explicitlyConfirmedEmpty);
}

/// Extensible adapter contract for public model catalog & pricing sources.
abstract class FreeModelsCatalogAdapter {
  String get canonicalProvider;
  String get displayName;
  String get catalogUrl;
  String get pricingUrl;
  Set<String> get allowedHosts;

  Future<CatalogAdapterFetchResult> fetchCatalog({
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 12),
  });
}

/// Canonicalizes a configured provider slug (and optional explicit endpoint
/// URL from gateway config) to a [ConfiguredProviderMapping].
ConfiguredProviderMapping resolveConfiguredProviderMapping({
  required String configuredSlug,
  String? displayName,
  String? endpointUrl,
}) {
  final rawSlug = configuredSlug.trim();
  final lowerSlug = rawSlug.toLowerCase();
  final label = (displayName != null && displayName.trim().isNotEmpty)
      ? displayName.trim()
      : rawSlug;
  final rawEndpoint = endpointUrl?.trim();
  final uri = rawEndpoint != null && rawEndpoint.isNotEmpty
      ? Uri.tryParse(rawEndpoint)
      : null;
  // Endpoint mapping is metadata, not another credential store. Never persist
  // user-info, query tokens or fragments returned in a configured base URL.
  final normalizedUrl = uri != null && {'http', 'https'}.contains(uri.scheme)
      ? uri.origin
      : null;
  final host = uri?.host.toLowerCase() ?? '';

  String? canonical;
  var isAlias = false;

  if (lowerSlug == 'openrouter' ||
      lowerSlug == 'open-router' ||
      lowerSlug == 'openrouter-oauth') {
    canonical = 'openrouter';
    isAlias = lowerSlug != 'openrouter';
  } else if (lowerSlug == 'nous' ||
      lowerSlug == 'nousresearch' ||
      lowerSlug == 'nous-portal' ||
      lowerSlug == 'nous_portal') {
    canonical = 'nous';
    isAlias = lowerSlug != 'nous';
  } else if (lowerSlug == 'vercel' ||
      lowerSlug == 'ai-gateway' ||
      lowerSlug == 'ai_gateway' ||
      lowerSlug == 'vercel-ai-gateway') {
    canonical = 'vercel';
    isAlias = lowerSlug != 'vercel';
  } else if (lowerSlug == 'kilo' || lowerSlug == 'kilocode') {
    canonical = 'kilo';
    isAlias = lowerSlug != 'kilo';
  } else if (lowerSlug.startsWith('custom:') || lowerSlug == 'custom') {
    // Only map custom entries when their concrete endpoint URL matches a
    // verified public catalog host exactly.
    if (host == 'openrouter.ai') {
      canonical = 'openrouter';
      isAlias = true;
    } else if (host == 'inference-api.nousresearch.com') {
      canonical = 'nous';
      isAlias = true;
    } else if (host == 'ai-gateway.vercel.sh') {
      canonical = 'vercel';
      isAlias = true;
    } else if (host == 'api.kilo.ai') {
      canonical = 'kilo';
      isAlias = true;
    }
  }

  final adapter = canonical == null
      ? null
      : FreeModelsAdapterRegistry.adapterFor(canonical);
  if (adapter != null) {
    return ConfiguredProviderMapping(
      configuredSlug: rawSlug,
      displayName: label,
      canonicalProvider: adapter.canonicalProvider,
      pricingSupported: true,
      endpointUrl: normalizedUrl,
      catalogSourceUrl: adapter.catalogUrl,
      pricingUrl: adapter.pricingUrl,
      isAlias: isAlias,
    );
  }

  return ConfiguredProviderMapping(
    configuredSlug: rawSlug,
    displayName: label,
    canonicalProvider: lowerSlug,
    pricingSupported: false,
    endpointUrl: normalizedUrl,
    unsupportedReason:
        'Public complete catalog pricing is unsupported for $label.',
  );
}

/// Bounded, credential-free HTTP GET helper for public model catalogs.
Future<({int statusCode, String body})> _boundedPublicGet(
  Uri uri, {
  required Set<String> allowedHosts,
  required http.Client client,
  Duration timeout = const Duration(seconds: 12),
  int maxBytes = 8 * 1024 * 1024,
  int maxRedirects = 3,
}) async {
  var current = uri;
  for (var hop = 0; hop <= maxRedirects; hop++) {
    if (current.scheme.toLowerCase() != 'https' ||
        !allowedHosts.contains(current.host.toLowerCase()) ||
        current.userInfo.isNotEmpty) {
      throw const FormatException('Untrusted catalog origin');
    }
    final request = http.Request('GET', current)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..headers['User-Agent'] = 'Ares-FreeModelsMonitor/1.0';
    final streamed = await client.send(request).timeout(timeout);
    if (streamed.statusCode >= 300 && streamed.statusCode < 400) {
      await streamed.stream.drain<void>();
      final location = streamed.headers['location'];
      if (location == null || location.isEmpty || hop == maxRedirects) {
        return (statusCode: streamed.statusCode, body: '');
      }
      final next = current.resolve(location);
      if (next.scheme.toLowerCase() != 'https' ||
          !allowedHosts.contains(next.host.toLowerCase()) ||
          next.userInfo.isNotEmpty) {
        throw const FormatException('Untrusted redirect target');
      }
      current = next;
      continue;
    }

    final bytes = <int>[];
    await for (final chunk in streamed.stream.timeout(timeout)) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('Catalog response exceeded size budget');
      }
      bytes.addAll(chunk);
    }
    return (
      statusCode: streamed.statusCode,
      body: utf8.decode(bytes, allowMalformed: false),
    );
  }
  throw const FormatException('Redirect limit exceeded');
}

/// OpenRouter public catalog adapter supporting paginated `GET /api/v1/models`.
class OpenRouterCatalogAdapter implements FreeModelsCatalogAdapter {
  const OpenRouterCatalogAdapter();

  static const int pageLimit = 500;
  static const int maxPages = 20;
  static const int maxTotalBytes = 16 * 1024 * 1024;

  @override
  String get canonicalProvider => 'openrouter';

  @override
  String get displayName => 'OpenRouter';

  @override
  String get catalogUrl =>
      'https://openrouter.ai/api/v1/models?limit=$pageLimit&offset=0&output_modalities=all';

  @override
  String get pricingUrl => 'https://openrouter.ai/models';

  @override
  Set<String> get allowedHosts => const {'openrouter.ai'};

  @override
  Future<CatalogAdapterFetchResult> fetchCatalog({
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    final now = DateTime.now().toUtc();
    try {
      final allEntries = <String, FreeModelEntry>{};
      int? expectedTotal;
      var totalBytes = 0;
      final visitedUrls = <String>{};
      Uri? nextUri = Uri.parse(catalogUrl);
      var pageCount = 0;

      while (nextUri != null) {
        if (pageCount >= maxPages) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.incompleteOrError,
            entries: const [],
            errorMessage: 'OpenRouter pagination exceeded page budget',
            fetchedAtUtc: now,
          );
        }
        if (!visitedUrls.add(nextUri.toString())) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.incompleteOrError,
            entries: const [],
            errorMessage: 'OpenRouter pagination loop detected',
            fetchedAtUtc: now,
          );
        }
        pageCount++;
        final res = await _boundedPublicGet(
          nextUri,
          allowedHosts: allowedHosts,
          client: client,
          timeout: timeout,
        ).timeout(timeout);
        if (res.statusCode != 200) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.incompleteOrError,
            entries: const [],
            errorMessage: 'HTTP ${res.statusCode}',
            fetchedAtUtc: now,
          );
        }
        totalBytes += utf8.encode(res.body).length;
        if (totalBytes > maxTotalBytes) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.incompleteOrError,
            entries: const [],
            errorMessage: 'OpenRouter payload exceeded size budget',
            fetchedAtUtc: now,
          );
        }
        final decoded = jsonDecode(res.body);
        if (decoded is! Map<String, dynamic> || decoded['data'] is! List) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.incompleteOrError,
            entries: const [],
            errorMessage: 'Malformed OpenRouter catalog payload',
            fetchedAtUtc: now,
          );
        }
        if (decoded['complete'] == false ||
            decoded['policy_filtered'] == true ||
            decoded['filtered'] == true) {
          throw const FormatException('Filtered or incomplete public catalog');
        }
        final rawTotal = decoded['total_count'];
        if (rawTotal is int) {
          if (expectedTotal != null && expectedTotal != rawTotal) {
            throw const FormatException('Catalog changed during pagination');
          }
          expectedTotal ??= rawTotal;
          if (rawTotal < 0) {
            return CatalogAdapterFetchResult(
              canonicalProvider: canonicalProvider,
              sourceUrl: catalogUrl,
              status: CatalogFetchStatus.incompleteOrError,
              entries: const [],
              errorMessage: 'Invalid OpenRouter total_count',
              fetchedAtUtc: now,
            );
          }
        }
        final rows = decoded['data'] as List;
        if (rows.isEmpty && pageCount == 1) {
          final confirmedEmpty =
              decoded['complete'] == true &&
              (expectedTotal == null || expectedTotal == 0);
          if (!confirmedEmpty) {
            return CatalogAdapterFetchResult(
              canonicalProvider: canonicalProvider,
              sourceUrl: catalogUrl,
              status: CatalogFetchStatus.incompleteOrError,
              entries: const [],
              errorMessage: 'Ambiguous empty OpenRouter catalog response',
              fetchedAtUtc: now,
            );
          }
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: now,
          );
        }

        for (final row in rows) {
          if (row is! Map) throw const FormatException('Malformed catalog row');
          final map = row is Map<String, dynamic>
              ? row
              : row.map((k, v) => MapEntry(k.toString(), v));
          final price = classifyOpenRouterLikePricing(map);
          final entry = normalizeCatalogItem(
            canonicalProvider: canonicalProvider,
            item: map,
            price: price,
            pricingUrl: _modelPricingUrl(map['id']?.toString()),
          );
          if (entry == null || allEntries.containsKey(entry.modelId)) {
            throw const FormatException(
              'Invalid or duplicate catalog identity',
            );
          }
          allEntries[entry.modelId] = entry;
        }

        final links = decoded['links'];
        final rawNext = links is Map ? links['next'] : null;
        if (rawNext is String && rawNext.trim().isNotEmpty) {
          final resolved = nextUri.resolve(rawNext.trim());
          if (resolved.scheme.toLowerCase() != 'https' ||
              !allowedHosts.contains(resolved.host.toLowerCase())) {
            return CatalogAdapterFetchResult(
              canonicalProvider: canonicalProvider,
              sourceUrl: catalogUrl,
              status: CatalogFetchStatus.incompleteOrError,
              entries: const [],
              errorMessage: 'Untrusted OpenRouter pagination link',
              fetchedAtUtc: now,
            );
          }
          nextUri = resolved;
        } else if (expectedTotal != null &&
            allEntries.length < expectedTotal &&
            rows.isNotEmpty) {
          // Paginated server omitted `links.next` while total_count remains
          // unmet: step offset explicitly.
          final currentOffset =
              int.tryParse(nextUri.queryParameters['offset'] ?? '0') ?? 0;
          final nextOffset = currentOffset + rows.length;
          nextUri = nextUri.replace(
            queryParameters: {
              ...nextUri.queryParameters,
              'offset': '$nextOffset',
              'limit': '$pageLimit',
            },
          );
        } else {
          nextUri = null;
        }
      }

      if (expectedTotal != null && allEntries.length != expectedTotal) {
        return CatalogAdapterFetchResult(
          canonicalProvider: canonicalProvider,
          sourceUrl: catalogUrl,
          status: CatalogFetchStatus.incompleteOrError,
          entries: const [],
          errorMessage:
              'Incomplete OpenRouter catalog (${allEntries.length}/$expectedTotal)',
          fetchedAtUtc: now,
        );
      }

      return CatalogAdapterFetchResult(
        canonicalProvider: canonicalProvider,
        sourceUrl: catalogUrl,
        status: CatalogFetchStatus.complete,
        entries: List.unmodifiable(allEntries.values),
        fetchedAtUtc: now,
      );
    } catch (e) {
      return CatalogAdapterFetchResult(
        canonicalProvider: canonicalProvider,
        sourceUrl: catalogUrl,
        status: CatalogFetchStatus.incompleteOrError,
        entries: const [],
        errorMessage: 'Catalog fetch failed (${e.runtimeType})',
        fetchedAtUtc: now,
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  String _modelPricingUrl(String? modelId) {
    final clean = modelId?.trim() ?? '';
    if (clean.isEmpty) return pricingUrl;
    final parts = clean.split(':').first.split('/');
    if (parts.length == 2 &&
        parts[0].isNotEmpty &&
        parts[1].isNotEmpty &&
        RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(parts[0]) &&
        RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(parts[1])) {
      return 'https://openrouter.ai/${parts[0]}/${parts[1]}';
    }
    return pricingUrl;
  }
}

/// Shared single-document OpenRouter-compatible catalog adapter for Nous,
/// Vercel AI Gateway, and Kilo Gateway.
class SinglePageCatalogAdapter implements FreeModelsCatalogAdapter {
  const SinglePageCatalogAdapter({
    required this.canonicalProvider,
    required this.displayName,
    required this.catalogUrl,
    required this.pricingUrl,
    required this.allowedHosts,
    this.promptKey = 'prompt',
    this.completionKey = 'completion',
    this.honorKiloFreeFlag = false,
    this.requirePromptAndCompletion = true,
  });

  @override
  final String canonicalProvider;
  @override
  final String displayName;
  @override
  final String catalogUrl;
  @override
  final String pricingUrl;
  @override
  final Set<String> allowedHosts;
  final String promptKey;
  final String completionKey;
  final bool honorKiloFreeFlag;
  final bool requirePromptAndCompletion;

  @override
  Future<CatalogAdapterFetchResult> fetchCatalog({
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    final now = DateTime.now().toUtc();
    try {
      final res = await _boundedPublicGet(
        Uri.parse(catalogUrl),
        allowedHosts: allowedHosts,
        client: client,
        timeout: timeout,
      ).timeout(timeout);
      if (res.statusCode != 200) {
        return CatalogAdapterFetchResult(
          canonicalProvider: canonicalProvider,
          sourceUrl: catalogUrl,
          status: CatalogFetchStatus.incompleteOrError,
          entries: const [],
          errorMessage: 'HTTP ${res.statusCode}',
          fetchedAtUtc: now,
        );
      }
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic> || decoded['data'] is! List) {
        return CatalogAdapterFetchResult(
          canonicalProvider: canonicalProvider,
          sourceUrl: catalogUrl,
          status: CatalogFetchStatus.incompleteOrError,
          entries: const [],
          errorMessage: 'Malformed $displayName catalog payload',
          fetchedAtUtc: now,
        );
      }
      final rows = decoded['data'] as List;
      final links = decoded['links'];
      if (decoded['complete'] == false ||
          decoded['has_more'] == true ||
          decoded['policy_filtered'] == true ||
          decoded['filtered'] == true ||
          (links is Map && links['next'] != null) ||
          (decoded['total_count'] is int &&
              decoded['total_count'] != rows.length)) {
        throw const FormatException('Incomplete or filtered catalog');
      }
      if (rows.isEmpty) {
        if (decoded['complete'] == true) {
          return CatalogAdapterFetchResult(
            canonicalProvider: canonicalProvider,
            sourceUrl: catalogUrl,
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: now,
          );
        }
        return CatalogAdapterFetchResult(
          canonicalProvider: canonicalProvider,
          sourceUrl: catalogUrl,
          status: CatalogFetchStatus.incompleteOrError,
          entries: const [],
          errorMessage: 'Ambiguous empty $displayName catalog response',
          fetchedAtUtc: now,
        );
      }

      final entries = <String, FreeModelEntry>{};
      for (final row in rows) {
        if (row is! Map) throw const FormatException('Malformed catalog row');
        final map = row is Map<String, dynamic>
            ? row
            : row.map((k, v) => MapEntry(k.toString(), v));
        final price = classifyOpenRouterLikePricing(
          map,
          promptKey: promptKey,
          completionKey: completionKey,
          honorKiloFreeFlag: honorKiloFreeFlag,
          requirePromptAndCompletion: requirePromptAndCompletion,
        );
        final entry = normalizeCatalogItem(
          canonicalProvider: canonicalProvider,
          item: map,
          price: price,
          pricingUrl: pricingUrl,
        );
        if (entry == null || entries.containsKey(entry.modelId)) {
          throw const FormatException('Invalid or duplicate catalog identity');
        }
        entries[entry.modelId] = entry;
      }

      return CatalogAdapterFetchResult(
        canonicalProvider: canonicalProvider,
        sourceUrl: catalogUrl,
        status: CatalogFetchStatus.complete,
        entries: List.unmodifiable(entries.values),
        fetchedAtUtc: now,
      );
    } catch (e) {
      return CatalogAdapterFetchResult(
        canonicalProvider: canonicalProvider,
        sourceUrl: catalogUrl,
        status: CatalogFetchStatus.incompleteOrError,
        entries: const [],
        errorMessage: 'Catalog fetch failed (${e.runtimeType})',
        fetchedAtUtc: now,
      );
    } finally {
      if (ownsClient) client.close();
    }
  }
}

/// Registry of validated public catalog adapters.
abstract final class FreeModelsAdapterRegistry {
  static const openRouter = OpenRouterCatalogAdapter();

  static const nous = SinglePageCatalogAdapter(
    canonicalProvider: 'nous',
    displayName: 'Nous Research',
    catalogUrl: 'https://inference-api.nousresearch.com/v1/models',
    pricingUrl: 'https://portal.nousresearch.com/models',
    allowedHosts: {'inference-api.nousresearch.com'},
  );

  static const vercel = SinglePageCatalogAdapter(
    canonicalProvider: 'vercel',
    displayName: 'Vercel AI Gateway',
    catalogUrl: 'https://ai-gateway.vercel.sh/v1/models',
    pricingUrl: 'https://vercel.com/ai-gateway/models',
    allowedHosts: {'ai-gateway.vercel.sh'},
    promptKey: 'input',
    completionKey: 'output',
    requirePromptAndCompletion: true,
  );

  static const kilo = SinglePageCatalogAdapter(
    canonicalProvider: 'kilo',
    displayName: 'Kilo Gateway',
    catalogUrl: 'https://api.kilo.ai/api/gateway/models',
    pricingUrl: 'https://kilo.ai/models',
    allowedHosts: {'api.kilo.ai'},
    honorKiloFreeFlag: true,
    requirePromptAndCompletion: true,
  );

  static final Map<String, FreeModelsCatalogAdapter> _byCanonical = {
    openRouter.canonicalProvider: openRouter,
    nous.canonicalProvider: nous,
    vercel.canonicalProvider: vercel,
    kilo.canonicalProvider: kilo,
  };

  static FreeModelsCatalogAdapter? adapterFor(String canonicalProvider) =>
      _byCanonical[canonicalProvider.trim().toLowerCase()];

  static List<FreeModelsCatalogAdapter> get all =>
      List.unmodifiable(_byCanonical.values);
}
