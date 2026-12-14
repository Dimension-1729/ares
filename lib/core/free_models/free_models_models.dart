import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';

import '../capabilities/discover_models.dart';
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';

/// How a model's price in a provider catalog was classified.
enum FreeModelPriceClassification {
  /// All billable dimensions verified finite zero (or explicit authoritative
  /// gateway free flag such as Kilo `isFree: true` without subscription lock).
  free,

  /// All required pricing dimensions are valid finite numbers and at least one
  /// billable dimension (or conditional override) is strictly positive.
  paid,

  /// Pricing is `-1` (dynamic/router), missing, blank, `NaN`, `Infinity`, or
  /// malformed. Never treated as free AND never treated as confirmed paid.
  dynamicOrUnknown,

  /// Gateway reports `billing_mode == 'subscription'` (quota included in plan,
  /// not per-token zero).
  subscriptionOnly,

  /// Provider has no verified complete public pricing catalog adapter.
  unsupported,
}

/// Lifecycle state of a tracked model entry in the monitor.
enum FreeModelStatus {
  /// Currently free on the provider catalog.
  available,

  /// Newly free since the previous authoritative baseline.
  newFree,

  /// Confirmed removed from the provider catalog (2+ separated authoritative
  /// complete polls or explicit retired marker).
  removed,

  /// Previously tracked as free, now confirmed paid with fresh accurate pricing.
  noLongerFree,
}

/// Where in Ares a model is currently allocated.
enum FreeModelAllocationKind {
  mainDefault,
  fallback,
  auxiliary,
  botProfile,
  sessionOverride,
}

/// Completeness of the authoritative assignment inventory read.
enum AssignmentCoverageStatus { complete, partial, unavailable }

/// Completeness of a provider catalog fetch.
enum CatalogFetchStatus { complete, incompleteOrError, unsupported }

@immutable
class FreeModelPrice {
  const FreeModelPrice({
    required this.classification,
    this.promptPerToken,
    this.completionPerToken,
    this.requestPrice,
    this.nonZeroDimensions = const [],
    this.hasConditionalOverrides = false,
    this.isExplicitFreeFlag = false,
    this.billingMode,
    this.summaryLabel,
  });

  final FreeModelPriceClassification classification;
  final double? promptPerToken;
  final double? completionPerToken;
  final double? requestPrice;
  final List<String> nonZeroDimensions;
  final bool hasConditionalOverrides;
  final bool isExplicitFreeFlag;
  final String? billingMode;
  final String? summaryLabel;

  bool get isFree => classification == FreeModelPriceClassification.free;
  bool get isPaid => classification == FreeModelPriceClassification.paid;
  bool get isUnknown =>
      classification == FreeModelPriceClassification.dynamicOrUnknown;

  Map<String, Object?> toJson() => {
    'classification': classification.name,
    if (promptPerToken != null) 'promptPerToken': promptPerToken,
    if (completionPerToken != null) 'completionPerToken': completionPerToken,
    if (requestPrice != null) 'requestPrice': requestPrice,
    if (nonZeroDimensions.isNotEmpty) 'nonZeroDimensions': nonZeroDimensions,
    if (hasConditionalOverrides) 'hasConditionalOverrides': true,
    if (isExplicitFreeFlag) 'isExplicitFreeFlag': true,
    if (billingMode != null) 'billingMode': billingMode,
    if (summaryLabel != null) 'summaryLabel': summaryLabel,
  };

  factory FreeModelPrice.fromJson(Map<String, dynamic> json) {
    final cls =
        FreeModelPriceClassification.values
            .where((v) => v.name == json['classification'])
            .firstOrNull ??
        FreeModelPriceClassification.dynamicOrUnknown;
    return FreeModelPrice(
      classification: cls,
      promptPerToken: (json['promptPerToken'] as num?)?.toDouble(),
      completionPerToken: (json['completionPerToken'] as num?)?.toDouble(),
      requestPrice: (json['requestPrice'] as num?)?.toDouble(),
      nonZeroDimensions: [
        for (final d in (json['nonZeroDimensions'] as List? ?? const []))
          if (d is String) d,
      ],
      hasConditionalOverrides: json['hasConditionalOverrides'] == true,
      isExplicitFreeFlag: json['isExplicitFreeFlag'] == true,
      billingMode: json['billingMode'] as String?,
      summaryLabel: json['summaryLabel'] as String?,
    );
  }
}

