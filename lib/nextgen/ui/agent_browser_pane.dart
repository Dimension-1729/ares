import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/agent_browser/agent_browser_annotate_models.dart';
import '../../core/agent_browser/agent_browser_controller.dart';
import '../../core/agent_browser/agent_browser_url.dart';
import '../../l10n/app_localizations.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'agent_browser_annotate_strip.dart';
import 'widgets.dart';

/// Callback triggered by a real user tap on "Add to chat" in the Annotate strip.
typedef OnAddAgentBrowserAnnotations =
    Future<void> Function(List<AnnotatePin> pins, String pageUrl);

/// Hosts the chat alongside (wide >= 850 px) or underneath (narrow < 850 px)
/// the live [AgentBrowserPane].
///
/// On narrow screens, collapsing the sheet parks the WebView inside an
/// [Offstage] layer so the live page stays mounted while Hermes continues
/// driving it (as long as the chat remains mounted and Ares stays foreground).
class AgentBrowserLayout extends StatelessWidget {
  const AgentBrowserLayout({
    super.key,
    required this.controller,
    required this.chat,
    this.onOpenExternal,
    this.onAddAnnotationsToChat,
  });

  final AgentBrowserController controller;
  final Widget chat;
  final Future<void> Function(Uri uri)? onOpenExternal;
  final OnAddAgentBrowserAnnotations? onAddAnnotationsToChat;

