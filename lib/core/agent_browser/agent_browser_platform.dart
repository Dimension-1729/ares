import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../parked_automotive.dart';
import 'agent_browser_engine.dart';
import 'agent_browser_webview_flutter.dart';
import 'agent_browser_webview_windows.dart';

/// Platform capability, engine factory and preference sync for the in-app
/// Agent Browser.
///
/// Replaceable in tests via [instance] so controller, wire, settings and widget
/// tests run deterministically with a fake engine and without touching native
/// WebViews.
class AgentBrowserPlatform {
  AgentBrowserPlatform({
    this.engineFactory,
    this.clearDataHandler,
    this.supportedOverride,
    this.linuxOverride,
    this.parkedAutomotiveOverride,
  });

  static AgentBrowserPlatform instance = AgentBrowserPlatform();

  /// SharedPreferences key matching `NextGenPreferences.agentBrowserEnabledKey`.
  static const String enabledPrefKey = 'nextgen_agent_browser_enabled';

  /// Reactive mirror of the per-device Agent Browser toggle (default OFF).
  /// Updated whenever [loadEnabled] or [setEnabled] runs; does zero gateway work.
  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(false);

  final AgentBrowserEngine Function()? engineFactory;
  final Future<void> Function()? clearDataHandler;
  final bool? supportedOverride;
  final bool? linuxOverride;
  final bool? parkedAutomotiveOverride;

  /// True in the parked-only Android Automotive build, where the browser is
  /// hidden and disabled.
  bool get isParkedBuild => parkedAutomotiveOverride ?? isParkedAutomotive;

  /// True on Linux desktop, where no embedded WebView engine is available.
  bool get isLinux =>
      linuxOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux);

  /// True when this device/build can host an embedded Agent Browser WebView.
  bool get isSupportedPlatform {
    if (isParkedBuild) return false;
    if (supportedOverride != null) return supportedOverride!;
    if (kIsWeb) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
  }

  /// Reads the per-device Agent Browser preference (default OFF) and updates
  /// [enabledNotifier]. Performs zero gateway work.
  Future<bool> loadEnabled([SharedPreferences? prefs]) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    final value = store.getBool(enabledPrefKey) ?? false;
    enabledNotifier.value = value;
    return value;
  }

  /// Persists the per-device Agent Browser preference and updates
  /// [enabledNotifier]. Performs zero gateway work.
  Future<void> setEnabled(bool enabled, [SharedPreferences? prefs]) async {
    final store = prefs ?? await SharedPreferences.getInstance();
    await store.setBool(enabledPrefKey, enabled);
    enabledNotifier.value = enabled;
  }

  /// Creates one platform [AgentBrowserEngine] for a chat's Agent Browser.
  AgentBrowserEngine createEngine() {
    final factory = engineFactory;
    if (factory != null) return factory();
    if (!isSupportedPlatform) {
      throw UnsupportedError(
        'Agent browser is not supported on this platform.',
      );
    }
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return WindowsAgentBrowserEngine();
    }
    return WebViewFlutterAgentEngine();
  }

  /// Clears cookies and storage of the Agent Browser WebView on this device.
  Future<void> clearAllBrowsingData() async {
    final handler = clearDataHandler;
    if (handler != null) {
      await handler();
      return;
    }
    if (!isSupportedPlatform) return;
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await WindowsAgentBrowserEngine.clearWindowsWebViewData();
    } else {
      await WebViewFlutterAgentEngine.clearWebViewFlutterData();
    }
  }
}