/// One model entry normalized from a public catalog adapter.
@immutable
class FreeModelEntry {
  const FreeModelEntry({
    required this.canonicalProvider,
    required this.modelId,
    required this.price,
    this.displayName,
    this.description,
    this.canonicalSlug,
    this.aliases = const [],
    this.contextLength,
    this.maxCompletionTokens,
    this.supportsTools,
    this.supportsReasoning,
    this.inputModalities = const [],
    this.outputModalities = const [],
    this.isRateLimited = false,
    this.rateLimitSummary,
    this.isExplicitRetired = false,
    this.synthesizedFreeVariant = false,
    this.pricingUrl,
  });

  final String canonicalProvider;
  final String modelId;
  final FreeModelPrice price;
  final String? displayName;
  final String? description;
  final String? canonicalSlug;
  final List<String> aliases;
  final int? contextLength;
  final int? maxCompletionTokens;
  final bool? supportsTools;
  final bool? supportsReasoning;
  final List<String> inputModalities;
  final List<String> outputModalities;
  final bool isRateLimited;
  final String? rateLimitSummary;
  final bool isExplicitRetired;
  final bool synthesizedFreeVariant;
  final String? pricingUrl;

  /// Canonical key inside a provider catalog (preserves version/variant tags).
  String get key => '${canonicalProvider.toLowerCase()}::${modelId.trim()}';

  /// All explicit identity aliases reported for this exact model entry.
  Set<String> get explicitIdentityAliases => {
    modelId.trim(),
    if (canonicalSlug != null && canonicalSlug!.trim().isNotEmpty)
      canonicalSlug!.trim(),
    for (final a in aliases)
      if (a.trim().isNotEmpty) a.trim(),
  };

  Map<String, Object?> toJson() => {
    'canonicalProvider': canonicalProvider,
    'modelId': modelId,
    'price': price.toJson(),
    if (displayName != null) 'displayName': displayName,
    if (description != null) 'description': description,
    if (canonicalSlug != null) 'canonicalSlug': canonicalSlug,
    if (aliases.isNotEmpty) 'aliases': aliases,
    if (contextLength != null) 'contextLength': contextLength,
    if (maxCompletionTokens != null) 'maxCompletionTokens': maxCompletionTokens,
    if (supportsTools != null) 'supportsTools': supportsTools,
    if (supportsReasoning != null) 'supportsReasoning': supportsReasoning,
    if (inputModalities.isNotEmpty) 'inputModalities': inputModalities,
    if (outputModalities.isNotEmpty) 'outputModalities': outputModalities,
    if (isRateLimited) 'isRateLimited': true,
    if (rateLimitSummary != null) 'rateLimitSummary': rateLimitSummary,
    if (isExplicitRetired) 'isExplicitRetired': true,
    if (synthesizedFreeVariant) 'synthesizedFreeVariant': true,
    if (pricingUrl != null) 'pricingUrl': pricingUrl,
  };

  factory FreeModelEntry.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    return FreeModelEntry(
      canonicalProvider: (json['canonicalProvider'] ?? '').toString(),
      modelId: (json['modelId'] ?? '').toString(),
      price: rawPrice is Map<String, dynamic>
          ? FreeModelPrice.fromJson(rawPrice)
          : FreeModelPrice.fromJson(
              rawPrice is Map
                  ? rawPrice.map((k, v) => MapEntry(k.toString(), v))
                  : const {},
            ),
      displayName: json['displayName'] as String?,
      description: json['description'] as String?,
      canonicalSlug: json['canonicalSlug'] as String?,
      aliases: [
        for (final a in (json['aliases'] as List? ?? const []))
          if (a is String) a,
      ],
      contextLength: (json['contextLength'] as num?)?.toInt(),
      maxCompletionTokens: (json['maxCompletionTokens'] as num?)?.toInt(),
      supportsTools: json['supportsTools'] as bool?,
      supportsReasoning: json['supportsReasoning'] as bool?,
      inputModalities: [
        for (final m in (json['inputModalities'] as List? ?? const []))
          if (m is String) m,
      ],
      outputModalities: [
        for (final m in (json['outputModalities'] as List? ?? const []))
          if (m is String) m,
      ],
      isRateLimited: json['isRateLimited'] == true,
      rateLimitSummary: json['rateLimitSummary'] as String?,
      isExplicitRetired: json['isExplicitRetired'] == true,
      synthesizedFreeVariant: json['synthesizedFreeVariant'] == true,
      pricingUrl: json['pricingUrl'] as String?,
    );
  }
}

