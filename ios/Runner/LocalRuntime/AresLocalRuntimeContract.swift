import Foundation

/// Pure (Foundation-only) wire contract for `com.hermesagent.ares/local_runtime`
/// on iOS: catalog, preflight maths and every map shape Dart reads.
///
/// Mirrors the Android `LocalRuntimeBridge`/`FullRuntimeContract`/`LocalRuntimeCatalog`
/// so `MethodChannelLocalRuntimePlatform` in `lib/core/services/local_runtime_platform.dart`
/// needs no iOS branch. Compiled into Runner and RunnerTests only for the
/// `*-localruntime` configurations; kept free of Flutter/Python so XCTest can
/// exercise it directly.
enum AresLocalRuntimeContract {
  static let methodChannel = "com.hermesagent.ares/local_runtime"
  static let eventChannel = "com.hermesagent.ares/local_runtime_events"

  /// Every method the Dart side invokes (see local_runtime_platform.dart) plus
  /// the Android extras, so the iOS host never answers `notImplemented` for a
  /// method Android implements.
  static let methodNames: [String] = [
    "getCapabilities", "getStatus", "selectModel", "startDownload", "pauseDownload",
    "cancelDownload", "deleteModel", "startRuntime", "stopRuntime", "runtimeCapabilities",
    "setBackgroundEnabled", "setBackgroundWork", "unloadLocalModel", "loadLocalModel",
  ]

  static let profile = "mobile-full"
  static let localProviderId = "ares-local"
  static let hermesForkCommit = "dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9"
  static let hermesUpstreamBaseCommit = "13bed071c448c7b2d63a89cc1db1eae2005aaf35"
  static let hermesForkBranch = "feat/ares-mobile-full"
  static let llamaCppCommit = "1579b02545274244eb159d204218d8dfab37baf0"
  static let backgroundUnloadDelaySeconds: TimeInterval = 3

  /// iOS cannot keep an embedded interpreter serving while suspended, so the
  /// profile is foreground-only (Android uses a foreground service).
  static let profileFlags: [String: Any] = [
    "profile": profile,
    "basicChatTextOnly": false,
    "backgroundSupported": false,
  ]

  static func shortSha(_ sha: String) -> String { String(sha.prefix(8)) }

  static func backgroundEnabledReply(status: [String: Any]) -> [String: Any] {
    status.merging([
      "ok": false,
      "enabled": false,
      "errorCode": "unavailable",
      "error": "iOS suspends the app in the background; Local Hermes runs while Ares is open.",
    ]) { _, new in new }
  }

  static func unknownModelReply() -> [String: Any] {
    ["ok": false, "errorCode": "unknown_model", "error": "Unsupported local model id."]
  }
}

/// One allow-listed GGUF (same pins as Android `LocalRuntimeCatalog`).
struct AresPinnedModel: Equatable {
  let id: String
  let displayName: String
  let filename: String
  let repository: String
  let revision: String
  let downloadUrl: String
  let expectedBytes: Int64
  let expectedSha256: String
  let license: String
  let fp16KvBytesAt4096: Int64
  let estimatedMinRuntimeRamBytes: Int64
  var capabilityLabel = "Basic chat only"
  var description = "Small default model with a 2K context, non-thinking replies and no tools."
  var minimumTotalRamBytes: Int64 = 6_000_000_000
  var ramRequirementLabel = "6 GB+"
  var recommendedRamLabel = "8 GB recommended"
  var accelerationDescription =
    "llama.cpp with Metal on device (CPU in the Simulator); physical-device performance is unverified."
  var experimental = true
  var supportsTools = false
  var maxContextLength = 4096
  var decodeBackend = "llama.cpp"

  var totalDownloadBytes: Int64 { expectedBytes }
}

enum AresLocalRuntimeCatalog {
  static let defaultModelId = "qwen3-0.6b-q8_0"

