import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'agent_browser_annotate_bridge.dart';
import 'agent_browser_annotate_models.dart';
import 'agent_browser_annotate_script.dart';
import 'agent_browser_engine.dart';
import 'agent_browser_platform.dart';
import 'agent_browser_rules.dart';
import 'agent_browser_script.dart';
import 'agent_browser_url.dart';

/// Who currently owns pointer/keyboard interaction with the live page.
enum AgentBrowserControl { agent, user }

/// One bounded entry in the per-chat agent activity log.
/// Never records typed text or secret field values.
@immutable
class AgentBrowserActivity {
  const AgentBrowserActivity({
    required this.time,
    required this.verb,
    required this.target,
    required this.ok,
  });

  final DateTime time;
  final String verb;
  final String target;
  final bool ok;
}

/// Per-chat controller for the in-app Agent Browser.
///
/// Owns ONE live WebView page ([AgentBrowserEngine]), navigation state,
/// explicit `agent` | `user` takeover control, a bounded activity log, and
/// asynchronous execution of stock Hermes `preview.read` and `preview.act`
/// server requests with socket/session/page-generation and timeout fences.
class AgentBrowserController extends ChangeNotifier {
  AgentBrowserController({
    AgentBrowserPlatform? platform,
    this.firstCallTimeout = const Duration(seconds: 8),
    this.subsequentCallTimeout = const Duration(seconds: 30),
    this.actionSettleDelay = const Duration(milliseconds: 180),
    this.annotatePollInterval = const Duration(milliseconds: 120),
    this.annotateCaptureSettleDelay = Duration.zero,
    this.annotateInstallTimeout = const Duration(seconds: 4),
    this.annotateCaptureReadyTimeout = const Duration(milliseconds: 400),
    this.annotateCaptureReadyPollInterval = const Duration(milliseconds: 16),
    this.annotateFlutterPaintTimeout = const Duration(milliseconds: 250),
    Future<bool> Function(Duration timeout)? waitForFlutterFrame,
    bool initiallyForeground = true,
    bool initiallyMounted = false,
  }) : _platformOverride = platform,
       _waitForFlutterFrameOverride = waitForFlutterFrame,
       _appForeground = initiallyForeground,
       _viewMounted = initiallyMounted;

  static const int maxActivityLog = 50;
  static const int _maxCaptureReadyPolls = 40;

  final AgentBrowserPlatform? _platformOverride;
  final Duration firstCallTimeout;
  final Duration subsequentCallTimeout;
  final Duration actionSettleDelay;
  final Duration annotatePollInterval;
  final Duration annotateCaptureSettleDelay;
  final Duration annotateInstallTimeout;
  final Duration annotateCaptureReadyTimeout;
  final Duration annotateCaptureReadyPollInterval;
  final Duration annotateFlutterPaintTimeout;
  final Future<bool> Function(Duration timeout)? _waitForFlutterFrameOverride;

  AgentBrowserPlatform get _platform =>
      _platformOverride ?? AgentBrowserPlatform.instance;

  AgentBrowserEngine? _engine;
  StreamSubscription<AgentBrowserNavEvent>? _navSub;

  bool _disposed = false;
  bool _isOpen = false;
  bool _sheetExpanded = true;
  String _url = '';
  String _title = '';
  String _label = '';
  bool _loading = false;
  bool _canGoBack = false;
  bool _canGoForward = false;
  AgentBrowserControl _control = AgentBrowserControl.agent;
  String? _lastError;
  int _pageGeneration = 0;
  bool _firstAnswerSent = false;
  bool _appForeground;
  bool _viewMounted;
  final List<AgentBrowserActivity> _activities = [];

  // Annotate mode state (per-chat, cleared on close/dispose).
  bool _annotateMode = false;
  bool _annotateStarting = false;
  bool _annotateStagingFrozen = false;
  int _annotateSessionId = 0;
  int _annotateCaptureSeq = 0;
  bool _annotatePolling = false;
  Timer? _annotatePollTimer;
  AnnotateStack _annotateStack = AnnotateStack.empty;
  Future<Uint8List?> Function(Rect viewportRect)? _viewportCapture;
  Size? Function()? _viewportLogicalSizeProvider;

  bool get isDisposed => _disposed;
  bool get isOpen => _isOpen;
  bool get sheetExpanded => _sheetExpanded;
  String get url => _url;
  String get title => _title;
  String get label => _label;
  bool get loading => _loading;
  bool get canGoBack => _canGoBack;
  bool get canGoForward => _canGoForward;
  AgentBrowserControl get control => _control;
  bool get isUserInControl => _control == AgentBrowserControl.user;
  bool get isAgentDriving => _control == AgentBrowserControl.agent;
  bool get supportsAnnotate => _platform.isSupportedPlatform;
  bool get supportsRegionScreenshot =>
      _engine?.supportsRegionScreenshot ?? false;
  bool get isAnnotating => _annotateMode;
  List<AnnotatePin> get annotatePins => _annotateStack.pins;
  int get annotatePinCount => _annotateStack.length;
  bool get isAnnotateAtCap => _annotateStack.isAtCap;
  String? get lastError => _lastError;
  int get pageGeneration => _pageGeneration;
  bool get appForeground => _appForeground;
  bool get viewMounted => _viewMounted;
  List<AgentBrowserActivity> get activities => List.unmodifiable(_activities);
  AgentBrowserActivity? get latestActivity =>
      _activities.isEmpty ? null : _activities.last;

