import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/agent_browser/agent_browser_platform.dart';
import '../../l10n/app_localizations.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

/// Per-device Settings card for the in-app Agent Browser (default OFF).
///
/// Performs ZERO gateway work: only reads/writes local device preferences and
/// clears local WebView cookies/storage when requested.
class AgentBrowserSettingsCard extends StatefulWidget {
  const AgentBrowserSettingsCard({super.key, this.platform, this.preferences});

  final AgentBrowserPlatform? platform;
  final SharedPreferences? preferences;

  @override
  State<AgentBrowserSettingsCard> createState() =>
      _AgentBrowserSettingsCardState();
}

class _AgentBrowserSettingsCardState extends State<AgentBrowserSettingsCard> {
  AgentBrowserPlatform get _platform =>
      widget.platform ?? AgentBrowserPlatform.instance;

  bool _enabled = AgentBrowserPlatform.enabledNotifier.value;
  bool _clearing = false;

  AppLocalizations _l(BuildContext context) =>
      AppLocalizations.of(context) ?? ngL;

  @override
  void initState() {
    super.initState();
    AgentBrowserPlatform.enabledNotifier.addListener(_onExternalChange);
    unawaited(_load());
  }

  @override
  void dispose() {
    AgentBrowserPlatform.enabledNotifier.removeListener(_onExternalChange);
    super.dispose();
  }

  void _onExternalChange() {
    if (!mounted) return;
    final next = AgentBrowserPlatform.enabledNotifier.value;
    if (next != _enabled) setState(() => _enabled = next);
  }

  Future<void> _load() async {
    final value = await _platform.loadEnabled(widget.preferences);
    if (mounted && value != _enabled) {
      setState(() => _enabled = value);
    }
  }

  Future<void> _toggle(bool next) async {
    setState(() => _enabled = next);
    await _platform.setEnabled(next, widget.preferences);
  }

  Future<void> _clearData() async {
    if (_clearing) return;
    final l = _l(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('ng-agent-browser-clear-dialog'),
        title: Text(l.ng_agent_browser_clear_data_confirm_title),
        content: Text(l.ng_agent_browser_clear_data_confirm_body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('ng-agent-browser-clear-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.ng_agent_browser_clear_data),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _clearing = true);
    try {
      await _platform.clearAllBrowsingData();
      if (mounted) {
        ngToast(context, l.ng_agent_browser_clear_data_done);
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = _l(context);
    final supported = _platform.isSupportedPlatform;
    final isLinux = _platform.isLinux;

    return NgCard(
      key: const ValueKey('ng-settings-agent-browser'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.public_rounded,
                color: supported ? c.accentText : c.text3,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.ng_agent_browser_title,
                      style: NgType.heading.copyWith(color: c.text),
                    ),
                    Text(
                      !supported && isLinux
                          ? l.ng_agent_browser_not_available_linux
                          : l.ng_agent_browser_settings_subtitle,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const ValueKey('ng-agent-browser-toggle'),
                value: supported && _enabled,
                onChanged: supported ? _toggle : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l.ng_agent_browser_settings_desc,
            style: NgType.caption.copyWith(color: c.text2),
          ),
          if (supported) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.stroke),
            const SizedBox(height: 8),
            NgRow(
              key: const ValueKey('ng-agent-browser-clear-data'),
              icon: Icons.delete_sweep_outlined,
              title: l.ng_agent_browser_clear_data,
              subtitle: l.ng_agent_browser_clear_data_subtitle,
              trailing: _clearing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _clearing ? null : _clearData,
            ),
          ],
        ],
      ),
    );
  }
}
