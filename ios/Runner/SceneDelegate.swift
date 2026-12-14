import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var aresChannels: AresAppleChannels?
  private var keepAwake: AresKeepAwakeChannel?
  private var viewportChannel: AresViewportChannel?
  private var phoneUse: PhoneUsePlugin?
  private var freeModelsBg: FreeModelsBackgroundChannel?
  #if ARES_LOCAL_RUNTIME
  private var localRuntime: AresLocalRuntimeHost?
  #endif
  private let deepLinks = AresDeepLinkInbox()

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    registerAresChannels()
    // Cold launch from a hermes:// link: Dart reads it with getInitialLink.
    for context in connectionOptions.urlContexts {
      deepLinks.receive(context.url)
    }
  }

  // Warm: a hermes:// link while the scene is connected.
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    registerAresChannels()
    for context in URLContexts {
      deepLinks.receive(context.url)
    }
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    registerAresChannels()
  }

  private func registerAresChannels() {
    guard aresChannels == nil,
          let controller = window?.rootViewController as? FlutterViewController
    else { return }
    aresChannels = AresAppleChannels(messenger: controller.binaryMessenger)
    keepAwake = AresKeepAwakeChannel(messenger: controller.binaryMessenger)
    viewportChannel = AresViewportChannel(messenger: controller.binaryMessenger, window: window)
    phoneUse = PhoneUsePlugin(messenger: controller.binaryMessenger)
    freeModelsBg = FreeModelsBackgroundChannel(messenger: controller.binaryMessenger)
    #if ARES_LOCAL_RUNTIME
    localRuntime = AresLocalRuntimeHost(messenger: controller.binaryMessenger)
    #endif
    deepLinks.attach(messenger: controller.binaryMessenger)
  }
}

/// `com.hermesagent.ares/power` on iOS (Settings → Keep screen on): the same
/// `isSupported` / `setAwake {owner, enabled}` contract as the desktop
/// runners, implemented with `UIApplication.isIdleTimerDisabled`. iOS ignores
/// the flag in the background, and Dart also releases it when the app pauses.
final class AresKeepAwakeChannel {
  private let channel: FlutterMethodChannel
  private var owners = Set<String>()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.hermesagent.ares/power",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
    if !owners.isEmpty {
      DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = false }
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      result(true)
    case "setAwake":
      guard let args = call.arguments as? [String: Any],
            let owner = args["owner"] as? String, (1...128).contains(owner.count),
            let enabled = args["enabled"] as? Bool
      else {
        result(FlutterError(code: "bad-args", message: "setAwake expects {owner, enabled}", details: nil))
        return
      }
      if enabled {
        if owners.count < 32 { owners.insert(owner) }
      } else {
        owners.remove(owner)
      }
      UIApplication.shared.isIdleTimerDisabled = !owners.isEmpty
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// `com.hermesagent.ares/viewport` on iOS: tracks real UIKit keyboard visibility
/// and window overlap so Dart can clear stale pre-background `viewInsets` if
/// iOS dismissed the keyboard while backgrounding without delivering a hide metric.
final class AresViewportChannel {
  private let channel: FlutterMethodChannel
  private weak var window: UIWindow?
  private var observers: [NSObjectProtocol] = []
  private var keyboardVisible = false
  private var keyboardInset = 0.0

  init(messenger: FlutterBinaryMessenger, window: UIWindow?) {
    self.window = window
    channel = FlutterMethodChannel(
      name: "com.hermesagent.ares/viewport",
      binaryMessenger: messenger
    )
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(
        forName: UIResponder.keyboardWillChangeFrameNotification,
        object: nil,
        queue: .main
      ) { [weak self] note in
        self?.handleKeyboardNotification(note, hiding: false)
      }
    )
    observers.append(
      center.addObserver(
        forName: UIResponder.keyboardDidChangeFrameNotification,
        object: nil,
        queue: .main
      ) { [weak self] note in
        self?.handleKeyboardNotification(note, hiding: false)
      }
    )
    observers.append(
      center.addObserver(
        forName: UIResponder.keyboardWillHideNotification,
        object: nil,
        queue: .main
      ) { [weak self] note in
        self?.handleKeyboardNotification(note, hiding: true)
      }
    )
    observers.append(
      center.addObserver(
        forName: UIResponder.keyboardDidHideNotification,
        object: nil,
        queue: .main
      ) { [weak self] note in
        self?.handleKeyboardNotification(note, hiding: true)
      }
    )
    observers.append(
      center.addObserver(
        forName: UIScene.didEnterBackgroundNotification,
        object: nil,
        queue: .main
      ) { [weak self] note in
        self?.handleDidEnterBackground(note)
      }
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
    for observer in observers {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  private func handleDidEnterBackground(_ note: Notification) {
    if let scene = note.object as? UIScene,
       let windowScene = window?.windowScene,
       scene !== windowScene {
      return
    }
    if !hasFirstResponder(inSceneOf: window) {
      keyboardVisible = false
      keyboardInset = 0.0
    }
  }

  private func handleKeyboardNotification(_ note: Notification, hiding: Bool) {
    if hiding {
      keyboardVisible = false
      keyboardInset = 0.0
      return
    }
    guard let window = window,
          let rawFrame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue
    else { return }
    let screenFrame = rawFrame.cgRectValue
    let windowFrame = window.convert(screenFrame, from: nil)
    let overlap = window.bounds.intersection(windowFrame)
    let height = overlap.isNull || overlap.isEmpty
      ? 0.0
      : max(0.0, Double(window.bounds.maxY - overlap.minY))
    keyboardVisible = height > 0.5
    keyboardInset = keyboardVisible ? height : 0.0
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getKeyboardInset":
      let active = keyboardVisible && keyboardInset > 0.0 && hasFirstResponder(inSceneOf: window)
      if !active {
        keyboardVisible = false
        keyboardInset = 0.0
      }
      result([
        "visible": active,
        "bottomInset": active ? keyboardInset : 0.0,
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func hasFirstResponder(inSceneOf window: UIWindow?) -> Bool {
    guard let window = window else { return false }
    let windows = window.windowScene?.windows ?? [window]
    for candidate in windows where !candidate.isHidden {
      if findFirstResponder(in: candidate) != nil {
        return true
      }
    }
    return false
  }

  private func findFirstResponder(in view: UIView) -> UIView? {
    if view.isFirstResponder { return view }
    for subview in view.subviews {
      if let found = findFirstResponder(in: subview) {
        return found
      }
    }
    return nil
  }
}
