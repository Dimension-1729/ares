import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const MethodChannel _viewportChannel = MethodChannel(
  'com.hermesagent.ares/viewport',
);

/// Whether [platform] uses a transient OS soft keyboard that can be dismissed
/// while the app is backgrounded.
bool isMobileSoftKeyboardPlatform(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.android;

bool _isDescendantContext(BuildContext ancestor, BuildContext descendant) {
  if (identical(ancestor, descendant)) return true;
  var found = false;
  descendant.visitAncestorElements((element) {
    if (identical(element, ancestor)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

bool _isEditableTextFocus(FocusNode node) {
  final ctx = node.context;
  if (ctx == null) return false;
  final editable = ctx.findAncestorStateOfType<EditableTextState>();
  return editable != null && !editable.widget.readOnly;
}

/// Releases active soft-keyboard focus on mobile when entering actual
/// background (`hidden`/`paused`), preserving text and selection.
void releaseMobileFocusOnBackground(BuildContext context, {FocusNode? node}) {
  if (!isMobileSoftKeyboardPlatform(Theme.of(context).platform)) return;
  if (node != null) {
    if (node.hasFocus) node.unfocus();
    return;
  }
  final primary = FocusManager.instance.primaryFocus;
  final primaryCtx = primary?.context;
  if (primary == null || primaryCtx == null) return;
  if (_isEditableTextFocus(primary) &&
      _isDescendantContext(context, primaryCtx)) {
    primary.unfocus();
  }
}

/// Reconciles per-[FlutterView] keyboard insets across mobile app background
/// and resume transitions so a stale pre-background engine `viewInsets.bottom`
/// never traps the composer above an empty gap when the OS keyboard is hidden.
class KeyboardInsetGuard extends StatefulWidget {
  const KeyboardInsetGuard({super.key, required this.child});

  final Widget child;

  /// Clears any post-resume stale-inset override for the enclosing
  /// [FlutterView] when the user explicitly taps an input field to reopen the
  /// keyboard.
  static void notifyUserKeyboardRequest(BuildContext context) {
    final viewId = View.maybeOf(context)?.viewId;
    final scope = _KeyboardInsetScope.maybeOf(context);
    if (scope != null && scope.viewId == viewId) {
      scope.onUserKeyboardRequest();
    }
  }

  @override
  State<KeyboardInsetGuard> createState() => _KeyboardInsetGuardState();
}

class _KeyboardInsetGuardState extends State<KeyboardInsetGuard>
    with WidgetsBindingObserver {
  int? _viewId;
  TargetPlatform _platform = TargetPlatform.android;
  bool _isOwner = false;
  bool _wasBackgrounded = false;
  double? _backgroundPhysicalInset;
  bool _sawMetricsChangeInBackground = false;
  bool _reconcileStaleInset = false;
  int _resumeEpoch = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _platform = Theme.of(context).platform;
    _viewId = View.maybeOf(context)?.viewId;
    final ancestor = _KeyboardInsetScope.maybeOf(context);
    final shouldOwn = ancestor == null || ancestor.viewId != _viewId;
    _setOwnership(shouldOwn);
  }

  void _setOwnership(bool shouldOwn) {
    if (_isOwner == shouldOwn) return;
    _isOwner = shouldOwn;
    if (shouldOwn) {
      WidgetsBinding.instance.addObserver(this);
      FocusManager.instance.addListener(_onPrimaryFocusChanged);
    } else {
      WidgetsBinding.instance.removeObserver(this);
      FocusManager.instance.removeListener(_onPrimaryFocusChanged);
    }
  }

  @override
  void dispose() {
    _setOwnership(false);
    super.dispose();
  }

  double _currentPhysicalBottomInset() {
    if (!mounted) return 0.0;
    final view = View.maybeOf(context);
    if (view == null) return 0.0;
    return view.viewInsets.bottom;
  }

  void _onPrimaryFocusChanged() {
    if (!_isOwner || !mounted || !_reconcileStaleInset) return;
    final primary = FocusManager.instance.primaryFocus;
    final primaryCtx = primary?.context;
    if (primary == null || primaryCtx == null) return;
    if (View.maybeOf(primaryCtx)?.viewId != _viewId) return;
    if (!_isEditableTextFocus(primary)) return;
    _onUserKeyboardRequest();
  }

  void _onUserKeyboardRequest() {
    if (!mounted || !_reconcileStaleInset) return;
    setState(() {
      _reconcileStaleInset = false;
      _backgroundPhysicalInset = null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isOwner || !mounted || !isMobileSoftKeyboardPlatform(_platform)) {
      return;
    }
    final backgrounded =
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached;
    if (backgrounded) {
      if (!_wasBackgrounded) {
        _wasBackgrounded = true;
        _sawMetricsChangeInBackground = false;
        _backgroundPhysicalInset = _currentPhysicalBottomInset();
        _reconcileStaleInset = false;
        _releaseViewEditableFocus();
      }
      return;
    }
    if (state != AppLifecycleState.resumed || !_wasBackgrounded) return;

    _wasBackgrounded = false;
    final epoch = ++_resumeEpoch;
    final currentPhysical = _currentPhysicalBottomInset();
    if (currentPhysical <= 0) {
      _backgroundPhysicalInset = null;
      if (_reconcileStaleInset) {
        setState(() => _reconcileStaleInset = false);
      }
      return;
    }
    if (_sawMetricsChangeInBackground) {
      unawaited(_queryNativeKeyboardInset(epoch));
      return;
    }
    // Default mobile resume to keyboard-hidden when no hide metric arrived
    // while backgrounded, then verify with the native viewport if available.
    setState(() => _reconcileStaleInset = true);
    unawaited(_queryNativeKeyboardInset(epoch));
  }

  void _releaseViewEditableFocus() {
    final primary = FocusManager.instance.primaryFocus;
    final primaryCtx = primary?.context;
    if (primary == null || primaryCtx == null) return;
    if (View.maybeOf(primaryCtx)?.viewId != _viewId) return;
    if (_isEditableTextFocus(primary)) {
      primary.unfocus();
    }
  }

  @override
  void didChangeMetrics() {
    if (!_isOwner || !mounted) return;
    final currentPhysical = _currentPhysicalBottomInset();
    if (_wasBackgrounded) {
      if (_backgroundPhysicalInset != null &&
          (currentPhysical - _backgroundPhysicalInset!).abs() > 0.5) {
        _sawMetricsChangeInBackground = true;
      }
      return;
    }
    if (!_reconcileStaleInset) return;
    if (currentPhysical <= 0) {
      setState(() {
        _reconcileStaleInset = false;
        _backgroundPhysicalInset = null;
      });
    } else if (_backgroundPhysicalInset != null &&
        (currentPhysical - _backgroundPhysicalInset!).abs() > 0.5) {
      setState(() {
        _reconcileStaleInset = false;
        _backgroundPhysicalInset = null;
      });
    }
  }

  Future<void> _queryNativeKeyboardInset(int epoch) async {
    try {
      final result = await _viewportChannel.invokeMapMethod<String, dynamic>(
        'getKeyboardInset',
      );
      if (!mounted || epoch != _resumeEpoch || _wasBackgrounded) return;
      if (result == null) return;
      final visible = result['visible'] == true;
      final bottomInset = (result['bottomInset'] as num?)?.toDouble() ?? 0.0;
      if (visible && bottomInset > 0) {
        if (_reconcileStaleInset) {
          setState(() {
            _reconcileStaleInset = false;
            _backgroundPhysicalInset = null;
          });
        }
      } else if (!visible && _currentPhysicalBottomInset() > 0) {
        if (!_reconcileStaleInset) {
          setState(() => _reconcileStaleInset = true);
        }
      }
    } on MissingPluginException {
      // No native viewport bridge registered (e.g., widget tests or desktop):
      // keep the lifecycle-derived state.
    } catch (_) {
      // Ignore transient platform channel errors without disrupting layout.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isOwner) return widget.child;
    final media = MediaQuery.of(context);
    var child = widget.child;
    if (_reconcileStaleInset && media.viewInsets.bottom > 0) {
      final restoredBottomPadding = math.max(
        media.padding.bottom,
        media.viewPadding.bottom,
      );
      child = MediaQuery(
        data: media.copyWith(
          viewInsets: media.viewInsets.copyWith(bottom: 0.0),
          padding: media.padding.copyWith(bottom: restoredBottomPadding),
        ),
        child: child,
      );
    }
    return _KeyboardInsetScope(
      viewId: _viewId,
      reconcileStaleInset: _reconcileStaleInset,
      onUserKeyboardRequest: _onUserKeyboardRequest,
      child: child,
    );
  }
}

class _KeyboardInsetScope extends InheritedWidget {
  const _KeyboardInsetScope({
    required this.viewId,
    required this.reconcileStaleInset,
    required this.onUserKeyboardRequest,
    required super.child,
  });

  final int? viewId;
  final bool reconcileStaleInset;
  final VoidCallback onUserKeyboardRequest;

  static _KeyboardInsetScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KeyboardInsetScope>();

  @override
  bool updateShouldNotify(_KeyboardInsetScope oldWidget) =>
      viewId != oldWidget.viewId ||
      reconcileStaleInset != oldWidget.reconcileStaleInset;
}

/// The on-screen keyboard's height over this window, in logical pixels.
///
/// Unlike `MediaQuery.viewInsetsOf`, this also sees a keyboard that an
/// ancestor Scaffold has already resized for: that Scaffold removes the
/// bottom inset from its body's MediaQuery, so a chat nested in it (a
/// Parallel workspace pane, a tab of another page) would otherwise never
/// know the keyboard is up and keep chrome it has no room for.
double keyboardHeightOf(BuildContext context) {
  final local = MediaQuery.viewInsetsOf(context).bottom;
  if (local > 0) return local;
  final view = View.maybeOf(context);
  final scope = _KeyboardInsetScope.maybeOf(context);
  if (scope != null &&
      scope.viewId == view?.viewId &&
      scope.reconcileStaleInset) {
    return 0;
  }
  if (view == null || view.devicePixelRatio <= 0) return 0;
  return view.viewInsets.bottom / view.devicePixelRatio;
}

/// Under this much height above the keyboard (the whole chat, its own app
/// bar included), a chat folds its header chrome while the keyboard is up.
const double foldChatChromeBelow = 440;

/// Under this much height for the transcript and composer together, the
/// composer folds its model/status row while the keyboard is up.
const double foldComposerStatusBelow = 200;

/// Under this much height above the keyboard, a workspace folds its tab
/// strip and pane switcher while the keyboard is up.
const double foldWorkspaceStripBelow = 480;

/// Under this much height above the keyboard, a workspace also folds its
/// own app bar while the keyboard is up (landscape phones).
const double foldWorkspaceBarBelow = 280;