/// One active allocation inside Ares referencing a `(provider, model)` pair.
@immutable
class FreeModelAssignment {
  const FreeModelAssignment({
    required this.kind,
    required this.configuredProvider,
    required this.canonicalProvider,
    required this.modelId,
    required this.targetLabel,
    this.slotId,
  });

  final FreeModelAllocationKind kind;
  final String configuredProvider;
  final String canonicalProvider;
  final String modelId;
  final String targetLabel;
  final String? slotId;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'configuredProvider': configuredProvider,
    'canonicalProvider': canonicalProvider,
    'modelId': modelId,
    'targetLabel': targetLabel,
    if (slotId != null) 'slotId': slotId,
  };

  factory FreeModelAssignment.fromJson(Map<String, dynamic> json) {
    final kind =
        FreeModelAllocationKind.values
            .where((k) => k.name == json['kind'])
            .firstOrNull ??
        FreeModelAllocationKind.mainDefault;
    return FreeModelAssignment(
      kind: kind,
      configuredProvider: (json['configuredProvider'] ?? '').toString(),
      canonicalProvider: (json['canonicalProvider'] ?? '').toString(),
      modelId: (json['modelId'] ?? '').toString(),
      targetLabel: (json['targetLabel'] ?? '').toString(),
      slotId: json['slotId'] as String?,
    );
  }
}

@immutable
class AssignmentCoverage {
  const AssignmentCoverage({
    required this.status,
    required this.mainChecked,
    required this.fallbackChecked,
    required this.auxiliaryChecked,
    required this.botsChecked,
    required this.sessionOverridesChecked,
    this.unavailableReasons = const [],
    this.capturedAtUtc,
  });

  static const unknown = AssignmentCoverage(
    status: AssignmentCoverageStatus.unavailable,
    mainChecked: false,
    fallbackChecked: false,
    auxiliaryChecked: false,
    botsChecked: false,
    sessionOverridesChecked: false,
  );

  final AssignmentCoverageStatus status;
  final bool mainChecked;
  final bool fallbackChecked;
  final bool auxiliaryChecked;
  final bool botsChecked;
  final bool sessionOverridesChecked;
  final List<String> unavailableReasons;
  final DateTime? capturedAtUtc;

  bool get isAuthoritativeForAlerts =>
      status != AssignmentCoverageStatus.unavailable &&
      (mainChecked ||
          fallbackChecked ||
          auxiliaryChecked ||
          botsChecked ||
          sessionOverridesChecked);

  Map<String, Object?> toJson() => {
    'status': status.name,
    'mainChecked': mainChecked,
    'fallbackChecked': fallbackChecked,
    'auxiliaryChecked': auxiliaryChecked,
    'botsChecked': botsChecked,
    'sessionOverridesChecked': sessionOverridesChecked,
    if (unavailableReasons.isNotEmpty) 'unavailableReasons': unavailableReasons,
    if (capturedAtUtc != null)
      'capturedAtUtc': capturedAtUtc!.toUtc().toIso8601String(),
  };

  factory AssignmentCoverage.fromJson(Map<String, dynamic> json) {
    final status =
        AssignmentCoverageStatus.values
            .where((v) => v.name == json['status'])
            .firstOrNull ??
        AssignmentCoverageStatus.unavailable;
    return AssignmentCoverage(
      status: status,
      mainChecked: json['mainChecked'] == true,
      fallbackChecked: json['fallbackChecked'] == true,
      auxiliaryChecked: json['auxiliaryChecked'] == true,
      botsChecked: json['botsChecked'] == true,
      sessionOverridesChecked: json['sessionOverridesChecked'] == true,
      unavailableReasons: [
        for (final r in (json['unavailableReasons'] as List? ?? const []))
          if (r is String) r,
      ],
      capturedAtUtc: json['capturedAtUtc'] is String
          ? DateTime.tryParse(json['capturedAtUtc'] as String)?.toUtc()
          : null,
    );
  }
}

