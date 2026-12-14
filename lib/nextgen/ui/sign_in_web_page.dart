// The gateway's browser sign-in, shown inside the app on a phone.
//
// The browser sign-in ends on `http://127.0.0.1:<port>/callback`, a listener
// inside this app (RFC 8252). On a phone that listener only answers while the
// app runs: with the sign-in in the system browser, Android and iOS suspend
// the app, sooner still when the person opens an authenticator app for a
// one-time code, and the browser then waits on the callback for good.
//
// Here the sign-in page lives in the app's own web view, so the app is the
// one in front while the person signs in, and the page takes the callback
// address from the navigation itself: nothing has to reach the listener.
// A person who leaves for an authenticator app comes back to the same page.
// Cookies stay in the web view, so a later sign-in passes straight through
// while the identity provider still knows the person.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/services/hermes_sign_in.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';

/// What the web view reports to the page. A test drives these directly.
class NgSignInWebEvents {
  NgSignInWebEvents._(this._state);
  final _NgSignInWebPageState _state;

  /// The view is about to load, or has moved to, [url]. True when it was the
  /// callback: the page has closed itself and [url] must not be loaded.
  bool visit(String url) => _state._visit(url);

  void progress(int percent) => _state._onProgress(percent);

  /// The main page failed to load.
  void failed(String description) => _state._onFailed(description);
}

class NgSignInWebPage extends StatefulWidget {
  const NgSignInWebPage({
    super.key,
    required this.authorize,
    required this.isCallback,
    this.debugView,
  });

  /// The gateway's `/auth/native/authorize` address.
  final Uri authorize;

  /// Whether an address is the app's loopback callback.
  final bool Function(Uri) isCallback;

  /// Replaces the web view (tests have none).
  @visibleForTesting
  final Widget Function(NgSignInWebEvents events)? debugView;

  static bool get _underTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  /// Set by tests to exercise either path.
  @visibleForTesting
  static bool? debugSupported;

  /// Stands in for the web view of every page [show] opens (tests).
  @visibleForTesting
  static Widget Function(Uri authorize, NgSignInWebEvents events)?
  debugShownView;

  /// True on a phone or tablet, where the system suspends the app while the
  /// sign-in is in another one. A computer keeps the loopback listener
  /// running, so there the system browser (saved passwords, passkeys, an
  /// existing session) stays the way in.
  static bool get supported {
    if (debugSupported case final forced?) return forced;
    if (kIsWeb || _underTest) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Forgets the web view's cookies, the identity provider's session among
  /// them, so that signing out is not undone by the next sign-in passing
  /// straight through as the same person.
  static Future<void> forget() async {
    if (!supported) return;
    try {
      await WebViewCookieManager().clearCookies();
    } catch (_) {
      // Nothing was ever shown in a web view on this device.
    }
  }

  /// Shows the page over [navigator] and returns how it ended.
  static Future<SignInPageOutcome> show(
    NavigatorState navigator, {
    required Uri authorize,
    required bool Function(Uri) isCallback,
  }) async {
    final outcome = await navigator.push<SignInPageOutcome>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => NgSignInWebPage(
          authorize: authorize,
          isCallback: isCallback,
          debugView: switch (debugShownView) {
            final view? => (events) => view(authorize, events),
            null => null,
          },
        ),
      ),
    );
    return outcome ?? const SignInPageClosed();
  }

  @override
  State<NgSignInWebPage> createState() => _NgSignInWebPageState();
}

class _NgSignInWebPageState extends State<NgSignInWebPage> {
  WebViewController? _controller;
  late final NgSignInWebEvents _events = NgSignInWebEvents._(this);
  bool _done = false;
  int _progress = 0;
  String? _error;
  late Uri _at = widget.authorize;

  @override
  void initState() {
    super.initState();
    if (widget.debugView == null) _create();
  }

  void _create() {
    final controller = WebViewController();
    unawaited(controller.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(
      controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_visit(request.url)) return NavigationDecision.prevent;
            final scheme = Uri.tryParse(request.url)?.scheme ?? '';
            // A sign-in only ever moves between web pages.
            return scheme == 'http' || scheme == 'https' || scheme == 'about'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          // A redirect the platform did not ask about still shows up here,
          // before anything is fetched.
          onPageStarted: _visit,
          onUrlChange: (change) {
            final url = change.url;
            if (url != null) _visit(url);
          },
          onProgress: _onProgress,
          onWebResourceError: (error) {
            // The callback is plain http on the loopback, which the web view
            // may refuse to load. That refusal is the callback arriving.
            final url = error.url;
            if (url != null && _visit(url)) return;
            // A missing icon or a blocked image is not a failed page.
            if (error.isForMainFrame ?? false) _onFailed(error.description);
          },
        ),
      ),
    );
    unawaited(controller.loadRequest(widget.authorize));
    _controller = controller;
  }

  void _finish(SignInPageOutcome outcome) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(outcome);
  }

  bool _visit(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    if (widget.isCallback(uri)) {
      _finish(SignInPageCallback(uri));
      return true;
    }
    if (mounted && !_done && uri.host.isNotEmpty && uri != _at) {
      setState(() {
        _at = uri;
        _error = null;
      });
    }
    return false;
  }

  void _onProgress(int percent) {
    if (mounted && !_done) setState(() => _progress = percent);
  }

  void _onFailed(String description) {
    if (mounted && !_done) setState(() => _error = description);
  }

  Future<void> _back() async {
    final controller = _controller;
    if (controller != null && _error == null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    _finish(const SignInPageClosed());
  }

  void _retry() {
    setState(() {
      _error = null;
      _progress = 0;
    });
    unawaited(_controller?.reload());
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final secure = _at.scheme == 'https';
    final error = _error;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back());
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: c.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            key: const Key('ng-sign-in-web-close'),
            icon: const Icon(Icons.close),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => _finish(const SignInPageClosed()),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ngL.ng_sign_in_2,
                style: NgType.heading.copyWith(color: c.text),
              ),
              // Where the password is about to go.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    secure ? Icons.lock_outline : Icons.lock_open_outlined,
                    size: 12,
                    color: secure ? c.text3 : c.warning,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      _at.host,
                      key: const Key('ng-sign-in-web-host'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              key: const Key('ng-sign-in-web-use-browser'),
              icon: const Icon(Icons.open_in_browser),
              tooltip: ngL.ng_sign_in_use_default_browser,
              onPressed: () => _finish(const SignInPageUseBrowser()),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: SizedBox(
              height: 2,
              child: _progress < 100 && error == null
                  ? LinearProgressIndicator(
                      value: _progress == 0 ? null : _progress / 100,
                      minHeight: 2,
                    )
                  : null,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: error != null
              ? _SignInWebError(message: error, onRetry: _retry)
              : widget.debugView?.call(_events) ??
                    WebViewWidget(controller: _controller!),
        ),
      ),
    );
  }
}

class _SignInWebError extends StatelessWidget {
  const _SignInWebError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ngL.ng_couldn_t_load,
              style: NgType.heading.copyWith(color: c.text),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 16),
            TextButton(
              key: const Key('ng-sign-in-web-retry'),
              onPressed: onRetry,
              child: Text(ngL.ng_try_again),
            ),
          ],
        ),
      ),
    );
  }
}
