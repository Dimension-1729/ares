import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // flutter_local_notifications receives notification taps and action
    // buttons through the app delegate's UNUserNotificationCenterDelegate
    // forwarding. Without this, iOS never reports a tap to Dart: Ares opened
    // but stayed on whatever chat was last on screen. Set it before launch
    // finishes so a cold-start tap is not delivered to a missing delegate.
    UNUserNotificationCenter.current().delegate = self
    FreeModelsBackgroundScheduler.shared.register { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
