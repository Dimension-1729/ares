// Inline HTML5 demo video player for Discover detail pages.
// Uses webview_flutter on Android/iOS/macOS and webview_windows on Windows,
// rendering ONLY a minimal `<video controls playsinline>` page with strict CSP.
// On Linux (no WebView) or when WebView2 is unavailable, callers open externally.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import '../data/discover/discover_models.dart';
import '../theme/nextgen_theme.dart';

/// Builds a minimal HTML5 document containing only a `<video>` element for
/// streaming [videoUrl] (must be an HTTPS `.mp4`/`.webm`/`.mov` URL).
String buildDiscoverVideoHtml(String videoUrl) {
  assert(isStreamableVideoUrl(videoUrl));
  final escaped = const HtmlEscape(HtmlEscapeMode.attribute).convert(videoUrl);
  const csp =
      "default-src 'none'; media-src https:; style-src 'unsafe-inline'; "
      "img-src 'none'; script-src 'none'; connect-src 'none'; "
      "frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'";
  return '<!doctype html>'
      '<html><head>'
      '<meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1">'
      '<meta http-equiv="Content-Security-Policy" content="$csp">'
      '<style>'
      'html,body{margin:0;padding:0;width:100%;height:100%;background:transparent;'
      'display:flex;align-items:center;justify-content:center;overflow:hidden;}'
      'video{width:100%;height:100%;max-height:100vh;object-fit:contain;}'
      '</style>'
      '</head><body>'
      '<video controls playsinline autoplay preload="metadata" src="$escaped"></video>'
      '</body></html>';
}

/// Streams a single HTTPS demo video inside Ares via platform WebView.
class DiscoverVideoPlayer extends StatelessWidget {
  const DiscoverVideoPlayer({
    super.key,
    required this.videoUrl,
    this.onUnavailable,
  });

  final String videoUrl;
  final VoidCallback? onUnavailable;

  static bool get _underTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  /// True on Android, iOS, macOS and Windows outside widget tests.
  static bool get inlineSupported {
    if (kIsWeb || _underTest) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!isStreamableVideoUrl(videoUrl) || !inlineSupported) {
      return const SizedBox.shrink();
    }
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return _WindowsVideoWebView(
        videoUrl: videoUrl,
        onUnavailable: onUnavailable,
      );
    }
    return _SystemVideoWebView(videoUrl: videoUrl);
  }
}

class _SystemVideoWebView extends StatefulWidget {
  const _SystemVideoWebView({required this.videoUrl});

  final String videoUrl;

  @override
  State<_SystemVideoWebView> createState() => _SystemVideoWebViewState();
}

class _SystemVideoWebViewState extends State<_SystemVideoWebView> {
  WebViewController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final controller = WebViewController();
    unawaited(controller.setJavaScriptMode(JavaScriptMode.disabled));
    unawaited(
      controller
          .setBackgroundColor(Colors.transparent)
          .catchError((Object _) {}),
    );
    unawaited(
      controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null &&
                (uri.scheme == 'about' || uri.scheme == 'data')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _ready = true);
          },
          onWebResourceError: (_) {},
        ),
      ),
    );
    unawaited(
      controller.loadHtmlString(buildDiscoverVideoHtml(widget.videoUrl)),
    );
    _controller = controller;
  }

  @override
  void didUpdateWidget(covariant _SystemVideoWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _ready = false;
      unawaited(
        _controller?.loadHtmlString(buildDiscoverVideoHtml(widget.videoUrl)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    return ColoredBox(
      color: c.well,
      child: Stack(
        fit: StackFit.expand,
        children: [
          WebViewWidget(controller: controller),
          if (!_ready)
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    );
  }
}

class _WindowsVideoWebView extends StatefulWidget {
  const _WindowsVideoWebView({required this.videoUrl, this.onUnavailable});

  final String videoUrl;
  final VoidCallback? onUnavailable;

  @override
  State<_WindowsVideoWebView> createState() => _WindowsVideoWebViewState();
}

class _WindowsVideoWebViewState extends State<_WindowsVideoWebView> {
  static Future<void>? _environment;

  static Future<void> _ensureEnvironment() => _environment ??= () async {
    try {
      final support = await getApplicationSupportDirectory();
      await win.WebviewController.initializeEnvironment(
        userDataPath: '${support.path}${Platform.pathSeparator}webview2',
      );
    } catch (_) {}
  }();

  final _controller = win.WebviewController();
  bool _ready = false;
  bool _failed = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _ensureEnvironment();
      await _controller.initialize();
      if (_disposed) return;
      await _controller.setBackgroundColor(Colors.transparent);
      await _controller.setPopupWindowPolicy(win.WebviewPopupWindowPolicy.deny);
      await _controller.loadStringContent(
        buildDiscoverVideoHtml(widget.videoUrl),
      );
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
      widget.onUnavailable?.call();
    }
  }

  @override
  void didUpdateWidget(covariant _WindowsVideoWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl && _ready) {
      unawaited(
        _controller
            .loadStringContent(buildDiscoverVideoHtml(widget.videoUrl))
            .catchError((Object _) {}),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_controller.dispose().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    final c = NgColors.of(context);
    return ColoredBox(
      color: c.well,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready)
            win.Webview(
              _controller,
              permissionRequested: (_, _, _) async =>
                  win.WebviewPermissionDecision.deny,
            ),
          if (!_ready)
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    );
  }
}
