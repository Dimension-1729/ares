import 'free_models_models.dart';

/// Non-price metadata keys that may appear inside a `pricing` object.
const _nonBillablePricingKeys = <String>{'original', 'discount', 'currency'};

/// Tiered or nested map pricing keys that can hold positive or variable rates.
const _nestedPricingKeys = <String>{
  'overrides',
  'input_tiers',
  'output_tiers',
  'input_cache_read_tiers',
  'input_cache_write_tiers',
  'peak_pricing',
  'service_tiers',
  'regional',
  'video_duration_pricing',
  'video_token_pricing',
  'image_dimension_quality_pricing',
  'fast',
};

enum _ScalarStatus { zero, positive, invalidOrDynamic }

({double? value, _ScalarStatus status}) _parsePriceScalar(Object? raw) {
  if (raw == null || raw is bool) {
    return (value: null, status: _ScalarStatus.invalidOrDynamic);
  }
  final double? parsed;
  if (raw is num) {
    parsed = raw.toDouble();
  } else if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (value: null, status: _ScalarStatus.invalidOrDynamic);
    }
    parsed = double.tryParse(trimmed);
  } else {
    return (value: null, status: _ScalarStatus.invalidOrDynamic);
  }
  if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
    return (value: null, status: _ScalarStatus.invalidOrDynamic);
  }
  if (parsed == 0.0) {
    return (value: 0.0, status: _ScalarStatus.zero);
  }
  return (value: parsed, status: _ScalarStatus.positive);
}

/// Recursively inspects nested pricing objects/lists (such as OpenRouter
/// `overrides` or Vercel `input_tiers`) to ensure no conditional tier adds a
/// positive or dynamic charge.
({bool hasPositive, bool hasInvalid, List<String> positiveKeys})
_inspectNestedPricing(String prefix, Object? value) {
  var hasPositive = false;
  var hasInvalid = false;
  final positiveKeys = <String>[];

  void walk(String path, Object? node) {
    if (node == null) return;
    if (node is List) {
      for (final item in node) {
        walk(path, item);
      }
      return;
    }
    if (node is Map) {
      for (final entry in node.entries) {
        final key = entry.key.toString();
        // Threshold keys like `min_prompt_tokens` are conditions, not prices.
        if (key == 'min_prompt_tokens' ||
            key == 'max_prompt_tokens' ||
            key == 'unit' ||
            key == 'currency') {
          continue;
        }
        walk('$path.$key', entry.value);
      }
      return;
    }
    final parsed = _parsePriceScalar(node);
    switch (parsed.status) {
      case _ScalarStatus.zero:
        break;
      case _ScalarStatus.positive:
        hasPositive = true;
        positiveKeys.add(path);
      case _ScalarStatus.invalidOrDynamic:
        hasInvalid = true;
    }
  }

  walk(prefix, value);
  return (
    hasPositive: hasPositive,
    hasInvalid: hasInvalid,
    positiveKeys: positiveKeys,
  );
}

/// Formats a per-token rate as `$/M` or `free` for display.
String formatPerMillionRate(double? perUnit, {bool perRequest = false}) {
  if (perUnit == null || perUnit.isNaN || perUnit.isInfinite || perUnit < 0) {
    return '?';
  }
  if (perUnit == 0.0) return r'$0';
  if (perRequest) {
    return '\$${_trimTrailingZeros(perUnit.toStringAsFixed(6))}/req';
  }
  final perM = perUnit * 1000000.0;
  if (perM >= 0.01) {
    return '\$${perM.toStringAsFixed(2)}/M';
  }
  return '\$${_trimTrailingZeros(perM.toStringAsFixed(6))}/M';
}

