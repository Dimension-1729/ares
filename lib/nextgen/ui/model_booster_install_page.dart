// More › Server plugins › Quota booster: install, update, switch on or remove
// the gateway host's quota booster over SSH (see model_booster_installer.dart).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/managed_server_installer.dart';
import '../../core/services/model_booster_installer.dart';
import '../../core/services/model_booster_runner.dart';
import '../../core/services/ssh_host_key_trust.dart';
import '../../core/workspace/ssh_terminal_dialog.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

class NgModelBoosterInstallPage extends StatefulWidget {
  const NgModelBoosterInstallPage({
    super.key,
    required this.gatewayHost,
    required this.isCurrent,
    this.gatewayHostKeys,
    this.installer,
    this.hostKeyResolver,
    this.promptLogin,
  });

  /// The signed-in gateway's host name, offered as the SSH host.
  final String gatewayHost;
  final bool Function() isCurrent;

  /// Host keys the signed-in gateway reports for its own machine.
  final GatewayHostKeysLoader? gatewayHostKeys;
  final ModelBoosterInstaller? installer;
  final HostKeyResolver? hostKeyResolver;
  final Future<SshLogin?> Function(BuildContext context)? promptLogin;

  @override
  State<NgModelBoosterInstallPage> createState() =>
      _NgModelBoosterInstallPageState();
}

class _NgModelBoosterInstallPageState extends State<NgModelBoosterInstallPage> {
  late final ModelBoosterInstaller _installer =
      widget.installer ??
      ModelBoosterInstaller(isCurrent: () => mounted && widget.isCurrent());
  BoosterHostStatus? _status;
  BoosterOperation? _running;
  String? _message;
  bool _messageIsError = false;
  int? _lastPort;
  String? _lastUser;
  String? _lastPin;