  /// Exposed for tests that need to inspect the active engine.
  @visibleForTesting
  AgentBrowserEngine? get debugEngine => _engine;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Updates app foreground state (from `WidgetsBindingObserver`).
  void setAppForeground(bool foreground) {
    if (_appForeground == foreground) return;
    _appForeground = foreground;
    if (!foreground) {
      _stopAnnotateLocal(clearPins: false);
    }
    _notify();
  }

  /// Updates whether the owning chat's Agent Browser host is mounted on screen.
  ///
  /// Foreground/visibility rule for state-changing actions:
  /// - Wide layout: the pane is mounted beside the chat and the app is
  ///   foreground (`appForeground && viewMounted`).
  /// - Narrow/phone layout: the WebView host stays mounted (in an `Offstage`
  ///   layer while the sheet is collapsed to the chip) so Hermes can continue
  ///   working while the chat itself is on screen and Ares is foreground.
  ///   Navigating away from the chat or backgrounding Ares sets `viewMounted`
  ///   or `appForeground` to false, which immediately refuses actions with
  ///   `app_backgrounded` and stops Annotate polling/capture.
  void setViewMounted(bool mounted) {
    if (_viewMounted == mounted) return;
    _viewMounted = mounted;
    if (!mounted) {
      final hadAnnotate =
          _annotateMode || _annotateStarting || _annotatePollTimer != null;
      _stopAnnotateLocal(clearPins: false);
      if (hadAnnotate) {
        scheduleMicrotask(_notify);
      }
    }
  }

  void setSheetExpanded(bool expanded) {
    if (_sheetExpanded == expanded) return;
    _sheetExpanded = expanded;
    _notify();
  }

  /// Opens [rawUrl] in the live WebView.
  ///
  /// Returns null on success, or an error string if the URL is invalid / uses
  /// a disallowed scheme or the platform is unsupported.
  Future<String?> openUrl(
    String rawUrl, {
    String label = '',
    bool byUser = false,
  }) async {
    if (_disposed) return 'Browser controller has been closed.';
    if (!_platform.isSupportedPlatform) {
      _lastError = _platform.isLinux
          ? 'Agent browser is not available on Linux.'
          : 'Agent browser is not available on this device.';
      _notify();
      return _lastError;
    }
    final check = AgentBrowserUrl.validate(rawUrl);
    if (check.uri == null) {
      _lastError = check.error ?? 'Ares can only open web pages.';
      _notify();
      return _lastError;
    }
    final uri = check.uri!;
    final engine = _ensureEngine();
    _isOpen = true;
    _sheetExpanded = true;
    _url = uri.toString();
    _label = label.trim();
    _loading = true;
    _lastError = null;
    if (byUser) {
      _control = AgentBrowserControl.user;
    } else if (_title.isEmpty && _activities.isEmpty) {
      _control = AgentBrowserControl.agent;
    }
    _pageGeneration++;
    _stopAnnotateLocal(clearPins: false);
    _notify();
    try {
      await engine.loadUrl(uri);
    } catch (e) {
      if (!_disposed) {
        _loading = false;
        _lastError = e.toString();
        _notify();
      }
      return _lastError;
    }
    return null;
  }

  /// Opens the browser manually in user control so the user can pre-sign-in or
  /// navigate before handing over to Hermes.
  void openEmptyForUser({String? initialUrl}) {
    if (_disposed || !_platform.isSupportedPlatform) return;
    _ensureEngine();
    _isOpen = true;
    _sheetExpanded = true;
    _control = AgentBrowserControl.user;
    _lastError = null;
    _notify();
    if (initialUrl != null && initialUrl.trim().isNotEmpty) {
      unawaited(openUrl(initialUrl, byUser: true));
    }
  }

  /// Closes the Agent Browser if [closeUrl] is empty or matches the current
  /// page URL.
  bool close({String url = ''}) {
    if (!_isOpen) return false;
    if (!AgentBrowserUrl.matchesCloseTarget(url, _url)) return false;
    _stopAnnotateLocal(clearPins: true);
    _teardownEngine();
    _isOpen = false;
    _sheetExpanded = true;
    _url = '';
    _title = '';
    _label = '';
    _loading = false;
    _canGoBack = false;
    _canGoForward = false;
    _lastError = null;
    _control = AgentBrowserControl.agent;
    _activities.clear();
    _pageGeneration++;
    _notify();
    return true;
  }

  void takeOver() {
    if (_control == AgentBrowserControl.user) return;
    _control = AgentBrowserControl.user;
    _notify();
  }

  void handBack() {
    if (_control == AgentBrowserControl.agent) return;
    _control = AgentBrowserControl.agent;
    _notify();
  }

  Future<String?> userNavigate(String rawUrl) => openUrl(rawUrl, byUser: true);

  Future<void> userBack() async {
    final engine = _engine;
    if (engine == null || !_canGoBack) return;
    _stopAnnotateLocal(clearPins: false);
    _pageGeneration++;
    await engine.goBack();
  }

  Future<void> userForward() async {
    final engine = _engine;
    if (engine == null || !_canGoForward) return;
    _stopAnnotateLocal(clearPins: false);
    _pageGeneration++;
    await engine.goForward();
  }

  Future<void> userReload() async {
    final engine = _engine;
    if (engine == null) return;
    _stopAnnotateLocal(clearPins: false);
    _pageGeneration++;
    _loading = true;
    _lastError = null;
    _notify();
    await engine.reload();
  }

