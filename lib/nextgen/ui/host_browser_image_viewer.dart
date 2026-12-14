// Local image inspection only. This never changes the host browser viewport.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/services/connection_manager.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';

/// A fitted screenshot scene. The key supplied by the page fences its owner,
/// tab and remote geometry; fresh pixels alone must not discard inspection.
class HostBrowserImageViewer extends StatelessWidget {
  const HostBrowserImageViewer({
    super.key,
    required this.frame,
    required this.maxHeight,
    required this.label,
    required this.control,
    required this.onClick,
    required this.onScroll,
  });

  final HostBrowserFrame frame;
  final double maxHeight;
  final String label;
  final bool control;
  final ValueChanged<Offset> onClick;
  final ValueChanged<double> onScroll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fitted = applyBoxFit(
        BoxFit.contain,
        Size(frame.width.toDouble(), frame.height.toDouble()),
        Size(constraints.maxWidth, maxHeight),
      ).destination;
      // Actual layout changes reset/recentre. Not tied to frame bytes or etag.
      return _ZoomScene(
        key: ValueKey(fitted),
        size: fitted,
        frame: frame,
        label: label,
        control: control,
        onClick: onClick,
        onScroll: onScroll,
      );
    },
  );
}

/// One transform, shared by painting and the inverse input map. No device
/// pixel ratio or remote CSS viewport multiplier belongs in this map: the
/// host protocol accepts fractions and resolves CSS coordinates server-side.
class HostBrowserViewTransform extends TransformationController {
  HostBrowserViewTransform(this.viewport, this.image);
  final Size viewport;
  final Rect image;
  static const minScale = 1.0;
  static const maxScale = 4.0;

  double get scale => value.getMaxScaleOnAxis();

  void reset() => value = Matrix4.identity();

  void place(double scale, Offset translation) {
    final boundedScale = scale.clamp(minScale, maxScale);
    double bound(double start, double end, double extent, double position) {
      if ((end - start) * boundedScale <= extent) {
        return (extent - (start + end) * boundedScale) / 2;
      }
      return position.clamp(extent - end * boundedScale, -start * boundedScale);
    }

    value = Matrix4.identity()
      ..setEntry(0, 0, boundedScale)
      ..setEntry(1, 1, boundedScale)
      ..setTranslationRaw(
        bound(image.left, image.right, viewport.width, translation.dx),
        bound(image.top, image.bottom, viewport.height, translation.dy),
        0,
      );
  }

  void zoom(double next, Offset focal) {
    final sceneFocal = toScene(focal);
    final bounded = next.clamp(minScale, maxScale);
    place(bounded, focal - sceneFocal * bounded);
  }

  void pan(Offset delta) =>
      place(scale, Offset(value.entry(0, 3), value.entry(1, 3)) + delta);

  Offset project(Offset fraction) => MatrixUtils.transformPoint(
    value,
    image.topLeft +
        Offset(fraction.dx * image.width, fraction.dy * image.height),
  );

  Offset moveCursor(Offset current, Offset delta) {
    var position = project(current);
    final bounds = Offset.zero & viewport;
    if (!bounds.contains(position)) position = bounds.center;
    final next = position + delta;
    return fraction(
          Offset(
            next.dx.clamp(0.0, math.max(0.0, viewport.width - 0.001)),
            next.dy.clamp(0.0, math.max(0.0, viewport.height - 0.001)),
          ),
        ) ??
        current;
  }

  Offset? fraction(Offset local) {
    final scene = toScene(local);
    if (!image.contains(scene)) return null;
    return Offset(
      ((scene.dx - image.left) / image.width).clamp(0, 1),
      ((scene.dy - image.top) / image.height).clamp(0, 1),
    );
  }
}

class _ZoomScene extends StatefulWidget {
  const _ZoomScene({
    super.key,
    required this.size,
    required this.frame,
    required this.label,
    required this.control,
    required this.onClick,
    required this.onScroll,
  });
  final Size size;
  final HostBrowserFrame frame;
  final String label;
  final bool control;
  final ValueChanged<Offset> onClick;
  final ValueChanged<double> onScroll;

  @override
  State<_ZoomScene> createState() => _ZoomSceneState();
}

class _ZoomSceneState extends State<_ZoomScene> {
  late final HostBrowserViewTransform _view;
  final _pointers = <int, Offset>{};
  bool _multiple = false;
  bool _cancelled = false;
  bool _moved = false;
  bool _panMode = false;
  double _startScale = 1;
  double _startSpan = 1;
  Offset _sceneFocal = Offset.zero;
  Offset _downPosition = Offset.zero;
  double _remoteDrag = 0;
  double _wheelPixels = 0;
  Timer? _wheelFlush;
  Timer? _tapTimer;
  Offset? _tapPosition;
  Offset _cursor = const Offset(0.5, 0.5);