/// Configured provider on the selected gateway/profile and how it maps to a
/// canonical public catalog source.
@immutable
class ConfiguredProviderMapping {
  const ConfiguredProviderMapping({
    required this.configuredSlug,
    required this.displayName,
    required this.canonicalProvider,
    required this.pricingSupported,
    this.endpointUrl,
    this.catalogSourceUrl,
    this.pricingUrl,
    this.isAlias = false,
    this.unsupportedReason,
  });

  final String configuredSlug;
  final String displayName;
  final String canonicalProvider;
  final bool pricingSupported;
  final String? endpointUrl;
  final String? catalogSourceUrl;
  final String? pricingUrl;
  final bool isAlias;
  final String? unsupportedReason;

  Map<String, Object?> toJson() => {
    'configuredSlug': configuredSlug,
    'displayName': displayName,
    'canonicalProvider': canonicalProvider,
    'pricingSupported': pricingSupported,
    if (endpointUrl != null) 'endpointUrl': endpointUrl,
    if (catalogSourceUrl != null) 'catalogSourceUrl': catalogSourceUrl,
    if (pricingUrl != null) 'pricingUrl': pricingUrl,
    if (isAlias) 'isAlias': true,
    if (unsupportedReason != null) 'unsupportedReason': unsupportedReason,
  };

  factory ConfiguredProviderMapping.fromJson(Map<String, dynamic> json) =>
      ConfiguredProviderMapping(
        configuredSlug: (json['configuredSlug'] ?? '').toString(),
        displayName: (json['displayName'] ?? '').toString(),
        canonicalProvider: (json['canonicalProvider'] ?? '').toString(),
        pricingSupported: json['pricingSupported'] == true,
        endpointUrl: json['endpointUrl'] as String?,
        catalogSourceUrl: json['catalogSourceUrl'] as String?,
        pricingUrl: json['pricingUrl'] as String?,
        isAlias: json['isAlias'] == true,
        unsupportedReason: json['unsupportedReason'] as String?,
      );
}

/// Durable tracked state for one model inside a `(scope, canonicalProvider)`
/// baseline.
@immutable
class TrackedFreeModelRecord {
  const TrackedFreeModelRecord({
    required this.entry,
    required this.status,
    required this.generation,
    required this.firstSeenFreeAtUtc,
    required this.lastSeenFreeAtUtc,
    this.missingStrikes = 0,
    this.lastMissingCheckAtUtc,
    this.removedOrPaidAtUtc,
    this.unavailableAlertPending = false,
  });

  final FreeModelEntry entry;
  final FreeModelStatus status;

  /// Incremented each time a model transitions into free after having been
  /// removed or paid, so republished generations deduplicate properly.
  final int generation;
  final DateTime firstSeenFreeAtUtc;
  final DateTime lastSeenFreeAtUtc;
  final int missingStrikes;
  final DateTime? lastMissingCheckAtUtc;
  final DateTime? removedOrPaidAtUtc;

  /// Catalogue transition is known, but assignment coverage was not sufficient
  /// to decide whether an assigned-unavailable alert is due. No stale refs.
  final bool unavailableAlertPending;

  TrackedFreeModelRecord copyWith({
    FreeModelEntry? entry,
    FreeModelStatus? status,
    int? generation,
    DateTime? firstSeenFreeAtUtc,
    DateTime? lastSeenFreeAtUtc,
    int? missingStrikes,
    DateTime? lastMissingCheckAtUtc,
    bool clearLastMissingCheckAt = false,
    DateTime? removedOrPaidAtUtc,
    bool clearRemovedOrPaidAt = false,
    bool? unavailableAlertPending,
  }) => TrackedFreeModelRecord(
    entry: entry ?? this.entry,
    status: status ?? this.status,
    generation: generation ?? this.generation,
    unavailableAlertPending:
        unavailableAlertPending ?? this.unavailableAlertPending,
    firstSeenFreeAtUtc: firstSeenFreeAtUtc ?? this.firstSeenFreeAtUtc,
    lastSeenFreeAtUtc: lastSeenFreeAtUtc ?? this.lastSeenFreeAtUtc,
    missingStrikes: missingStrikes ?? this.missingStrikes,
    lastMissingCheckAtUtc: clearLastMissingCheckAt
        ? null
        : (lastMissingCheckAtUtc ?? this.lastMissingCheckAtUtc),
    removedOrPaidAtUtc: clearRemovedOrPaidAt
        ? null
        : (removedOrPaidAtUtc ?? this.removedOrPaidAtUtc),
  );

