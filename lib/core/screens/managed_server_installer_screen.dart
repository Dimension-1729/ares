import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/managed_server_installer.dart';
import '../services/managed_server_release.dart';
import '../widgets/composer_context_status.dart' show ContextUsageBar;
import '../workspace/ssh_terminal_dialog.dart';

class ManagedServerInstallerScreen extends StatefulWidget {
  const ManagedServerInstallerScreen({
    super.key,
    required this.scope,
    required this.isCurrent,
  });
  final String scope;
  final bool Function() isCurrent;
  @override
  State<ManagedServerInstallerScreen> createState() =>
      _ManagedServerInstallerScreenState();
}

class _ManagedServerInstallerScreenState
    extends State<ManagedServerInstallerScreen> {
  late final ManagedServerInstaller installer = ManagedServerInstaller(
    scope: widget.scope,
    isCurrent: () => mounted && widget.isCurrent(),
  );
  bool busy = false;
  ManagedServerReceipt? receipt;
  bool failed = false;
  @override
  void dispose() {
    installer.close();
    super.dispose();
  }

  Future<void> run(String operation) async {
    if (busy || !widget.isCurrent()) return;
    final login = await showDialog<SshLogin>(
      context: context,
      builder: (_) =>
          SshTerminalDialog(title: context.sharedL10n.managed_server_title),
    );
    if (login == null || !mounted || !widget.isCurrent()) return;
    final host = ManagedServerHost(
      login.host,
      login.port,
      login.user,
      login.pin,
    );
    final l = context.sharedL10n;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.managed_server_title),
        content: SingleChildScrollView(
          child: Text(
            operation == 'start'
                ? l.managed_server_start_consent
                : l.managed_server_consent(
                    '${login.user}@${login.host}:${login.port}',
                    login.pin,
                    managedServerRelease,
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.rel_ops_host_cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.rel_ops_host_confirm),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted || !widget.isCurrent()) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await installer.run(
        host: host,
        password: login.password,
        consent: true,
        operation: operation,
      );
      if (mounted) setState(() => receipt = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final result = receipt;
    return Scaffold(
      appBar: AppBar(title: Text(l.managed_server_title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.managed_server_body),
          const SizedBox(height: 16),
          SelectableText('$managedServerRelease\n~/.local/share/ares-server'),
          if (busy) ...[
            // No measurable progress here: the context-style bar stays full
            // and its moving starfield shows the step is still running.
            ContextUsageBar(
              key: const Key('managed-server-progress-bar'),
              value: 1,
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              label: l.managed_server_progress_short,
              percent: '',
            ),
            const SizedBox(height: 6),
            Text(l.managed_server_progress),
          ],
          if (failed) Text(l.managed_server_unknown),
          if (result != null) ...[
            Text(switch (result.state) {
              ManagedServerState.staged => l.managed_server_staged,
              ManagedServerState.readyLoopback => l.managed_server_ready,
              ManagedServerState.refused => l.managed_server_refused(
                result.reason ?? 'unknown',
              ),
              ManagedServerState.unknown => l.managed_server_unknown,
              ManagedServerState.readbackFailed =>
                '${l.managed_server_refused('native_readback_failed')}\n${l.managed_server_unknown}',
            }),
            SelectableText(result.action),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('managed-server-install'),
            onPressed: busy || receipt != null ? null : () => run('stage'),
            child: Text(l.managed_server_install),
          ),
          OutlinedButton(
            key: const Key('managed-server-receipt'),
            onPressed: busy ? null : () => run('receipt'),
            child: Text(l.managed_server_receipt),
          ),
          OutlinedButton(
            key: const Key('managed-server-start'),
            onPressed: busy || result?.state != ManagedServerState.staged
                ? null
                : () => run('start'),
            child: Text(l.managed_server_start),
          ),
        ],
      ),
    );
  }
}
