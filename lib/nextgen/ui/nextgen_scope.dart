// What every NextGen screen needs: the shared connection store, preferences,
// the gateway in use and the actions that change it.
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/free_models/free_models_monitor_service.dart';
import '../../core/services/connection_manager.dart';
import '../../core/services/local_runtime_platform.dart';
import '../../core/widgets/server_profile_sheet.dart';
import '../data/nextgen_gateway.dart';

class NgScope extends InheritedWidget {
  const NgScope({
    super.key,
    required this.connManager,
    required this.gateway,
    required this.connections,
    required this.switchTo,
    required this.addGateway,
    required this.signOut,
    required this.reload,
    required this.signInAgain,
    this.switchServerProfile,
    this.testProfileLoader,
    this.onTurnActivityChanged,
    this.localRuntime,
    this.useLocalConnection,
    this.freeModelsMonitor,
    this.renameConnection,
    required super.child,
  });

  final ConnectionManager connManager;
  final NextGenGateway gateway;
  final List<SavedConnection> connections;
  final LocalRuntimeController? localRuntime;
  final Future<void> Function(SavedConnection connection)? useLocalConnection;
  final FreeModelsMonitorService? freeModelsMonitor;

  /// Switches NextGen to another saved gateway.
  final Future<void> Function(String connectionId) switchTo;

  /// Switches the selected server profile on the active connection in place.
  final Future<void> Function(String? profile)? switchServerProfile;

  /// Optional override for server profile discovery (used by tests).
  final ServerProfileLoader? testProfileLoader;

  /// Recomputes [nextGenTurnActive] across the active gateway and any retained
  /// sibling-profile gateways.
  final VoidCallback? onTurnActivityChanged;

  /// Opens the connect flow to add a gateway.
  final Future<void> Function() addGateway;

  /// Signs out of (and forgets) a gateway.
  final Future<void> Function(SavedConnection connection) signOut;

  /// Re-reads saved connections (after editing them elsewhere).
  final Future<void> Function() reload;

  /// Opens the sign-in flow for the gateway in use.
  final Future<void> Function() signInAgain;

  /// Renames a saved gateway (label only) and refreshes every surface.
  /// Resolves to whether the new name was saved. Null hides Rename.
  final Future<bool> Function(SavedConnection connection, String label)?
  renameConnection;

  SharedPreferences get prefs => connManager.prefs;

  /// The gateway in use. A rename after the gateway was opened only changes
  /// the saved list; this carries the new name so every screen shows it,
  /// while the gateway keeps its own snapshot (credentials, origin, epoch).
  SavedConnection get connection {
    final live = gateway.connection;
    for (final saved in connections) {
      if (saved.id == live.id && saved.label != live.label) {
        final cached = _relabelled[live];
        if (cached != null && cached.label == saved.label) return cached;
        return _relabelled[live] = live.copyWith(label: saved.label);
      }
    }
    return live;
  }

  static final _relabelled = Expando<SavedConnection>();

  static NgScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NgScope>();

  static NgScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'No NgScope above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(NgScope oldWidget) =>
      oldWidget.gateway != gateway || oldWidget.connections != connections;
}
