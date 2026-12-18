import Darwin
import Foundation
import os.log
import UIKit

/// Native iOS coordinator for the experimental in-process Local Hermes runtime.
///
/// Mirrors Android's `LocalRuntimeBridge`:
/// - Initializes embedded CPython 3.14 once on a serial background queue.
/// - Extracts the SHA-256-verified Hermes runtime snapshot into
///   `Application Support/local-hermes/snapshots` (excluded from iCloud backup).
/// - Starts/stops the Hermes ASGI dashboard on `127.0.0.1` + in-process
///   `AresLlama.framework` (Metal / CPU) via `ares_local_runtime.ios_entrypoint`.
/// - Emits ONLY non-secret status snapshots via `eventListener`; the per-launch
///   session token is returned ONLY in the direct `startRuntime` callback.
final class AresLocalRuntimeBridge {
  static let shared = AresLocalRuntimeBridge()

  private let log = OSLog(subsystem: "com.hermesagent.ares", category: "local-runtime")
  private let downloader = AresLocalModelDownloader()
  private let ctrlQueue = DispatchQueue(label: "com.hermesagent.ares.localruntime.ctrl", qos: .userInitiated)
  private let stateLock = NSLock()
  private let prefsKeySelectedModel = "ares_local_runtime_selected_model_id"

  private var selectedModelId: String
  private var snapshot: AresRuntimeSnapshot
  private var hermesSourceDir: String?
  private var startInFlight = false
  private var pendingBackgroundUnload: DispatchWorkItem?
  private var eventListener: (([String: Any]) -> Void)?

  private let runtimeRoot: URL
  private let hermesHome: URL
  private let hermesTmp: URL
  private let snapshotsRoot: URL

  private init() {
    let saved = UserDefaults.standard.string(forKey: prefsKeySelectedModel)
    self.selectedModelId = AresLocalRuntimeCatalog.model(byId: saved)?.id ?? AresLocalRuntimeCatalog.defaultModelId
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    self.runtimeRoot = appSupport.appendingPathComponent("local-hermes", isDirectory: true)
    self.hermesHome = runtimeRoot.appendingPathComponent("home", isDirectory: true)
    self.hermesTmp = FileManager.default.temporaryDirectory.appendingPathComponent("hermes-tmp", isDirectory: true)
    self.snapshotsRoot = runtimeRoot.appendingPathComponent("snapshots", isDirectory: true)
    AresLocalModelDownloader.ensureExcludedDirectory(runtimeRoot)
    AresLocalModelDownloader.ensureExcludedDirectory(hermesHome)
    AresLocalModelDownloader.ensureExcludedDirectory(snapshotsRoot)
    try? FileManager.default.createDirectory(at: hermesTmp, withIntermediateDirectories: true)

    let preflight = Self.devicePreflight(for: AresLocalRuntimeCatalog.qwen3_0_6bQ8, storageURL: runtimeRoot)
    self.snapshot = AresRuntimeSnapshot(supported: preflight.supported)

    registerLifecycleObservers()
    verifyPreStagedModelsAsync()
  }