  Future<void> userStop() async {
    final engine = _engine;
    if (engine == null) return;
    _loading = false;
    _notify();
    await engine.stopLoading();
  }

  Future<void> clearBrowsingData() async {
    final engine = _engine;
    if (engine != null) {
      await engine.clearBrowsingData();
    } else {
      await _platform.clearAllBrowsingData();
    }
  }

  /// Builds the underlying WebView widget when an engine is active.
  Widget buildWebView(BuildContext context) {
    final engine = _engine;
    if (engine == null) return const SizedBox.shrink();
    return engine.buildView(context);
  }

  // ── Annotate mode ─────────────────────────────────────────────────────────

  /// Registers the pane's `RepaintBoundary` cropper used for Texture-backed
  /// WebViews (e.g. Windows WebView2) when capturing a pin region screenshot.
  void registerViewportCapture(
    Future<Uint8List?> Function(Rect viewportRect)? callback, {
    Size? Function()? logicalSizeProvider,
  }) {
    _viewportCapture = callback;
    _viewportLogicalSizeProvider = callback == null
        ? null
        : logicalSizeProvider;
  }

  bool _isAnnotateSessionActive(int session, int startGen) =>
      !_disposed &&
      _annotateMode &&
      _appForeground &&
      _viewMounted &&
      _annotateSessionId == session &&
      _pageGeneration == startGen;

  bool _isAnnotateStartAttemptCurrent(
    int session,
    int startGen,
    AgentBrowserEngine engine,
  ) =>
      !_disposed &&
      _isOpen &&
      identical(_engine, engine) &&
      _annotateStarting &&
      !_annotateMode &&
      _annotateSessionId == session &&
      _pageGeneration == startGen &&
      _appForeground &&
      _viewMounted;

  void _teardownOrphanAnnotateInstallIfIdle(AgentBrowserEngine engine) {
    if (_disposed || !identical(_engine, engine)) return;
    if (_annotateMode || _annotateStarting) return;
    unawaited(_teardownAnnotateOverlay(_annotateSessionId));
  }

  /// Turns Annotate mode on, injects the in-page overlay, syncs any existing
  /// same-origin pin markers, and begins polling for user element/area picks.
  Future<bool> startAnnotate() async {
    if (_disposed || !_isOpen || _engine == null || _url.isEmpty) return false;
    if (!_platform.isSupportedPlatform) return false;
    if (!_appForeground || !_viewMounted) return false;
    if (_annotateMode) return true;
    if (_annotateStarting) return false;

    final session = ++_annotateSessionId;
    final startGen = _pageGeneration;
    final engine = _engine!;
    _annotateStarting = true;

    Future<Object?>? rawInstallFuture;
    Map<String, dynamic>? installData;
    var timedOut = false;
    try {
      rawInstallFuture = engine.runJavaScriptReturningResult(
        AgentBrowserAnnotateScript.buildInstallCall(session),
      );
      final raw = await rawInstallFuture.timeout(annotateInstallTimeout);
      installData = AgentBrowserRules.decodeJsJsonResult(raw);
    } on TimeoutException {
      timedOut = true;
    } catch (_) {
      installData = null;
    }

    if (timedOut && rawInstallFuture != null) {
      // If JS install finishes late after a timeout, tear down any orphan
      // overlay only when no newer annotate session owns or is starting it.
      unawaited(
        rawInstallFuture.then(
          (_) => _teardownOrphanAnnotateInstallIfIdle(engine),
          onError: (Object _) {},
        ),
      );
    }

    if (!_isAnnotateStartAttemptCurrent(session, startGen, engine)) {
      if (!timedOut && rawInstallFuture != null) {
        _teardownOrphanAnnotateInstallIfIdle(engine);
      }
      return false;
    }

    final installOk =
        !timedOut &&
        installData != null &&
        installData['ok'] == true &&
        installData['installed'] == true &&
        installData['stale'] != true &&
        (installData['session'] == null || installData['session'] == session);
    if (!installOk) {
      _annotateStarting = false;
      _annotateMode = false;
      final teardownSession = ++_annotateSessionId;
      _notify();
      unawaited(_teardownAnnotateOverlay(teardownSession));
      return false;
    }

    _annotateStarting = false;
    _annotateMode = true;
    _notify();

    if (_annotateStack.isNotEmpty) {
      await _syncAnnotatePins();
    }
    if (!_isAnnotateSessionActive(session, startGen)) {
      return false;
    }
    _startAnnotatePollTimer();
    return true;
  }

  /// Turns Annotate mode off and tears down the in-page overlay.
  Future<void> stopAnnotate() async {
    if (!_annotateMode && !_annotateStarting && _annotatePollTimer == null) {
      return;
    }
    final session = ++_annotateSessionId;
    _annotatePollTimer?.cancel();
    _annotatePollTimer = null;
    _annotateSessionId++;
    _annotateMode = false;
    _annotateStarting = false;
    _annotateStagingFrozen = false;
    _notify();
    await _teardownAnnotateOverlay(session);
  }

  /// Freezes or unfreezes annotation polling/pick acceptance while async
  /// "Add to chat" staging is in progress so newly picked pins are not lost.
  void setAnnotateStagingFrozen(bool frozen) {
    if (_annotateStagingFrozen == frozen) return;
    _annotateStagingFrozen = frozen;
  }

  Future<void> toggleAnnotate() async {
    if (_annotateMode) {
      await stopAnnotate();
    } else {
      await startAnnotate();
    }
  }

