import 'package:flutter/foundation.dart';

enum DiscoverOperationStage {
  preparing,
  awaitingConfirmation,
  installing,
  updating,
  verifying,
  ready,
  needsSetup,
  restartRequired,
  outcomeUnknown,
  failed,
}

/// Display-safe action receipt. Never contains configuration values or secrets.
@immutable
class DiscoverOperation {
  const DiscoverOperation({
    required this.keyId,
    required this.itemName,
    required this.verb,
    required this.stage,
    required this.updatedAtMs,
    this.source = '',
    this.version = '',
    this.ref = '',
    this.error,
    this.missingEnv = const [],
    this.missingDependencies = const [],
    this.enabled = false,
    this.installedVersion = '',
    this.installedRef = '',
  });

  factory DiscoverOperation.fromJson(Map<String, dynamic> value) =>
      DiscoverOperation(
        keyId: '${value['keyId'] ?? ''}',
        itemName: '${value['itemName'] ?? ''}',
        verb: '${value['verb'] ?? 'install'}',
        stage: DiscoverOperationStage.values.firstWhere(
          (stage) => stage.name == value['stage'],
          orElse: () => DiscoverOperationStage.outcomeUnknown,
        ),
        updatedAtMs: (value['updatedAtMs'] as num?)?.toInt() ?? 0,
        source: '${value['source'] ?? ''}',
        version: '${value['version'] ?? ''}',
        ref: '${value['ref'] ?? ''}',
        error: value['error'] as String?,
        enabled: value['enabled'] == true,
        installedVersion: '${value['installedVersion'] ?? ''}',
        installedRef: '${value['installedRef'] ?? ''}',
        missingEnv: List.unmodifiable(
          (value['missingEnv'] as List? ?? const []).whereType<String>(),
        ),
        missingDependencies: List.unmodifiable(
          (value['missingDependencies'] as List? ?? const [])
              .whereType<String>(),
        ),
      );

  final String keyId, itemName, verb, source, version, ref;
  final DiscoverOperationStage stage;
  final int updatedAtMs;
  final String? error;
  final List<String> missingEnv, missingDependencies;
  final bool enabled;
  final String installedVersion, installedRef;

  bool get busy => const {
    DiscoverOperationStage.preparing,
    DiscoverOperationStage.installing,
    DiscoverOperationStage.updating,
    DiscoverOperationStage.verifying,
  }.contains(stage);
  bool get blocksMutation =>
      busy || stage == DiscoverOperationStage.outcomeUnknown;

  DiscoverOperation copyWith({
    DiscoverOperationStage? stage,
    String? error,
    bool clearError = false,
    List<String>? missingEnv,
    List<String>? missingDependencies,
    bool? enabled,
    String? installedVersion,
    String? installedRef,
  }) => DiscoverOperation(
    keyId: keyId,
    itemName: itemName,
    verb: verb,
    source: source,
    version: version,
    ref: ref,
    stage: stage ?? this.stage,
    error: clearError ? null : error ?? this.error,
    missingEnv: missingEnv ?? this.missingEnv,
    missingDependencies: missingDependencies ?? this.missingDependencies,
    enabled: enabled ?? this.enabled,
    installedVersion: installedVersion ?? this.installedVersion,
    installedRef: installedRef ?? this.installedRef,
    updatedAtMs: DateTime.now().millisecondsSinceEpoch,
  );

  Map<String, dynamic> toJson() => {
    'keyId': keyId,
    'itemName': itemName,
    'verb': verb,
    'stage': stage.name,
    'updatedAtMs': updatedAtMs,
    'source': source,
    'version': version,
    'ref': ref,
    if (error != null) 'error': error,
    'missingEnv': missingEnv,
    'missingDependencies': missingDependencies,
    'enabled': enabled,
    'installedVersion': installedVersion,
    'installedRef': installedRef,
  };
}