String _trimTrailingZeros(String s) {
  if (!s.contains('.')) return s;
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _buildPaidSummary({
  required double? prompt,
  required double? completion,
  required double? request,
  required List<String> nonZeroDimensions,
}) {
  final parts = <String>[];
  if (prompt != null && prompt > 0) {
    parts.add('${formatPerMillionRate(prompt)} in');
  }
  if (completion != null && completion > 0) {
    parts.add('${formatPerMillionRate(completion)} out');
  }
  if (request != null && request > 0) {
    parts.add(formatPerMillionRate(request, perRequest: true));
  }
  if (parts.isEmpty && nonZeroDimensions.isNotEmpty) {
    return 'Paid (${nonZeroDimensions.join(', ')})';
  }
  return parts.isEmpty ? 'Paid' : parts.join(' · ');
}

/// Classifies OpenRouter / Nous `pricing` objects.
///
/// Requires ALL billable dimensions to be finite `0` to qualify as free.
/// A model with `prompt: "0", completion: "0", request: "0.001"` is [paid],
/// and `-1` / `NaN` / blank / missing pricing is [dynamicOrUnknown].
FreeModelPrice classifyOpenRouterLikePricing(
  Map<String, dynamic> item, {
  String promptKey = 'prompt',
  String completionKey = 'completion',
  bool honorKiloFreeFlag = false,
  bool requirePromptAndCompletion = true,
}) {
  final billingMode = item['billing_mode']?.toString().trim();
  if (billingMode == 'subscription') {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.subscriptionOnly,
      billingMode: 'subscription',
      summaryLabel: 'Subscription quota',
    );
  }

  final rawIsFree = item['isFree'];
  if (honorKiloFreeFlag && rawIsFree == true) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.free,
      promptPerToken: 0,
      completionPerToken: 0,
      requestPrice: 0,
      isExplicitFreeFlag: true,
      summaryLabel: 'Free',
    );
  }

  final rawPricing = item['pricing'];
  if (rawPricing is! Map || rawPricing.isEmpty) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Unknown pricing',
    );
  }

  final pricing = rawPricing.map((k, v) => MapEntry(k.toString(), v));
  final architecture = item['architecture'];
  final modalities = architecture is Map
      ? architecture['output_modalities']
      : null;
  final mediaOutput = modalities is List && modalities.any((v) => v != 'text');
  if (mediaOutput &&
      pricing.keys.every((k) => k == promptKey || k == completionKey)) {
    // Text token zeros do not establish image/audio/video generation charges.
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Incomplete media pricing',
    );
  }
  if (requirePromptAndCompletion &&
      (!pricing.containsKey(promptKey) ||
          !pricing.containsKey(completionKey))) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Incomplete pricing',
    );
  }

  if (pricing['varies_by_provider'] == true) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Dynamic pricing (varies by provider)',
    );
  }

  var hasInvalidOrDynamic = false;
  var hasConditionalOverrides = false;
  var hasAtLeastOneBillableDimension = false;
  final nonZeroDimensions = <String>[];
  double? promptVal;
  double? completionVal;
  double? requestVal;

  for (final entry in pricing.entries) {
    final key = entry.key;
    final val = entry.value;
    if (_nonBillablePricingKeys.contains(key) || key == 'varies_by_provider') {
      continue;
    }
    if (_nestedPricingKeys.contains(key)) {
      if (val == null ||
          (val is List && val.isEmpty) ||
          (val is Map && val.isEmpty)) {
        continue;
      }
      final nested = _inspectNestedPricing(key, val);
      if (nested.hasInvalid) {
        hasInvalidOrDynamic = true;
      }
      if (nested.hasPositive) {
        hasConditionalOverrides = true;
        nonZeroDimensions.addAll(nested.positiveKeys);
      }
      continue;
    }

    if (val is Map || val is List) {
      final nested = _inspectNestedPricing(key, val);
      if (nested.hasInvalid) {
        hasInvalidOrDynamic = true;
      }
      if (nested.hasPositive) {
        nonZeroDimensions.addAll(nested.positiveKeys);
      }
      continue;
    }

    final parsed = _parsePriceScalar(val);
    hasAtLeastOneBillableDimension = true;
    if (key == promptKey) promptVal = parsed.value;
    if (key == completionKey) completionVal = parsed.value;
    if (key == 'request') requestVal = parsed.value;

    switch (parsed.status) {
      case _ScalarStatus.zero:
        break;
      case _ScalarStatus.positive:
        nonZeroDimensions.add(key);
      case _ScalarStatus.invalidOrDynamic:
        hasInvalidOrDynamic = true;
    }
  }

  if (!hasAtLeastOneBillableDimension) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Unknown pricing',
    );
  }

  // If any dimension is invalid/dynamic (e.g. -1, NaN, junk), do NOT call it
  // free, and do NOT call it confirmed paid unless all required dimensions are
  // valid (dynamic/unknown cannot be proven paid).
  if (hasInvalidOrDynamic) {
    return FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      promptPerToken: promptVal,
      completionPerToken: completionVal,
      requestPrice: requestVal,
      nonZeroDimensions: List.unmodifiable(nonZeroDimensions),
      hasConditionalOverrides: hasConditionalOverrides,
      summaryLabel: 'Dynamic / unknown pricing',
    );
  }

  if (nonZeroDimensions.isNotEmpty) {
    return FreeModelPrice(
      classification: FreeModelPriceClassification.paid,
      promptPerToken: promptVal,
      completionPerToken: completionVal,
      requestPrice: requestVal,
      nonZeroDimensions: List.unmodifiable(nonZeroDimensions),
      hasConditionalOverrides: hasConditionalOverrides,
      summaryLabel: _buildPaidSummary(
        prompt: promptVal,
        completion: completionVal,
        request: requestVal,
        nonZeroDimensions: nonZeroDimensions,
      ),
    );
  }

  // Explicit `isFree: false` on Kilo overrides zero-looking rates.
  if (honorKiloFreeFlag && rawIsFree == false) {
    return const FreeModelPrice(
      classification: FreeModelPriceClassification.dynamicOrUnknown,
      summaryLabel: 'Not marked free by gateway',
    );
  }

  return FreeModelPrice(
    classification: FreeModelPriceClassification.free,
    promptPerToken: promptVal ?? 0,
    completionPerToken: completionVal ?? 0,
    requestPrice: requestVal ?? 0,
    summaryLabel: 'Free',
  );
}