  @override
  void dispose() {
    _installer.close();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String accept) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(ngL.ng_cancel),
            ),
            FilledButton(
              key: const ValueKey('booster-host-confirm'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(accept),
            ),
          ],
        ),
      ) ==
      true;

  Future<String?> _hostKey(SshLogin login) async {
    final host = login.host.trim();
    final manual = login.pin.trim();
    if (manual.isNotEmpty || host.isEmpty) return manual;
    final resolver = widget.hostKeyResolver ?? const HostKeyResolver();
    final sameHost = host.toLowerCase() == widget.gatewayHost.toLowerCase();
    final result = await resolver.resolve(
      host: host,
      port: login.port,
      manualFingerprint: '',
      gatewayKeys: sameHost ? widget.gatewayHostKeys : null,
    );
    if (!mounted) return null;
    switch (result) {
      case HostKeyTrusted(:final fingerprint):
        return fingerprint;
      case HostKeyUnreachable():
        _fail(ngL.ng_boosterhost_err_unreachable);
        return null;
      case HostKeyMismatch():
        _fail(ngL.ng_boosterhost_err_host_key);
        return null;
      case HostKeyNeedsConfirmation(:final fingerprint):
        final trusted = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            key: const Key('booster-host-trust-key'),
            title: Text(ngL.maintenance_ux_trust_title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ngL.maintenance_ux_trust_body(host)),
                  const SizedBox(height: 10),
                  SelectableText(
                    fingerprint,
                    textDirection: TextDirection.ltr,
                    style: NgType.code,
                  ),
                  const SizedBox(height: 10),
                  Text(ngL.maintenance_ux_trust_note),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(ngL.ng_cancel),
              ),
              FilledButton(
                key: const Key('booster-host-trust-key-accept'),
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(ngL.maintenance_ux_trust_accept),
              ),
            ],
          ),
        );
        if (trusted != true || !mounted) return null;
        await resolver.store.remember(host, login.port, fingerprint);
        return fingerprint;
    }
  }

  void _fail(String text) {
    if (!mounted) return;
    setState(() {
      _message = text;
      _messageIsError = true;
    });
  }

  Future<void> _run(BoosterOperation operation) async {
    if (_running != null || !widget.isCurrent()) return;
    if (operation == BoosterOperation.activate &&
        !await _confirm(
          ngL.ng_boosterhost_activate_title,
          ngL.ng_boosterhost_activate_body,
          ngL.ng_boosterhost_activate,
        )) {
      return;
    }
    if (operation == BoosterOperation.uninstall &&
        !await _confirm(
          ngL.ng_boosterhost_remove_title,
          ngL.ng_boosterhost_remove_body,
          ngL.ng_boosterhost_remove,
        )) {
      return;
    }
    if (!mounted) return;
    final login = widget.promptLogin != null
        ? await widget.promptLogin!(context)
        : await showDialog<SshLogin>(
            context: context,
            builder: (_) => SshTerminalDialog(
              title: ngL.ng_boosterhost_title,
              body: ngL.maintenance_ux_ssh_body(widget.gatewayHost),
              initialHost: widget.gatewayHost,
              initialPort: _lastPort ?? 22,
              initialUser: _lastUser,
              initialPin: _lastPin,
              fingerprintOptional: true,
              hostHelperText: ngL.maintenance_ux_ssh_host_helper(
                widget.gatewayHost,
              ),
            ),
          );
    if (login == null || !mounted || !widget.isCurrent()) return;
    _lastPort = login.port > 0 ? login.port : _lastPort;
    if (login.user.isNotEmpty) _lastUser = login.user;
    if (login.pin.isNotEmpty) _lastPin = login.pin;
    setState(() {
      _running = operation;
      _message = null;
    });
    try {
      final pin = await _hostKey(login);
      if (pin == null || !mounted) return;
      final host = ManagedServerHost(
        login.host.trim(),
        login.port,
        login.user.trim(),
        pin,
      );
      final receipt = await _installer.run(operation, host, login.password);
      if (!mounted) return;
      setState(() {
        _status = receipt.status ?? _status;
        switch (receipt.state) {
          case BoosterReceiptState.inspected:
            _message = null;
          case BoosterReceiptState.done:
            _message = ngL.ng_boosterhost_done;
            _messageIsError = false;
          case BoosterReceiptState.refused || BoosterReceiptState.failed:
            _message = _reason(receipt.reason);
            _messageIsError = true;
        }
      });
    } on FormatException catch (e) {
      _fail(switch (e.message) {
        'invalid_ssh_identity' => ngL.ng_boosterhost_err_details,
        'receipt_mismatch' ||
        'receipt_unreadable' ||
        'oversized_receipt' => ngL.ng_boosterhost_err_receipt,
        _ => ngL.ng_boosterhost_err_connect,
      });
    } on StateError {
      // The page or gateway changed underneath; nothing to report here.
    } catch (_) {
      _fail(ngL.ng_boosterhost_err_connect);
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  String _reason(String? code) => switch (code) {
    'hermes_not_found' => ngL.ng_boosterhost_err_hermes,
    'busy' => ngL.ng_boosterhost_err_busy,
    'plugin_enable_failed' => ngL.ng_boosterhost_err_enable,
    'plugin_import_failed' => ngL.ng_boosterhost_err_import,
    'not_installed' => ngL.ng_boosterhost_err_not_installed,
    'settings_invalid' => ngL.ng_boosterhost_err_settings,
    _ => ngL.ng_boosterhost_err_other(code ?? 'internal_error'),
  };

  String _schedule(String state) => switch (state) {
    'loaded' => ngL.ng_boosterhost_sched_loaded,
    'stopped' => ngL.ng_boosterhost_sched_stopped,
    'unsupported' => ngL.ng_boosterhost_sched_unsupported,
    _ => ngL.ng_boosterhost_sched_missing,
  };

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final s = _status;
    final busy = _running != null;
    final installed = s?.installed == true;
    Widget button(
      String key,
      String label,
      BoosterOperation op, {
      bool filled = false,
    }) {
      final onPressed = busy ? null : () => unawaited(_run(op));
      final child = Text(label);
      return filled
          ? FilledButton(key: ValueKey(key), onPressed: onPressed, child: child)
          : OutlinedButton(
              key: ValueKey(key),
              onPressed: onPressed,
              child: child,
            );
    }

    return NgPage(
      title: ngL.ng_boosterhost_title,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            Text(
              ngL.ng_boosterhost_intro,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 12),
            NgCard(
              key: const ValueKey('booster-host-status'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (s == null)
                    Text(
                      ngL.ng_boosterhost_not_checked,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    )
                  else ...[
                    Text(
                      installed
                          ? ngL.ng_boosterhost_installed(
                              s.installedVersion ?? '—',
                            )
                          : ngL.ng_boosterhost_not_installed,
                      key: const ValueKey('booster-host-installed'),
                      style: NgType.label.copyWith(color: c.text),
                    ),
                    if (installed && !s.current)
                      _line(
                        c,
                        ngL.ng_boosterhost_update_available(
                          modelBoosterPluginVersion,
                        ),
                      ),
                    if (installed && s.managed == false)
                      _line(c, ngL.ng_boosterhost_unmanaged),
                    if (installed) ...[
                      _line(
                        c,
                        ngL.ng_boosterhost_schedule(_schedule(s.scheduler)),
                      ),
                      _line(
                        c,
                        ngL.ng_boosterhost_mode(
                          s.paused
                              ? ngL.ng_booster_state_paused
                              : s.mode == 'active'
                              ? ngL.ng_boosterhost_mode_active
                              : ngL.ng_booster_state_observe,
                        ),
                        key: 'booster-host-mode',
                      ),
                      _line(c, ngL.ng_boosterhost_rules(s.rules)),
                      if (s.rules == 0) _line(c, ngL.ng_boosterhost_no_rules),
                    ],
                    if (s.mainModel case final model?)
                      _line(c, ngL.ng_boosterhost_main_model(model)),
                  ],
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 6),
                    Text(
                      ngL.ng_boosterhost_working,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                  if (_message case final message?) ...[
                    const SizedBox(height: 10),
                    Text(
                      message,
                      key: const ValueKey('booster-host-message'),
                      style: NgType.bodySmall.copyWith(
                        color: _messageIsError ? c.warning : c.text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                button(
                  'booster-host-check',
                  ngL.ng_boosterhost_check,
                  BoosterOperation.inspect,
                ),
                button(
                  'booster-host-install',
                  installed
                      ? ngL.ng_boosterhost_update
                      : ngL.ng_boosterhost_install,
                  BoosterOperation.install,
                  filled: !installed || s?.current != true,
                ),
                if (installed && s?.mode == 'active')
                  button(
                    'booster-host-observe',
                    ngL.ng_booster_state_observe,
                    BoosterOperation.observe,
                  ),
                if (installed && s?.mode != 'active')
                  button(
                    'booster-host-activate',
                    ngL.ng_boosterhost_activate,
                    BoosterOperation.activate,
                  ),
                if (installed)
                  button(
                    'booster-host-remove',
                    ngL.ng_boosterhost_remove,
                    BoosterOperation.uninstall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(NgColors c, String text, {String? key}) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      key: key == null ? null : ValueKey(key),
      style: NgType.bodySmall.copyWith(color: c.text2),
    ),
  );
}