  Map<String, Object?> toJson() => {
    'entry': entry.toJson(),
    'status': status.name,
    'generation': generation,
    'firstSeenFreeAtUtc': firstSeenFreeAtUtc.toUtc().toIso8601String(),
    'lastSeenFreeAtUtc': lastSeenFreeAtUtc.toUtc().toIso8601String(),
    'missingStrikes': missingStrikes,
    if (lastMissingCheckAtUtc != null)
      'lastMissingCheckAtUtc': lastMissingCheckAtUtc!.toUtc().toIso8601String(),
    if (unavailableAlertPending) 'unavailableAlertPending': true,
    if (removedOrPaidAtUtc != null)
      'removedOrPaidAtUtc': removedOrPaidAtUtc!.toUtc().toIso8601String(),
  };

  factory TrackedFreeModelRecord.fromJson(Map<String, dynamic> json) {
    final status =
        FreeModelStatus.values
            .where((v) => v.name == json['status'])
            .firstOrNull ??
        FreeModelStatus.available;
    final rawEntry = json['entry'];
    final entryMap = rawEntry is Map<String, dynamic>
        ? rawEntry
        : rawEntry is Map
        ? rawEntry.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return TrackedFreeModelRecord(
      entry: FreeModelEntry.fromJson(entryMap),
      status: status,
      generation: (json['generation'] as num?)?.toInt() ?? 1,
      firstSeenFreeAtUtc:
          DateTime.tryParse(
            (json['firstSeenFreeAtUtc'] ?? '').toString(),
          )?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      lastSeenFreeAtUtc:
          DateTime.tryParse(
            (json['lastSeenFreeAtUtc'] ?? '').toString(),
          )?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      unavailableAlertPending: json['unavailableAlertPending'] == true,
      missingStrikes: (json['missingStrikes'] as num?)?.toInt() ?? 0,
      lastMissingCheckAtUtc: json['lastMissingCheckAtUtc'] is String
          ? DateTime.tryParse(json['lastMissingCheckAtUtc'] as String)?.toUtc()
          : null,
      removedOrPaidAtUtc: json['removedOrPaidAtUtc'] is String
          ? DateTime.tryParse(json['removedOrPaidAtUtc'] as String)?.toUtc()
          : null,
    );
  }
}

/// Durable snapshot of a single canonical provider's baseline and status.
@immutable
class ProviderCatalogBaseline {
  const ProviderCatalogBaseline({
    required this.canonicalProvider,
    required this.sourceUrl,
    required this.hasSeededBaseline,
    required this.records,
    this.lastAttemptAtUtc,
    this.lastSuccessfulCheckAtUtc,
    this.lastStatus = CatalogFetchStatus.complete,
    this.lastError,
    this.isStale = false,
  });

  final String canonicalProvider;
  final String sourceUrl;
  final bool hasSeededBaseline;
  final Map<String, TrackedFreeModelRecord> records;
  final DateTime? lastAttemptAtUtc;
  final DateTime? lastSuccessfulCheckAtUtc;
  final CatalogFetchStatus lastStatus;
  final String? lastError;
  final bool isStale;

  Map<String, Object?> toJson() => {
    'canonicalProvider': canonicalProvider,
    'sourceUrl': sourceUrl,
    'hasSeededBaseline': hasSeededBaseline,
    'records': {
      for (final entry in records.entries) entry.key: entry.value.toJson(),
    },
    if (lastAttemptAtUtc != null)
      'lastAttemptAtUtc': lastAttemptAtUtc!.toUtc().toIso8601String(),
    if (lastSuccessfulCheckAtUtc != null)
      'lastSuccessfulCheckAtUtc': lastSuccessfulCheckAtUtc!
          .toUtc()
          .toIso8601String(),
    'lastStatus': lastStatus.name,
    if (lastError != null) 'lastError': lastError,
    if (isStale) 'isStale': true,
  };