  static const double wideBreakpoint = 850;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isOpen) return chat;
        final c = NgColors.of(context);
        return LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= wideBreakpoint;
            final paneWidth = wide
                ? (box.maxWidth * 0.44).clamp(360.0, 650.0)
                : box.maxWidth;
            final showPane = wide || controller.sheetExpanded;
            return Stack(
              children: [
                Positioned.fill(
                  right: wide ? paneWidth : 0,
                  child: ExcludeFocus(
                    excluding: !wide && showPane,
                    child: chat,
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: paneWidth,
                  child: Offstage(
                    offstage: !showPane,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.background,
                        border: wide
                            ? Border(left: BorderSide(color: c.stroke))
                            : null,
                      ),
                      child: AgentBrowserPane(
                        controller: controller,
                        isSheet: !wide,
                        onOpenExternal: onOpenExternal,
                        onAddAnnotationsToChat: onAddAnnotationsToChat,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Live in-app Agent Browser pane (wide side pane or narrow full-height sheet).
class AgentBrowserPane extends StatefulWidget {
  const AgentBrowserPane({
    super.key,
    required this.controller,
    required this.isSheet,
    this.onOpenExternal,
    this.onAddAnnotationsToChat,
  });

  final AgentBrowserController controller;
  final bool isSheet;
  final Future<void> Function(Uri uri)? onOpenExternal;
  final OnAddAgentBrowserAnnotations? onAddAnnotationsToChat;

  @override
  State<AgentBrowserPane> createState() => _AgentBrowserPaneState();
}

class _AgentBrowserPaneState extends State<AgentBrowserPane> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocus = FocusNode();
  final GlobalKey _cropBoundaryKey = GlobalKey();
  bool _editingUrl = false;
  bool _showTakeoverHint = false;
  bool _flushingAnnotations = false;
  Timer? _hintTimer;

  AgentBrowserController get _ctrl => widget.controller;

  AppLocalizations _l(BuildContext context) =>
      AppLocalizations.of(context) ?? ngL;

  @override
  void initState() {
    super.initState();
    _urlController.text = _ctrl.url;
    _ctrl.addListener(_onControllerChanged);
    _ctrl.registerViewportCapture(
      _captureWebViewRegion,
      logicalSizeProvider: _webViewLogicalSize,
    );
    _urlFocus.addListener(_onUrlFocusChanged);
  }

  @override
  void didUpdateWidget(covariant AgentBrowserPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      oldWidget.controller.registerViewportCapture(null);
      widget.controller.addListener(_onControllerChanged);
      widget.controller.registerViewportCapture(
        _captureWebViewRegion,
        logicalSizeProvider: _webViewLogicalSize,
      );
      _urlController.text = _ctrl.url;
    }
  }

  Size? _webViewLogicalSize() {
    final ro = _cropBoundaryKey.currentContext?.findRenderObject();
    if (ro is! AgentBrowserCropLayer) return null;
    return ro.logicalSize;
  }

  Future<Uint8List?> _captureWebViewRegion(Rect viewportRect) async {
    final ro = _cropBoundaryKey.currentContext?.findRenderObject();
    if (ro is! AgentBrowserCropLayer) return null;
    return ro.captureRegionPng(viewportRect);
  }

  Future<void> _toggleAnnotate() async {
    if (_ctrl.isAnnotating) {
      await _ctrl.stopAnnotate();
      return;
    }
    final ok = await _ctrl.startAnnotate();
    if (!ok && mounted) {
      ngToast(context, _l(context).ng_h1ba_annotate_failed);
    }
  }

  Future<void> _editPinNote(AnnotatePin pin) async {
    final updated = await showAgentBrowserPinNoteSheet(context, pin: pin);
    if (updated == null || !mounted) return;
    _ctrl.updateAnnotatePinNote(pin.id, updated);
  }

  Future<void> _addAnnotationsToChat() async {
    if (_flushingAnnotations || _ctrl.annotatePins.isEmpty) return;
    final handler = widget.onAddAnnotationsToChat;
    final pins = List<AnnotatePin>.of(_ctrl.annotatePins);
    final flushedIds = pins.map((p) => p.id).toList(growable: false);
    final pageUrl = resolveAnnotateBatchUrl(pins, fallbackUrl: _ctrl.url);
    _ctrl.setAnnotateStagingFrozen(true);
    setState(() => _flushingAnnotations = true);
    try {
      if (handler != null) {
        await handler(pins, pageUrl);
      }
      await _ctrl.completeAnnotateFlush(flushedPinIds: flushedIds);
      if (!mounted) return;
      if (widget.isSheet) {
        _ctrl.setSheetExpanded(false);
      }
    } catch (e) {
      if (mounted) ngToast(context, e.toString());
    } finally {
      _ctrl.setAnnotateStagingFrozen(false);
      if (mounted) setState(() => _flushingAnnotations = false);
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (!_editingUrl && _urlController.text != _ctrl.url) {
      _urlController.text = _ctrl.url;
    }
    if (_ctrl.isUserInControl && _showTakeoverHint) {
      _hintTimer?.cancel();
      setState(() => _showTakeoverHint = false);
    }
  }

  void _onUrlFocusChanged() {
    if (!_urlFocus.hasFocus && _editingUrl && mounted) {
      setState(() {
        _editingUrl = false;
        _urlController.text = _ctrl.url;
      });
    }
  }

  void _beginEditUrl() {
    setState(() {
      _editingUrl = true;
      _urlController.text = _ctrl.url;
      _urlController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _urlController.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _urlFocus.requestFocus();
    });
  }

  Future<void> _submitUrl(String raw) async {
    setState(() => _editingUrl = false);
    _urlFocus.unfocus();
    final err = await _ctrl.userNavigate(raw);
    if (err != null && mounted) {
      ngToast(context, err);
    }
  }

  void _flashTakeoverHint() {
    _hintTimer?.cancel();
    setState(() => _showTakeoverHint = true);
    _hintTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _showTakeoverHint = false);
    });
  }

  Future<void> _openExternal() async {
    final check = AgentBrowserUrl.validate(_ctrl.url);
    final uri = check.uri;
    if (uri == null) return;
    if (widget.onOpenExternal != null) {
      await widget.onOpenExternal!(uri);
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showActivitySheet() {
    final l = _l(context);
    final c = NgColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(NgRadii.xl)),
      ),
      builder: (ctx) {
        final items = _ctrl.activities.reversed.toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.ng_agent_browser_activity_title,
                        style: NgType.heading.copyWith(color: c.text),
                      ),
                    ),
                    IconButton(
                      tooltip: l.ng_agent_browser_dismiss,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      l.ng_agent_browser_activity_empty,
                      style: NgType.body.copyWith(color: c.text2),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: c.stroke),
                      itemBuilder: (_, i) {
                        final entry = items[i];
                        final ts =
                            '${entry.time.hour.toString().padLeft(2, '0')}:'
                            '${entry.time.minute.toString().padLeft(2, '0')}:'
                            '${entry.time.second.toString().padLeft(2, '0')}';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(
                                entry.ok
                                    ? Icons.check_circle_outline
                                    : Icons.error_outline,
                                size: 16,
                                color: entry.ok ? c.success : c.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  formatAgentBrowserActivity(l, entry),
                                  style: NgType.body.copyWith(color: c.text),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                ts,
                                style: NgType.caption.copyWith(color: c.text3),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _ctrl.registerViewportCapture(null);
    _ctrl.removeListener(_onControllerChanged);
    _urlFocus.removeListener(_onUrlFocusChanged);
    _urlController.dispose();
    _urlFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = _l(context);

    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final driving = _ctrl.isAgentDriving;
        final latest = _ctrl.latestActivity;
        final hasValidUrl = AgentBrowserUrl.isAllowedNavigationUrl(_ctrl.url);
        return SafeArea(
          child: LayoutBuilder(
            builder: (context, paneBox) {
              final tightHeight = paneBox.maxHeight < 460;
              final webViewBody = _ctrl.url.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          l.ng_agent_browser_empty_hint,
                          textAlign: TextAlign.center,
                          style: NgType.body.copyWith(color: c.text2),
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        AbsorbPointer(
                          key: const ValueKey('agent-browser-absorb'),
                          absorbing: driving && !_ctrl.isAnnotating,
                          child: AgentBrowserCropBoundary(
                            key: _cropBoundaryKey,
                            child: _ctrl.buildWebView(context),
                          ),
                        ),
                        if (driving && !_ctrl.isAnnotating)
                          Positioned.fill(
                            child: GestureDetector(
                              key: const ValueKey(
                                'agent-browser-pointer-shield',
                              ),
                              behavior: HitTestBehavior.opaque,
                              onTap: _flashTakeoverHint,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        if (driving && !_ctrl.isAnnotating && _showTakeoverHint)
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  key: const ValueKey(
                                    'agent-browser-takeover-hint',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.inverse,
                                    borderRadius: BorderRadius.circular(
                                      NgRadii.full,
                                    ),
                                  ),
                                  child: Text(
                                    l.ng_agent_browser_take_over_hint,
                                    style: NgType.caption.copyWith(
                                      color: c.onInverse,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );

              final content = Column(
                mainAxisSize: tightHeight ? MainAxisSize.min : MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.isSheet)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragEnd: (details) {
                        if ((details.primaryVelocity ?? 0) > 250) {
                          _ctrl.setSheetExpanded(false);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 2),
                        child: Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: c.strokeStrong,
                              borderRadius: BorderRadius.circular(NgRadii.full),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Toolbar row (compact, wraps gracefully without overflowing at 320px/2.0x).
                  Container(
                    color: c.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            if (widget.isSheet)
                              _ToolbarIcon(
                                key: const ValueKey('agent-browser-collapse'),
                                tooltip: l.ng_agent_browser_collapse,
                                icon: Icons.keyboard_arrow_down_rounded,
                                onPressed: () => _ctrl.setSheetExpanded(false),
                              ),
                            _ToolbarIcon(
                              key: const ValueKey('agent-browser-back'),
                              tooltip: l.ng_agent_browser_back,
                              icon: Icons.arrow_back_rounded,
                              onPressed: _ctrl.canGoBack
                                  ? _ctrl.userBack
                                  : null,
                            ),
                            _ToolbarIcon(
                              key: const ValueKey('agent-browser-forward'),
                              tooltip: l.ng_agent_browser_forward,
                              icon: Icons.arrow_forward_rounded,
                              onPressed: _ctrl.canGoForward
                                  ? _ctrl.userForward
                                  : null,
                            ),
                            _ToolbarIcon(
                              key: const ValueKey('agent-browser-reload'),
                              tooltip: _ctrl.loading
                                  ? l.ng_agent_browser_stop
                                  : l.ng_agent_browser_reload,
                              icon: _ctrl.loading
                                  ? Icons.close_rounded
                                  : Icons.refresh_rounded,
                              onPressed: _ctrl.url.isEmpty
                                  ? null
                                  : (_ctrl.loading
                                        ? _ctrl.userStop
                                        : _ctrl.userReload),
                            ),
                            const Spacer(),
                            if (_ctrl.supportsAnnotate)
                              _ToolbarIcon(
                                key: const ValueKey('agent-browser-annotate'),
                                tooltip: _ctrl.isAnnotating
                                    ? l.ng_h1ba_annotate_stop
                                    : l.ng_h1ba_annotate_button,
                                icon: _ctrl.isAnnotating
                                    ? Icons.edit_rounded
                                    : Icons.edit_outlined,
                                active: _ctrl.isAnnotating,
                                onPressed: _ctrl.url.isEmpty
                                    ? null
                                    : () => unawaited(_toggleAnnotate()),
                              ),
                            _ToolbarIcon(
                              key: const ValueKey(
                                'agent-browser-open-external',
                              ),
                              tooltip: l.ng_agent_browser_open_external,
                              icon: Icons.open_in_new_rounded,
                              onPressed: hasValidUrl ? _openExternal : null,
                            ),
                            _ToolbarIcon(
                              key: const ValueKey('agent-browser-close'),
                              tooltip: l.ng_agent_browser_close,
                              icon: Icons.close_rounded,
                              onPressed: () => _ctrl.close(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Address bar (read-only by default; tap to edit).
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _editingUrl
                              ? TextField(
                                  key: const ValueKey(
                                    'agent-browser-url-input',
                                  ),
                                  controller: _urlController,
                                  focusNode: _urlFocus,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  keyboardType: TextInputType.url,
                                  textInputAction: TextInputAction.go,
                                  style: NgType.body.copyWith(color: c.text),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    hintText: l.ng_agent_browser_url_hint,
                                    filled: true,
                                    fillColor: c.input,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(
                                        NgRadii.sm,
                                      ),
                                      borderSide: BorderSide(color: c.accent),
                                    ),
                                  ),
                                  onSubmitted: _submitUrl,
                                )
                              : Semantics(
                                  button: true,
                                  label: l.ng_agent_browser_edit_url,
                                  value: _ctrl.url,
                                  child: InkWell(
                                    key: const ValueKey(
                                      'agent-browser-url-bar',
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      NgRadii.sm,
                                    ),
                                    onTap: _beginEditUrl,
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.input,
                                        borderRadius: BorderRadius.circular(
                                          NgRadii.sm,
                                        ),
                                        border: Border.all(color: c.stroke),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            _ctrl.url.startsWith('https://')
                                                ? Icons.lock_outline_rounded
                                                : Icons.public_rounded,
                                            size: 14,
                                            color: c.text3,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              _ctrl.url.isEmpty
                                                  ? l.ng_agent_browser_url_hint
                                                  : _ctrl.url,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: NgType.caption.copyWith(
                                                color: _ctrl.url.isEmpty
                                                    ? c.text3
                                                    : c.text,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 14,
                                            color: c.text3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (_ctrl.isAnnotating)
                    AgentBrowserAnnotateBanner(
                      pinCount: _ctrl.annotatePinCount,
                      atCap: _ctrl.isAnnotateAtCap,
                      supportsScreenshot: _ctrl.supportsRegionScreenshot,
                      onDone: () => unawaited(_ctrl.stopAnnotate()),
                    )
                  else
                    // Control state banner: Hermes driving vs User in control.
                    Container(
                      key: const ValueKey('agent-browser-control-banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: driving ? c.accentSoft : c.warningSoft,
                        border: Border(
                          top: BorderSide(color: c.stroke),
                          bottom: BorderSide(color: c.stroke),
                        ),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: driving ? c.accent : c.warning,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      driving
                                          ? l.ng_agent_browser_hermes_driving
                                          : l.ng_agent_browser_user_control,
                                      style: NgType.label.copyWith(
                                        color: driving ? c.accentText : c.text,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (driving && latest != null)
                                      Text(
                                        formatAgentBrowserActivity(l, latest),
                                        key: const ValueKey(
                                          'agent-browser-last-action',
                                        ),
                                        style: NgType.caption.copyWith(
                                          color: c.text2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              IconButton(
                                key: const ValueKey(
                                  'agent-browser-activity-button',
                                ),
                                tooltip: l.ng_agent_browser_activity_title,
                                icon: Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: c.text2,
                                ),
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                onPressed: _showActivitySheet,
                              ),
                              if (driving)
                                FilledButton(
                                  key: const ValueKey(
                                    'agent-browser-take-over',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: c.accent,
                                    foregroundColor: c.onAccent,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: _ctrl.takeOver,
                                  child: Text(
                                    l.ng_agent_browser_take_over,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              else
                                OutlinedButton(
                                  key: const ValueKey(
                                    'agent-browser-hand-back',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: c.text,
                                    side: BorderSide(color: c.strokeStrong),
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: _ctrl.handBack,
                                  child: Text(
                                    l.ng_agent_browser_hand_back,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  if (_ctrl.loading)
                    LinearProgressIndicator(
                      minHeight: 2,
                      color: c.accent,
                      backgroundColor: c.surface2,
                    ),
                  if (_ctrl.lastError case final err?)
                    Container(
                      color: c.dangerSoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        err,
                        style: NgType.caption.copyWith(color: c.danger),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (tightHeight)
                    SizedBox(height: 180, child: webViewBody)
                  else
                    Expanded(child: webViewBody),
                  if (_ctrl.annotatePins.isNotEmpty)
                    AgentBrowserAnnotateStrip(
                      pins: _ctrl.annotatePins,
                      busy: _flushingAnnotations,
                      onTapPin: (pin) => unawaited(_editPinNote(pin)),
                      onRemovePin: (pin) =>
                          unawaited(_ctrl.removeAnnotatePin(pin.id)),
                      onAddToChat: () => unawaited(_addAnnotationsToChat()),
                    ),
                ],
              );

              if (!tightHeight) return content;
              return SingleChildScrollView(child: content);
            },
          ),
        );
      },
    );
  }
}

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return IconButton(
      tooltip: tooltip,
      icon: Icon(
        icon,
        size: 19,
        color: onPressed == null
            ? c.textMuted
            : (active ? c.accentText : c.text),
      ),
      style: active
          ? IconButton.styleFrom(backgroundColor: c.accentSoft)
          : null,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
    );
  }
}

/// Compact persistent pill shown in narrow chats while the Agent Browser is
/// open (especially collapsed), so the user can see live activity and reopen
/// the sheet without tearing down the WebView.
class AgentBrowserChip extends StatelessWidget {
  const AgentBrowserChip({super.key, required this.controller});

  final AgentBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isOpen) return const SizedBox.shrink();
        final driving = controller.isAgentDriving;
        final label = controller.title.isNotEmpty
            ? controller.title
            : (controller.label.isNotEmpty
                  ? controller.label
                  : (controller.url.isNotEmpty
                        ? controller.url
                        : l.ng_agent_browser_title));
        final status = driving
            ? l.ng_agent_browser_hermes_driving
            : l.ng_agent_browser_user_control;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Semantics(
            button: true,
            label: '${l.ng_agent_browser_expand}: $label — $status',
            child: Material(
              key: const ValueKey('agent-browser-chip'),
              color: driving ? c.accentSoft : c.surface2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NgRadii.full),
                side: BorderSide(color: driving ? c.accent : c.stroke),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(NgRadii.full),
                onTap: () => controller.setSheetExpanded(true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: driving ? c.accent : c.warning,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.label.copyWith(color: c.text),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(
                            color: driving ? c.accentText : c.text2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.open_in_full_rounded,
                        size: 14,
                        color: c.text2,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One-time in-chat card shown the first time Hermes sends `preview.open`
/// while the Agent Browser device setting is OFF.
class AgentBrowserConsentCard extends StatelessWidget {
  const AgentBrowserConsentCard({
    super.key,
    required this.url,
    required this.onTurnOn,
    required this.onNotNow,
  });

  final String url;
  final VoidCallback onTurnOn;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: NgCard(
        key: const ValueKey('agent-browser-consent-card'),
        padding: const EdgeInsets.all(14),
        borderColor: c.accent.withValues(alpha: 0.45),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.public_rounded, size: 18, color: c.accentText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.ng_agent_browser_consent_title,
                    style: NgType.heading.copyWith(color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NgType.caption.copyWith(
                fontFamily: NgType.mono,
                color: c.accentText,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l.ng_agent_browser_consent_body,
              style: NgType.caption.copyWith(color: c.text2),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton(
                  key: const ValueKey('agent-browser-consent-turn-on'),
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                  ),
                  onPressed: onTurnOn,
                  child: Text(l.ng_agent_browser_consent_turn_on),
                ),
                TextButton(
                  key: const ValueKey('agent-browser-consent-not-now'),
                  onPressed: onNotNow,
                  child: Text(l.ng_agent_browser_consent_not_now),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small in-chat notice shown on Linux when Hermes calls `preview.open`.
class AgentBrowserLinuxNoticeCard extends StatelessWidget {
  const AgentBrowserLinuxNoticeCard({
    super.key,
    required this.url,
    required this.onDismiss,
    this.onOpenExternal,
  });

  final String url;
  final VoidCallback onDismiss;
  final Future<void> Function(Uri uri)? onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = AppLocalizations.of(context) ?? ngL;
    final uri = AgentBrowserUrl.validate(url).uri;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: NgCard(
        key: const ValueKey('agent-browser-linux-notice'),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: c.text2),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.ng_agent_browser_linux_notice,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                ),
                IconButton(
                  tooltip: l.ng_agent_browser_dismiss,
                  icon: const Icon(Icons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: onDismiss,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NgType.caption.copyWith(
                fontFamily: NgType.mono,
                color: c.text2,
                fontSize: 12,
              ),
            ),
            if (uri != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('agent-browser-linux-open-external'),
                onPressed: () {
                  if (onOpenExternal != null) {
                    unawaited(onOpenExternal!(uri));
                  } else {
                    unawaited(
                      launchUrl(uri, mode: LaunchMode.externalApplication),
                    );
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(l.ng_agent_browser_open_external),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Formats one [AgentBrowserActivity] entry for the banner and activity sheet.
/// Never displays typed text.
String formatAgentBrowserActivity(
  AppLocalizations l,
  AgentBrowserActivity entry,
) {
  final t = entry.target.isEmpty ? entry.verb : entry.target;
  return switch (entry.verb) {
    'click' => l.ng_agent_browser_act_clicked(t),
    'type' => l.ng_agent_browser_act_typed(t),
    'hover' => l.ng_agent_browser_act_hovered(t),
    'press' => l.ng_agent_browser_act_pressed(t),
    'scroll' => l.ng_agent_browser_act_scrolled,
    'read' => l.ng_agent_browser_act_read,
    _ => entry.target.isEmpty ? entry.verb : '${entry.verb}: ${entry.target}',
  };
}
