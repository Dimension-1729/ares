// Server plugins: the Hermes plugins Ares features rely on, whether the
// connected server has them, and a button that asks Hermes to install one.
// Nothing is installed or switched on without a confirmation.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/screens/host_operations_screen.dart';
import '../../core/screens/server_maintenance_screen.dart';
import '../../core/services/gateway_runtime_check.dart';
import '../../core/services/ssh_host_key_trust.dart';
import '../../core/services/ws_client.dart' show JsonRpcError;
import '../../core/services/connection_mutation_barrier.dart';
import '../data/nextgen_gateway.dart';
import '../data/server_plugins.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'model_booster_install_page.dart';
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

  NextGenGateway? _gateway;
  int _ownerGeneration = 0;
  GroupCompletionSupport _completion = GroupCompletionSupport.unknown;

  bool get _current => switch (_host) {
    ServerPluginAuthority authority => authority.isCurrent,
    _ => true,
  };

  @override
  void initState() {
    super.initState();
    ConnectionMutationBarrier.addListener(_accountChanged);
  }

  void _accountChanged() {
    if (!mounted || _current) return;
    setState(() {
      _ownerGeneration++;
      _generation++;
      _statuses = const {};
      _unavailable = true;
      _completion = GroupCompletionSupport.unknown;
      _busy = null;
      _errors.clear();
    });
  }

  void _bind() {
    final gateway = widget.host == null ? NgScope.of(context).gateway : null;
    if (_host != null &&
        identical(gateway, _gateway) &&
        (widget.host == null || identical(widget.host, _host))) {
      return;
    }
    _ownerGeneration++;
    final owner = _ownerGeneration;
    _gateway = gateway;
    _host =
        widget.host ??
        GatewayServerPluginHost(
          gateway!,
          mayUse: () => mounted && owner == _ownerGeneration,
        );
    _statuses = null;
    _completion = GroupCompletionSupport.unknown;
    _busy = null;
    _errors.clear();
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bind();
  }

  @override
  void didUpdateWidget(NgServerPluginsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bind();
  }

  @override
  void dispose() {
    ConnectionMutationBarrier.removeListener(_accountChanged);
    _ownerGeneration++;
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final host = _host!;
    Map<String, ServerPluginStatus>? statuses;
    // Independently read Core support even if the plugin manager is unavailable.
    final core = Future.sync(() async {
      try {
        return host is ServerCoreStatusHost
            ? await (host as ServerCoreStatusHost).groupCompletion()
            : GroupCompletionSupport.unknown;
      } catch (_) {
        return GroupCompletionSupport.unknown;
      }
    });
    try {
      statuses = await host.list();
    } catch (_) {
      statuses = null;
    }
    final completion = await core;
    if (!mounted || generation != _generation || !_current) return;
    setState(() {
      _statuses = statuses ?? const {};
      _unavailable = statuses == null;
      _completion = completion;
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
    if (_busy != null || !_current) return;
    final owner = _ownerGeneration;
    final host = _host!;
    setState(() {
      _busy = spec.id;
      _errors.remove(spec.id);
    });
    String? failure;
    try {
      await work(host);
    } catch (e) {
      failure = _reason(e);
    }
    if (!mounted || owner != _ownerGeneration || !_current) return;
    await _load();
    if (!mounted || owner != _ownerGeneration || !_current) return;
    // An acknowledgement is not installation proof, nor is a plugin listing
    // proof of a new Core contract. Both are read back independently.
    if (failure == null &&
        (_unavailable ||
            _statuses?[spec.name]?.state != ServerPluginState.on)) {
      failure = '';
    }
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
  }

  Future<void> _install(ServerPluginSpec spec) async {
    final owner = _ownerGeneration;
    if (!_current) return;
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
    if (agreed != true || !mounted || owner != _ownerGeneration || !_current) {
      return;
    }
    await _run(spec, (host) => host.install(spec));
  }

  void _openHost() {
    if (!_current) return;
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

  /// Public host keys of the gateway's own machine, read over the signed-in
  /// gateway connection, so no fingerprint has to be typed.
  Future<Set<String>> _gatewayHostKeys(
    NextGenGateway gateway,
    bool Function() current,
  ) async {
    final texts = <String>[];
    for (final path in sshHostPublicKeyPaths) {
      if (!current()) return const {};
      try {
        final data = await gateway.dashboard.apiGet(
          'fs/read-text',
          queryParameters: {'path': path},
        );
        final text = data['text'];
        if (data['binary'] != true && text is String) texts.add(text);
      } catch (_) {
        // Missing file or older gateway: the other keys may still do.
      }
    }
    return current() ? sshFingerprintsFromPublicKeyFiles(texts) : const {};
  }

  void _openBooster() {
    final gateway = _gateway;
    final owner = _ownerGeneration;
    bool current() =>
        mounted &&
        owner == _ownerGeneration &&
        identical(_gateway, gateway) &&
        _current;
    if (gateway == null || !current()) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NgModelBoosterInstallPage(
            gatewayHost: Uri.parse(gateway.dashboard.baseUrl).host,
            isCurrent: current,
            gatewayHostKeys: () => _gatewayHostKeys(gateway, current),
          ),
        ),
      ),
    );
  }

  Future<void> _openMaintenance() async {
    final gateway = _gateway;
    final host = _host;
    final owner = _ownerGeneration;
    bool current() =>
        mounted &&
        owner == _ownerGeneration &&
        identical(_gateway, gateway) &&
        _current;
    if (gateway == null || host == null || !current()) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServerMaintenanceScreen(
          scope:
              '${gateway.connection.id}:${gateway.dashboard.baseUrl}:${gateway.connection.gatewayProfile}',
          gatewayHost: Uri.parse(gateway.dashboard.baseUrl).host,
          isCurrent: current,
          // Public host keys of the gateway's own machine, read over the
          // signed-in gateway connection, so no fingerprint has to be typed.
          gatewayHostKeys: () => _gatewayHostKeys(gateway, current),
          verifyRuntime: (pid, requireFeature) async {
            if (!current()) return false;
            final status = await gateway.dashboard.apiGet(
              'status',
              queryParameters: {'profile': ?gateway.connection.gatewayProfile},
            );
            if (!current() || !gatewayStatusConfirmsRuntime(status, pid)) {
              return false;
            }
            if (!requireFeature) return true;
            if (host is! ServerCoreStatusHost) return false;
            final feature = await (host as ServerCoreStatusHost)
                .groupCompletion();
            return current() && feature == GroupCompletionSupport.supported;
          },
        ),
      ),
    );
    if (current()) await _load();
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
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  _coreCard(c),
                  const SizedBox(height: 12),
                  _boosterCard(c),
                  const SizedBox(height: 12),
                  if (_unavailable)
                    NgEmpty(
                      key: const ValueKey('server-plugins-unavailable'),
                      icon: Icons.extension_off_outlined,
                      title: ngL.ng_server_plugins_title,
                      body: ngL.ng_server_plugins_unavailable,
                      action: FilledButton.tonal(
                        onPressed: !_current
                            ? null
                            : () {
                                setState(() => _statuses = null);
                                unawaited(_load());
                              },
                        child: Text(ngL.ng_try_again),
                      ),
                    )
                  else ...[
                    Text(
                      ngL.ng_server_plugins_intro,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: 12),
                    for (final spec in serverPlugins) ...[
                      _card(c, spec, statuses[spec.name]),
                      const SizedBox(height: 10),
                    ],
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
                      onPressed: _current ? _openHost : null,
                      child: Text(ngL.ng_host_browser_open_host),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _boosterCard(NgColors c) => NgCard(
    key: const ValueKey('server-model-booster'),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ngL.ng_boosterhost_title, style: NgType.label),
        const SizedBox(height: 6),
        Text(
          ngL.ng_boosterhost_card_body,
          style: NgType.bodySmall.copyWith(color: c.text2),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          key: const ValueKey('server-model-booster-open'),
          onPressed: _current && _gateway != null ? _openBooster : null,
          child: Text(ngL.ng_boosterhost_open),
        ),
      ],
    ),
  );

  Widget _coreCard(NgColors c) => NgCard(
    key: const ValueKey('server-core-handoff'),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ngL.ng_core_handoff_title, style: NgType.label),
        const SizedBox(height: 6),
        Text(
          switch (_completion) {
            GroupCompletionSupport.supported => ngL.ng_core_handoff_supported,
            GroupCompletionSupport.coreUpdateRequired =>
              ngL.ng_core_handoff_update,
            GroupCompletionSupport.unknown => ngL.ng_core_handoff_unknown,
          },
          key: ValueKey('server-core-handoff-${_completion.name}'),
          style: NgType.bodySmall.copyWith(color: c.text2),
        ),
        const SizedBox(height: 4),
        const Text(
          groupCompletionHandoffFeature,
          textDirection: TextDirection.ltr,
        ),
        FilledButton.tonal(
          key: const ValueKey('server-core-maintenance'),
          onPressed: _current && _busy == null && _gateway != null
              ? () => unawaited(_openMaintenance())
              : null,
          child: Text(ngL.maintenance_title),
        ),
        IconButton(
          key: const ValueKey('server-core-handoff-refresh'),
          onPressed: _current && _busy == null
              ? () => unawaited(_load())
              : null,
          tooltip: ngL.ng_try_again,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
  );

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
