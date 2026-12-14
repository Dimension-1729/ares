import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../nextgen/ui/cloud_providers_page.dart';
import '../../nextgen/ui/models_page.dart';
import '../../nextgen/ui/nextgen_scope.dart';
import '../../nextgen/ui/settings_page.dart';
import '../screens/bots_screen.dart';
import '../services/connection_manager.dart';
import '../settings/settings_browser.dart';
import 'free_models_assignments.dart';
import 'free_models_monitor_service.dart';
import 'free_models_page.dart';

/// Lazily creates and caches one [FreeModelsMonitorService] per
/// [SharedPreferences] instance when no ancestor [NgScope] supplies one.
abstract final class FreeModelsMonitorRegistry {
  static final _byPrefs = Expando<FreeModelsMonitorService>();

  static FreeModelsMonitorService forPrefs(SharedPreferences prefs) =>
      _byPrefs[prefs] ??= FreeModelsMonitorService(prefs: prefs);

  static FreeModelsMonitorService forSavedConnection(
    ConnectionManager manager,
    SavedConnection connection, {
    DashboardClient? dashboardClient,
  }) {
    final service = forPrefs(manager.prefs);
    service.bind(
      connection: connection,
      dashboardClient: dashboardClient,
      currentConnectionLookup: () => manager
          .getConnections()
          .where((c) => c.id == connection.id)
          .firstOrNull,
    );
    return service;
  }

  static FreeModelsMonitorService resolve(
    BuildContext context, {
    SharedPreferences? prefs,
  }) {
    final scope = NgScope.maybeOf(context);
    if (scope?.freeModelsMonitor != null) {
      return scope!.freeModelsMonitor!;
    }
    final resolvedPrefs = prefs ?? scope?.prefs;
    if (resolvedPrefs != null) {
      final service = forPrefs(resolvedPrefs);
      if (scope != null) {
        bindServiceToScope(service, scope);
      }
      return service;
    }
    throw StateError(
      'No SharedPreferences or NgScope available for FreeModelsMonitorService',
    );
  }

  static void bindServiceToScope(
    FreeModelsMonitorService service,
    NgScope scope,
  ) {
    final gateway = scope.gateway;
    final conn = scope.connection;
    service.bind(
      connection: conn,
      gatewayIdentity: gateway,
      dashboardClient: conn.hasDashboardAuth ? gateway.dashboard : null,
      apiClient: conn.hasDashboardAuth ? null : ApiClient.forConnection(conn),
      readBots: conn.singleLogin
          ? () => readBotsFromWorkspace(gateway.workspace)
          : null,
      currentConnectionLookup: () => scope.connManager
          .getConnections()
          .where((c) => c.id == conn.id)
          .firstOrNull,
    );
  }
}

/// Opens the shared [FreeModelsPage] wired to proven navigation contracts in
/// the current [NgScope] (or Classic context when no [NgScope] is present).
Future<void> openFreeModelsPage(
  BuildContext context, {
  SharedPreferences? prefs,
  String? initialProvider,
  String? initialModelId,
  FreeModelsFilter initialFilter = FreeModelsFilter.allAvailable,
  VoidCallback? onOpenNotificationSettings,
}) {
  final scope = NgScope.maybeOf(context);
  final monitor = FreeModelsMonitorRegistry.resolve(context, prefs: prefs);
  void push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => FreeModelsPage(
        monitor: monitor,
        initialProvider: initialProvider,
        initialModelId: initialModelId,
        initialFilter: initialFilter,
        onOpenNotificationSettings:
            onOpenNotificationSettings ??
            (scope == null
                ? null
                : () => push(
                    const NgSettingsPage(
                      initialCategory: SettingsCategory.notifications,
                    ),
                  )),
        onOpenModelsManagement: scope == null
            ? null
            : () => push(
                NgModelsPage(
                  connection: scope.connection,
                  client: scope.gateway.dashboard,
                ),
              ),
        onOpenAgents: scope == null
            ? null
            : () => push(
                BotsScreen(
                  owner: scope.gateway.workspace,
                  route: scope.gateway.workspace.route(),
                  connection: scope.connection,
                ),
              ),
        onOpenProviders: scope == null
            ? null
            : () => push(
                NgCloudProvidersPage(
                  connection: scope.connection,
                  client: scope.gateway.dashboard,
                ),
              ),
      ),
    ),
  );
}
