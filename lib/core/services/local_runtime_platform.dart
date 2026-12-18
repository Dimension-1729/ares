import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'connection_manager.dart';
import 'desktop_local_runtime/desktop_local_runtime_config.dart';
import 'desktop_local_runtime/desktop_local_runtime_platform.dart';

/// iOS bundles Local Hermes in the standard app. Android remains opt-in via
/// ARES_LOCAL_RUNTIME (matching Gradle); desktop and remote paths are unchanged.
bool get isLocalRuntimeBuild =>
    const bool.fromEnvironment('ARES_LOCAL_RUNTIME') ||
    (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

/// True when either the Android embedded runtime or the desktop managed
/// Hermes runtime is enabled in this build.
bool get isAnyLocalRuntimeEnabled =>
    isLocalRuntimeBuild || isDesktopLocalRuntimeEnabled;

@immutable
class LocalRuntimeModelSpec {
  const LocalRuntimeModelSpec({
    required this.id,
    required this.displayName,
    required this.filename,
    required this.repository,
    required this.revision,
    required this.expectedBytes,
    required this.expectedSha256,
    required this.license,
    required this.fp16KvBytesAt4096,
    this.capabilityLabel = 'Basic chat only',
    this.description = '',
    this.estimatedMinRuntimeRamBytes = 0,
    this.minimumTotalRamBytes = 2000000000,
    this.ramRequirementLabel = '2 GB+',
    this.recommendedRamLabel = '4 GB recommended',
    this.accelerationDescription =
        'Standard llama.cpp decode; physical-device performance is unverified.',
    this.experimental = true,
    this.supportsTools = false,
    this.maxContextLength = 4096,
    this.decodeBackend = 'llama.cpp',
    this.totalDownloadBytes = 0,
    this.requiredFreeStorageBytes = 0,
    this.recommendedContextLength = 2048,
    this.recommendedThreads = 2,
    this.storageSufficient = true,
    this.memorySufficient = true,
    this.draftFilename,
    this.draftExpectedBytes = 0,
    this.draftExpectedSha256 = '',
  });

  final String id;
  final String displayName;
  final String filename;
  final String repository;
  final String revision;
  final int expectedBytes;
  final String expectedSha256;
  final String license;
  final int fp16KvBytesAt4096;
  final String capabilityLabel;
  final String description;
  final int estimatedMinRuntimeRamBytes;
  final int minimumTotalRamBytes;
  final String ramRequirementLabel;
  final String recommendedRamLabel;
  final String accelerationDescription;
  final bool experimental;
  final bool supportsTools;
  final int maxContextLength;
  final String decodeBackend;
  final int totalDownloadBytes;
  final int requiredFreeStorageBytes;
  final int recommendedContextLength;
  final int recommendedThreads;
  final bool storageSufficient;
  final bool memorySufficient;
  final String? draftFilename;
  final int draftExpectedBytes;
  final String draftExpectedSha256;

  int get effectiveDownloadBytes =>
      totalDownloadBytes > 0 ? totalDownloadBytes : expectedBytes;

  factory LocalRuntimeModelSpec.fromMap(Map<Object?, Object?> map) {
    return LocalRuntimeModelSpec(
      id: (map['id'] as String?) ?? 'qwen3-0.6b-q8_0',
      displayName: (map['displayName'] as String?) ?? 'Qwen3 0.6B (Q8_0)',
      filename: (map['filename'] as String?) ?? 'Qwen3-0.6B-Q8_0.gguf',
      repository:
          (map['repository'] as String?) ??
          'https://huggingface.co/Qwen/Qwen3-0.6B-GGUF',
      revision: (map['revision'] as String?) ?? '',
      expectedBytes: (map['expectedBytes'] as num?)?.toInt() ?? 639446688,
      expectedSha256: (map['expectedSha256'] as String?) ?? '',
      license: (map['license'] as String?) ?? 'Apache-2.0',
      fp16KvBytesAt4096:
          (map['fp16KvBytesAt4096'] as num?)?.toInt() ?? 469762048,
      capabilityLabel: (map['capabilityLabel'] as String?) ?? 'Basic chat only',
      description: (map['description'] as String?) ?? '',
      estimatedMinRuntimeRamBytes:
          (map['estimatedMinRuntimeRamBytes'] as num?)?.toInt() ?? 0,
      minimumTotalRamBytes:
          (map['minimumTotalRamBytes'] as num?)?.toInt() ?? 2000000000,
      ramRequirementLabel: (map['ramRequirementLabel'] as String?) ?? '2 GB+',
      recommendedRamLabel:
          (map['recommendedRamLabel'] as String?) ?? '4 GB recommended',
      accelerationDescription:
          (map['accelerationDescription'] as String?) ??
          'Standard llama.cpp decode; physical-device performance is unverified.',
      experimental: map['experimental'] != false,
      supportsTools: map['supportsTools'] == true,
      maxContextLength: (map['maxContextLength'] as num?)?.toInt() ?? 4096,
      decodeBackend: (map['decodeBackend'] as String?) ?? 'llama.cpp',
      totalDownloadBytes: (map['totalDownloadBytes'] as num?)?.toInt() ?? 0,
      requiredFreeStorageBytes:
          (map['requiredFreeStorageBytes'] as num?)?.toInt() ?? 0,
      recommendedContextLength:
          (map['recommendedContextLength'] as num?)?.toInt() ?? 2048,
      recommendedThreads: (map['recommendedThreads'] as num?)?.toInt() ?? 2,
      storageSufficient: map['storageSufficient'] != false,
      memorySufficient: map['memorySufficient'] != false,
      draftFilename: map['draftFilename'] as String?,
      draftExpectedBytes: (map['draftExpectedBytes'] as num?)?.toInt() ?? 0,
      draftExpectedSha256: (map['draftExpectedSha256'] as String?) ?? '',
    );
  }
}

@immutable
class LocalRuntimeCapabilities {
  const LocalRuntimeCapabilities({
    required this.supported,
    required this.buildEnabled,
    this.reason,
    this.abi = 'unknown',
    this.apiLevel = 0,
    this.totalRamBytes = 0,
    this.availableRamBytes = 0,
    this.freeStorageBytes = 0,
    this.requiredFreeStorageBytes = 0,
    this.estimatedMinRuntimeRamBytes = 0,
    this.recommendedContextLength = 2048,
    this.recommendedThreads = 2,
    this.storageSufficient = false,
    this.memorySufficient = false,
    this.runtimeForkCommit = '',
    this.runtimeForkShort = '',
    this.runtimeUpstreamBaseCommit = '',
    this.runtimeUpstreamBaseShort = '',
    this.runtimeForkBranch = '',
    this.runtimePublishedUpstream = false,
    this.llamaCppCommit = '',
    this.singlePinnedModelOnly = true,
    this.basicChatTextOnly = true,
    this.desktopHost = false,
    this.model,
    this.models = const <LocalRuntimeModelSpec>[],
  });

  static const unsupported = LocalRuntimeCapabilities(
    supported: false,
    buildEnabled: false,
    reason: 'build_disabled',
  );

  final bool supported;
  final bool buildEnabled;
  final String? reason;
  final String abi;
  final int apiLevel;
  final int totalRamBytes;
  final int availableRamBytes;
  final int freeStorageBytes;
  final int requiredFreeStorageBytes;
  final int estimatedMinRuntimeRamBytes;
  final int recommendedContextLength;
  final int recommendedThreads;
  final bool storageSufficient;
  final bool memorySufficient;
  final String runtimeForkCommit;
  final String runtimeForkShort;
  final String runtimeUpstreamBaseCommit;
  final String runtimeUpstreamBaseShort;
  final String runtimeForkBranch;
  final bool runtimePublishedUpstream;
  final String llamaCppCommit;
  final bool singlePinnedModelOnly;
  final bool basicChatTextOnly;
  final bool desktopHost;
  final LocalRuntimeModelSpec? model;
  final List<LocalRuntimeModelSpec> models;

  List<LocalRuntimeModelSpec> get availableModels {
    if (models.isNotEmpty) return models;
    final selected = model;
    return selected == null ? const [] : [selected];
  }

  factory LocalRuntimeCapabilities.fromMap(Map<Object?, Object?> map) {
    final modelRaw = map['model'];
    final modelsRaw = map['models'];
    return LocalRuntimeCapabilities(
      supported: map['supported'] == true,
      buildEnabled: map['buildEnabled'] == true,
      reason: map['reason'] as String?,
      abi: (map['abi'] as String?) ?? 'unknown',
      apiLevel: (map['apiLevel'] as num?)?.toInt() ?? 0,
      totalRamBytes: (map['totalRamBytes'] as num?)?.toInt() ?? 0,
      availableRamBytes: (map['availableRamBytes'] as num?)?.toInt() ?? 0,
      freeStorageBytes: (map['freeStorageBytes'] as num?)?.toInt() ?? 0,
      requiredFreeStorageBytes:
          (map['requiredFreeStorageBytes'] as num?)?.toInt() ?? 0,
      estimatedMinRuntimeRamBytes:
          (map['estimatedMinRuntimeRamBytes'] as num?)?.toInt() ?? 0,
      recommendedContextLength:
          (map['recommendedContextLength'] as num?)?.toInt() ?? 2048,
      recommendedThreads: (map['recommendedThreads'] as num?)?.toInt() ?? 2,
      storageSufficient: map['storageSufficient'] == true,
      memorySufficient: map['memorySufficient'] == true,
      runtimeForkCommit: (map['runtimeForkCommit'] as String?) ?? '',
      runtimeForkShort: (map['runtimeForkShort'] as String?) ?? '',
      runtimeUpstreamBaseCommit:
          (map['runtimeUpstreamBaseCommit'] as String?) ?? '',
      runtimeUpstreamBaseShort:
          (map['runtimeUpstreamBaseShort'] as String?) ?? '',
      runtimeForkBranch: (map['runtimeForkBranch'] as String?) ?? '',
      runtimePublishedUpstream: map['runtimePublishedUpstream'] == true,
      llamaCppCommit: (map['llamaCppCommit'] as String?) ?? '',
      singlePinnedModelOnly: map['singlePinnedModelOnly'] != false,
      basicChatTextOnly: map['basicChatTextOnly'] != false,
      desktopHost: map['desktopHost'] == true,
      model: modelRaw is Map<Object?, Object?>
          ? LocalRuntimeModelSpec.fromMap(modelRaw)
          : null,
      models: modelsRaw is List
          ? modelsRaw
                .whereType<Map<Object?, Object?>>()
                .map(LocalRuntimeModelSpec.fromMap)
                .toList(growable: false)
          : const [],
    );
  }
}

/// Non-secret status & download progress snapshot.
/// Never carries session tokens or credentials.
@immutable
class LocalRuntimeStatus {
  const LocalRuntimeStatus({
    required this.supported,
    required this.runtimeState,
    this.running = false,
    this.port = 0,
    this.nCtx = 0,
    this.runtimeErrorCode,
    this.runtimeErrorMessage,
    this.modelId = 'qwen3-0.6b-q8_0',
    this.modelInstalled = false,
    this.localModelLoaded = false,
    this.downloadState = 'idle',
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.downloadErrorCode,
    this.downloadErrorMessage,
    this.generation = 0,
  });

  static const initial = LocalRuntimeStatus(
    supported: false,
    runtimeState: 'stopped',
  );

  final bool supported;
  final String
  runtimeState; // stopped | starting | running | stopping | error | unsupported
  final bool running;
  final int port;
  final int nCtx;
  final String? runtimeErrorCode;
  final String? runtimeErrorMessage;
  final String modelId;
  final bool modelInstalled;
  final bool localModelLoaded;
  final String
  downloadState; // idle | downloading | verifying | paused | ready | error
  final int downloadedBytes;
  final int totalBytes;
  final String? downloadErrorCode;
  final String? downloadErrorMessage;
  final int generation;

  bool get isDownloading =>
      downloadState == 'downloading' || downloadState == 'verifying';
  bool get isPaused => downloadState == 'paused';
  bool get isStarting => runtimeState == 'starting';
  bool get isStopping => runtimeState == 'stopping';

  double? get downloadFraction {
    if (totalBytes <= 0) return null;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  factory LocalRuntimeStatus.fromMap(Map<Object?, Object?> map) {
    return LocalRuntimeStatus(
      supported: map['supported'] == true,
      runtimeState: (map['runtimeState'] as String?) ?? 'stopped',
      running: map['running'] == true,
      port: (map['port'] as num?)?.toInt() ?? 0,
      nCtx: (map['nCtx'] as num?)?.toInt() ?? 0,
      runtimeErrorCode: map['runtimeErrorCode'] as String?,
      runtimeErrorMessage: map['runtimeErrorMessage'] as String?,
      modelId: (map['modelId'] as String?) ?? 'qwen3-0.6b-q8_0',
      modelInstalled: map['modelInstalled'] == true,
      localModelLoaded: map['localModelLoaded'] == true,
      downloadState: (map['downloadState'] as String?) ?? 'idle',
      downloadedBytes: (map['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
      downloadErrorCode: map['downloadErrorCode'] as String?,
      downloadErrorMessage: map['downloadErrorMessage'] as String?,
      generation: (map['generation'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Direct MethodChannel reply from starting the worker.
/// [token] is secret material: pass only to [ConnectionManager] secure storage,
/// never to EventChannel, logs, or SharedPreferences.
@immutable
class LocalRuntimeStartResult {
  const LocalRuntimeStartResult({
    required this.ok,
    this.cancelled = false,
    this.port = 0,
    this.token,
    this.modelId,
    this.nCtx = 0,
    this.generation = 0,
    this.errorCode,
    this.errorMessage,
  });

  final bool ok;
  final bool cancelled;
  final int port;
  final String? token;
  final String? modelId;
  final int nCtx;
  final int generation;
  final String? errorCode;
  final String? errorMessage;

  factory LocalRuntimeStartResult.fromMap(Map<Object?, Object?> map) {
    return LocalRuntimeStartResult(
      ok: map['ok'] == true,
      cancelled: map['cancelled'] == true,
      port: (map['port'] as num?)?.toInt() ?? 0,
      token: map['token'] as String?,
      modelId: map['modelId'] as String?,
      nCtx: (map['nCtx'] as num?)?.toInt() ?? 0,
      generation: (map['generation'] as num?)?.toInt() ?? 0,
      errorCode: map['errorCode'] as String?,
      errorMessage: map['error'] as String?,
    );
  }
}

abstract interface class LocalRuntimePlatform {
  Future<LocalRuntimeCapabilities> getCapabilities();
  Future<LocalRuntimeStatus> getStatus();
  Stream<LocalRuntimeStatus> statusStream();
  Future<Map<String, Object?>> selectModel({String? modelId});
  Future<Map<String, Object?>> startDownload({String? modelId});
  Future<LocalRuntimeStatus> pauseDownload();
  Future<LocalRuntimeStatus> cancelDownload();
  Future<bool> deleteModel({String? modelId});
  Future<LocalRuntimeStartResult> startRuntime({String? modelId});
  Future<void> stopRuntime();
}

abstract interface class LocalRuntimeModelControlPlatform {
  Future<Map<String, Object?>> loadLocalModel();
}

class MethodChannelLocalRuntimePlatform
    implements LocalRuntimePlatform, LocalRuntimeModelControlPlatform {
  MethodChannelLocalRuntimePlatform({
    bool? buildEnabled,
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : buildEnabled = buildEnabled ?? isLocalRuntimeBuild,
       _methodChannel =
           methodChannel ??
           const MethodChannel('com.hermesagent.ares/local_runtime'),
       _eventChannel =
           eventChannel ??
           const EventChannel('com.hermesagent.ares/local_runtime_events');

  final bool buildEnabled;
  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  @override
  Future<LocalRuntimeCapabilities> getCapabilities() async {
    if (!buildEnabled) return LocalRuntimeCapabilities.unsupported;
    try {
      final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'getCapabilities',
      );
      if (raw == null) return LocalRuntimeCapabilities.unsupported;
      return LocalRuntimeCapabilities.fromMap({
        ...raw,
        ...await _runtimeProfileFlags(),
      });
    } on MissingPluginException {
      return LocalRuntimeCapabilities.unsupported;
    } on PlatformException {
      return LocalRuntimeCapabilities.unsupported;
    }
  }

  /// The full runtime's profile flags (`runtimeCapabilities`) are the
  /// authority for what the embedded Hermes can do; an older native side
  /// without that method keeps its `getCapabilities` answer.
  Future<Map<Object?, Object?>> _runtimeProfileFlags() async {
    try {
      final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'runtimeCapabilities',
      );
      final textOnly = raw?['basicChatTextOnly'];
      return textOnly is bool ? {'basicChatTextOnly': textOnly} : const {};
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }

  @override
  Future<LocalRuntimeStatus> getStatus() async {
    if (!buildEnabled) return LocalRuntimeStatus.initial;
    try {
      final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'getStatus',
      );
      if (raw == null) return LocalRuntimeStatus.initial;
      return LocalRuntimeStatus.fromMap(raw);
    } on MissingPluginException {
      return LocalRuntimeStatus.initial;
    } on PlatformException {
      return LocalRuntimeStatus.initial;
    }
  }

  @override
  Stream<LocalRuntimeStatus> statusStream() {
    if (!buildEnabled) return const Stream<LocalRuntimeStatus>.empty();
    return _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map<Object?, Object?>)
        .map(
          (event) => LocalRuntimeStatus.fromMap(event as Map<Object?, Object?>),
        );
  }

  @override
  Future<Map<String, Object?>> selectModel({String? modelId}) async {
    if (!buildEnabled) {
      return const {'ok': false, 'errorCode': 'build_disabled'};
    }
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'selectModel',
      {'modelId': modelId},
    );
    return raw == null
        ? const {'ok': false, 'errorCode': 'no_reply'}
        : raw.map((k, v) => MapEntry(k.toString(), v));
  }

  @override
  Future<Map<String, Object?>> startDownload({String? modelId}) async {
    if (!buildEnabled) {
      return const {'ok': false, 'errorCode': 'build_disabled'};
    }
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'startDownload',
      {'modelId': modelId},
    );
    return raw == null
        ? const {'ok': false, 'errorCode': 'no_reply'}
        : raw.map((k, v) => MapEntry(k.toString(), v));
  }

  @override
  Future<LocalRuntimeStatus> pauseDownload() async {
    if (!buildEnabled) return LocalRuntimeStatus.initial;
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'pauseDownload',
    );
    return raw == null
        ? LocalRuntimeStatus.initial
        : LocalRuntimeStatus.fromMap(raw);
  }

  @override
  Future<LocalRuntimeStatus> cancelDownload() async {
    if (!buildEnabled) return LocalRuntimeStatus.initial;
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'cancelDownload',
    );
    return raw == null
        ? LocalRuntimeStatus.initial
        : LocalRuntimeStatus.fromMap(raw);
  }

  @override
  Future<bool> deleteModel({String? modelId}) async {
    if (!buildEnabled) return false;
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'deleteModel',
      {'modelId': modelId},
    );
    return raw?['ok'] == true;
  }

  @override
  Future<LocalRuntimeStartResult> startRuntime({String? modelId}) async {
    if (!buildEnabled) {
      return const LocalRuntimeStartResult(
        ok: false,
        errorCode: 'build_disabled',
        errorMessage: 'On-device local Hermes is not enabled in this build.',
      );
    }
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'startRuntime',
      {'modelId': modelId},
    );
    if (raw == null) {
      return const LocalRuntimeStartResult(
        ok: false,
        errorCode: 'no_reply',
        errorMessage: 'No response from local runtime service.',
      );
    }
    return LocalRuntimeStartResult.fromMap(raw);
  }

  @override
  Future<Map<String, Object?>> loadLocalModel() async {
    if (!buildEnabled) {
      return const {'ok': false, 'errorCode': 'build_disabled'};
    }
    final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'loadLocalModel',
    );
    return raw == null
        ? const {'ok': false, 'errorCode': 'no_reply'}
        : raw.map((k, v) => MapEntry(k.toString(), v));
  }

  @override
  Future<void> stopRuntime() async {
    if (!buildEnabled) return;
    await _methodChannel.invokeMethod<Map<Object?, Object?>>('stopRuntime');
  }
}

/// Reply from `setBackgroundEnabled` on the local runtime MethodChannel.
///
/// Carries no secrets. [errorCode] `unavailable` means this build's native
/// side does not implement background operation yet.
@immutable
class LocalRuntimeBackgroundResult {
  const LocalRuntimeBackgroundResult({
    required this.ok,
    this.enabled = false,
    this.errorCode,
    this.errorMessage,
  });

  static const unavailable = LocalRuntimeBackgroundResult(
    ok: false,
    errorCode: 'unavailable',
  );

  final bool ok;

  /// Whether native background operation is on after the call.
  final bool enabled;
  final String? errorCode;
  final String? errorMessage;

  factory LocalRuntimeBackgroundResult.fromMap(Map<Object?, Object?> map) =>
      LocalRuntimeBackgroundResult(
        ok: map['ok'] == true,
        // The Android bridge answers with its status map (`backgroundEnabled`)
        // plus `enabled`; accept either spelling.
        enabled: (map['enabled'] ?? map['backgroundEnabled']) == true,
        errorCode: map['errorCode'] as String?,
        errorMessage: map['error'] as String?,
      );
}

/// Background-operation and runtime-capability bridge for the full on-device
/// Hermes profile. Kept separate from [LocalRuntimePlatform] so existing
/// platform implementations stay source compatible.
///
/// MethodChannel `com.hermesagent.ares/local_runtime`:
/// - `setBackgroundEnabled` `{enabled: bool}` →
///   `{ok: bool, enabled: bool, errorCode?: String, error?: String}`.
///   Enabling keeps cloud-model turns alive with a persistent notification;
///   the on-device model stays foreground-only regardless.
/// - `runtimeCapabilities` → `Map` (see docs/ng-mobile-full-ui.md), e.g.
///   `{profile: 'full', backgroundSupported: true, backgroundEnabled: false,
///   localModelForegroundOnly: true}`.
abstract interface class LocalRuntimeBackgroundPlatform {
  Future<LocalRuntimeBackgroundResult> setBackgroundEnabled(bool enabled);
  Future<Map<String, Object?>> runtimeCapabilities();
}

class MethodChannelLocalRuntimeBackground
    implements LocalRuntimeBackgroundPlatform {
  MethodChannelLocalRuntimeBackground({
    bool? buildEnabled,
    MethodChannel? methodChannel,
  }) : buildEnabled = buildEnabled ?? isLocalRuntimeBuild,
       _methodChannel =
           methodChannel ??
           const MethodChannel('com.hermesagent.ares/local_runtime');

  final bool buildEnabled;
  final MethodChannel _methodChannel;

  @override
  Future<LocalRuntimeBackgroundResult> setBackgroundEnabled(
    bool enabled,
  ) async {
    if (!buildEnabled) return LocalRuntimeBackgroundResult.unavailable;
    try {
      final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'setBackgroundEnabled',
        {'enabled': enabled},
      );
      if (raw == null) return LocalRuntimeBackgroundResult.unavailable;
      return LocalRuntimeBackgroundResult.fromMap(raw);
    } on MissingPluginException {
      return LocalRuntimeBackgroundResult.unavailable;
    } on PlatformException catch (e) {
      return LocalRuntimeBackgroundResult(
        ok: false,
        errorCode: e.code,
        errorMessage: e.message,
      );
    }
  }

  @override
  Future<Map<String, Object?>> runtimeCapabilities() async {
    if (!buildEnabled) return const {};
    try {
      final raw = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'runtimeCapabilities',
      );
      return raw == null
          ? const {}
          : raw.map((k, v) => MapEntry(k.toString(), v));
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }
}