  /// Drains queued pick events from the active overlay once.
  Future<void> pollAnnotateEvents() async {
    if (_disposed ||
        !_annotateMode ||
        _annotateStagingFrozen ||
        !_appForeground ||
        !_viewMounted ||
        _annotatePolling ||
        _engine == null) {
      return;
    }
    _annotatePolling = true;
    final session = _annotateSessionId;
    final startGen = _pageGeneration;
    try {
      final raw = await _engine!
          .runJavaScriptReturningResult(
            AgentBrowserAnnotateScript.buildDrainCall(),
          )
          .timeout(const Duration(seconds: 2));
      if (!_isAnnotateSessionActive(session, startGen) ||
          _annotateStagingFrozen) {
        return;
      }
      await _processBridgeEvents(raw, session: session, startGen: startGen);
    } catch (_) {
      // Transient script/page error during poll; next tick retries.
    } finally {
      _annotatePolling = false;
    }
  }

  /// Processes a raw untrusted bridge payload directly (used by tests to pin
  /// bridge bounds without timers).
  Future<void> ingestAnnotateDrainPayload(Object? raw) async {
    if (_disposed ||
        _annotateStagingFrozen ||
        !_appForeground ||
        !_viewMounted) {
      return;
    }
    await _processBridgeEvents(
      raw,
      session: _annotateSessionId,
      startGen: _pageGeneration,
    );
  }

  void updateAnnotatePinNote(String id, String note) {
    final next = _annotateStack.updatePinNote(id, note);
    if (identical(next, _annotateStack)) return;
    _annotateStack = next;
    _notify();
  }

  Future<void> removeAnnotatePin(String id) async {
    final next = _annotateStack.removePin(id);
    if (next.length == _annotateStack.length) return;
    _annotateStack = next;
    _notify();
    if (_annotateMode) {
      await _syncAnnotatePins();
    }
  }

  /// Clears flushed pins (preserving monotonic numbering for this page and
  /// keeping any pins not in [flushedPinIds]) and exits Annotate mode after a
  /// user-initiated "Add to chat" hand-off.
  Future<void> completeAnnotateFlush({Iterable<String>? flushedPinIds}) async {
    _annotateStagingFrozen = false;
    _annotateStack = flushedPinIds == null
        ? _annotateStack.clearPins()
        : _annotateStack.removePinsByIds(flushedPinIds);
    await stopAnnotate();
    _notify();
  }

  void _startAnnotatePollTimer() {
    _annotatePollTimer?.cancel();
    if (annotatePollInterval <= Duration.zero) return;
    _annotatePollTimer = Timer.periodic(annotatePollInterval, (_) {
      unawaited(pollAnnotateEvents());
    });
  }

  void _stopAnnotateLocal({required bool clearPins}) {
    final wasActive = _annotateMode || _annotateStarting;
    final session = ++_annotateSessionId;
    _annotatePollTimer?.cancel();
    _annotatePollTimer = null;
    _annotateSessionId++;
    _annotateMode = false;
    _annotateStarting = false;
    _annotateStagingFrozen = false;
    if (clearPins) {
      _annotateStack = AnnotateStack.empty;
    }
    if (wasActive) {
      unawaited(_teardownAnnotateOverlay(session));
    }
  }

  Future<void> _teardownAnnotateOverlay(int session) async {
    final engine = _engine;
    if (engine == null || _disposed) return;
    try {
      await engine
          .runJavaScriptReturningResult(
            AgentBrowserAnnotateScript.buildTeardownCall(session),
          )
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Guest may already be navigated away or disposed.
    }
  }

