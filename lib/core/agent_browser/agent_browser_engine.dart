import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Lifecycle and navigation notifications emitted by an [AgentBrowserEngine].
enum AgentBrowserNavEventKind {
  started,
  finished,
  failed,
  urlChanged,
  titleChanged,
  historyChanged,
}

@immutable
class AgentBrowserNavEvent {
  const AgentBrowserNavEvent({
    required this.kind,
    this.url,
    this.title,
    this.error,
    this.canGoBack,
    this.canGoForward,
  });

  final AgentBrowserNavEventKind kind;
  final String? url;
  final String? title;
  final String? error;
  final bool? canGoBack;
  final bool? canGoForward;
}

/// Platform-agnostic interface over an embedded live WebView so the Agent
/// Browser controller, safety rules, and UI can be tested without a native
/// WebView runtime.
abstract class AgentBrowserEngine {
  Future<void> loadUrl(Uri url);

  Future<Object?> runJavaScriptReturningResult(String script);

  Future<bool> canGoBack();

  Future<bool> canGoForward();

  Future<void> goBack();

  Future<void> goForward();

  Future<void> reload();

  Future<void> stopLoading();

  Future<String?> currentUrl();

  Future<String?> title();

  Future<void> clearBrowsingData();

  Stream<AgentBrowserNavEvent> get onNavigation;

  /// Whether this platform WebView engine can capture a cropped PNG screenshot
  /// of a viewport region (true for Texture-backed engines such as
  /// `webview_windows`, false for PlatformView engines such as
  /// `webview_flutter` where Flutter's compositor cannot read native pixels).
  bool get supportsRegionScreenshot => false;

  /// Optional engine-owned region screenshot capture (used by fakes or native
  /// snapshot implementations). When this returns null and
  /// [supportsRegionScreenshot] is true, the pane captures its
  /// `RepaintBoundary` wrapping [buildView].
  Future<Uint8List?> captureRegionScreenshot(Rect viewportRect) async => null;

  /// Builds the live platform WebView widget (or a test placeholder).
  Widget buildView(BuildContext context);

  void dispose();
}