/// Validates a safe external HTTPS pricing/model documentation URL.
String? safeHttpsPricingUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      uri.scheme.toLowerCase() != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri.toString();
}

/// Normalizes a raw OpenRouter / Nous / Kilo / Vercel catalog item into a
/// [FreeModelEntry]. Returns null when the item lacks a non-empty `id`.
FreeModelEntry? normalizeCatalogItem({
  required String canonicalProvider,
  required Map<String, dynamic> item,
  required FreeModelPrice price,
  String? pricingUrl,
}) {
  final id = item['id'] is String ? (item['id'] as String).trim() : '';
  if (id.isEmpty) return null;

  final topProvider = item['top_provider'] is Map
      ? item['top_provider'] as Map
      : const {};
  final arch = item['architecture'] is Map
      ? item['architecture'] as Map
      : const {};
  final modalities = item['modalities'] is Map
      ? item['modalities'] as Map
      : const {};

  int? positiveInt(Object? raw) {
    if (raw is int) return raw > 0 ? raw : null;
    if (raw is num) {
      final v = raw.toInt();
      return v > 0 ? v : null;
    }
    return null;
  }

  final contextLength =
      positiveInt(item['context_length']) ??
      positiveInt(item['context_window']) ??
      positiveInt(topProvider['context_length']);
  final maxCompletionTokens =
      positiveInt(topProvider['max_completion_tokens']) ??
      positiveInt(item['max_tokens']);

  final supportedParams = [
    for (final p in (item['supported_parameters'] as List? ?? const []))
      if (p is String && p.trim().isNotEmpty) p.trim().toLowerCase(),
  ];

  bool? supportsTools;
  if (supportedParams.isNotEmpty) {
    supportsTools =
        supportedParams.contains('tools') ||
        supportedParams.contains('tool_choice');
  }

  bool? supportsReasoning;
  if (item['reasoning'] is bool) {
    supportsReasoning = item['reasoning'] as bool;
  } else if (item['reasoning_options'] is List &&
      (item['reasoning_options'] as List).isNotEmpty) {
    supportsReasoning = true;
  } else if (supportedParams.isNotEmpty) {
    supportsReasoning =
        supportedParams.contains('reasoning') ||
        supportedParams.contains('include_reasoning');
  }

  List<String> stringList(Object? raw) => [
    for (final v in (raw is List ? raw : const []))
      if (v is String && v.trim().isNotEmpty) v.trim().toLowerCase(),
  ];

  final inputModalities = stringList(
    arch['input_modalities'] ?? modalities['input'],
  );
  final outputModalities = stringList(
    arch['output_modalities'] ?? modalities['output'],
  );

  final aliases = <String>[
    for (final a in (item['aliases'] as List? ?? const []))
      if (a is String && a.trim().isNotEmpty) a.trim(),
  ];
  final aliasTarget = item['alias_target'];
  String? canonicalSlug = item['canonical_slug']?.toString().trim();
  if (canonicalSlug != null && canonicalSlug.isEmpty) canonicalSlug = null;
  if (aliasTarget is Map) {
    final targetSlug = aliasTarget['slug']?.toString().trim();
    if (targetSlug != null && targetSlug.isNotEmpty) {
      aliases.add(targetSlug);
    }
  }

  final limits = item['per_request_limits'];
  var isRateLimited = false;
  String? rateLimitSummary;
  if (limits is Map && limits.isNotEmpty) {
    isRateLimited = true;
    final parts = <String>[];
    for (final entry in limits.entries) {
      parts.add('${entry.key}: ${entry.value}');
    }
    rateLimitSummary = parts.take(3).join(', ');
  } else if (item['rate_limited'] == true) {
    isRateLimited = true;
    rateLimitSummary = 'Rate-limited by provider';
  }

  var isRetired = item['retired'] == true || item['is_retired'] == true;
  final deprecatedAt = item['deprecated_at']?.toString().trim();
  if (!isRetired && deprecatedAt != null && deprecatedAt.isNotEmpty) {
    final parsedDep = DateTime.tryParse(deprecatedAt)?.toUtc();
    if (parsedDep != null && !parsedDep.isAfter(DateTime.now().toUtc())) {
      isRetired = true;
    }
  }

  final rawName = item['name']?.toString().trim();
  final rawDesc = item['description']?.toString().trim();
  final safeDesc = rawDesc != null && rawDesc.length > 280
      ? '${rawDesc.substring(0, 279).trimRight()}…'
      : rawDesc;

  return FreeModelEntry(
    canonicalProvider: canonicalProvider,
    modelId: id,
    price: price,
    displayName: rawName != null && rawName.isNotEmpty ? rawName : null,
    description: safeDesc != null && safeDesc.isNotEmpty ? safeDesc : null,
    canonicalSlug: canonicalSlug,
    aliases: List.unmodifiable(aliases),
    contextLength: contextLength,
    maxCompletionTokens: maxCompletionTokens,
    supportsTools: supportsTools,
    supportsReasoning: supportsReasoning,
    inputModalities: List.unmodifiable(inputModalities),
    outputModalities: List.unmodifiable(outputModalities),
    isRateLimited: isRateLimited,
    rateLimitSummary: rateLimitSummary,
    isExplicitRetired: isRetired,
    synthesizedFreeVariant: item['synthesizedFreeVariant'] == true,
    pricingUrl: safeHttpsPricingUrl(pricingUrl),
  );
}