  private func registerLifecycleObservers() {
    let nc = NotificationCenter.default
    nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
      self?.onAppVisibilityChanged(foreground: false)
    }
    nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
      self?.onAppVisibilityChanged(foreground: true)
    }
    nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
      self?.onMemoryWarning()
    }
  }

  private func verifyPreStagedModelsAsync() {
    ctrlQueue.async { [weak self] in
      guard let self else { return }
      var changed = false
      for model in AresLocalRuntimeCatalog.models {
        let finalURL = self.downloader.modelFile(for: model)
        let markerURL = self.downloader.verifiedMarker(for: model)
        if FileManager.default.fileExists(atPath: finalURL.path) &&
           !FileManager.default.fileExists(atPath: markerURL.path) {
          if self.downloader.verifyInstalledModel(model) {
            changed = true
          }
        }
      }
      if changed { self.emitStatus() }
    }
  }

  private func currentModel() -> AresPinnedModel {
    stateLock.lock()
    let id = selectedModelId
    stateLock.unlock()
    return AresLocalRuntimeCatalog.model(byId: id) ?? AresLocalRuntimeCatalog.qwen3_0_6bQ8
  }

  func setEventListener(_ listener: (([String: Any]) -> Void)?) {
    stateLock.lock()
    eventListener = listener
    stateLock.unlock()
    if listener != nil { emitStatus() }
  }

  private func emitStatus() {
    let payload = getStatus()
    stateLock.lock()
    let listener = eventListener
    stateLock.unlock()
    guard let listener else { return }
    DispatchQueue.main.async { listener(payload) }
  }

  // MARK: - Device preflight

  private static func availableMemoryBytes() -> Int64 {
    let procAvail = Int64(os_proc_available_memory())
    if procAvail > 0 { return procAvail }
    // In iOS Simulator os_proc_available_memory() may return 0; fall back to host_statistics64.
    var pageSize: vm_size_t = 0
    host_page_size(mach_host_self(), &pageSize)
    var vmStat = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &vmStat) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    if kr == KERN_SUCCESS {
      let availPages = Int64(vmStat.free_count) + Int64(vmStat.inactive_count)
      return min(Int64(ProcessInfo.processInfo.physicalMemory), availPages * Int64(pageSize))
    }
    return Int64(ProcessInfo.processInfo.physicalMemory) / 2
  }

  private static func freeStorageBytes(at url: URL) -> Int64 {
    if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]) {
      if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
        return important
      }
      if let standard = values.volumeAvailableCapacity, standard > 0 {
        return Int64(standard)
      }
    }
    return 0
  }

  private static func devicePreflight(for model: AresPinnedModel, storageURL: URL) -> AresDevicePreflight {
    #if arch(arm64)
    let isArm64 = true
    #else
    let isArm64 = false
    #endif
    let osMajor = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    let totalRam = Int64(ProcessInfo.processInfo.physicalMemory)
    let availRam = availableMemoryBytes()
    let freeStorage = freeStorageBytes(at: storageURL)
    let cores = ProcessInfo.processInfo.activeProcessorCount
    return AresDevicePreflight.evaluate(
      model: model,
      isArm64: isArm64,
      osMajorVersion: osMajor,
      totalRamBytes: totalRam,
      availableRamBytes: availRam,
      freeStorageBytes: freeStorage,
      activeProcessorCount: cores
    )
  }

  // MARK: - Channel methods

  func getCapabilities() -> [String: Any] {
    let selected = currentModel()
    let preflight = Self.devicePreflight(for: selected, storageURL: runtimeRoot)
    return AresLocalRuntimeContract.capabilitiesMap(selected: selected, preflight: preflight) { model in
      Self.devicePreflight(for: model, storageURL: self.runtimeRoot)
    }
  }

  func getStatus() -> [String: Any] {
    let model = currentModel()
    let dl = downloader.snapshot(for: model)
    stateLock.lock()
    let snap = snapshot
    stateLock.unlock()
    return AresLocalRuntimeContract.statusMap(runtime: snap, modelId: model.id, download: dl)
  }

  func runtimeCapabilities() -> [String: Any] {
    let model = currentModel()
    let pyReady = ares_py_is_initialized() != 0
    return AresLocalRuntimeContract.runtimeCapabilitiesMap(selectedModelId: model.id, pythonReady: pyReady)
  }

  func selectModel(modelId: String?) -> [String: Any] {
    guard let model = AresLocalRuntimeCatalog.model(byId: modelId) else {
      return AresLocalRuntimeContract.unknownModelReply()
    }
    stateLock.lock()
    if snapshot.runtimeState == "running" || snapshot.runtimeState == "starting" {
      stateLock.unlock()
      return ["ok": false, "errorCode": "runtime_running", "error": "Stop Local Hermes before switching models."]
    }
    selectedModelId = model.id
    UserDefaults.standard.set(model.id, forKey: prefsKeySelectedModel)
    stateLock.unlock()
    emitStatus()
    return ["ok": true, "modelId": model.id]
  }

  func startDownload(modelId: String?, completion: @escaping ([String: Any]) -> Void) {
    let model: AresPinnedModel
    if let modelId {
      guard let found = AresLocalRuntimeCatalog.model(byId: modelId) else {
        completion(AresLocalRuntimeContract.unknownModelReply())
        return
      }
      model = found
    } else {
      model = currentModel()
    }
    downloader.startDownload(
      model: model,
      onUpdate: { [weak self] _ in self?.emitStatus() },
      completion: { [weak self] reply in
        self?.emitStatus()
        DispatchQueue.main.async { completion(reply) }
      }
    )
  }

  func pauseDownload() -> [String: Any] {
    _ = downloader.pauseDownload()
    emitStatus()
    return getStatus()
  }

  func cancelDownload() -> [String: Any] {
    _ = downloader.cancelDownload()
    emitStatus()
    return getStatus()
  }

  func deleteModel(modelId: String?, completion: @escaping ([String: Any]) -> Void) {
    let model = (modelId != nil ? AresLocalRuntimeCatalog.model(byId: modelId) : currentModel()) ?? currentModel()
    ctrlQueue.async { [weak self] in
      guard let self else { return }
      self.stateLock.lock()
      let running = self.snapshot.runtimeState == "running" || self.snapshot.runtimeState == "starting"
      self.stateLock.unlock()
      if running {
        _ = self.callPythonJSON(module: "ares_local_runtime.ios_entrypoint", function: "unload_local_model_json",
                                payload: ["reason": "delete_model"])
        self.stateLock.lock()
        self.snapshot.localModelLoaded = false
        self.stateLock.unlock()
      }
      let ok = self.downloader.deleteModel(model)
      self.emitStatus()
      DispatchQueue.main.async { completion(["ok": ok, "modelId": model.id]) }
    }
  }

  func setBackgroundEnabled(_ enabled: Bool) -> [String: Any] {
    AresLocalRuntimeContract.backgroundEnabledReply(status: getStatus())
  }

  func setBackgroundWork(workId: String?, active: Bool, label: String?) -> [String: Any] {
    var map = getStatus()
    map["ok"] = false
    map["errorCode"] = "unavailable"
    return map
  }

  // MARK: - Embedded Python + Hermes lifecycle

  private func ensurePythonAndHermesOnCtrlQueue() -> Result<String, NSError> {
    guard let resourcePath = Bundle.main.resourcePath else {
      return .failure(NSError(domain: "AresLocalRuntime", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "Missing app bundle resourcePath."]))
    }
    if ares_py_is_initialized() == 0 {
      let pyHome = (resourcePath as NSString).appendingPathComponent("python")
      let appPath = (resourcePath as NSString).appendingPathComponent("app")
      let pkgsPath = (resourcePath as NSString).appendingPathComponent("app_packages")
      var errPtr: UnsafeMutablePointer<CChar>?
      let rc = ares_py_initialize(pyHome, appPath, pkgsPath, &errPtr)
      if rc != 0 {
        let msg = errPtr.map { String(cString: $0) } ?? "Unknown CPython init error"
        if let errPtr { ares_py_free(errPtr) }
        os_log("CPython init failed: %{public}@", log: log, type: .error, msg)
        return .failure(NSError(domain: "AresLocalRuntime", code: 2, userInfo: [NSLocalizedDescriptionKey: msg]))
      }
      os_log("Embedded CPython initialized", log: log, type: .info)
    }

    if let cached = hermesSourceDir, FileManager.default.fileExists(atPath: cached) {
      return .success(cached)
    }

    let hermesBundleDir = (resourcePath as NSString).appendingPathComponent("hermes")
    let archivePath = (hermesBundleDir as NSString).appendingPathComponent("hermes-mobile-runtime.tgz")
    let manifestPath = (hermesBundleDir as NSString).appendingPathComponent("hermes-mobile-runtime.manifest.json")
    guard FileManager.default.fileExists(atPath: archivePath),
          FileManager.default.fileExists(atPath: manifestPath)
    else {
      return .failure(NSError(domain: "AresLocalRuntime", code: 3,
                              userInfo: [NSLocalizedDescriptionKey: "Bundled Hermes runtime archive missing from app bundle."]))
    }

    let extractReply = callPythonJSON(
      module: "ares_local_runtime.ios_entrypoint",
      function: "extract_hermes_snapshot_json",
      payload: [
        "archive_path": archivePath,
        "manifest_path": manifestPath,
        "snapshot_root": snapshotsRoot.path,
      ]
    )
    guard extractReply["ok"] as? Bool == true,
          let sourceDir = extractReply["source_dir"] as? String, !sourceDir.isEmpty
    else {
      let msg = (extractReply["error"] as? String) ?? "Failed to extract Hermes runtime snapshot."
      os_log("Hermes snapshot extraction failed: %{public}@", log: log, type: .error, msg)
      return .failure(NSError(domain: "AresLocalRuntime", code: 4, userInfo: [NSLocalizedDescriptionKey: msg]))
    }
    AresLocalModelDownloader.excludeFromBackup(URL(fileURLWithPath: sourceDir))
    hermesSourceDir = sourceDir
    return .success(sourceDir)
  }

  private func llamaLibraryPath() -> String {
    if let fwRoot = Bundle.main.privateFrameworksPath {
      let path = (fwRoot as NSString).appendingPathComponent("AresLlama.framework/AresLlama")
      if FileManager.default.fileExists(atPath: path) {
        return path
      }
    }
    return "@rpath/AresLlama.framework/AresLlama"
  }

  private func defaultGpuLayers() -> Int {
    if let raw = ProcessInfo.processInfo.environment["ARES_LLAMA_GPU_LAYERS"], let val = Int(raw) {
      return val
    }
    #if targetEnvironment(simulator)
    // iOS Simulator's emulated Metal layer exhibits Q8_0 logit degeneration;
    // default to CPU + Accelerate in Simulator and full Metal offload on device.
    return 0
    #else
    return -1
    #endif
  }

  func runSelftest() -> [String: Any] {
    callPythonJSON(
      module: "ares_local_runtime.ios_entrypoint",
      function: "selftest_json",
      payload: ["llama_library_path": llamaLibraryPath()]
    )
  }

  func pythonRuntimeStatus() -> [String: Any] {
    callPythonJSON(
      module: "ares_local_runtime.ios_entrypoint",
      function: "get_runtime_status_json",
      payload: [:]
    )
  }

  func llamaModelInfo() -> [String: Any] {
    callPythonJSON(
      module: "ares_local_runtime.ios_entrypoint",
      function: "llama_model_info_json",
      payload: [:]
    )
  }

  private func callPythonJSON(module: String, function: String, payload: [String: Any]) -> [String: Any] {
    guard let data = try? JSONSerialization.data(withJSONObject: payload),
          let argStr = String(data: data, encoding: .utf8)
    else {
      return ["ok": false, "error_code": "encode_failed", "error": "Failed to encode JSON payload."]
    }
    guard let rawPtr = ares_py_call_json(module, function, argStr) else {
      return ["ok": false, "error_code": "python_null", "error": "Embedded Python returned NULL."]
    }
    defer { ares_py_free(rawPtr) }
    guard let rawData = String(cString: rawPtr).data(using: .utf8),
          let parsed = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any]
    else {
      return ["ok": false, "error_code": "invalid_json", "error": "Embedded Python returned non-JSON."]
    }
    return parsed
  }

  func startRuntime(modelId: String?, completion: @escaping ([String: Any]) -> Void) {
    let model: AresPinnedModel
    if let modelId {
      guard let found = AresLocalRuntimeCatalog.model(byId: modelId) else {
        completion(AresLocalRuntimeContract.unknownModelReply())
        return
      }
      model = found
    } else {
      model = currentModel()
    }

    stateLock.lock()
    if startInFlight {
      let gen = snapshot.generation
      stateLock.unlock()
      completion(["ok": false, "errorCode": "start_in_progress", "error": "Local Hermes is already starting.", "generation": gen])
      return
    }
    startInFlight = true
    snapshot.generation += 1
    let myGen = snapshot.generation
    snapshot.runtimeState = "starting"
    snapshot.errorCode = nil
    snapshot.errorMessage = nil
    stateLock.unlock()
    emitStatus()

    ctrlQueue.async { [weak self] in
      guard let self else { return }
      defer {
        self.stateLock.lock()
        self.startInFlight = false
        self.stateLock.unlock()
      }

      let preflight = Self.devicePreflight(for: model, storageURL: self.runtimeRoot)
      guard preflight.supported else {
        self.failStart(generation: myGen, code: preflight.unsupportedReason ?? "unsupported",
                       message: "This iOS device is not supported for Local Hermes.", completion: completion)
        return
      }

      let initRes = self.ensurePythonAndHermesOnCtrlQueue()
      let sourceDir: String
      switch initRes {
      case .success(let dir):
        sourceDir = dir
      case .failure(let err):
        self.failStart(generation: myGen, code: "python_init_failed", message: err.localizedDescription, completion: completion)
        return
      }

      // Check if model is installed (including newly pre-staged files).
      let hasModel = self.downloader.isModelVerified(model) || self.downloader.verifyInstalledModel(model)
      // A cloud-only runtime remains usable when local inference exceeds the
      // device budget. Never load weights implicitly just because they exist.
      self.stateLock.lock()
      let foreground = self.snapshot.appForeground
      self.stateLock.unlock()
      let modelPath = hasModel && preflight.memorySufficient && foreground ? self.downloader.modelFile(for: model).path : ""

      let pyReply = self.callPythonJSON(
        module: "ares_local_runtime.ios_entrypoint",
        function: "start_local_hermes_json",
        payload: [
          "home_dir": self.hermesHome.path,
          "source_dir": sourceDir,
          "model_path": modelPath,
          "model_id": model.id,
          "n_ctx": preflight.recommendedContextLength,
          "n_threads": preflight.recommendedThreads,
          "tmp_dir": self.hermesTmp.path,
          "supports_tools": model.supportsTools,
          "llama_library_path": self.llamaLibraryPath(),
          "n_gpu_layers": self.defaultGpuLayers(),
        ]
      )

      // Check generation fencing in case stopRuntime raced with startRuntime.
      self.stateLock.lock()
      let stale = self.snapshot.generation != myGen
      self.stateLock.unlock()
      if stale {
        _ = self.callPythonJSON(module: "ares_local_runtime.ios_entrypoint", function: "stop_local_hermes_json", payload: [:])
        DispatchQueue.main.async {
          completion(["ok": false, "cancelled": true, "generation": myGen])
        }
        return
      }

      var mapped = AresLocalRuntimeContract.startReply(
        python: pyReply, model: model, defaultCtx: preflight.recommendedContextLength, generation: myGen
      )

      // Visibility may change while CPython/model startup is in flight.
      self.stateLock.lock()
      let nowForeground = self.snapshot.appForeground
      self.stateLock.unlock()
      if !nowForeground && mapped["localModelLoaded"] as? Bool == true {
        _ = self.callPythonJSON(module: "ares_local_runtime.ios_entrypoint", function: "unload_local_model_json", payload: ["reason": "background"])
        mapped["localModelLoaded"] = false
      }
      self.stateLock.lock()
      if mapped["ok"] as? Bool == true {
        self.snapshot.runtimeState = "running"
        self.snapshot.port = (mapped["port"] as? Int) ?? 0
        self.snapshot.nCtx = (mapped["nCtx"] as? Int) ?? preflight.recommendedContextLength
        self.snapshot.localModelLoaded = (mapped["localModelLoaded"] as? Bool) ?? false
        self.snapshot.localModelUnloadedForBackground = !nowForeground && hasModel
        self.snapshot.errorCode = nil
        self.snapshot.errorMessage = nil
        os_log("Local Hermes started on 127.0.0.1:%d (modelLoaded=%{public}d, nCtx=%d)",
               log: self.log, type: .info, self.snapshot.port, self.snapshot.localModelLoaded ? 1 : 0, self.snapshot.nCtx)
      } else {
        self.snapshot.runtimeState = "error"
        self.snapshot.port = 0
        self.snapshot.localModelLoaded = false
        self.snapshot.errorCode = mapped["errorCode"] as? String
        self.snapshot.errorMessage = mapped["error"] as? String
        os_log("Local Hermes start failed: %{public}@",
               log: self.log, type: .error, self.snapshot.errorMessage ?? "unknown")
      }
      self.stateLock.unlock()
      self.emitStatus()
      DispatchQueue.main.async { completion(mapped) }
    }
  }

  private func failStart(generation: Int64, code: String, message: String, completion: @escaping ([String: Any]) -> Void) {
    stateLock.lock()
    if snapshot.generation == generation {
      snapshot.runtimeState = "error"
      snapshot.port = 0
      snapshot.localModelLoaded = false
      snapshot.errorCode = code
      snapshot.errorMessage = message
    }
    stateLock.unlock()
    emitStatus()
    DispatchQueue.main.async {
      completion(["ok": false, "errorCode": code, "error": message, "generation": generation])
    }
  }

  func stopRuntime(completion: @escaping ([String: Any]) -> Void) {
    stateLock.lock()
    snapshot.generation += 1
    snapshot.runtimeState = "stopping"
    pendingBackgroundUnload?.cancel()
    pendingBackgroundUnload = nil
    stateLock.unlock()
    emitStatus()

    ctrlQueue.async { [weak self] in
      guard let self else { return }
      var reply: [String: Any] = ["ok": true, "was_running": false]
      if ares_py_is_initialized() != 0 {
        reply = self.callPythonJSON(module: "ares_local_runtime.ios_entrypoint", function: "stop_local_hermes_json", payload: [:])
      }
      self.stateLock.lock()
      self.snapshot.runtimeState = "stopped"
      self.snapshot.port = 0
      self.snapshot.nCtx = 0
      self.snapshot.localModelLoaded = false
      self.snapshot.localModelUnloadedForBackground = false
      self.snapshot.errorCode = nil
      self.snapshot.errorMessage = nil
      self.stateLock.unlock()
      self.emitStatus()
      DispatchQueue.main.async { completion(reply) }
    }
  }

  func loadLocalModel(completion: @escaping ([String: Any]) -> Void) {
    let model = currentModel()
    stateLock.lock()
    let isRunning = snapshot.runtimeState == "running"
    let foreground = snapshot.appForeground
    stateLock.unlock()
    guard foreground else {
      completion(["ok": false, "errorCode": "foreground_required", "error": "Keep Ares open to load the local model."])
      return
    }
    if !isRunning {
      // NgLocalRuntimeScreen._useThisDevice() calls loadLocalModel() before
      // ensureRunningAndBind() when a model is installed on disk but not yet
      // loaded. Booting the runtime here loads the model and leaves startRuntime()
      // idempotent for the immediate bind step that follows.
      startRuntime(modelId: model.id, completion: completion)
      return
    }
    ctrlQueue.async { [weak self] in
      guard let self else { return }
      let budget = Self.devicePreflight(for: model, storageURL: self.runtimeRoot)
      guard budget.memorySufficient else {
        DispatchQueue.main.async {
          completion(["ok": false, "errorCode": "insufficient_memory", "error": "Local inference needs 6 GB RAM and 1.6 GB available; cloud models remain usable."])
        }
        return
      }
      guard ares_py_is_initialized() != 0 else {
        DispatchQueue.main.async {
          completion(["ok": false, "errorCode": "not_running", "error": "Local Hermes is not running."])
        }
        return
      }
      let hasModel = self.downloader.isModelVerified(model) || self.downloader.verifyInstalledModel(model)
      guard hasModel else {
        DispatchQueue.main.async {
          completion(["ok": false, "errorCode": "model_not_installed", "error": "No verified local GGUF model is installed."])
        }
        return
      }
      let reply = self.callPythonJSON(
        module: "ares_local_runtime.ios_entrypoint",
        function: "ensure_local_model_loaded_json",
        payload: [
          "model_path": self.downloader.modelFile(for: model).path,
          "llama_library_path": self.llamaLibraryPath(),
          "n_gpu_layers": self.defaultGpuLayers(),
        ]
      )
      self.stateLock.lock()
      if reply["ok"] as? Bool == true {
        self.snapshot.localModelLoaded = true
        self.snapshot.localModelUnloadedForBackground = false
      }
      self.stateLock.unlock()
      self.emitStatus()
      DispatchQueue.main.async { completion(reply) }
    }
  }

  func unloadLocalModel(reason: String = "manual", completion: @escaping ([String: Any]) -> Void) {
    ctrlQueue.async { [weak self] in
      guard let self else { return }
      guard ares_py_is_initialized() != 0 else {
        DispatchQueue.main.async { completion(["ok": true, "was_loaded": false]) }
        return
      }
      let reply = self.callPythonJSON(
        module: "ares_local_runtime.ios_entrypoint",
        function: "unload_local_model_json",
        payload: ["reason": reason]
      )
      self.stateLock.lock()
      if reply["ok"] as? Bool == true {
        self.snapshot.localModelLoaded = false
        if reason == "background" && (reply["was_loaded"] as? Bool == true) {
          self.snapshot.localModelUnloadedForBackground = true
        }
      }
      self.stateLock.unlock()
      self.emitStatus()
      DispatchQueue.main.async { completion(reply) }
    }
  }

  // MARK: - Foreground/background & memory pressure

  private func onAppVisibilityChanged(foreground: Bool) {
    stateLock.lock()
    snapshot.appForeground = foreground
    pendingBackgroundUnload?.cancel()
    pendingBackgroundUnload = nil
    let running = snapshot.runtimeState == "running"
    let wasUnloadedForBg = snapshot.localModelUnloadedForBackground
    stateLock.unlock()
    emitStatus()

    if !foreground && running {
      let item = DispatchWorkItem { [weak self] in
        self?.unloadLocalModel(reason: "background") { _ in }
      }
      stateLock.lock()
      pendingBackgroundUnload = item
      stateLock.unlock()
      DispatchQueue.main.asyncAfter(deadline: .now() + AresLocalRuntimeContract.backgroundUnloadDelaySeconds, execute: item)
    } else if foreground && running && wasUnloadedForBg {
      loadLocalModel { _ in }
    }
  }

  private func onMemoryWarning() {
    os_log("iOS memory warning received; unloading local GGUF weights", log: log, type: .default)
    unloadLocalModel(reason: "memory_pressure") { _ in }
  }
}