  /// Syncs ONLY pins whose recorded origin strictly matches the current page's
  /// normalised `http:`/`https:` origin. Invalid or opaque origins fail closed
  /// (nothing synced).
  Future<void> _syncAnnotatePins() async {
    final engine = _engine;
    if (engine == null || _disposed || !_annotateMode) return;
    final currentOrigin = annotateOriginOf(_url);
    final sameOriginPins = currentOrigin == null
        ? const <AnnotatePin>[]
        : _annotateStack.pins
              .where(
                (pin) =>
                    pin.resolvedPageOrigin != null &&
                    pin.resolvedPageOrigin == currentOrigin,
              )
              .toList(growable: false);
    try {
      await engine
          .runJavaScriptReturningResult(
            AgentBrowserAnnotateScript.buildSyncPinsCall(sameOriginPins),
          )
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> _processBridgeEvents(
    Object? raw, {
    required int session,
    required int startGen,
  }) async {
    if (_annotateStagingFrozen || !_appForeground || !_viewMounted) return;
    final events = AgentBrowserAnnotateBridge.parseDrainPayload(
      raw,
      annotateActive: _annotateMode,
      currentPinCount: _annotateStack.length,
    );
    if (events.isEmpty) return;

    for (final event in events) {
      if (!_isAnnotateSessionActive(session, startGen) ||
          _annotateStagingFrozen) {
        return;
      }
      switch (event) {
        case AnnotateEndEvent():
          await stopAnnotate();
          return;
        case AnnotatePickElementEvent():
          await _captureAndAddPin(
            kind: AnnotatePinKind.element,
            rect: event.rect,
            identity: event.identity,
            coversSecret: event.coversSecret,
            session: session,
            startGen: startGen,
          );
        case AnnotatePickAreaEvent():
          await _captureAndAddPin(
            kind: AnnotatePinKind.area,
            rect: event.rect,
            identity: null,
            coversSecret: event.coversSecret,
            session: session,
            startGen: startGen,
          );
      }
    }
  }

  Future<void> _captureAndAddPin({
    required AnnotatePinKind kind,
    required AnnotateRect rect,
    required AnnotateIdentity? identity,
    required bool coversSecret,
    required int session,
    required int startGen,
  }) async {
    if (_annotateStack.isAtCap || _annotateStagingFrozen) return;
    final nextNumber = _annotateStack.nextNumber;
    final capture = await _capturePinScreenshot(
      rect: rect,
      number: nextNumber,
      coversSecret: coversSecret,
      session: session,
      startGen: startGen,
    );
    if (!_isAnnotateSessionActive(session, startGen) ||
        _annotateStagingFrozen) {
      return;
    }

    final effectiveCoversSecret =
        coversSecret ||
        capture.status == AnnotateScreenshotStatus.redactedSecret;
    _annotateStack = _annotateStack.addPin(
      AnnotatePinDraft(
        kind: kind,
        rect: rect,
        pageUrl: _url,
        pageOrigin: annotateOriginOf(_url),
        pageTitle: _title.isNotEmpty ? _title : _label,
        identity: identity,
        pngBytes: capture.bytes,
        screenshotStatus: capture.status,
        coversSecret: effectiveCoversSecret,
      ),
    );
    _notify();
    await _syncAnnotatePins();
  }

  Future<bool> _waitForFlutterPaint() async {
    final override = _waitForFlutterFrameOverride;
    if (override != null) {
      try {
        return await override(annotateFlutterPaintTimeout);
      } catch (_) {
        return false;
      }
    }
    try {
      final binding = SchedulerBinding.instance;
      binding.scheduleFrame();
      await binding.endOfFrame.timeout(annotateFlutterPaintTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<({Uint8List? bytes, AnnotateScreenshotStatus status})>
  _capturePinScreenshot({
    required AnnotateRect rect,
    required int number,
    required bool coversSecret,
    required int session,
    required int startGen,
  }) async {
    if (coversSecret) {
      return (bytes: null, status: AnnotateScreenshotStatus.redactedSecret);
    }
    final engine = _engine;
    if (engine == null || !engine.supportsRegionScreenshot) {
      return (
        bytes: null,
        status: AnnotateScreenshotStatus.platformUnsupported,
      );
    }
    if (!_isAnnotateSessionActive(session, startGen)) {
      return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
    }

    final captureId = ++_annotateCaptureSeq;
    var beganCapture = false;
    try {
      final beginRaw = await engine
          .runJavaScriptReturningResult(
            AgentBrowserAnnotateScript.buildBeginCaptureCall(
              rect,
              number,
              captureId: captureId,
            ),
          )
          .timeout(const Duration(seconds: 2));
      if (!_isAnnotateSessionActive(session, startGen)) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }
      final beginData = AgentBrowserRules.decodeJsJsonResult(beginRaw);
      if (beginData == null) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }
      if (beginData['coversSecret'] == true) {
        return (bytes: null, status: AnnotateScreenshotStatus.redactedSecret);
      }
      if (beginData['ok'] != true ||
          (beginData['captureId'] != null &&
              beginData['captureId'] != captureId)) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }
      beganCapture = true;

      var viewport = AnnotateViewportMetrics.tryParse(beginData['viewport']);
      var boundarySize = _viewportLogicalSizeProvider?.call();
      var mappedRect = mapAnnotateCssRectToCaptureRect(
        cssRect: rect,
        viewport: viewport,
        boundaryLogicalSize: boundarySize,
      );
      if (mappedRect == null) {
        return (
          bytes: null,
          status: AnnotateScreenshotStatus.ambiguousGeometry,
        );
      }

      // Bounded double-rAF paint-ready handshake; fail closed if not ready.
      var paintReady = beginData['ready'] == true;
      if (!paintReady) {
        final deadline = DateTime.now().add(annotateCaptureReadyTimeout);
        for (var poll = 0; poll < _maxCaptureReadyPolls; poll++) {
          if (annotateCaptureReadyPollInterval > Duration.zero) {
            await Future<void>.delayed(annotateCaptureReadyPollInterval);
          }
          if (!_isAnnotateSessionActive(session, startGen)) {
            return (
              bytes: null,
              status: AnnotateScreenshotStatus.captureFailed,
            );
          }
          final readyRaw = await engine
              .runJavaScriptReturningResult(
                AgentBrowserAnnotateScript.buildCheckCaptureReadyCall(
                  captureId,
                  rect,
                ),
              )
              .timeout(const Duration(seconds: 1));
          if (!_isAnnotateSessionActive(session, startGen)) {
            return (
              bytes: null,
              status: AnnotateScreenshotStatus.captureFailed,
            );
          }
          final readyData = AgentBrowserRules.decodeJsJsonResult(readyRaw);
          if (readyData == null) {
            return (
              bytes: null,
              status: AnnotateScreenshotStatus.captureFailed,
            );
          }
          if (readyData['coversSecret'] == true) {
            return (
              bytes: null,
              status: AnnotateScreenshotStatus.redactedSecret,
            );
          }
          if (readyData['ok'] != true ||
              readyData['stale'] == true ||
              (readyData['captureId'] != null &&
                  readyData['captureId'] != captureId)) {
            return (
              bytes: null,
              status: AnnotateScreenshotStatus.captureFailed,
            );
          }
          if (readyData['ready'] == true) {
            final readyViewport = AnnotateViewportMetrics.tryParse(
              readyData['viewport'],
            );
            viewport = readyViewport ?? viewport;
            boundarySize = _viewportLogicalSizeProvider?.call();
            mappedRect = mapAnnotateCssRectToCaptureRect(
              cssRect: rect,
              viewport: viewport,
              boundaryLogicalSize: boundarySize,
            );
            if (mappedRect == null) {
              return (
                bytes: null,
                status: AnnotateScreenshotStatus.ambiguousGeometry,
              );
            }
            paintReady = true;
            break;
          }
          if (DateTime.now().isAfter(deadline)) {
            break;
          }
        }
      }

      final captureRect = mappedRect;
      if (!paintReady || captureRect == null) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }

      if (!_isAnnotateSessionActive(session, startGen)) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }

      Uint8List? bytes = await engine.captureRegionScreenshot(captureRect);
      if ((bytes == null || bytes.isEmpty) && _viewportCapture != null) {
        // Wait for Flutter's compositor frame before reading the RepaintBoundary
        // texture; fail closed if Flutter cannot complete a frame in time.
        final flutterPainted = await _waitForFlutterPaint();
        if (!flutterPainted || !_isAnnotateSessionActive(session, startGen)) {
          return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
        }
        final postPaintSize = _viewportLogicalSizeProvider?.call();
        final postPaintRect = mapAnnotateCssRectToCaptureRect(
          cssRect: rect,
          viewport: viewport,
          boundaryLogicalSize: postPaintSize,
        );
        if (postPaintRect == null) {
          return (
            bytes: null,
            status: AnnotateScreenshotStatus.ambiguousGeometry,
          );
        }
        bytes = await _viewportCapture!(postPaintRect);
      }

      if (!_isAnnotateSessionActive(session, startGen)) {
        return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
      }
      if (bytes != null && bytes.isNotEmpty) {
        return (bytes: bytes, status: AnnotateScreenshotStatus.captured);
      }
      return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
    } catch (_) {
      return (bytes: null, status: AnnotateScreenshotStatus.captureFailed);
    } finally {
      if (beganCapture && !_disposed && _engine != null) {
        unawaited(
          _engine!
              .runJavaScriptReturningResult(
                AgentBrowserAnnotateScript.buildEndCaptureCall(),
              )
              .catchError((Object _) => null),
        );
      }
    }
  }