  factory ProviderCatalogBaseline.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'];
    final records = <String, TrackedFreeModelRecord>{};
    if (rawRecords is Map) {
      for (final entry in rawRecords.entries) {
        if (entry.key is String && entry.value is Map) {
          final valMap = entry.value is Map<String, dynamic>
              ? entry.value as Map<String, dynamic>
              : (entry.value as Map).map((k, v) => MapEntry(k.toString(), v));
          records[entry.key as String] = TrackedFreeModelRecord.fromJson(
            valMap,
          );
        }
      }
    }
    final status =
        CatalogFetchStatus.values
            .where((v) => v.name == json['lastStatus'])
            .firstOrNull ??
        CatalogFetchStatus.complete;
    return ProviderCatalogBaseline(
      canonicalProvider: (json['canonicalProvider'] ?? '').toString(),
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
      hasSeededBaseline: json['hasSeededBaseline'] == true,
      records: records,
      lastAttemptAtUtc: json['lastAttemptAtUtc'] is String
          ? DateTime.tryParse(json['lastAttemptAtUtc'] as String)?.toUtc()
          : null,
      lastSuccessfulCheckAtUtc: json['lastSuccessfulCheckAtUtc'] is String
          ? DateTime.tryParse(
              json['lastSuccessfulCheckAtUtc'] as String,
            )?.toUtc()
          : null,
      lastStatus: status,
      lastError: json['lastError'] as String?,
      isStale: json['isStale'] == true,
    );
  }
}

/// Event emitted by the diff engine when a user-notifiable change occurs.
enum FreeModelAlertType { newFree, assignedRemoved, assignedBecamePaid }

@immutable
class FreeModelAlertEvent {
  const FreeModelAlertEvent({
    required this.type,
    required this.scopeKey,
    required this.canonicalProvider,
    required this.modelId,
    required this.generation,
    required this.entry,
    this.assignments = const [],
  });

  final FreeModelAlertType type;
  final String scopeKey;
  final String canonicalProvider;
  final String modelId;
  final int generation;
  final FreeModelEntry entry;
  final List<FreeModelAssignment> assignments;

  String get eventId => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            scopeKey,
            type.name,
            canonicalProvider,
            modelId,
            generation,
          ]),
        ),
      )
      .toString();
}

/// Immutable scope identity fencing a monitor run against connection, profile,
/// credential, custom-header, mTLS, and catalog-source mutations.
@immutable
class MonitorScopeIdentity {
  const MonitorScopeIdentity({
    required this.owner,
    required this.catalogSourceGeneration,
  });

  static const int currentSchemaGeneration = 1;

  final DiscoverOwnerSnapshot owner;
  final int catalogSourceGeneration;

  factory MonitorScopeIdentity.fromConnection(
    SavedConnection connection, {
    Object? gatewayIdentity,
    String? profileOverride,
    int catalogSourceGeneration = currentSchemaGeneration,
  }) {
    return MonitorScopeIdentity(
      owner: DiscoverOwnerSnapshot.fromConnection(
        connection,
        gatewayIdentity: gatewayIdentity,
        profileOverride: profileOverride,
      ),
      catalogSourceGeneration: catalogSourceGeneration,
    );
  }

  String get connectionId => owner.connectionId;
  String? get profile => owner.profile;
  String get label => owner.targetLabel;
  String get baseUrl => owner.baseUrl;
  String get authFingerprint => owner.authFingerprint;

  /// Collision-resistant storage namespace binding origin, connection, profile,
  /// auth/headers/mTLS fingerprint, and catalog source generation.
  String get scopeKey => sha256
      .convert(
        utf8.encode(
          jsonEncode([owner.durableOwnerKey, catalogSourceGeneration]),
        ),
      )
      .toString();

  bool get isBarrierCurrent => owner.isBarrierCurrent();

  bool matches(MonitorScopeIdentity other) =>
      owner.sameTargetAs(other.owner) &&
      catalogSourceGeneration == other.catalogSourceGeneration;

  bool isStillActiveFor(SavedConnection? current) {
    if (current == null) return false;
    final fresh = MonitorScopeIdentity.fromConnection(
      current,
      gatewayIdentity: owner.gatewayIdentity,
      profileOverride: current.gatewayProfile,
      catalogSourceGeneration: catalogSourceGeneration,
    );
    return matches(fresh) &&
        isBarrierCurrent &&
        !ConnectionMutationBarrier.isPending(connectionId);
  }
}