  bool get _remote => widget.control && !_panMode;

  @override
  void initState() {
    super.initState();
    _view = HostBrowserViewTransform(widget.size, Offset.zero & widget.size);
    _view.addListener(_keepCursorVisible);
  }

  void _keepCursorVisible() {
    final next = _view.moveCursor(_cursor, Offset.zero);
    if (mounted && next != _cursor) setState(() => _cursor = next);
  }

  @override
  void didUpdateWidget(_ZoomScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.control != widget.control) _cancelPendingInput();
  }

  void _cancelPendingInput() {
    _cancelled = true;
    _tapTimer?.cancel();
    _tapTimer = null;
    _tapPosition = null;
    _remoteDrag = 0;
    _wheelFlush?.cancel();
    _wheelFlush = null;
    _wheelPixels = 0;
  }

  @override
  void dispose() {
    _tapTimer?.cancel();
    _wheelFlush?.cancel();
    _view.removeListener(_keepCursorVisible);
    _view.dispose();
    super.dispose();
  }

  Offset get _focal =>
      _pointers.values.fold(Offset.zero, (sum, point) => sum + point) /
      _pointers.length.toDouble();

  double get _span {
    final center = _focal;
    return _pointers.values.fold(
          0.0,
          (sum, point) => sum + (point - center).distance,
        ) /
        _pointers.length;
  }

  void _rebase() {
    _startScale = _view.scale;
    _sceneFocal = _view.toScene(_focal);
    _startSpan = math.max(1, _span);
  }

  void _pointerDown(PointerDownEvent event) {
    if (event.buttons & kPrimaryButton == 0) return;
    if (_pointers.isEmpty) {
      _multiple = false;
      _cancelled = false;
      _moved = false;
      _remoteDrag = 0;
      _downPosition = event.localPosition;
      _wheelFlush?.cancel();
      _wheelFlush = null;
      _wheelPixels = 0;
    }
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length > 1) {
      // Sticky until ALL fingers lift, including stationary two-finger taps.
      _multiple = true;
      _remoteDrag = 0;
      _tapTimer?.cancel();
      _tapTimer = null;
      _tapPosition = null;
    }
    _rebase();
  }

  void _pointerMove(PointerMoveEvent event) {
    final previous = _pointers[event.pointer];
    if (previous == null) return;
    _pointers[event.pointer] = event.localPosition;
    if ((event.localPosition - _downPosition).distance > kTouchSlop ||
        _multiple) {
      _moved = true;
      _tapTimer?.cancel();
      _tapTimer = null;
      _tapPosition = null;
    }
    if (_cancelled) return;
    if (_multiple) {
      final scale = (_startScale * _span / _startSpan).clamp(1.0, 4.0);
      _view.place(scale, _focal - _sceneFocal * scale);
    } else if (!_remote) {
      _view.pan(event.localPosition - previous);
    } else {
      _remoteDrag -=
          (event.localPosition.dy - previous.dy) *
          widget.frame.height /
          (widget.size.height * _view.scale);
    }
  }

  void _pointerUp(PointerUpEvent event) {
    if (_pointers.remove(event.pointer) == null) return;
    if (_pointers.isNotEmpty) {
      _rebase();
      return;
    }
    if (_cancelled || _multiple) return;
    if (_moved) {
      if (_remote && _remoteDrag.abs() >= 1) widget.onScroll(_remoteDrag);
    } else {
      _tap(event.localPosition);
    }
    _remoteDrag = 0;
  }

  void _emitTap(Offset position) {
    if (!mounted ||
        !_remote ||
        _cancelled ||
        _multiple ||
        _pointers.isNotEmpty) {
      return;
    }
    final fraction = _view.fraction(position);
    if (fraction != null) {
      setState(() => _cursor = fraction);
      widget.onClick(fraction);
    }
  }

  void _trackpadMove(Offset delta) {
    if (!mounted || !widget.control) return;
    setState(() => _cursor = _view.moveCursor(_cursor, delta));
  }

  void _trackpadClick() {
    if (!mounted || !widget.control || _pointers.isNotEmpty) return;
    _cancelPendingInput();
    widget.onClick(_cursor);
  }

  void _tap(Offset position) {
    final previous = _tapPosition;
    if (_tapTimer != null && previous != null) {
      _tapTimer!.cancel();
      _tapTimer = null;
      _tapPosition = null;
      if ((position - previous).distance <= kDoubleTapSlop) {
        _cancelPendingInput();
        if (_view.scale > 1) {
          _view.reset();
        } else {
          _view.zoom(2, position);
        }
        return;
      }
      _emitTap(previous);
    }
    _tapPosition = position;
    // A single remote click waits until a double tap or pinch can no longer
    // claim it. Nothing is ever sent on pointer-down.
    _tapTimer = Timer(kDoubleTapTimeout, () {
      _tapTimer = null;
      _tapPosition = null;
      _emitTap(position);
    });
  }

  void _wheel(PointerSignalEvent signal) {
    if (signal is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(signal, (event) {
      final scroll = event as PointerScrollEvent;
      _tapTimer?.cancel();
      _tapTimer = null;
      _tapPosition = null;
      if (_pointers.isEmpty) _multiple = false;
      final keys = HardwareKeyboard.instance.logicalKeysPressed;
      final zoom =
          keys.contains(LogicalKeyboardKey.controlLeft) ||
          keys.contains(LogicalKeyboardKey.controlRight) ||
          keys.contains(LogicalKeyboardKey.metaLeft) ||
          keys.contains(LogicalKeyboardKey.metaRight);
      if (zoom) {
        _cancelPendingInput();
        _view.zoom(
          _view.scale * math.exp(-scroll.scrollDelta.dy / 300),
          scroll.localPosition,
        );
      } else if (!_remote) {
        _view.pan(-scroll.scrollDelta);
      } else if (!_multiple && _pointers.isEmpty) {
        _wheelPixels += scroll.scrollDelta.dy;
        _wheelFlush ??= Timer(const Duration(milliseconds: 150), () {
          _wheelFlush = null;
          final pixels = _wheelPixels;
          _wheelPixels = 0;
          if (mounted && _remote && !_multiple && pixels != 0) {
            widget.onScroll(pixels);
          }
        });
      }
    });
  }

  Widget _toolbar(NgColors colors) => ValueListenableBuilder<Matrix4>(
    valueListenable: _view,
    builder: (context, matrix, _) {
      final label = NumberFormat.percentPattern(
        Localizations.localeOf(context).toString(),
      ).format(_view.scale);
      Widget button(
        String key,
        String tooltip,
        IconData icon,
        VoidCallback? action, {
        bool? selected,
      }) => IconButton(
        key: ValueKey(key),
        tooltip: tooltip,
        isSelected: selected,
        style: selected == true
            ? IconButton.styleFrom(
                backgroundColor: colors.accent.withValues(alpha: 0.16),
              )
            : null,
        onPressed: action,
        icon: Icon(
          icon,
          color: action == null
              ? colors.textMuted
              : selected == true
              ? colors.accent
              : colors.text2,
        ),
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      );
      return Wrap(
        key: const ValueKey('host-browser-zoom-toolbar'),
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          button(
            'host-browser-zoom-out',
            ngL.ng_host_browser_zoom_out,
            Icons.zoom_out,
            _view.scale <= 1
                ? null
                : () {
                    _cancelPendingInput();
                    _view.zoom(
                      _view.scale / 1.5,
                      widget.size.center(Offset.zero),
                    );
                  },
          ),
          Semantics(
            value: label,
            excludeSemantics: true,
            child: Text(
              label,
              key: const ValueKey('host-browser-zoom-percent'),
              style: NgType.caption.copyWith(color: colors.text2),
            ),
          ),
          button(
            'host-browser-zoom-in',
            ngL.ng_host_browser_zoom_in,
            Icons.zoom_in,
            _view.scale >= 4
                ? null
                : () {
                    _cancelPendingInput();
                    _view.zoom(
                      _view.scale * 1.5,
                      widget.size.center(Offset.zero),
                    );
                  },
          ),
          button(
            'host-browser-zoom-reset',
            ngL.ng_host_browser_zoom_reset,
            Icons.fit_screen,
            () {
              _cancelPendingInput();
              _view.reset();
            },
          ),
          if (widget.control) ...[
            button(
              'host-browser-local-pan',
              ngL.ng_board_move,
              Icons.pan_tool_outlined,
              () {
                _cancelPendingInput();
                setState(() => _panMode = true);
              },
              selected: _panMode,
            ),
            button(
              'host-browser-remote-pointer',
              ngL.ng_host_browser_control,
              Icons.ads_click,
              () {
                _cancelPendingInput();
                setState(() => _panMode = false);
              },
              selected: !_panMode,
            ),
          ],
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = NgColors.of(context);
    final image = Image.memory(
      widget.frame.bytes,
      key: const ValueKey('host-browser-frame'),
      gaplessPlayback: true,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      semanticLabel: widget.label,
      errorBuilder: (_, _, _) => ColoredBox(
        color: colors.surface2,
        child: Center(
          child: Icon(Icons.broken_image_outlined, color: colors.text3),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toolbar(colors),
        Center(
          child: SizedBox.fromSize(
            size: widget.size,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _remote ? colors.accent : colors.stroke,
                  width: _remote ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(NgRadii.sm),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(NgRadii.sm),
                child: Listener(
                  key: const ValueKey('host-browser-viewport'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _pointerDown,
                  onPointerMove: _pointerMove,
                  onPointerUp: _pointerUp,
                  onPointerCancel: (event) {
                    _pointers.remove(event.pointer);
                    _cancelPendingInput();
                  },
                  onPointerPanZoomStart: (event) {
                    _cancelPendingInput();
                    _startScale = _view.scale;
                    _sceneFocal = _view.toScene(event.localPosition);
                  },
                  onPointerPanZoomUpdate: (event) {
                    final scale = (_startScale * event.scale).clamp(1.0, 4.0);
                    _view.place(
                      scale,
                      event.localPosition + event.pan - _sceneFocal * scale,
                    );
                  },
                  onPointerSignal: _wheel,
                  child: RawGestureDetector(
                    key: widget.control
                        ? const ValueKey('host-browser-touch')
                        : null,
                    behavior: HitTestBehavior.opaque,
                    // The image owns its gestures, not the outer sheet/ListView.
                    // Routing stays deferred in the listener above; claiming the
                    // arena early does NOT issue a remote action.
                    gestures: {
                      EagerGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            EagerGestureRecognizer
                          >(EagerGestureRecognizer.new, (_) {}),
                    },
                    child: AnimatedBuilder(
                      animation: _view,
                      child: image,
                      builder: (context, child) {
                        final cursor = _view.project(_cursor);
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            Transform(
                              key: const ValueKey('host-browser-transform'),
                              transform: _view.value,
                              // Input is mapped through the inverse exactly once.
                              transformHitTests: false,
                              child: child,
                            ),
                            if (widget.control)
                              Positioned(
                                left: cursor.dx - 10,
                                top: cursor.dy - 10,
                                child: IgnorePointer(
                                  child: ExcludeSemantics(
                                    child: Icon(
                                      Icons.add_circle_outline,
                                      key: const ValueKey(
                                        'host-browser-cursor',
                                      ),
                                      size: 20,
                                      color: colors.accent,
                                      shadows: [
                                        Shadow(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.shadow,
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.control) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  ngL.ng_host_browser_trackpad,
                  style: NgType.caption.copyWith(color: colors.text2),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('host-browser-trackpad-click'),
                onPressed: _trackpadClick,
                icon: const Icon(Icons.ads_click, size: 18),
                label: Text(ngL.ng_host_browser_click),
              ),
            ],
          ),
          _TrackpadSurface(
            onBegin: _cancelPendingInput,
            onMove: _trackpadMove,
            onClick: _trackpadClick,
          ),
          Text(
            ngL.ng_host_browser_trackpad_hint,
            style: NgType.caption.copyWith(color: colors.textMuted),
          ),
        ],
      ],
    );
  }
}

class _TrackpadSurface extends StatefulWidget {
  const _TrackpadSurface({
    required this.onBegin,
    required this.onMove,
    required this.onClick,
  });
  final VoidCallback onBegin;
  final ValueChanged<Offset> onMove;
  final VoidCallback onClick;

  @override
  State<_TrackpadSurface> createState() => _TrackpadSurfaceState();
}

class _TrackpadSurfaceState extends State<_TrackpadSurface> {
  final _pointers = <int>{};
  Offset _previous = Offset.zero;
  double _travel = 0;
  bool _cancelled = false;

  @override
  Widget build(BuildContext context) {
    final colors = NgColors.of(context);
    return Semantics(
      label: ngL.ng_host_browser_trackpad,
      onTap: widget.onClick,
      child: Listener(
        key: const ValueKey('host-browser-trackpad'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons & kPrimaryButton == 0) return;
          if (_pointers.isEmpty) {
            widget.onBegin();
            _travel = 0;
            _cancelled = false;
            _previous = event.localPosition;
          }
          _pointers.add(event.pointer);
          if (_pointers.length > 1) _cancelled = true;
        },
        onPointerMove: (event) {
          if (_cancelled ||
              _pointers.length != 1 ||
              !_pointers.contains(event.pointer)) {
            return;
          }
          final delta = event.localPosition - _previous;
          _previous = event.localPosition;
          _travel += delta.distance;
          widget.onMove(delta);
        },
        onPointerUp: (event) {
          if (!_pointers.remove(event.pointer)) return;
          if (_pointers.isEmpty && !_cancelled && _travel < 3) widget.onClick();
        },
        onPointerCancel: (event) {
          _pointers.remove(event.pointer);
          _cancelled = true;
        },
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              color: colors.surface2,
              border: Border.all(color: colors.stroke),
              borderRadius: BorderRadius.circular(NgRadii.sm),
            ),
            child: Icon(
              Icons.touch_app_outlined,
              color: colors.textMuted,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}