  static let qwen3_0_6bQ8 = AresPinnedModel(
    id: defaultModelId,
    displayName: "Qwen3 0.6B (Q8_0)",
    filename: "Qwen3-0.6B-Q8_0.gguf",
    repository: "https://huggingface.co/Qwen/Qwen3-0.6B-GGUF",
    revision: "23749fefcc72300e3a2ad315e1317431b06b590a",
    downloadUrl:
      "https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/23749fefcc72300e3a2ad315e1317431b06b590a/Qwen3-0.6B-Q8_0.gguf",
    expectedBytes: 639_446_688,
    expectedSha256: "9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031",
    license: "Apache-2.0",
    fp16KvBytesAt4096: 469_762_048,
    estimatedMinRuntimeRamBytes: 1_600_000_000
  )

  /// Phase 1 ships only the small default model on iOS; the Android 12–16 GB
  /// tool-capable models are outside iPhone memory budgets and unverified here.
  static let models: [AresPinnedModel] = [qwen3_0_6bQ8]

  static func model(byId id: String?) -> AresPinnedModel? {
    guard let id else { return qwen3_0_6bQ8 }
    return models.first { $0.id == id }
  }

  /// Bound iOS KV allocation independently of the larger Android budgets.
  static func recommendedContextLength(totalRamBytes: Int64, availableRamBytes: Int64) -> Int {
    return 2048 // Fixed conservative iOS KV budget until physical-device validation.
  }

  static func recommendedContextLength(
    model: AresPinnedModel, totalRamBytes: Int64, availableRamBytes: Int64
  ) -> Int {
    model.supportsTools
      ? model.maxContextLength
      : recommendedContextLength(totalRamBytes: totalRamBytes, availableRamBytes: availableRamBytes)
  }

  static func recommendedThreads(activeProcessorCount cores: Int) -> Int {
    cores >= 6 ? 4 : 2
  }

  /// All artifact bytes + 300 MiB headroom for download and verification.
  static func requiredFreeStorageBytes(_ model: AresPinnedModel) -> Int64 {
    model.totalDownloadBytes + 300 * 1024 * 1024
  }
}

struct AresDevicePreflight: Equatable {
  var supported: Bool
  var unsupportedReason: String?
  var abi: String
  var osMajorVersion: Int
  var totalRamBytes: Int64
  var availableRamBytes: Int64
  var freeStorageBytes: Int64
  var recommendedContextLength: Int
  var recommendedThreads: Int
  var storageSufficient: Bool
  var memorySufficient: Bool

  static func evaluate(
    model: AresPinnedModel,
    isArm64: Bool,
    osMajorVersion: Int,
    totalRamBytes: Int64,
    availableRamBytes: Int64,
    freeStorageBytes: Int64,
    activeProcessorCount: Int
  ) -> AresDevicePreflight {
    let reason: String? = !isArm64 ? "unsupported_abi" : (osMajorVersion < 16 ? "unsupported_os" : nil)
    return AresDevicePreflight(
      supported: reason == nil,
      unsupportedReason: reason,
      abi: isArm64 ? "arm64" : "unknown",
      osMajorVersion: osMajorVersion,
      totalRamBytes: totalRamBytes,
      availableRamBytes: availableRamBytes,
      freeStorageBytes: freeStorageBytes,
      recommendedContextLength: AresLocalRuntimeCatalog.recommendedContextLength(
        model: model, totalRamBytes: totalRamBytes, availableRamBytes: availableRamBytes),
      recommendedThreads: AresLocalRuntimeCatalog.recommendedThreads(
        activeProcessorCount: activeProcessorCount),
      storageSufficient: freeStorageBytes >= AresLocalRuntimeCatalog.requiredFreeStorageBytes(model),
      memorySufficient: totalRamBytes >= model.minimumTotalRamBytes && availableRamBytes >= model.estimatedMinRuntimeRamBytes
    )
  }
}

/// Download progress snapshot (mirrors Android `LocalModelDownloader.Snapshot`).
struct AresDownloadSnapshot: Equatable {
  enum State: String { case idle, downloading, verifying, paused, ready, error }
  var state: State
  var downloadedBytes: Int64
  var totalBytes: Int64
  var errorCode: String?
  var errorMessage: String?
}