/// Full persisted monitor state for one [MonitorScopeIdentity].
@immutable
class FreeModelsMonitorState {
  const FreeModelsMonitorState({
    required this.scopeKey,
    this.checkEpoch = 0,
    this.notificationRevision = 0,
    this.configuredProviders = const [],
    this.baselines = const {},
    this.assignments = const [],
    this.coverage = AssignmentCoverage.unknown,
    this.lastCheckAtUtc,
    this.lastSuccessfulCheckAtUtc,
  });

  final String scopeKey;
  final int checkEpoch;
  final int notificationRevision;
  final List<ConfiguredProviderMapping> configuredProviders;
  final Map<String, ProviderCatalogBaseline> baselines;
  final List<FreeModelAssignment> assignments;
  final AssignmentCoverage coverage;
  final DateTime? lastCheckAtUtc;
  final DateTime? lastSuccessfulCheckAtUtc;

  Map<String, Object?> toJson() => {
    'scopeKey': scopeKey,
    'checkEpoch': checkEpoch,
    'notificationRevision': notificationRevision,
    'configuredProviders': [for (final p in configuredProviders) p.toJson()],
    'baselines': {
      for (final entry in baselines.entries) entry.key: entry.value.toJson(),
    },
    'assignments': [for (final a in assignments) a.toJson()],
    'coverage': coverage.toJson(),
    if (lastCheckAtUtc != null)
      'lastCheckAtUtc': lastCheckAtUtc!.toUtc().toIso8601String(),
    if (lastSuccessfulCheckAtUtc != null)
      'lastSuccessfulCheckAtUtc': lastSuccessfulCheckAtUtc!
          .toUtc()
          .toIso8601String(),
  };

  factory FreeModelsMonitorState.fromJson(Map<String, dynamic> json) {
    final rawBaselines = json['baselines'];
    final baselines = <String, ProviderCatalogBaseline>{};
    if (rawBaselines is Map) {
      for (final entry in rawBaselines.entries) {
        if (entry.key is String && entry.value is Map) {
          final map = entry.value is Map<String, dynamic>
              ? entry.value as Map<String, dynamic>
              : (entry.value as Map).map((k, v) => MapEntry(k.toString(), v));
          baselines[entry.key as String] = ProviderCatalogBaseline.fromJson(
            map,
          );
        }
      }
    }
    return FreeModelsMonitorState(
      scopeKey: (json['scopeKey'] ?? '').toString(),
      checkEpoch: (json['checkEpoch'] as num?)?.toInt() ?? 0,
      notificationRevision:
          (json['notificationRevision'] as num?)?.toInt() ?? 0,
      configuredProviders: [
        for (final row in (json['configuredProviders'] as List? ?? const []))
          if (row is Map)
            ConfiguredProviderMapping.fromJson(
              row is Map<String, dynamic>
                  ? row
                  : row.map((k, v) => MapEntry(k.toString(), v)),
            ),
      ],
      baselines: baselines,
      assignments: [
        for (final row in (json['assignments'] as List? ?? const []))
          if (row is Map)
            FreeModelAssignment.fromJson(
              row is Map<String, dynamic>
                  ? row
                  : row.map((k, v) => MapEntry(k.toString(), v)),
            ),
      ],
      coverage: json['coverage'] is Map
          ? AssignmentCoverage.fromJson(
              json['coverage'] is Map<String, dynamic>
                  ? json['coverage'] as Map<String, dynamic>
                  : (json['coverage'] as Map).map(
                      (k, v) => MapEntry(k.toString(), v),
                    ),
            )
          : AssignmentCoverage.unknown,
      lastCheckAtUtc: json['lastCheckAtUtc'] is String
          ? DateTime.tryParse(json['lastCheckAtUtc'] as String)?.toUtc()
          : null,
      lastSuccessfulCheckAtUtc: json['lastSuccessfulCheckAtUtc'] is String
          ? DateTime.tryParse(
              json['lastSuccessfulCheckAtUtc'] as String,
            )?.toUtc()
          : null,
    );
  }
}