  // ── Gateway server request execution ──────────────────────────────────────

  Duration get _callTimeout =>
      _firstAnswerSent ? subsequentCallTimeout : firstCallTimeout;

  /// Handles `preview.read`.
  ///
  /// Returns null when the request was cancelled or superseded (socket,
  /// session, or page generation changed) and must NOT be answered.
  Future<Map<String, Object?>?> handleRead(
    Map<String, dynamic> params, {
    required bool Function() isStillValid,
  }) async {
    if (!_isOpen || _engine == null) return null;
    final startGen = _pageGeneration;
    final start = _asInt(params['start']);
    final count = _asInt(params['count']);

    final script = AgentBrowserScript.buildCall('read', {
      'start': ?start,
      'count': ?count,
    });

    final decoded = await _runScript(script, timeout: _callTimeout);
    if (_disposed || !isStillValid()) return null;

    _firstAnswerSent = true;
    if (_pageGeneration != startGen) {
      // Same socket and session, but the page moved on: say so rather than
      // leave the gateway waiting out its deadline.
      return AgentBrowserRules.windowPageText(
        url: _url,
        title: _title.isNotEmpty ? _title : _label,
        text: '',
        start: start,
        count: count,
        note: 'The page navigated while it was being read — read it again.',
      );
    }
    if (decoded.timedOut) {
      return {
        'success': false,
        'error': 'timeout',
        'message': 'Reading the page timed out before the browser answered.',
      };
    }
    final data = decoded.data;
    if (data == null) {
      return AgentBrowserRules.windowPageText(
        url: _url,
        title: _title.isNotEmpty ? _title : _label,
        text: '',
        start: start,
        count: count,
        note: 'The page has not finished loading — retry in a moment.',
      );
    }

    // Re-enforce the 24,000 char cap on the Dart side as well.
    final rawText = data['text']?.toString() ?? '';
    final pageUrl = data['url']?.toString().isNotEmpty == true
        ? data['url'].toString()
        : _url;
    final pageTitle = data['title']?.toString().isNotEmpty == true
        ? data['title'].toString()
        : (_title.isNotEmpty ? _title : _label);
    final totalChars = _asInt(data['total_chars']) ?? rawText.length;
    final resStart = _asInt(data['start']) ?? (start ?? 0).clamp(0, totalChars);
    final cappedText = rawText.length > AgentBrowserRules.maxReadChars
        ? rawText.substring(0, AgentBrowserRules.maxReadChars)
        : rawText;
    final resEnd = (resStart + cappedText.length).clamp(resStart, totalChars);

    _recordActivity('read', pageTitle.isNotEmpty ? pageTitle : pageUrl, true);
    return {
      'kind': 'url',
      'url': pageUrl,
      'title': pageTitle,
      'text': cappedText,
      'start': resStart,
      'end': resEnd,
      'total_chars': totalChars,
    };
  }

