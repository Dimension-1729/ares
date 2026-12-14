import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_engine.dart';

/// Deterministic, in-memory [AgentBrowserEngine] for unit and widget tests.
class FakeAgentBrowserEngine implements AgentBrowserEngine {
  FakeAgentBrowserEngine({
    this.jsHandler,
    this.supportsRegionScreenshot = true,
    this.captureHandler,
    this.viewKey = const ValueKey('fake-agent-browser-webview'),
  });

  /// Custom handler for [runJavaScriptReturningResult]. Receives the raw JS
  /// script string and returns the simulated platform result.
  Future<Object?> Function(String script)? jsHandler;

  @override
  bool supportsRegionScreenshot;

  /// Optional region screenshot handler for Annotate tests.
  Future<Uint8List?> Function(Rect viewportRect)? captureHandler;

  final List<Rect> capturedRects = [];
  Size? lastViewportSize;

  final Key viewKey;
  final _nav = StreamController<AgentBrowserNavEvent>.broadcast();
  final List<Uri> loadedUrls = [];
  final List<String> executedScripts = [];
  int goBackCalls = 0;
  int goForwardCalls = 0;
  int reloadCalls = 0;
  int stopCalls = 0;
  int clearDataCalls = 0;
  int webViewTapCount = 0;
  bool disposed = false;

  bool backAvailable = false;
  bool forwardAvailable = false;
  String? activeUrl;
  String? activeTitle;

  void emitNav(AgentBrowserNavEvent event) {
    if (disposed || _nav.isClosed) return;
    if (event.url != null) activeUrl = event.url;
    if (event.title != null) activeTitle = event.title;
    if (event.canGoBack != null) backAvailable = event.canGoBack!;
    if (event.canGoForward != null) forwardAvailable = event.canGoForward!;
    _nav.add(event);
  }

  /// Convenience helper to simulate a completed page load.
  void finishLoad(
    String url, {
    String title = 'Example',
    bool canGoBack = false,
    bool canGoForward = false,
  }) {
    activeUrl = url;
    activeTitle = title;
    backAvailable = canGoBack;
    forwardAvailable = canGoForward;
    emitNav(
      AgentBrowserNavEvent(
        kind: AgentBrowserNavEventKind.finished,
        url: url,
        title: title,
        canGoBack: canGoBack,
        canGoForward: canGoForward,
      ),
    );
  }

  @override
  Stream<AgentBrowserNavEvent> get onNavigation => _nav.stream;

  @override
  Future<void> loadUrl(Uri url) async {
    loadedUrls.add(url);
    activeUrl = url.toString();
  }

  @override
  Future<Object?> runJavaScriptReturningResult(String script) async {
    executedScripts.add(script);
    final handler = jsHandler;
    if (handler != null) {
      return handler(script);
    }
    return jsonEncode({
      'success': true,
      'url': activeUrl ?? '',
      'title': activeTitle ?? '',
    });
  }

  @override
  Future<bool> canGoBack() async => backAvailable;

  @override
  Future<bool> canGoForward() async => forwardAvailable;

  @override
  Future<void> goBack() async {
    goBackCalls++;
  }

  @override
  Future<void> goForward() async {
    goForwardCalls++;
  }

  @override
  Future<void> reload() async {
    reloadCalls++;
  }

  @override
  Future<void> stopLoading() async {
    stopCalls++;
  }

  @override
  Future<String?> currentUrl() async => activeUrl;

  @override
  Future<String?> title() async => activeTitle;

  @override
  Future<void> clearBrowsingData() async {
    clearDataCalls++;
  }

  @override
  Future<Uint8List?> captureRegionScreenshot(Rect viewportRect) async {
    capturedRects.add(viewportRect);
    final handler = captureHandler;
    if (handler != null) {
      return handler(viewportRect);
    }
    return null;
  }

  @override
  Widget buildView(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedWidth && constraints.hasBoundedHeight) {
          lastViewportSize = constraints.biggest;
        }
        return GestureDetector(
          key: viewKey,
          behavior: HitTestBehavior.opaque,
          onTap: () => webViewTapCount++,
          child: Center(child: Text(activeUrl ?? 'about:blank')),
        );
      },
    );
  }

  @override
  void dispose() {
    if (disposed) return;
    disposed = true;
    unawaited(_nav.close());
  }
}
