import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import 'agent_browser_engine.dart';
import 'agent_browser_url.dart';

/// [AgentBrowserEngine] backed by `webview_windows` (WebView2 on Windows).
///
/// Denies popups and page permission requests (camera, microphone, geolocation)
/// and shares the process-wide WebView2 profile folder under Application
/// Support.
class WindowsAgentBrowserEngine implements AgentBrowserEngine {
  WindowsAgentBrowserEngine() {
    unawaited(_init());
  }

  static Future<void>? _environment;

  static Future<void> _ensureEnvironment() => _environment ??= () async {
    try {
      final support = await getApplicationSupportDirectory();
      await win.WebviewController.initializeEnvironment(
        userDataPath: '${support.path}${Platform.pathSeparator}webview2',
      );
    } catch (_) {
      // Already initialised or default profile works.
    }
  }();

  final _controller = win.WebviewController();
  final _nav = StreamController<AgentBrowserNavEvent>.broadcast();
  final _ready = Completer<void>();
  final _subs = <StreamSubscription<dynamic>>[];
  bool _disposed = false;
  bool _initialized = false;
  bool _canGoBack = false;
  bool _canGoForward = false;
  String? _url;
  String? _title;
  Uri? _pendingUrl;

  void _emit(AgentBrowserNavEvent event) {
    if (!_disposed && !_nav.isClosed) _nav.add(event);
  }

  Future<void> _init() async {
    try {
      await _ensureEnvironment();
      await _controller.initialize();
      if (_disposed) return;
      await _controller.setPopupWindowPolicy(win.WebviewPopupWindowPolicy.deny);
      _subs.add(
        _controller.url.listen((url) {
          if (url.isEmpty) return;
          if (!AgentBrowserUrl.isAllowedNavigationUrl(url)) {
            unawaited(_controller.stop().catchError((Object _) {}));
            return;
          }
          _url = url;
          _emit(
            AgentBrowserNavEvent(
              kind: AgentBrowserNavEventKind.urlChanged,
              url: url,
            ),
          );
        }),
      );
      _subs.add(
        _controller.title.listen((t) {
          _title = t;
          _emit(
            AgentBrowserNavEvent(
              kind: AgentBrowserNavEventKind.titleChanged,
              title: t,
            ),
          );
        }),
      );
      _subs.add(
        _controller.historyChanged.listen((history) {
          _canGoBack = history.canGoBack;
          _canGoForward = history.canGoForward;
          _emit(
            AgentBrowserNavEvent(
              kind: AgentBrowserNavEventKind.historyChanged,
              canGoBack: history.canGoBack,
              canGoForward: history.canGoForward,
            ),
          );
        }),
      );
      _subs.add(
        _controller.loadingState.listen((state) {
          if (state == win.LoadingState.loading) {
            _emit(
              AgentBrowserNavEvent(
                kind: AgentBrowserNavEventKind.started,
                url: _url,
              ),
            );
          } else if (state == win.LoadingState.navigationCompleted) {
            _emit(
              AgentBrowserNavEvent(
                kind: AgentBrowserNavEventKind.finished,
                url: _url,
                title: _title,
                canGoBack: _canGoBack,
                canGoForward: _canGoForward,
              ),
            );
          }
        }),
      );
      _subs.add(
        _controller.onLoadError.listen((status) {
          _emit(
            AgentBrowserNavEvent(
              kind: AgentBrowserNavEventKind.failed,
              url: _url,
              error: status.name,
            ),
          );
        }),
      );
      _initialized = true;
      if (!_ready.isCompleted) _ready.complete();
      final queued = _pendingUrl;
      _pendingUrl = null;
      if (queued != null && !_disposed) {
        await _controller.loadUrl(queued.toString());
      }
    } catch (e) {
      if (!_ready.isCompleted) _ready.completeError(e);
      _emit(
        AgentBrowserNavEvent(
          kind: AgentBrowserNavEventKind.failed,
          error: 'WebView2 could not start: $e',
        ),
      );
    }
  }

  Future<bool> _waitReady() async {
    if (_disposed) return false;
    if (_initialized) return true;
    try {
      await _ready.future.timeout(const Duration(seconds: 6));
      return _initialized && !_disposed;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<AgentBrowserNavEvent> get onNavigation => _nav.stream;

  @override
  Future<void> loadUrl(Uri url) async {
    if (_disposed) return;
    _url = url.toString();
    if (!_initialized) {
      _pendingUrl = url;
      return;
    }
    await _controller.loadUrl(url.toString());
  }

  @override
  Future<Object?> runJavaScriptReturningResult(String script) async {
    if (!await _waitReady()) return null;
    return _controller.executeScript(script);
  }

  @override
  Future<bool> canGoBack() async => _canGoBack;

  @override
  Future<bool> canGoForward() async => _canGoForward;

  @override
  Future<void> goBack() async {
    if (!await _waitReady() || !_canGoBack) return;
    await _controller.goBack();
  }

  @override
  Future<void> goForward() async {
    if (!await _waitReady() || !_canGoForward) return;
    await _controller.goForward();
  }

  @override
  Future<void> reload() async {
    if (!await _waitReady()) return;
    await _controller.reload();
  }

  @override
  Future<void> stopLoading() async {
    if (!await _waitReady()) return;
    await _controller.stop();
  }

  @override
  Future<String?> currentUrl() async => _url;

  @override
  Future<String?> title() async => _title;

  @override
  Future<void> clearBrowsingData() async {
    if (!await _waitReady()) return;
    await clearWindowsWebViewData(controller: _controller);
  }

  /// Clears cookies and cache in WebView2. Safe to call from Settings even
  /// when no Agent Browser view is open.
  static Future<void> clearWindowsWebViewData({
    win.WebviewController? controller,
  }) async {
    final owned = controller == null;
    final target = controller ?? win.WebviewController();
    try {
      if (owned) {
        await _ensureEnvironment();
        await target.initialize();
      }
      await target.clearCookies();
      await target.clearCache();
    } catch (_) {
    } finally {
      if (owned) {
        await target.dispose().catchError((Object _) {});
      }
    }
  }

  @override
  bool get supportsRegionScreenshot => true;

  @override
  Future<Uint8List?> captureRegionScreenshot(Rect viewportRect) async => null;

  @override
  Widget buildView(BuildContext context) {
    return ValueListenableBuilder<win.WebviewValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        return win.Webview(
          _controller,
          permissionRequested: (_, _, _) async =>
              win.WebviewPermissionDecision.deny,
        );
      },
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    unawaited(_nav.close());
    if (_initialized) {
      unawaited(_controller.dispose().catchError((Object _) {}));
    }
  }
}
