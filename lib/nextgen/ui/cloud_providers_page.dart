// Cloud provider setup for the on-device Hermes account (or any dashboard):
// provider API keys, provider sign-in (OAuth/device flows), the default
// model and named routes. Everything is read from and written to the
// authenticated dashboard the [DashboardClient] points at — for the device
// account that is the private loopback Hermes. Secrets the user types exist
// only in a disposed-on-close text field and the single request body; Ares
// never logs, caches or persists them.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/screens/model_admin_screen.dart';
import '../../core/screens/provider_oauth_screen.dart';
import '../../core/services/connection_manager.dart';
import '../../core/services/model_admin.dart';
import '../../core/services/provider_oauth_flow_store.dart';
import '../../core/services/remote_model_admin.dart';
import '../data/model_capabilities.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'models_page.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

class NgCloudProvidersPage extends StatefulWidget {
  const NgCloudProvidersPage({
    super.key,
    required this.connection,
    this.client,
  });

  final SavedConnection connection;

  /// The account's own authenticated client, never closed here. When null
  /// the page builds one for [connection] and closes it when it goes away.
  final DashboardClient? client;

  @override
  State<NgCloudProvidersPage> createState() => _NgCloudProvidersPageState();
}

class _NgCloudProvidersPageState extends State<NgCloudProvidersPage> {
  late DashboardClient _client;
  late bool _ownsClient;
  late RemoteModelAdmin _admin;
  List<ProviderKeyGroup>? _keys;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _ownsClient = widget.client == null;
    _client =
        widget.client ?? DashboardClient.fromConnection(widget.connection);
    _admin = RemoteModelAdmin(_client);
    _keys = null;
    _failed = false;
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant NgCloudProvidersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.client, widget.client) ||
        oldWidget.connection != widget.connection) {
      _generation++;
      if (_ownsClient) _client.close();
      _bind();
    }
  }

  @override
  void dispose() {
    _generation++;
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    if (mounted) setState(() => _failed = false);
    try {
      final keys = await _admin.keys();
      if (!mounted || generation != _generation) return;
      setState(() => _keys = keys);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  Map<String, String>? get _profileQuery {
    final profile = _client.gatewayProfile;
    return profile == null || profile.isEmpty ? null : {'profile': profile};
  }

  /// Validates then saves [value] for [group]. Returns a message to show in
  /// the dialog, or null once saved.
  Future<String?> _save(ProviderKeyGroup group, String value) async {
    final secret = value.trim();
    if (secret.isEmpty) return ngL.ng_cloud_key_rejected;
    try {
      final res = await _client.apiRequest(
        'POST',
        'providers/validate',
        body: {'key': group.envKey, 'value': secret},
        queryParameters: _profileQuery,
      );
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map &&
            decoded['ok'] == false &&
            decoded['reachable'] == true) {
          final message = decoded['message']?.toString().trim();
          return message == null || message.isEmpty
              ? ngL.ng_cloud_key_rejected
              : message;
        }
      }
      // An older Hermes without the probe, or an offline probe: save anyway,
      // as the Hermes desktop does.
    } catch (_) {}
    try {
      await _admin.saveKey(group.envKey, secret);
    } catch (_) {
      return ngL.ng_cloud_key_save_failed;
    }
    _changed();
    return null;
  }

  Future<String?> _remove(ProviderKeyGroup group) async {
    try {
      await _admin.clearKey(group.envKey);
    } catch (_) {
      return ngL.ng_cloud_key_save_failed;
    }
    _changed();
    return null;
  }

  void _changed() {
    unawaited(NgModelCapabilities.of(_client).invalidate());
    unawaited(_load());
  }

  Future<void> _edit(ProviderKeyGroup group) async {
    final outcome = await showDialog<_KeyOutcome>(
      context: context,
      builder: (_) => _KeyDialog(
        group: group,
        onSave: (value) => _save(group, value),
        onRemove: group.saved ? () => _remove(group) : null,
      ),
    );
    if (!mounted || outcome == null) return;
    ngToast(
      context,
      outcome == _KeyOutcome.saved
          ? ngL.ng_cloud_key_saved_toast(group.name)
          : ngL.ng_cloud_key_removed_toast(group.name),
    );
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final preferences = NgScope.maybeOf(context)?.prefs;
    final keys = _keys;
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(16.0, (width - 720) / 2);
    return NgPage(
      key: const ValueKey('ng-cloud-providers-page'),
      title: ngL.ng_cloud_providers,
      actions: [
        IconButton(
          tooltip: ngL.refresh,
          icon: const Icon(Icons.refresh),
          onPressed: _load,
        ),
      ],
      body: ListView(
        padding: EdgeInsets.fromLTRB(side, 0, side, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              ngL.ng_cloud_providers_intro,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ),
          NgSectionLabel(ngL.ng_cloud_api_keys),
          if (_failed)
            NgCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      ngL.ng_cloud_keys_unavailable,
                      key: const ValueKey('ng-cloud-keys-unavailable'),
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  ),
                  TextButton(onPressed: _load, child: Text(ngL.ng_retry)),
                ],
              ),
            )
          else if (keys == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (keys.isEmpty)
            NgCard(
              child: Text(
                ngL.ng_cloud_no_keys,
                style: NgType.bodySmall.copyWith(color: c.text3),
              ),
            )
          else
            NgCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final group in keys)
                    NgRow(
                      key: ValueKey('ng-cloud-key-${group.envKey}'),
                      icon: Icons.key_outlined,
                      title: group.name,
                      subtitle: group.description.isEmpty
                          ? null
                          : group.description,
                      trailing: NgPill(
                        group.saved
                            ? ngL.ng_cloud_key_saved
                            : ngL.ng_cloud_key_not_set,
                        tone: group.saved ? NgTone.success : NgTone.neutral,
                      ),
                      onTap: () => _edit(group),
                    ),
                ],
              ),
            ),
          NgSectionLabel(ngL.ng_cloud_more),
          NgCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                NgRow(
                  key: const ValueKey('ng-cloud-oauth'),
                  icon: Icons.login,
                  title: ngL.ng_provider_sign_in,
                  subtitle: ngL.ng_connect_provider_accounts_with_oauth,
                  onTap: () => _push(
                    ProviderOAuthScreen(
                      connection: widget.connection,
                      dashboardClient: _client,
                      flowStore: preferences == null
                          ? null
                          : ProviderOAuthFlowStore(preferences),
                      onProviderChanged: _changed,
                    ),
                  ),
                ),
                NgRow(
                  key: const ValueKey('ng-cloud-default-model'),
                  icon: Icons.tune,
                  title: ngL.ng_cloud_default_model,
                  subtitle: ngL.ng_cloud_default_model_subtitle,
                  onTap: () => _push(
                    NgModelsPage(
                      connection: widget.connection,
                      client: _client,
                    ),
                  ),
                ),
                NgRow(
                  key: const ValueKey('ng-cloud-routes'),
                  icon: Icons.alt_route,
                  title: ngL.ng_release_more_providers_routes,
                  subtitle: ngL.ng_release_more_providers_routes_subtitle,
                  onTap: () => _push(
                    ModelAdminScreen(
                      connection: widget.connection,
                      dashboard: _client,
                      initialSection: ModelAdminSection.endpoints,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _KeyOutcome { saved, removed }

class _KeyDialog extends StatefulWidget {
  const _KeyDialog({required this.group, required this.onSave, this.onRemove});
  final ProviderKeyGroup group;
  final Future<String?> Function(String value) onSave;
  final Future<String?> Function()? onRemove;

  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final _value = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _value.clear();
    _value.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<String?> Function() action,
    _KeyOutcome outcome,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await action();
    if (!mounted) return;
    if (error == null) {
      _value.clear();
      Navigator.of(context).pop(outcome);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final remove = widget.onRemove;
    return AlertDialog(
      title: Text(ngL.ng_cloud_key_title(widget.group.name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.group.description.isNotEmpty) ...[
            Text(
              widget.group.description,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const ValueKey('ng-cloud-key-field'),
            controller: _value,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            keyboardType: TextInputType.visiblePassword,
            autofillHints: const <String>[],
            enabled: !_busy,
            decoration: InputDecoration(
              labelText: ngL.ng_cloud_key_field,
              errorText: _error,
              errorMaxLines: 4,
              suffixIcon: IconButton(
                tooltip: _obscure
                    ? ngL.ng_shell_show_token
                    : ngL.ng_shell_hide_token,
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (remove != null)
          TextButton(
            key: const ValueKey('ng-cloud-key-remove'),
            style: TextButton.styleFrom(foregroundColor: c.danger),
            onPressed: _busy ? null : () => _run(remove, _KeyOutcome.removed),
            child: Text(ngL.ng_cloud_key_remove),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(ngL.ng_cancel),
        ),
        FilledButton(
          key: const ValueKey('ng-cloud-key-save'),
          onPressed: _busy
              ? null
              : () => _run(() => widget.onSave(_value.text), _KeyOutcome.saved),
          child: _busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(ngL.ng_cloud_key_save),
        ),
      ],
    );
  }
}

/// The optional onboarding step after "Run Hermes on this device": connect a
/// cloud provider now, or skip. [onDone] finishes connecting the account.
class NgCloudProviderOnboardingStep extends StatefulWidget {
  const NgCloudProviderOnboardingStep({
    super.key,
    required this.connection,
    required this.onDone,
  });

  final SavedConnection connection;
  final VoidCallback onDone;

  @override
  State<NgCloudProviderOnboardingStep> createState() =>
      _NgCloudProviderOnboardingStepState();
}

class _NgCloudProviderOnboardingStepState
    extends State<NgCloudProviderOnboardingStep> {
  bool _done = false;

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(24.0, (width - 560) / 2);
    return Scaffold(
      key: const ValueKey('ng-onboarding-cloud-step'),
      backgroundColor: c.background,
      body: NgGlow(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(side, 48, side, 32),
            children: [
              Icon(Icons.cloud_outlined, size: 40, color: c.accentText),
              const SizedBox(height: 16),
              Text(
                ngL.ng_onboarding_cloud_title,
                style: NgType.title.copyWith(color: c.text),
              ),
              const SizedBox(height: 12),
              Text(
                ngL.ng_onboarding_cloud_body,
                style: NgType.body.copyWith(color: c.text2),
              ),
              const SizedBox(height: 32),
              NgPrimaryButton(
                key: const ValueKey('ng-onboarding-cloud-connect'),
                label: ngL.ng_onboarding_cloud_connect,
                icon: Icons.add_link,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        NgCloudProvidersPage(connection: widget.connection),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  key: const ValueKey('ng-onboarding-cloud-skip'),
                  onPressed: _finish,
                  child: Text(ngL.ng_onboarding_cloud_skip),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