typedef LocalHealthProbe = Future<bool> Function(int port, String sessionToken);

/// `setBackgroundWork {workId, active, label?}` on the local runtime channel.
Future<bool> methodChannelSetBackgroundWork(
  String workId, {
  required bool active,
  String? label,
  bool? buildEnabled,
  MethodChannel channel = const MethodChannel(
    'com.hermesagent.ares/local_runtime',
  ),
}) async {
  if (!(buildEnabled ?? isLocalRuntimeBuild)) return false;
  try {
    final raw = await channel.invokeMethod<Map<Object?, Object?>>(
      'setBackgroundWork',
      {'workId': workId, 'active': active, 'label': ?label},
    );
    return raw?['ok'] == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Future<bool> defaultLocalHealthProbe(int port, String sessionToken) async {
  if (port <= 0 || sessionToken.isEmpty) return false;
  final client = http.Client();
  try {
    final res = await client
        .get(
          Uri.parse('http://127.0.0.1:$port/api/local-runtime/ready'),
          headers: {'X-Hermes-Session-Token': sessionToken},
        )
        .timeout(const Duration(seconds: 3));
    if (res.statusCode != 200) return false;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return false;
    return decoded['status'] == 'ok' &&
        (decoded['runtime_ready'] == true ||
            (decoded['runtime_ready'] == null &&
                decoded['model_ready'] == true));
  } catch (_) {
    return false;
  } finally {
    client.close();
  }
}

/// Shared application-level controller for the experimental on-device Hermes
/// runtime. Enforces:
/// - Explicit user consent (refresh/open NEVER initiates a download).
/// - Single-flight start with generation fencing and late-start compensation.
/// - Real health + model-readiness verification before binding/reconnecting.
/// - Secrets kept strictly out of status broadcasts and plaintext preferences.
class LocalRuntimeController extends ChangeNotifier {
  LocalRuntimeController({
    LocalRuntimePlatform? platform,
    LocalHealthProbe? healthProbe,
  }) : _platform =
           platform ??
           (isDesktopLocalRuntimeEnabled
               ? DesktopLocalRuntimePlatform.shared
               : MethodChannelLocalRuntimePlatform()),
       _healthProbe =
           healthProbe ??
           ((platform is DesktopLocalRuntimePlatform ||
                   (platform == null && isDesktopLocalRuntimeEnabled))
               ? desktopHermesHealthProbe
               : defaultLocalHealthProbe);

  static LocalRuntimeController instance = LocalRuntimeController();

  final LocalRuntimePlatform _platform;
  final LocalHealthProbe _healthProbe;

  LocalRuntimePlatform get platform => _platform;

  /// Non-null when this controller drives a desktop-managed Hermes install.
  DesktopLocalHermesService? get desktopService {
    final Object p = _platform;
    return p is DesktopLocalHermesService ? p : null;
  }

  StreamSubscription<LocalRuntimeStatus>? _statusSub;
  LocalRuntimeCapabilities _capabilities = LocalRuntimeCapabilities.unsupported;
  LocalRuntimeStatus _status = LocalRuntimeStatus.initial;
  bool _initialized = false;
  int _operationGeneration = 0;
  Future<LocalRuntimeStartResult>? _startInFlight;
  int _startGeneration = 0;
  int _nativeGeneration = 0;
  Future<void>? _stopInFlight;

  // Native stop is unconditional and queued on its control executor. Drain it
  // before allowing a newer start; never fire-and-forget stale cleanup.
  Future<void> _stopNative() {
    final previous = _stopInFlight;
    final next = () async {
      if (previous != null) await previous;
      await _platform.stopRuntime();
    }();
    _stopInFlight = next;
    return next.whenComplete(() {
      if (identical(_stopInFlight, next)) _stopInFlight = null;
    });
  }

  // In-memory live endpoint metadata for the currently running worker only.
  int _livePort = 0;
  String? _liveToken;

  LocalRuntimeCapabilities get capabilities => _capabilities;
  LocalRuntimeStatus get status => _status;
  bool get initialized => _initialized;
  bool get isSupported => _capabilities.supported;
  bool get isModelInstalled => _status.modelInstalled;
  bool get isRunning => _status.running && _livePort > 0;
  int get livePort => _livePort;
  int get operationGeneration => _operationGeneration;

  bool matchesLiveEndpoint(SavedConnection connection) {
    if (!connection.isLocalDevice) return false;
    final token = _liveToken;
    if (!isRunning || token == null || token.isEmpty) return false;
    return connection.port == _livePort && connection.deploymentToken == token;
  }

  /// Re-reads the native worker and returns the same stable local account bound
  /// to its current live endpoint. Never starts/stops the worker or changes
  /// account identity. The token remains only in the in-memory connection.
  Future<SavedConnection?> refreshLiveConnection(
    SavedConnection connection,
  ) async {
    if (!connection.isLocalDevice) return null;
    if (!_initialized) {
      await refresh();
    } else {
      _onStatusEvent(await _platform.getStatus());
    }
    final token = _liveToken;
    if (!isRunning || token == null || token.isEmpty) return null;
    return connection.copyWith(port: _livePort, deploymentToken: token);
  }

  /// Foreground/Retry check for the bound on-device account. Re-reads the
  /// native runtime state (Android may have stopped or frozen the worker while
  /// Ares was in the background) and, only when it still claims this exact
  /// endpoint, probes private-loopback readiness with the account's own
  /// credential. Never starts, stops or downloads anything.
  Future<bool> verifyLiveEndpoint(SavedConnection connection) async {
    final token = connection.deploymentToken;
    if (!connection.isLocalDevice || token == null || token.isEmpty) {
      return false;
    }
    if (!_initialized) {
      await refresh();
    } else {
      _onStatusEvent(await _platform.getStatus());
    }
    if (!matchesLiveEndpoint(connection)) return false;
    final generation = _operationGeneration;
    final healthy = await _healthProbe(connection.port, token);
    return healthy &&
        generation == _operationGeneration &&
        matchesLiveEndpoint(connection);
  }

  /// Queries device capabilities and current disk/runtime state ONLY.
  /// Never initiates a download or starts inference.
  Future<void> refresh() async {
    _capabilities = await _platform.getCapabilities();
    if (_capabilities.supported) {
      _onStatusEvent(await _platform.getStatus());
      if (!_status.running) {
        _livePort = 0;
        _liveToken = null;
      }
      _statusSub ??= _platform.statusStream().listen(
        _onStatusEvent,
        onError: (_) {},
      );
    } else {
      _status = LocalRuntimeStatus.initial;
      _livePort = 0;
      _liveToken = null;
    }
    _initialized = true;
    notifyListeners();
  }

  void _onStatusEvent(LocalRuntimeStatus next) {
    if (next.generation < _nativeGeneration) return;
    _nativeGeneration = next.generation;
    _status = next;
    if (!next.running) {
      _livePort = 0;
      _liveToken = null;
    }
    notifyListeners();
  }

  Future<Map<String, Object?>> selectModel(String modelId) async {
    if (_startInFlight != null || _status.running || _status.isDownloading) {
      return const {
        'ok': false,
        'errorCode': 'model_switch_blocked',
        'error': 'Stop Local Hermes before changing models.',
      };
    }
    final result = await _platform.selectModel(modelId: modelId);
    if (result['ok'] == true) {
      await refresh();
    } else {
      notifyListeners();
    }
    return result;
  }

  Future<Map<String, Object?>> startDownload() async {
    if (!_capabilities.supported) {
      await refresh();
      if (!_capabilities.supported) {
        return const {'ok': false, 'errorCode': 'unsupported'};
      }
    }
    final res = await _platform.startDownload(modelId: _capabilities.model?.id);
    _onStatusEvent(await _platform.getStatus());
    notifyListeners();
    return res;
  }

  Future<void> pauseDownload() async {
    _onStatusEvent(await _platform.pauseDownload());
    notifyListeners();
  }

  Future<void> cancelDownload() async {
    _onStatusEvent(await _platform.cancelDownload());
    notifyListeners();
  }

  Future<bool> deleteModel() async {
    _operationGeneration++;
    _livePort = 0;
    _liveToken = null;
    final ok = await _platform.deleteModel(modelId: _capabilities.model?.id);
    _onStatusEvent(await _platform.getStatus());
    notifyListeners();
    return ok;
  }

  /// Single-flight start with generation fencing.
  /// If [stopRuntime] is called while a start is in flight, the late start
  /// compensates by stopping the worker and never exposes the stale endpoint.
  Future<LocalRuntimeStartResult> startRuntime() async {
    final existing = _startInFlight;
    if (existing != null) {
      if (_startGeneration == _operationGeneration) return existing;
      final waitingGeneration = _operationGeneration;
      await existing;
      if (waitingGeneration != _operationGeneration) {
        return const LocalRuntimeStartResult(ok: false, cancelled: true);
      }
      return startRuntime();
    }
    final pendingStop = _stopInFlight;
    if (pendingStop != null) {
      final waitingGeneration = _operationGeneration;
      await pendingStop;
      if (waitingGeneration != _operationGeneration) {
        return const LocalRuntimeStartResult(ok: false, cancelled: true);
      }
      return startRuntime();
    }

    if (!_initialized) {
      final waitingGeneration = _operationGeneration;
      await refresh();
      if (waitingGeneration != _operationGeneration) {
        return const LocalRuntimeStartResult(ok: false, cancelled: true);
      }
      return startRuntime();
    }
    if (!_capabilities.supported) {
      return const LocalRuntimeStartResult(
        ok: false,
        errorCode: 'unsupported',
        errorMessage: 'On-device local Hermes is not supported on this device.',
      );
    }

    final myGen = ++_operationGeneration;
    _startGeneration = myGen;
    final future = _performStart(myGen);
    _startInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_startInFlight, future)) {
        _startInFlight = null;
      }
    }
  }

  Future<LocalRuntimeStartResult> _performStart(int myGen) async {
    final result = await _platform.startRuntime(
      modelId: _capabilities.model?.id,
    );
    if (myGen != _operationGeneration) {
      if (result.ok) {
        await _stopNative();
      }
      return LocalRuntimeStartResult(
        ok: false,
        cancelled: true,
        generation: myGen,
        errorCode: 'cancelled',
        errorMessage: 'Local Hermes start was superseded.',
      );
    }
    if (!result.ok || result.port <= 0 || (result.token?.isEmpty ?? true)) {
      _livePort = 0;
      _liveToken = null;
      _onStatusEvent(await _platform.getStatus());
      notifyListeners();
      return result;
    }

    if (result.generation > _nativeGeneration) {
      _nativeGeneration = result.generation;
    }
    final healthy = await _healthProbe(result.port, result.token!);
    if (myGen != _operationGeneration) {
      await _stopNative();
      return LocalRuntimeStartResult(
        ok: false,
        cancelled: true,
        generation: myGen,
        errorCode: 'cancelled',
        errorMessage: 'Local Hermes start was cancelled before readiness.',
      );
    }
    if (!healthy) {
      await _stopNative();
      _livePort = 0;
      _liveToken = null;
      _onStatusEvent(await _platform.getStatus());
      notifyListeners();
      return LocalRuntimeStartResult(
        ok: false,
        generation: myGen,
        errorCode: 'health_check_failed',
        errorMessage:
            'Local Hermes started but failed its runtime readiness health check.',
      );
    }

    _livePort = result.port;
    _liveToken = result.token;
    _onStatusEvent(await _platform.getStatus());
    if (myGen != _operationGeneration) {
      await _stopNative();
      return const LocalRuntimeStartResult(ok: false, cancelled: true);
    }
    notifyListeners();
    return LocalRuntimeStartResult(
      ok: true,
      port: result.port,
      token: result.token,
      modelId: result.modelId,
      nCtx: result.nCtx,
      generation: myGen,
    );
  }

  Future<void> stopRuntime() async {
    _operationGeneration++;
    _livePort = 0;
    _liveToken = null;
    await _stopNative();
    _onStatusEvent(await _platform.getStatus());
    notifyListeners();
  }

  Future<Map<String, Object?>> loadLocalModel() async {
    final platform = _platform;
    if (platform is! LocalRuntimeModelControlPlatform) {
      final result = await startRuntime();
      return {'ok': result.ok, 'error': result.errorMessage};
    }
    final result = await (platform as LocalRuntimeModelControlPlatform)
        .loadLocalModel();
    _onStatusEvent(await _platform.getStatus());
    notifyListeners();
    return result;
  }

  /// Ensures the local backend is genuinely running & ready, then saves
  /// or updates the single stable local-device account in [connManager].
  /// Returns null if cancelled/superseded by a newer operation.
  Future<SavedConnection?> ensureRunningAndBind(
    ConnectionManager connManager, {
    String label = 'This device (Local Hermes)',
    bool Function()? isCurrent,
  }) async {
    if (!_initialized) {
      await refresh();
    }
    if (isCurrent != null && !isCurrent()) return null;
    final genBefore = _operationGeneration;
    var bindingGeneration = genBefore;
    var port = _livePort;
    var token = _liveToken;
    if (!(isRunning && token != null && await _healthProbe(port, token))) {
      if (_operationGeneration != genBefore ||
          (isCurrent != null && !isCurrent())) {
        return null;
      }
      final startRes = await startRuntime();
      if (startRes.cancelled) return null;
      if (!startRes.ok || startRes.token == null || startRes.port <= 0) {
        throw StateError(
          startRes.errorMessage ??
              'Could not start Local Hermes on this device.',
        );
      }
      bindingGeneration = startRes.generation;
      port = startRes.port;
      token = startRes.token;
    }
    bool ownsBinding() =>
        _operationGeneration == bindingGeneration &&
        (isCurrent == null || isCurrent()) &&
        isRunning &&
        _livePort == port &&
        _liveToken == token;
    if (!ownsBinding()) return null;
    try {
      final saved = await connManager.saveLocalDeviceConnection(
        port: port,
        sessionToken: token!,
        label: label,
        isCurrent: ownsBinding,
      );
      return ownsBinding() ? saved : null;
    } catch (_) {
      if (!ownsBinding()) return null;
      rethrow;
    }
  }

  @override
  void dispose() {
    unawaited(_statusSub?.cancel());
    _statusSub = null;
    super.dispose();
  }
}
