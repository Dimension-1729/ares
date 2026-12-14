import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';

/// Shared high-contrast QR painter backed by [NgColors] (no literal colours).
/// Dark modules are always drawn onto a bright quiet zone regardless of theme
/// brightness so phone cameras can reliably scan the code.
class NgQrCodeView extends StatelessWidget {
  const NgQrCodeView({
    super.key,
    required this.image,
    required this.semanticLabel,
    this.maxSide = 216,
  });

  final QrImage image;
  final String semanticLabel;
  final double maxSide;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final quietZone = isDark ? c.inverse : c.onInverse;
    final moduleInk = isDark ? c.onInverse : c.inverse;
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : maxSide;
        final side = available < maxSide ? available : maxSide;
        return Center(
          child: Semantics(
            label: semanticLabel,
            image: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(NgRadii.sm),
              child: CustomPaint(
                size: Size.square(side.clamp(120, maxSide)),
                painter: _NgQrPainter(
                  image: image,
                  background: quietZone,
                  foreground: moduleInk,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NgQrPainter extends CustomPainter {
  const _NgQrPainter({
    required this.image,
    required this.background,
    required this.foreground,
  });

  final QrImage image;
  final Color background;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    final side = image.moduleCount + 8;
    final unit = size.shortestSide / side;
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final pen = Paint()
      ..color = foreground
      ..isAntiAlias = false;
    for (var y = 0; y < image.moduleCount; y++) {
      for (var x = 0; x < image.moduleCount; x++) {
        if (image.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH((x + 4) * unit, (y + 4) * unit, unit, unit),
            pen,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_NgQrPainter oldDelegate) =>
      image != oldDelegate.image ||
      background != oldDelegate.background ||
      foreground != oldDelegate.foreground;
}

/// Explicit-start WhatsApp QR onboarding flow embedded inside
/// [ProfileAdminPanel]'s messaging setup section.
///
/// Never starts pairing on mount or visit; requires an explicit Start tap.
/// Cancels polling immediately whenever the route is covered, the app is
/// backgrounded, or the widget is disposed, and never logs or prints raw QR
/// credentials.
class WhatsAppQrSection extends StatefulWidget {
  const WhatsAppQrSection({
    super.key,
    required this.admin,
    required this.onApplied,
    this.pollInterval = const Duration(milliseconds: 1500),
    this.enabled = true,
  });

  final RemoteProfileAdmin admin;
  final void Function(List<ProfileChannel> channels, bool needsRestart)
  onApplied;
  final Duration pollInterval;
  final bool enabled;

  @override
  State<WhatsAppQrSection> createState() => _WhatsAppQrSectionState();
}

class _WhatsAppQrSectionState extends State<WhatsAppQrSection>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => _expanded || _setup != null;
  bool _expanded = false;
  bool _unsupported = false;
  bool _busy = false;
  bool _appActive = true;
  bool _routeVisible = true;
  bool _resetSession = false;
  String _mode = 'bot';
  final _allowedUsersController = TextEditingController();

  WhatsAppSetup? _setup;
  String? _renderedPayload;
  QrImage? _qrImage;
  int _qrVersion = 0;
  String? _statusMessage;
  String? _errorMessage;
  bool _retryingPoll = false;

  Timer? _pollTimer;
  int _flowGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (visible != _routeVisible) {
      _routeVisible = visible;
      _reconcilePolling();
    }
  }

  @override
  void didUpdateWidget(covariant WhatsAppQrSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.admin, widget.admin)) {
      _stopPolling();
      _flowGeneration++;
      _setup = null;
      _renderedPayload = null;
      _qrImage = null;
      _statusMessage = null;
      _errorMessage = null;
      _retryingPoll = false;
      _unsupported = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _appActive) return;
    _appActive = active;
    _reconcilePolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flowGeneration++;
    _stopPolling();
    _allowedUsersController.dispose();
    super.dispose();
  }

  bool get _canPoll =>
      mounted &&
      _appActive &&
      _routeVisible &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      _setup != null &&
      !_setup!.isTerminal;

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _reconcilePolling() {
    if (!_canPoll) {
      _stopPolling();
      return;
    }
    _schedulePoll();
  }

  void _schedulePoll([Duration? delay]) {
    _stopPolling();
    if (!_canPoll) return;
    final generation = _flowGeneration;
    _pollTimer = Timer(delay ?? widget.pollInterval, () {
      unawaited(_pollOnce(generation));
    });
  }

  void _updateQrFromSetup(WhatsAppSetup next) {
    final payload = next.qrPayload;
    if (payload == null || payload.isEmpty) return;
    if (payload == _renderedPayload && _qrImage != null) return;
    final code = QrCode.fromData(
      data: payload,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    _renderedPayload = payload;
    _qrImage = QrImage(code);
    _qrVersion++;
  }

  Future<void> _start() async {
    if (_busy || !widget.enabled) return;
    final l = context.sharedL10n;
    final generation = ++_flowGeneration;
    _stopPolling();
    setState(() {
      _busy = true;
      _setup = null;
      _renderedPayload = null;
      _qrImage = null;
      _statusMessage = null;
      _errorMessage = null;
      _retryingPoll = false;
    });
    try {
      final result = await widget.admin.startWhatsApp(
        mode: _mode,
        allowedUsers: _allowedUsersController.text,
        resetSession: _resetSession,
      );
      if (!mounted || generation != _flowGeneration) return;
      _applySetupSnapshot(result, l);
    } on WhatsAppOnboardingException catch (e) {
      if (!mounted || generation != _flowGeneration) return;
      setState(() {
        _busy = false;
        _errorMessage = switch (e.detail) {
          WhatsAppOnboardingFailure.busy => l.ng_h1mg_wa_busy,
          WhatsAppOnboardingFailure.notReady => l.ng_h1mg_wa_not_ready,
        };
      });
    } on WorkspaceException catch (e) {
      if (!mounted || generation != _flowGeneration) return;
      if (e.reason == WorkspaceFailure.unsupported) {
        // Older gateway without WhatsApp QR routes: hide cleanly without noise.
        setState(() {
          _busy = false;
          _expanded = false;
          _unsupported = true;
          _errorMessage = null;
        });
        return;
      }
      setState(() {
        _busy = false;
        _errorMessage = l.ng_h1mg_wa_failed;
      });
    } catch (_) {
      if (!mounted || generation != _flowGeneration) return;
      setState(() {
        _busy = false;
        _errorMessage = l.ng_h1mg_wa_failed;
      });
    }
  }

  void _applySetupSnapshot(WhatsAppSetup next, AppLocalizations l) {
    _updateQrFromSetup(next);
    if (next.status == WhatsAppOnboardingState.connected) {
      _stopPolling();
      setState(() {
        _busy = false;
        _setup = next;
        _mode = next.mode;
        if (next.allowedUsers.isNotEmpty &&
            _allowedUsersController.text.trim().isEmpty) {
          _allowedUsersController.text = next.allowedUsers;
        }
        _retryingPoll = false;
        _errorMessage = null;
      });
      return;
    }
    if (next.status == WhatsAppOnboardingState.expired) {
      _stopPolling();
      setState(() {
        _busy = false;
        _setup = next;
        _renderedPayload = null;
        _qrImage = null;
        _retryingPoll = false;
        _errorMessage = null;
      });
      return;
    }
    if (next.status == WhatsAppOnboardingState.error) {
      _stopPolling();
      setState(() {
        _busy = false;
        _setup = next;
        _renderedPayload = null;
        _qrImage = null;
        _retryingPoll = false;
        _errorMessage = next.error ?? l.ng_h1mg_wa_failed;
      });
      return;
    }
    if (next.status == WhatsAppOnboardingState.cancelled) {
      _stopPolling();
      setState(() {
        _busy = false;
        _setup = null;
        _renderedPayload = null;
        _qrImage = null;
        _retryingPoll = false;
        _statusMessage = l.ng_h1mg_wa_cancelled;
      });
      return;
    }
    setState(() {
      _busy = false;
      _setup = next;
      _retryingPoll = false;
      _errorMessage = null;
    });
    _reconcilePolling();
  }

  Future<void> _pollOnce(int generation) async {
    if (!mounted || generation != _flowGeneration || !_canPoll) return;
    final current = _setup;
    if (current == null || current.isTerminal) return;
    final l = context.sharedL10n;
    try {
      final updated = await widget.admin.whatsappStatus(current);
      if (!mounted || generation != _flowGeneration) return;
      _applySetupSnapshot(updated, l);
    } on WorkspaceException catch (e) {
      if (!mounted || generation != _flowGeneration) return;
      if (e.reason == WorkspaceFailure.stale ||
          e.reason == WorkspaceFailure.denied ||
          e.reason == WorkspaceFailure.mismatch) {
        _stopPolling();
        setState(() {
          _setup = null;
          _renderedPayload = null;
          _qrImage = null;
          _retryingPoll = false;
          _errorMessage = l.ng_h1mg_wa_failed;
        });
        return;
      }
      if (!current.expires.isAfter(DateTime.now())) {
        _stopPolling();
        setState(() {
          _renderedPayload = null;
          _qrImage = null;
          _retryingPoll = false;
          _errorMessage = l.ng_h1mg_wa_expired;
          _setup = null;
        });
        return;
      }
      setState(() => _retryingPoll = true);
      _schedulePoll(widget.pollInterval);
    } catch (_) {
      if (!mounted || generation != _flowGeneration) return;
      setState(() => _retryingPoll = true);
      _schedulePoll(widget.pollInterval);
    }
  }

  Future<void> _apply() async {
    final current = _setup;
    if (_busy ||
        current == null ||
        current.status != WhatsAppOnboardingState.connected) {
      return;
    }
    final l = context.sharedL10n;
    final generation = _flowGeneration;
    _stopPolling();
    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final result = await widget.admin.applyWhatsApp(
        current,
        mode: _mode,
        allowedUsers: _allowedUsersController.text,
      );
      if (!mounted || generation != _flowGeneration) return;
      setState(() {
        _busy = false;
        _setup = null;
        _renderedPayload = null;
        _qrImage = null;
        _resetSession = false;
        _statusMessage = result.needsRestart
            ? l.ng_h1mg_wa_saved_restart_required
            : l.ng_h1mg_wa_saved_restarting;
      });
      widget.onApplied(result.channels, result.needsRestart);
    } on WhatsAppOnboardingException catch (e) {
      if (!mounted || generation != _flowGeneration) return;
      setState(() {
        _busy = false;
        _errorMessage = switch (e.detail) {
          WhatsAppOnboardingFailure.busy => l.ng_h1mg_wa_busy,
          WhatsAppOnboardingFailure.notReady => l.ng_h1mg_wa_not_ready,
        };
      });
    } catch (_) {
      if (!mounted || generation != _flowGeneration) return;
      setState(() {
        _busy = false;
        _errorMessage = l.ng_h1mg_wa_failed;
      });
    }
  }

  Future<void> _cancel() async {
    final current = _setup;
    final l = context.sharedL10n;
    _flowGeneration++;
    _stopPolling();
    if (current != null && !current.isTerminal) {
      setState(() => _busy = true);
      try {
        await widget.admin.cancelWhatsApp(current);
      } catch (_) {
        // Local cleanup always wins on cancel.
      }
      if (!mounted) return;
    }
    setState(() {
      _busy = false;
      _setup = null;
      _renderedPayload = null;
      _qrImage = null;
      _retryingPoll = false;
      _errorMessage = null;
      _statusMessage = current != null ? l.ng_h1mg_wa_cancelled : null;
    });
  }

  String _linkedAccountSummary(WhatsAppSetup s) {
    final parts = <String>[
      if (s.accountName != null) s.accountName!,
      if (s.accountPhone != null) s.accountPhone!,
      if (s.accountName == null &&
          s.accountPhone == null &&
          s.accountId != null)
        s.accountId!,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_unsupported) return const SizedBox.shrink();
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final setup = _setup;

    if (!_expanded && setup == null) {
      return ListTile(
        key: const Key('whatsapp-qr-open'),
        title: Text(l.ng_h1mg_wa_setup_title),
        subtitle: Text(
          _statusMessage ?? l.ng_h1mg_wa_setup_subtitle,
          style: NgType.caption.copyWith(color: c.text2),
        ),
        onTap: widget.enabled
            ? () => setState(() {
                _expanded = true;
                _statusMessage = null;
                _errorMessage = null;
              })
            : null,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        key: const Key('whatsapp-qr-panel'),
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NgRadii.md),
          side: BorderSide(color: c.stroke),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.ng_h1mg_wa_setup_title,
                      style: NgType.title.copyWith(color: c.text),
                    ),
                  ),
                  if (setup == null || setup.isTerminal)
                    TextButton(
                      key: const Key('whatsapp-qr-close'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _expanded = false;
                              _setup = null;
                              _qrImage = null;
                              _renderedPayload = null;
                              _errorMessage = null;
                            }),
                      child: Text(l.ng_h1mg_wa_close),
                    ),
                ],
              ),
              if (_busy) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  key: const Key('whatsapp-qr-status-message'),
                  style: NgType.bodySmall.copyWith(color: c.success),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('whatsapp-qr-error'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.dangerSoft,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: NgType.bodySmall.copyWith(color: c.danger),
                  ),
                ),
              ],
              if (setup == null ||
                  setup.status == WhatsAppOnboardingState.expired ||
                  setup.status == WhatsAppOnboardingState.error) ...[
                if (setup?.status == WhatsAppOnboardingState.expired) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('whatsapp-qr-expired'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.warningSoft,
                      borderRadius: BorderRadius.circular(NgRadii.sm),
                    ),
                    child: Text(
                      l.ng_h1mg_wa_expired,
                      style: NgType.bodySmall.copyWith(color: c.warning),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  l.ng_h1mg_wa_mode_label,
                  style: NgType.label.copyWith(color: c.text2),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const Key('whatsapp-mode-bot'),
                      label: Text(l.ng_h1mg_wa_mode_bot),
                      selected: _mode == 'bot',
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _mode = 'bot'),
                    ),
                    ChoiceChip(
                      key: const Key('whatsapp-mode-self-chat'),
                      label: Text(l.ng_h1mg_wa_mode_self_chat),
                      selected: _mode == 'self-chat',
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _mode = 'self-chat'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('whatsapp-allowed-users'),
                  controller: _allowedUsersController,
                  enabled: !_busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l.ng_h1mg_wa_allowed_users_label,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  key: const Key('whatsapp-reset-session'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(l.ng_h1mg_wa_reset_session),
                  value: _resetSession,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _resetSession = v == true),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      key: const Key('whatsapp-qr-start'),
                      onPressed: _busy || !widget.enabled
                          ? null
                          : () => unawaited(_start()),
                      child: Text(
                        setup?.status == WhatsAppOnboardingState.expired ||
                                setup?.status == WhatsAppOnboardingState.error
                            ? l.ng_h1mg_wa_start_again
                            : l.ng_h1mg_wa_start,
                      ),
                    ),
                  ],
                ),
              ] else if (setup.status == WhatsAppOnboardingState.connected) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('whatsapp-qr-connected'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.successSoft,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.ng_h1mg_wa_connected,
                        style: NgType.label.copyWith(color: c.success),
                      ),
                      if (_linkedAccountSummary(setup).isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          l.ng_h1mg_wa_linked_account(
                            _linkedAccountSummary(setup),
                          ),
                          style: NgType.bodySmall.copyWith(color: c.text),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l.ng_h1mg_wa_mode_label,
                  style: NgType.label.copyWith(color: c.text2),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const Key('whatsapp-apply-mode-bot'),
                      label: Text(l.ng_h1mg_wa_mode_bot),
                      selected: _mode == 'bot',
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _mode = 'bot'),
                    ),
                    ChoiceChip(
                      key: const Key('whatsapp-apply-mode-self-chat'),
                      label: Text(l.ng_h1mg_wa_mode_self_chat),
                      selected: _mode == 'self-chat',
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _mode = 'self-chat'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('whatsapp-apply-allowed-users'),
                  controller: _allowedUsersController,
                  enabled: !_busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l.ng_h1mg_wa_allowed_users_label,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      key: const Key('whatsapp-qr-apply'),
                      onPressed: _busy ? null : () => unawaited(_apply()),
                      child: Text(l.ng_h1mg_wa_apply),
                    ),
                    TextButton(
                      key: const Key('whatsapp-qr-cancel'),
                      onPressed: _busy ? null : () => unawaited(_cancel()),
                      child: Text(l.ng_h1mg_wa_cancel),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 10),
                Text(
                  setup.status == WhatsAppOnboardingState.installing
                      ? l.ng_h1mg_wa_installing
                      : setup.status == WhatsAppOnboardingState.waiting &&
                            _qrImage != null
                      ? l.ng_h1mg_wa_scan_hint
                      : l.ng_h1mg_wa_starting,
                  key: const Key('whatsapp-qr-phase-text'),
                  style: NgType.bodySmall.copyWith(color: c.text2),
                ),
                if (_qrImage != null) ...[
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: const Key('whatsapp-qr-code'),
                    child: NgQrCodeView(
                      key: ValueKey('whatsapp-qr-v$_qrVersion'),
                      image: _qrImage!,
                      semanticLabel: l.ng_h1mg_wa_qr_semantics,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  l.rel_admin_expires(setup.expires.toLocal().toString()),
                  style: NgType.caption.copyWith(color: c.text3),
                ),
                if (_retryingPoll) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.ng_h1mg_wa_poll_retrying,
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      key: const Key('whatsapp-qr-cancel'),
                      onPressed: _busy ? null : () => unawaited(_cancel()),
                      child: Text(l.ng_h1mg_wa_cancel),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
