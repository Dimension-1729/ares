import BackgroundTasks
import Flutter
import Foundation

/// Schedules and runs bounded periodic free-model catalog checks on iOS via
/// `BGAppRefreshTask` (`com.hermesagent.ares.freeModelsRefresh`).
final class FreeModelsBackgroundScheduler {
  static let shared = FreeModelsBackgroundScheduler()

  static var taskIdentifier: String {
    let base = Bundle.main.bundleIdentifier ?? "com.hermesagent.ares"
    return "\(base).freeModelsRefresh"
  }

  private let lock = NSLock()
  private var registered = false
  private var pluginRegistrant: ((FlutterPluginRegistry) -> Void)?
  private var activeTask: BGAppRefreshTask?
  private var activeEngine: FlutterEngine?
  private var activeChannel: FlutterMethodChannel?
  private var intervalMinutes: Int = 60
  private var watchdogWorkItem: DispatchWorkItem?

  private var commitOwner: UUID?

  // Main-thread channel handlers arbitrate foreground/headless engines.
  func acquireCommit(_ owner: UUID) -> Bool {
    guard commitOwner == nil else { return false }
    commitOwner = owner
    return true
  }

  func releaseCommit(_ owner: UUID) {
    if commitOwner == owner { commitOwner = nil }
  }

  private let workerOwner = UUID()
  private init() {}

  func register(pluginRegistrant: @escaping (FlutterPluginRegistry) -> Void) {
    lock.lock()
    self.pluginRegistrant = pluginRegistrant
    let alreadyRegistered = registered
    registered = true
    lock.unlock()
    if alreadyRegistered { return }

    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: Self.taskIdentifier,
      using: nil
    ) { [weak self] task in
      guard let refreshTask = task as? BGAppRefreshTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.handleRefreshTask(refreshTask)
    }
  }

  @discardableResult
  func schedulePeriodic(intervalMinutes: Int = 60) -> Bool {
    let clamped = max(15, intervalMinutes)
    lock.lock()
    self.intervalMinutes = clamped
    lock.unlock()

    let request = BGAppRefreshTaskRequest(identifier: Self.taskIdentifier)
    request.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(clamped * 60))
    do {
      try BGTaskScheduler.shared.submit(request)
      return true
    } catch {
      return false
    }
  }

  func cancelPeriodic() {
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskIdentifier)
    DispatchQueue.main.async { [weak self] in
      self?.finishActiveTask(success: false)
    }
  }

  func isScheduled(completion: @escaping (Bool) -> Void) {
    BGTaskScheduler.shared.getPendingTaskRequests { requests in
      let found = requests.contains { $0.identifier == Self.taskIdentifier }
      DispatchQueue.main.async { completion(found) }
    }
  }

  static func shouldRunHeadless() -> Bool {
    let defaults = UserDefaults.standard
    guard let raw = defaults.string(forKey: "flutter.hermes_notification_prefs"),
          let data = raw.data(using: .utf8),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          (json["enabled"] as? Bool) == true,
          let kinds = json["kinds"] as? [String: Any]
    else {
      return false
    }
    let newOn = (kinds["newFreeModels"] as? Bool) == true
    let unavailOn = (kinds["assignedFreeModelUnavailable"] as? Bool) == true
    guard newOn || unavailOn else { return false }
    return defaults.bool(forKey: "flutter.hermes_free_models_monitor.catalog_consent")
  }

  private func handleRefreshTask(_ task: BGAppRefreshTask) {
    guard Self.shouldRunHeadless() else {
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskIdentifier)
      task.setTaskCompleted(success: true)
      return
    }

    lock.lock()
    let minutes = intervalMinutes
    let registrant = pluginRegistrant
    lock.unlock()
    _ = schedulePeriodic(intervalMinutes: minutes)

    DispatchQueue.main.async { [weak self] in
      guard let self = self else {
        task.setTaskCompleted(success: false)
        return
      }
      self.finishActiveTask(success: false)
      self.activeTask = task

      task.expirationHandler = { [weak self] in
        DispatchQueue.main.async {
          self?.finishActiveTask(success: false)
        }
      }

      let engine = FlutterEngine(name: "free_models_bg")
      self.activeEngine = engine
      guard engine.run(withEntrypoint: "freeModelsBackgroundMain") else {
        self.finishActiveTask(success: false)
        return
      }
      registrant?(engine)

      let channel = FlutterMethodChannel(
        name: "com.hermesagent.ares/free_models_bg",
        binaryMessenger: engine.binaryMessenger
      )
      self.activeChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "acquireCommit":
          result(self?.acquireCommit(self!.workerOwner) ?? false)
        case "releaseCommit":
          if let self = self { self.releaseCommit(self.workerOwner) }
          result(nil)
        case "completeJob":
          let args = call.arguments as? [String: Any]
          let ok = (args?["success"] as? Bool) ?? false
          result(nil)
          self?.finishActiveTask(success: ok)
        case "cancelPeriodic":
          self?.cancelPeriodic()
          result(true)
        case "schedulePeriodic":
          let args = call.arguments as? [String: Any]
          let mins = (args?["intervalMinutes"] as? NSNumber)?.intValue ?? 60
          result(self?.schedulePeriodic(intervalMinutes: mins) ?? false)
        case "isScheduled":
          self?.isScheduled { scheduled in result(scheduled) }
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      let watchdog = DispatchWorkItem { [weak self] in
        self?.finishActiveTask(success: false)
      }
      self.watchdogWorkItem = watchdog
      DispatchQueue.main.asyncAfter(deadline: .now() + 25.0, execute: watchdog)
    }
  }

  private func finishActiveTask(success: Bool) {
    releaseCommit(workerOwner)
    watchdogWorkItem?.cancel()
    watchdogWorkItem = nil
    activeChannel?.setMethodCallHandler(nil)
    activeChannel = nil
    if let engine = activeEngine {
      engine.destroyContext()
      activeEngine = nil
    }
    if let task = activeTask {
      activeTask = nil
      task.setTaskCompleted(success: success)
    }
  }
}

/// Foreground scene channel for `com.hermesagent.ares/free_models_bg`.
final class FreeModelsBackgroundChannel {
  private let channel: FlutterMethodChannel
  private let owner = UUID()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.hermesagent.ares/free_models_bg",
      binaryMessenger: messenger
    )
    let owner = self.owner
    channel.setMethodCallHandler { call, result in
      let scheduler = FreeModelsBackgroundScheduler.shared
      switch call.method {
      case "acquireCommit":
        result(scheduler.acquireCommit(owner))
      case "releaseCommit":
        scheduler.releaseCommit(owner)
        result(nil)
      case "schedulePeriodic":
        let args = call.arguments as? [String: Any]
        let mins = (args?["intervalMinutes"] as? NSNumber)?.intValue ?? 60
        result(scheduler.schedulePeriodic(intervalMinutes: mins))
      case "cancelPeriodic":
        scheduler.cancelPeriodic()
        result(true)
      case "isScheduled":
        scheduler.isScheduled { scheduled in result(scheduled) }
      case "completeJob":
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  deinit {
    FreeModelsBackgroundScheduler.shared.releaseCommit(owner)
    channel.setMethodCallHandler(nil)
  }
}