  /// Handles `preview.act`.
  ///
  /// Returns null when the request was cancelled or superseded (socket,
  /// session, or page generation changed) and must NOT be answered.
  Future<Map<String, Object?>?> handleAct(
    Map<String, dynamic> params, {
    required bool replayed,
    required bool Function() isStillValid,
  }) async {
    if (!_isOpen || _engine == null) return null;

    final action = (params['action'] ?? '').toString().trim().toLowerCase();
    if (action.isEmpty) {
      _firstAnswerSent = true;
      return {
        'success': false,
        'error': 'invalid_action',
        'message': 'Missing preview action.',
      };
    }

    // Vault fill is explicitly refused in v1: the user types secrets directly.
    if (action == 'vault') {
      _firstAnswerSent = true;
      _recordActivity('vault', 'refused', false);
      return {
        'success': false,
        'error': 'vault_unsupported',
        'message':
            'Automatic vault fill is not supported in Ares. Ask the user to take over the page and enter credentials themselves.',
      };
    }

    final stateChanging = AgentBrowserRules.isStateChangingAction(
      'preview.act',
      action,
    );

    if (replayed && stateChanging) {
      _firstAnswerSent = true;
      return {
        'success': false,
        'error': 'replayed_not_executed',
        'message':
            'This browser action was replayed after reconnect and was not executed automatically.',
      };
    }

    if (stateChanging && (!_appForeground || !_viewMounted)) {
      _firstAnswerSent = true;
      return {
        'success': false,
        'error': 'app_backgrounded',
        'message':
            'Ares is in the background or this chat is not visible on screen. Wait until the user returns to the chat.',
      };
    }

    if (stateChanging && (_annotateMode || _annotateStarting)) {
      _firstAnswerSent = true;
      return {
        'success': false,
        'error': 'user_control',
        'message':
            'The user is annotating the page. Wait for them to finish before acting on it.',
      };
    }

    if (stateChanging && _control == AgentBrowserControl.user) {
      _firstAnswerSent = true;
      return {
        'success': false,
        'error': 'user_control',
        'message':
            'The user has taken over the page. Wait for them to hand it back.',
      };
    }

    // Navigation verbs owned by the native WebView.
    if (action == 'back' || action == 'forward' || action == 'reload') {
      if (!isStillValid()) return null;
      final engine = _engine;
      if (engine == null) return null;
      _pageGeneration++;
      try {
        if (action == 'back') {
          await engine.goBack();
        } else if (action == 'forward') {
          await engine.goForward();
        } else {
          await engine.reload();
        }
      } catch (e) {
        if (_disposed || !isStillValid()) return null;
        _firstAnswerSent = true;
        _recordActivity(action, 'failed', false);
        return {
          'success': false,
          'error': 'navigation_failed',
          'message': e.toString(),
        };
      }
      if (_disposed || !isStillValid()) return null;
      _firstAnswerSent = true;
      _recordActivity(action, _url, true);
      return {
        'success': true,
        'acted': action,
        'note': 'Page is loading — call elements to see what is on it.',
      };
    }

    final startGen = _pageGeneration;
    final payload = <String, Object?>{
      'action': action,
      if (params['ref'] != null) 'ref': params['ref'].toString(),
      if (params['selector'] != null) 'selector': params['selector'].toString(),
      if (params['text'] != null) 'text': params['text'].toString(),
      if (params['key'] != null) 'key': params['key'].toString(),
      if (params['submit'] is bool) 'submit': params['submit'],
      if (params['full'] is bool) 'full': params['full'],
      if (params['to'] != null) 'to': params['to'].toString(),
      if (_asInt(params['amount']) != null) 'amount': _asInt(params['amount']),
      if (_asInt(params['max']) != null) 'max': _asInt(params['max']),
      if (params['allow_shortcut'] is bool)
        'allow_shortcut': params['allow_shortcut'],
    };

    final script = AgentBrowserScript.buildCall('act', payload);
    final first = await _runScript(script, timeout: _callTimeout);
    if (_disposed || !isStillValid()) return null;

    _firstAnswerSent = true;
    if (_pageGeneration != startGen) {
      // Same socket and session, but the page moved on mid-request. Refs from
      // the old page are stale, so never pass its inventory through.
      final acted = first.data?['success'] == true
          ? first.data!['acted']?.toString()
          : null;
      _recordActivity(action, _activityTarget(params), acted != null);
      return {
        'success': acted != null,
        'acted': ?acted,
        if (acted == null) 'error': 'page_navigated',
        'note':
            'The page navigated while this ran — call elements to see where you landed.',
      };
    }
    if (first.timedOut) {
      _recordActivity(action, _activityTarget(params), false);
      return {
        'success': false,
        'error': 'timeout',
        'message': 'The page did not answer in time for $action.',
      };
    }
    final result = first.data;
    if (result == null) {
      _recordActivity(action, _activityTarget(params), false);
      return {
        'success': false,
        'error': 'no_answer',
        'message': 'The page did not answer the $action request.',
      };
    }

    final ok = result['success'] == true;
    _recordActivity(action, _safeActivityTarget(action, params, result), ok);

    // Mutating interaction verbs settle briefly and return a fresh delta
    // inventory in the same round trip, matching Hermes Desktop.
    const rescanAfter = {'click', 'hover', 'type', 'press', 'scroll'};
    if (ok && rescanAfter.contains(action)) {
      if (actionSettleDelay > Duration.zero) {
        await Future<void>.delayed(actionSettleDelay);
      }
      if (_disposed || !isStillValid()) return null;
      if (_pageGeneration != startGen) {
        // The click/submit itself navigated the page after returning.
        return {
          ...result,
          'note':
              'The page navigated right after — call elements to see where you landed.',
        };
      }
      final rescan = await _runScript(
        AgentBrowserScript.buildCall('act', const {'action': 'elements'}),
        timeout: const Duration(seconds: 4),
      );
      if (_disposed || !isStillValid()) return null;
      if (_pageGeneration != startGen) {
        return {
          ...result,
          'note':
              'The page navigated right after — call elements to see where you landed.',
        };
      }
      final after = rescan.data;
      if (after != null && after['success'] == true) {
        if (after['elements'] != null) result['elements'] = after['elements'];
        if (after['delta'] != null) result['delta'] = after['delta'];
        if (after['url'] != null) result['url'] = after['url'];
        if (after['title'] != null) result['title'] = after['title'];
      }
    }

    return result;
  }

