// Server plugins: the Hermes plugins Ares features rely on, whether the
// connected server has them, and a button that asks Hermes to install one.
// Nothing is installed or switched on without a confirmation.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/screens/host_operations_screen.dart';
import '../../core/services/ws_client.dart' show JsonRpcError;
import '../data/server_plugins.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

class NgServerPluginsPage extends StatefulWidget {
  const NgServerPluginsPage({super.key, this.host, this.openHost});

  @visibleForTesting
  final ServerPluginHost? host;

  /// Opens the Host page, where the gateway is restarted. Tests supply one.
  @visibleForTesting
  final VoidCallback? openHost;

  @override
  State<NgServerPluginsPage> createState() => _NgServerPluginsPageState();
}

class _NgServerPluginsPageState extends State<NgServerPluginsPage> {
  ServerPluginHost? _host;
  Map<String, ServerPluginStatus>? _statuses;
  bool _unavailable = false;
  int _generation = 0;

  /// The plugin being installed or switched on, and what the server said
  /// when it refused one.
  ServerPluginId? _busy;
  final Map<ServerPluginId, String> _errors = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_host != null) return;
    _host = widget.host ?? GatewayServerPluginHost(NgScope.of(context).gateway);
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    Map<String, ServerPluginStatus>? statuses;
    try {
      statuses = await _host!.list();
    } catch (_) {
      statuses = null;
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _statuses = statuses ?? const {};
      _unavailable = statuses == null;
    });
  }

  static String _reason(Object error) => error is JsonRpcError
      ? error.message.trim()
      : '$error'
            .replaceFirst('Bad state: ', '')
            .replaceFirst('Exception: ', '')
            .trim();

  Future<void> _run(
    ServerPluginSpec spec,
    Future<void> Function(ServerPluginHost host) work,
  ) async {
    if (_busy != null) return;
    setState(() {
      _busy = spec.id;
      _errors.remove(spec.id);
    });
    String? failure;
    try {
      await work(_host!);
    } catch (e) {
      failure = _reason(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (failure != null) {
        _errors[spec.id] = failure.isEmpty
            ? ngL.ng_host_browser_install_failed
            : '${ngL.ng_host_browser_install_failed}\n$failure';
      }
    });
    if (failure == null) {
      ngToast(context, ngL.ng_server_plugins_installed(spec.name));
    }
    await _load();
  }

  Future<void> _install(ServerPluginSpec spec) async {
    final agreed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: Text(ngL.ng_server_plugins_confirm_title(spec.name)),
        content: SingleChildScrollView(
          child: Text(
            [
              ngL.ng_server_plugins_confirm_body(spec.name, spec.source),
              if (_alsoNeeded(spec.id) case final more?)
                '${ngL.ng_server_plugins_also_needed}: $more',
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ngL.ng_cancel),
          ),
          FilledButton(
            key: const ValueKey('server-plugin-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(ngL.ng_host_browser_install),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    await _run(spec, (host) => host.install(spec));
  }

  void _openHost() {
    final open = widget.openHost;
    if (open != null) return open();
    final scope = NgScope.maybeOf(context);
    if (scope == null) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HostOperationsScreen(
            owner: scope.gateway.workspace,
            route: scope.gateway.workspace.route(),
            connection: scope.gateway.connection,
          ),
        ),
      ),
    );
  }

  static String _purpose(ServerPluginId id) => switch (id) {
    ServerPluginId.hostBrowser => ngL.ng_server_plugins_host_browser_for,
    ServerPluginId.camofox => ngL.ng_server_plugins_camofox_for,
    ServerPluginId.mobilePush => ngL.ng_server_plugins_mobile_push_for,
    ServerPluginId.mobileConnector => ngL.ng_server_plugins_connector_for,
    ServerPluginId.pushRelay => ngL.ng_server_plugins_relay_for,
    ServerPluginId.phone => ngL.ng_server_plugins_phone_for,
  };

  /// What the install does not do: the rest the feature needs on the server.
  static String? _alsoNeeded(ServerPluginId id) => switch (id) {
    ServerPluginId.hostBrowser => null,
    ServerPluginId.camofox => ngL.ng_server_plugins_camofox_note,
    ServerPluginId.mobilePush => ngL.ng_server_plugins_mobile_push_note,
    ServerPluginId.mobileConnector => ngL.ng_server_plugins_connector_note,
    ServerPluginId.pushRelay => ngL.ng_server_plugins_relay_note,
    ServerPluginId.phone => ngL.ng_server_plugins_phone_note,
  };

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final statuses = _statuses;
    return NgPage(
      title: ngL.ng_server_plugins_title,
      body: SafeArea(
        top: false,
        child: statuses == null
            ? const Center(
                key: ValueKey('server-plugins-loading'),
                child: CircularProgressIndicator(),
              )
            : _unavailable
            ? NgEmpty(
                key: const ValueKey('server-plugins-unavailable'),
                icon: Icons.extension_off_outlined,
                title: ngL.ng_server_plugins_title,
                body: ngL.ng_server_plugins_unavailable,
                action: FilledButton.tonal(
                  onPressed: () {
                    setState(() => _statuses = null);
                    unawaited(_load());
                  },
                  child: Text(ngL.ng_try_again),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  Text(
                    ngL.ng_server_plugins_intro,
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: 12),
                  for (final spec in serverPlugins) ...[
                    _card(c, spec, statuses[spec.name]),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    ngL.ng_server_plugins_restart_note,
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.tonal(
                      key: const ValueKey('server-plugins-open-host'),
                      onPressed: _openHost,
                      child: Text(ngL.ng_host_browser_open_host),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _card(NgColors c, ServerPluginSpec spec, ServerPluginStatus? found) {
    final status = found ?? ServerPluginStatus.missing;
    final busy = _busy == spec.id;
    final (String label, Color tint) = switch (status.state) {
      ServerPluginState.on => (ngL.ng_server_plugins_state_on, c.success),
      ServerPluginState.off => (ngL.ng_server_plugins_state_off, c.warning),
      ServerPluginState.missing => (
        ngL.ng_server_plugins_state_missing,
        c.text3,
      ),
    };
    final more = _alsoNeeded(spec.id);
    final error = _errors[spec.id];
    return NgCard(
      key: ValueKey('server-plugin-${spec.name}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            spec.name,
            textDirection: TextDirection.ltr,
            style: NgType.label.copyWith(color: c.text),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            key: ValueKey('server-plugin-state-${spec.name}'),
            style: NgType.caption.copyWith(color: tint),
          ),
          const SizedBox(height: 6),
          Text(
            _purpose(spec.id),
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          if (more != null) ...[
            const SizedBox(height: 4),
            Text(
              '${ngL.ng_server_plugins_also_needed}: $more',
              style: NgType.bodySmall.copyWith(color: c.text3),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error,
              key: ValueKey('server-plugin-error-${spec.name}'),
              style: NgType.bodySmall.copyWith(color: c.danger),
            ),
          ],
          if (status.state == ServerPluginState.missing) ...[
            const SizedBox(height: 8),
            FilledButton(
              key: ValueKey('server-plugin-install-${spec.name}'),
              onPressed: _busy != null ? null : () => _install(spec),
              child: Text(
                busy
                    ? ngL.ng_host_browser_installing
                    : ngL.ng_host_browser_install,
              ),
            ),
          ] else if (status.state == ServerPluginState.off &&
              status.key.isNotEmpty) ...[
            const SizedBox(height: 8),
            FilledButton.tonal(
              key: ValueKey('server-plugin-enable-${spec.name}'),
              onPressed: _busy != null
                  ? null
                  : () => _run(spec, (host) => host.enable(status.key)),
              child: Text(
                busy
                    ? ngL.ng_host_browser_installing
                    : ngL.ng_server_plugins_enable,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