/// Runtime fields owned by the bridge, rendered into the status map.
struct AresRuntimeSnapshot: Equatable {
  var supported: Bool
  var runtimeState: String = "stopped"  // stopped | starting | running | stopping | error
  var port: Int = 0
  var nCtx: Int = 0
  var errorCode: String?
  var errorMessage: String?
  var localModelLoaded = false
  var localModelUnloadedForBackground = false
  var appForeground = true
  var generation: Int64 = 0
}

extension AresLocalRuntimeContract {
  static func modelMap(_ model: AresPinnedModel, preflight: AresDevicePreflight) -> [String: Any] {
    [
      "id": model.id,
      "displayName": model.displayName,
      "filename": model.filename,
      "repository": model.repository,
      "revision": model.revision,
      "expectedBytes": model.expectedBytes,
      "expectedSha256": model.expectedSha256,
      "license": model.license,
      "fp16KvBytesAt4096": model.fp16KvBytesAt4096,
      "capabilityLabel": model.capabilityLabel,
      "description": model.description,
      "estimatedMinRuntimeRamBytes": model.estimatedMinRuntimeRamBytes,
      "minimumTotalRamBytes": model.minimumTotalRamBytes,
      "ramRequirementLabel": model.ramRequirementLabel,
      "recommendedRamLabel": model.recommendedRamLabel,
      "accelerationDescription": model.accelerationDescription,
      "experimental": model.experimental,
      "supportsTools": model.supportsTools,
      "maxContextLength": model.maxContextLength,
      "decodeBackend": model.decodeBackend,
      "totalDownloadBytes": model.totalDownloadBytes,
      "requiredFreeStorageBytes": AresLocalRuntimeCatalog.requiredFreeStorageBytes(model),
      "recommendedContextLength": preflight.recommendedContextLength,
      "recommendedThreads": preflight.recommendedThreads,
      "storageSufficient": preflight.storageSufficient,
      "memorySufficient": preflight.memorySufficient,
      "draftExpectedBytes": 0,
      "draftExpectedSha256": "",
    ]
  }

  static func capabilitiesMap(
    selected: AresPinnedModel,
    preflight: AresDevicePreflight,
    preflightFor: (AresPinnedModel) -> AresDevicePreflight
  ) -> [String: Any] {
    var map: [String: Any] = [
      "supported": preflight.supported,
      "buildEnabled": true,
      "abi": preflight.abi,
      // Dart reads `apiLevel` as an int; on iOS it carries the OS major version.
      "apiLevel": preflight.osMajorVersion,
      "platform": "ios",
      "totalRamBytes": preflight.totalRamBytes,
      "availableRamBytes": preflight.availableRamBytes,
      "freeStorageBytes": preflight.freeStorageBytes,
      "requiredFreeStorageBytes": AresLocalRuntimeCatalog.requiredFreeStorageBytes(selected),
      "estimatedMinRuntimeRamBytes": selected.estimatedMinRuntimeRamBytes,
      "recommendedContextLength": preflight.recommendedContextLength,
      "recommendedThreads": preflight.recommendedThreads,
      "storageSufficient": preflight.storageSufficient,
      "memorySufficient": preflight.memorySufficient,
      "runtimeForkCommit": hermesForkCommit,
      "runtimeForkShort": shortSha(hermesForkCommit),
      "runtimeUpstreamBaseCommit": hermesUpstreamBaseCommit,
      "runtimeUpstreamBaseShort": shortSha(hermesUpstreamBaseCommit),
      "runtimeForkBranch": hermesForkBranch,
      "runtimePublishedUpstream": false,
      "llamaCppCommit": llamaCppCommit,
      "singlePinnedModelOnly": AresLocalRuntimeCatalog.models.count == 1,
      "basicChatTextOnly": profileFlags["basicChatTextOnly"] as? Bool ?? false,
      "model": modelMap(selected, preflight: preflight),
      "models": AresLocalRuntimeCatalog.models.map { modelMap($0, preflight: preflightFor($0)) },
    ]
    if let reason = preflight.unsupportedReason { map["reason"] = reason }
    return map
  }