  /// Error payloads when no Agent Browser is open because the feature is OFF
  /// or unsupported on this device.
  static Map<String, Object?> disabledError() => const {
    'success': false,
    'error': 'agent_browser_disabled',
    'message':
        'The in-app Agent browser is switched off in Ares settings. Ask the user to enable it or open the link themselves.',
  };

  static Map<String, Object?> unsupportedError({required bool isLinux}) => {
    'success': false,
    'error': 'agent_browser_unsupported',
    'message': isLinux
        ? 'The in-app Agent browser is not available on Linux in Ares.'
        : 'The in-app Agent browser is not available on this device or Ares build.',
  };

  // ── Internals ─────────────────────────────────────────────────────────────

  AgentBrowserEngine _ensureEngine() {
    final existing = _engine;
    if (existing != null) return existing;
    final engine = _platform.createEngine();
    _engine = engine;
    _navSub = engine.onNavigation.listen(_onNavEvent);
    return engine;
  }

  void _teardownEngine() {
    unawaited(_navSub?.cancel());
    _navSub = null;
    _engine?.dispose();
    _engine = null;
  }

  void _onNavEvent(AgentBrowserNavEvent event) {
    if (_disposed) return;
    switch (event.kind) {
      case AgentBrowserNavEventKind.started:
        _stopAnnotateLocal(clearPins: false);
        _pageGeneration++;
        _loading = true;
        _lastError = null;
        if (event.url != null && event.url!.isNotEmpty) _url = event.url!;
      case AgentBrowserNavEventKind.finished:
        _loading = false;
        if (event.url != null && event.url!.isNotEmpty) _url = event.url!;
        if (event.title != null) _title = event.title!;
        if (event.canGoBack != null) _canGoBack = event.canGoBack!;
        if (event.canGoForward != null) _canGoForward = event.canGoForward!;
      case AgentBrowserNavEventKind.failed:
        _loading = false;
        if (event.error != null && event.error!.isNotEmpty) {
          _lastError = event.error;
        }
      case AgentBrowserNavEventKind.urlChanged:
        if (event.url != null && event.url!.isNotEmpty && event.url != _url) {
          _stopAnnotateLocal(clearPins: false);
          _pageGeneration++;
          _url = event.url!;
        }
      case AgentBrowserNavEventKind.titleChanged:
        if (event.title != null) _title = event.title!;
      case AgentBrowserNavEventKind.historyChanged:
        if (event.canGoBack != null) _canGoBack = event.canGoBack!;
        if (event.canGoForward != null) _canGoForward = event.canGoForward!;
    }
    _notify();
  }

  Future<({Map<String, dynamic>? data, bool timedOut})> _runScript(
    String script, {
    required Duration timeout,
  }) async {
    final engine = _engine;
    if (engine == null) return (data: null, timedOut: false);
    try {
      final raw = await engine
          .runJavaScriptReturningResult(script)
          .timeout(timeout);
      return (data: AgentBrowserRules.decodeJsJsonResult(raw), timedOut: false);
    } on TimeoutException {
      return (data: null, timedOut: true);
    } catch (_) {
      return (data: null, timedOut: false);
    }
  }

  void _recordActivity(String verb, String target, bool ok) {
    final cleanTarget = target.trim().length > 60
        ? '${target.trim().substring(0, 59)}…'
        : target.trim();
    _activities.add(
      AgentBrowserActivity(
        time: DateTime.now(),
        verb: verb,
        target: cleanTarget,
        ok: ok,
      ),
    );
    if (_activities.length > maxActivityLog) {
      _activities.removeRange(0, _activities.length - maxActivityLog);
    }
    _notify();
  }

  /// Never includes typed `text` in activity summaries.
  String _activityTarget(Map<String, dynamic> params) {
    final ref = params['ref']?.toString().trim();
    if (ref != null && ref.isNotEmpty) return ref;
    final selector = params['selector']?.toString().trim();
    if (selector != null && selector.isNotEmpty) return selector;
    final key = params['key']?.toString().trim();
    if (key != null && key.isNotEmpty) return key;
    final to = params['to']?.toString().trim();
    if (to != null && to.isNotEmpty) return to;
    return _title.isNotEmpty ? _title : _url;
  }

  String _safeActivityTarget(
    String action,
    Map<String, dynamic> params,
    Map<String, dynamic> result,
  ) {
    // For `type`, never pull freeform text from params or result.
    if (action == 'type') {
      return _activityTarget(params);
    }
    final acted = result['acted']?.toString().trim();
    if (acted != null && acted.isNotEmpty) return acted;
    return _activityTarget(params);
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _annotatePollTimer?.cancel();
    _annotatePollTimer = null;
    _annotateSessionId++;
    _annotateMode = false;
    _annotateStarting = false;
    _annotateStagingFrozen = false;
    _annotateStack = AnnotateStack.empty;
    _viewportCapture = null;
    _viewportLogicalSizeProvider = null;
    _pageGeneration++;
    _teardownEngine();
    super.dispose();
  }
}
