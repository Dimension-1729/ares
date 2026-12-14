import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/capabilities/capability_admin.dart';
import '../../core/capabilities/discover_controller.dart';
import '../../core/capabilities/discover_models.dart';
import '../../core/capabilities/discover_view.dart';
import '../../core/screens/host_operations_screen.dart';
import '../../core/services/server_profile_switcher.dart';
import '../data/nextgen_gateway.dart' show NgConnectionPhase;
import '../../core/widgets/server_profile_sheet.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

/// Reachable Discover Plugins, Tools & Skills page for NextGen (sidebar grid
/// tile, More row, command palette, and `/discover` / `/catalog` deep links),
/// backed by [DiscoverCatalogueScreen] and [CapabilityAdmin].
class NgDiscoverPage extends StatefulWidget {
  const NgDiscoverPage({
    super.key,
    this.initialCategory,
    this.initialKindFilter,
    this.isGatewayConnected,
    this.publicPluginFeedFetcher,
    this.controller,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
    this.automotiveOverride,
  });

  final DiscoverCategory? initialCategory;
  final DiscoverKindFilter? initialKindFilter;
  final bool? isGatewayConnected;

  @visibleForTesting
  final DiscoverPublicPluginFeedFetcher? publicPluginFeedFetcher;

  @visibleForTesting
  final DiscoverController? controller;

  @visibleForTesting
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @visibleForTesting
  final bool? debugInlineVideoSupported;

  @visibleForTesting
  final bool? automotiveOverride;

  @override
  State<NgDiscoverPage> createState() => _NgDiscoverPageState();
}

class _NgDiscoverPageState extends State<NgDiscoverPage> {
  Future<void> _openTargetSwitcher() async {
    final scope = NgScope.maybeOf(context);
    if (scope == null) return;
    final c = NgColors.of(context);
    final canSwitchProfile = supportsServerProfileSwitching(scope.connection);
    if (scope.connections.length <= 1 && canSwitchProfile) {
      await _pickServerProfile(scope);
      return;
    }
    final picked = await showNgSheet<String>(
      context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    ngL.ng_gateways,
                    style: NgType.title.copyWith(color: c.text),
                  ),
                ),
              ),
              for (final conn in scope.connections)
                ListTile(
                  leading: Icon(
                    conn.id == scope.connection.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: conn.id == scope.connection.id ? c.accent : c.text3,
                  ),
                  title: Text(conn.label),
                  subtitle: conn.gatewayProfile != null
                      ? Text(conn.gatewayProfile!)
                      : null,
                  onTap: () => Navigator.pop(sheetContext, conn.id),
                ),
              if (canSwitchProfile)
                ListTile(
                  leading: Icon(Icons.layers_outlined, color: c.text2),
                  title: Text(ngL.server_profile_switch),
                  onTap: () => Navigator.pop(sheetContext, '__profile__'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    if (picked == '__profile__') {
      await _pickServerProfile(scope);
    } else if (picked != scope.connection.id) {
      await scope.switchTo(picked);
    }
  }

  Future<void> _pickServerProfile(NgScope scope) async {
    final gateway = scope.gateway;
    final selection = await showServerProfileSheet(
      context,
      connection: scope.connection,
      dashboard: gateway.dashboard,
      loadProfiles: scope.testProfileLoader,
      useNextGenTheme: true,
    );
    if (selection == null || !mounted) return;
    if (!identical(NgScope.of(context).gateway, gateway)) return;
    try {
      await scope.switchServerProfile?.call(selection.profile);
    } catch (_) {
      if (mounted) ngToast(context, ngL.server_profile_save_failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = NgScope.maybeOf(context);
    final testController = widget.controller;
    final admin =
        testController?.admin ?? scope!.gateway.capabilityAdmin();
    final owner =
        testController?.owner ??
        DiscoverOwnerSnapshot.fromConnection(
          scope!.gateway.connection,
          gatewayIdentity: scope.gateway,
          profileOverride: scope.gateway.profile,
        );
    final canSwitch =
        scope != null &&
        (scope.connections.length > 1 ||
            supportsServerProfileSwitching(scope.connection));

    final gwPhase = scope?.gateway.state.phase;
    final gatewayConnected =
        testController?.isGatewayConnected ??
        widget.isGatewayConnected ??
        (scope == null
            ? true
            : gwPhase != NgConnectionPhase.failed &&
                  gwPhase != NgConnectionPhase.sessionExpired);
    final effectiveKindFilter =
        widget.initialKindFilter ??
        (widget.initialCategory == null
            ? DiscoverKindFilter.all
            : widget.initialCategory == DiscoverCategory.plugins
            ? DiscoverKindFilter.plugins
            : DiscoverKindFilter.skills);
    final effectiveCategory =
        widget.initialCategory ?? DiscoverCategory.skills;

    return DiscoverCatalogueScreen(
      admin: admin,
      owner: owner,
      prefs: scope?.prefs,
      initialCategory: effectiveCategory,
      initialKindFilter: effectiveKindFilter,
      isGatewayConnected: gatewayConnected,
      publicPluginFeedFetcher: widget.publicPluginFeedFetcher,
      controllerForTesting: testController,
      onSwitchTarget: canSwitch ? _openTargetSwitcher : null,
      onLaunchUrl: widget.onLaunchUrl,
      debugInlineVideoSupported: widget.debugInlineVideoSupported,
      automotiveOverride: widget.automotiveOverride,
      onOpenHost: scope == null
          ? null
          : () {
              final s = NgScope.maybeOf(context);
              if (s == null) return;
              unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HostOperationsScreen(
                      owner: s.gateway.workspace,
                      route: s.gateway.workspace.route(),
                      connection: s.gateway.connection,
                    ),
                  ),
                ),
              );
            },
    );
  }
}
