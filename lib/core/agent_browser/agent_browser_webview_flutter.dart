import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'agent_browser_engine.dart';
import 'agent_browser_url.dart';

/// [AgentBrowserEngine] backed by `webview_flutter` (Android, iOS, macOS).
///
/// Security properties:
/// - No JavaScript channels are registered (results are pulled exclusively via
///   [runJavaScriptReturningResult]).
/// - Top-level navigations are restricted to `http:` and `https:` URLs in the
///   navigation delegate; `file:`, `javascript:`, `data:`, `intent:` and custom
///   schemes are prevented.
/// - Page permission requests (camera, microphone, geolocation, etc.) are
///   unconditionally denied.
/// - Uses the platform WebView's own cookie/storage jar with no app credentials
///   or file access granted.
class WebViewFlutterAgentEngine implements AgentBrowserEngine {
  WebViewFlutterAgentEngine() {
    _controller = WebViewController(
      onPermissionRequest: (request) {
        unawaited(request.deny().catchError((Object _) {}));
      },
    );
    unawaited(_controller.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(
      _controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            return AgentBrowserUrl.isAllowedNavigationUrl(request.url)
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onPageStarted: (url) {
            _lastUrl = url;
            _emit(
              AgentBrowserNavEvent(
                kind: AgentBrowserNavEventKind.started,
                url: url,
              ),
            );
          },
          onPageFinished: (url) {
            _lastUrl = url;
            unawaited(_refreshAfterFinish(url));
          },
          onUrlChange: (change) {
            final url = change.url;
            if (url == null || url.isEmpty) return;
            if (!AgentBrowserUrl.isAllowedNavigationUrl(url)) return;
            _lastUrl = url;
            _emit(
              AgentBrowserNavEvent(
                kind: AgentBrowserNavEventKind.urlChanged,
                url: url,
              ),
            );
            unawaited(_refreshHistoryAndTitle());
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != true) return;
            _emit(
              AgentBrowserNavEvent(
                kind: AgentBrowserNavEventKind.failed,
                url: _lastUrl,
                error: error.description,
              ),
            );
          },
        ),
      ),
    );
  }

  late final WebViewController _controller;
  final _nav = StreamController<AgentBrowserNavEvent>.broadcast();
  bool _disposed = false;
  String? _lastUrl;

  void _emit(AgentBrowserNavEvent event) {
    if (!_disposed && !_nav.isClosed) _nav.add(event);
  }

  Future<void> _refreshAfterFinish(String url) async {
    String? pageTitle;
    bool? back;
    bool? forward;
    try {
      pageTitle = await _controller.getTitle();
    } catch (_) {}
    try {
      back = await _controller.canGoBack();
      forward = await _controller.canGoForward();
    } catch (_) {}
    if (_disposed) return;
    _emit(
      AgentBrowserNavEvent(
        kind: AgentBrowserNavEventKind.finished,
        url: url,
        title: pageTitle,
        canGoBack: back,
        canGoForward: forward,
      ),
    );
  }

  Future<void> _refreshHistoryAndTitle() async {
    String? pageTitle;
    bool? back;
    bool? forward;
    try {
      pageTitle = await _controller.getTitle();
    } catch (_) {}
    try {
      back = await _controller.canGoBack();
      forward = await _controller.canGoForward();
    } catch (_) {}
    if (_disposed) return;
    if (pageTitle != null) {
      _emit(
        AgentBrowserNavEvent(
          kind: AgentBrowserNavEventKind.titleChanged,
          title: pageTitle,
        ),
      );
    }
    if (back != null || forward != null) {
      _emit(
        AgentBrowserNavEvent(
          kind: AgentBrowserNavEventKind.historyChanged,
          canGoBack: back,
          canGoForward: forward,
        ),
      );
    }
  }

  @override
  Stream<AgentBrowserNavEvent> get onNavigation => _nav.stream;

  @override
  Future<void> loadUrl(Uri url) async {
    if (_disposed) return;
    _lastUrl = url.toString();
    await _controller.loadRequest(url);
  }

  @override
  Future<Object?> runJavaScriptReturningResult(String script) async {
    if (_disposed) return null;
    return _controller.runJavaScriptReturningResult(script);
  }

  @override
  Future<bool> canGoBack() async {
    if (_disposed) return false;
    return _controller.canGoBack();
  }

  @override
  Future<bool> canGoForward() async {
    if (_disposed) return false;
    return _controller.canGoForward();
  }

  @override
  Future<void> goBack() async {
    if (_disposed) return;
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    }
  }

  @override
  Future<void> goForward() async {
    if (_disposed) return;
    if (await _controller.canGoForward()) {
      await _controller.goForward();
    }
  }

  @override
  Future<void> reload() async {
    if (_disposed) return;
    await _controller.reload();
  }

  @override
  Future<void> stopLoading() async {
    if (_disposed) return;
    try {
      await _controller.runJavaScript('window.stop();');
    } catch (_) {}
  }

  @override
  Future<String?> currentUrl() async {
    if (_disposed) return _lastUrl;
    return _controller.currentUrl();
  }

  @override
  Future<String?> title() async {
    if (_disposed) return null;
    return _controller.getTitle();
  }

  @override
  Future<void> clearBrowsingData() async {
    await clearWebViewFlutterData(controller: _disposed ? null : _controller);
  }

  /// Clears cookies, local storage and cache for the platform `webview_flutter`
  /// storage jar. Safe to call from Settings when no WebView is currently open.
  static Future<void> clearWebViewFlutterData({
    WebViewController? controller,
  }) async {
    try {
      await WebViewCookieManager().clearCookies();
    } catch (_) {}
    final target = controller ?? WebViewController();
    try {
      await target.clearLocalStorage();
    } catch (_) {}
    try {
      await target.clearCache();
    } catch (_) {}
  }

  /// `webview_flutter` 4.x renders via native PlatformView (`AndroidView`,
  /// `UiKitView`, `AppKitView`) and does not expose a region snapshot API;
  /// `RepaintBoundary.toImage` cannot read native WebView pixels reliably.
  @override
  bool get supportsRegionScreenshot => false;

  @override
  Future<Uint8List?> captureRegionScreenshot(Rect viewportRect) async => null;

  @override
  Widget buildView(BuildContext context) {
    return WebViewWidget(
      controller: _controller,
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_nav.close());
  }
}