  /// Non-secret status map. NEVER contains session tokens or credentials.
  static func statusMap(
    runtime: AresRuntimeSnapshot, modelId: String, download: AresDownloadSnapshot
  ) -> [String: Any] {
    let running = runtime.runtimeState == "running"
    var map: [String: Any] = [
      "supported": runtime.supported,
      "runtimeState": runtime.runtimeState,
      "running": running && runtime.port > 0,
      "port": running ? runtime.port : 0,
      "nCtx": running ? runtime.nCtx : 0,
      "modelId": modelId,
      "modelInstalled": download.state == .ready,
      "localModelLoaded": runtime.localModelLoaded,
      "downloadState": download.state.rawValue,
      "downloadedBytes": download.downloadedBytes,
      "totalBytes": download.totalBytes,
      "generation": runtime.generation,
      "networkEnabled": true,
      "backgroundEnabled": false,
      "backgroundWorkCount": 0,
      "foregroundServiceActive": false,
      "appForeground": runtime.appForeground,
      "localModelUnloadedForBackground": runtime.localModelUnloadedForBackground,
    ]
    if let v = runtime.errorCode { map["runtimeErrorCode"] = v }
    if let v = runtime.errorMessage { map["runtimeErrorMessage"] = v }
    if let v = download.errorCode { map["downloadErrorCode"] = v }
    if let v = download.errorMessage { map["downloadErrorMessage"] = v }
    return map
  }

  static func runtimeCapabilitiesMap(selectedModelId: String, pythonReady: Bool) -> [String: Any] {
    profileFlags.merging([
      "networkEnabled": true,
      "cloudProviders": true,
      "localModelForegroundOnly": true,
      "localProviderId": localProviderId,
      "localModelId": selectedModelId,
      // iOS forbids fork/exec: no Python CLI launcher and no shell/terminal tool.
      "pythonLauncherPresent": false,
      "pythonLauncherPath": "",
      "shell": "",
      "embeddedPythonReady": pythonReady,
      "backgroundWorkSupported": false,
      "iosPolicy": "bundled-fixed-tools-v1",
      "runtimeCodeInstallSupported": false,
      "foregroundServiceType": "",
      "backgroundEnabled": false,
      "notificationPermissionGranted": false,
      "bundledProviderSdks": ["openai", "anthropic", "mistralai", "boto3", "google-auth", "azure-identity"],
      "unavailableProviderSdks": [String: String](),
    ]) { _, new in new }
  }

  /// Maps the Python `start_local_hermes` JSON reply onto the Dart
  /// `LocalRuntimeStartResult` shape. The token is ONLY in this direct reply.
  static func startReply(
    python: [String: Any], model: AresPinnedModel, defaultCtx: Int, generation: Int64
  ) -> [String: Any] {
    guard python["ok"] as? Bool == true else {
      return [
        "ok": false,
        "errorCode": (python["error_code"] as? String) ?? "startup_failed",
        "error": (python["error"] as? String) ?? "Local Hermes failed to start.",
        "generation": generation,
      ]
    }
    let port = (python["port"] as? NSNumber)?.intValue ?? 0
    let token = (python["token"] as? String) ?? ""
    guard port > 0, !token.isEmpty else {
      return [
        "ok": false,
        "errorCode": "invalid_endpoint",
        "error": "Local Hermes did not return a valid loopback endpoint.",
        "generation": generation,
      ]
    }
    return [
      "ok": true,
      "port": port,
      "token": token,
      "modelId": model.id,
      "nCtx": (python["n_ctx"] as? NSNumber)?.intValue ?? defaultCtx,
      "generation": generation,
      "localModelLoaded": python["model_loaded"] as? Bool ?? false,
      "pythonCliReady": false,
      "pythonCliError": "ios_no_subprocess",
      "localProviderId": localProviderId,
      "defaultProvider": (python["default_provider"] as? String) ?? "",
    ]
  }
}
