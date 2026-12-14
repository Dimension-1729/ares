// The Hermes server plugins Ares features rely on, and how the connected
// Hermes is asked to install them (its own `plugins.manage` installer).
import 'nextgen_gateway.dart';

/// Commit of this repository the Ares-owned plugins are installed from. A
/// moving branch is never installed; `test/server_plugins_test.dart` ties each
/// pin to the plugin files this build ships.
const aresServerPluginsRef = '418ea2e80e3d3fea1cf25780164b2b51ef912eda';
const aresHostBrowserPluginRef = '66cada527e522d7026da97b2216cea6a4fee878e';
// Reviewed source revision; publication is a separate operator-approved step.
const aresMobilePushPluginRef = '2cf5e7122e9f8b8bbb9ed635999b46398a714375';

enum ServerPluginId {
  hostBrowser,
  camofox,
  mobilePush,
  mobileConnector,
  pushRelay,
  phone,
}

/// One plugin: its folder name on the server and where Hermes gets it.
final class ServerPluginSpec {
  const ServerPluginSpec({
    required this.id,
    required this.name,
    this.catalogName,
    this.identifier,
    this.ref,
    this.path,
  }) : assert((catalogName == null) != (identifier == null));

  final ServerPluginId id;

  /// The plugin's own name, as Hermes lists it. Never translated.
  final String name;

  /// An entry of Hermes's curated catalog: Hermes resolves the repository
  /// and the reviewed commit itself.
  final String? catalogName;

  /// `owner/repo#folder` for a plugin kept in the Ares repository, installed
  /// at [ref] (a full commit id).
  final String? identifier;
  final String? ref;

  /// The plugin's folder in this repository, for the pin test.
  final String? path;

  /// Where the download comes from, as shown before the user agrees.
  String get source => catalogName != null
      ? 'github.com/NousResearch/hermes-official-plugins'
      : 'github.com/rusty4444/ares';

  Map<String, dynamic> get installParams => {
    'action': 'install',
    'identifier': identifier ?? '',
    'catalog_name': ?catalogName,
    'ref': ?ref,
    'enable': true,
  };
}

const serverPlugins = <ServerPluginSpec>[
  ServerPluginSpec(
    id: ServerPluginId.hostBrowser,
    name: 'ares_browser_view',
    identifier: 'rusty4444/ares#hermes_plugins/ares_browser_view',
    ref: aresHostBrowserPluginRef,
    path: 'hermes_plugins/ares_browser_view',
  ),
  ServerPluginSpec(
    id: ServerPluginId.camofox,
    name: 'camofox',
    catalogName: 'camofox',
  ),
  ServerPluginSpec(
    id: ServerPluginId.mobilePush,
    name: 'mobile-push',
    identifier: 'rusty4444/ares#server/mobile-push',
    ref: aresMobilePushPluginRef,
    path: 'server/mobile-push',
  ),
  ServerPluginSpec(
    id: ServerPluginId.mobileConnector,
    name: 'hermes-mobile-app-connector',
    catalogName: 'hermes-mobile-app-connector',
  ),
  ServerPluginSpec(
    id: ServerPluginId.pushRelay,
    name: 'ares-push-relay',
    identifier: 'rusty4444/ares#server/ares-push-relay',
    ref: aresServerPluginsRef,
    path: 'server/ares-push-relay',
  ),
  ServerPluginSpec(
    id: ServerPluginId.phone,
    name: 'ares_phone',
    identifier: 'rusty4444/ares#hermes_plugins/ares_phone',
    ref: aresServerPluginsRef,
    path: 'hermes_plugins/ares_phone',
  ),
];

enum ServerPluginState { missing, off, on }

/// What the server says about one plugin. [key] is what switching it on
/// needs; empty when the server gave none.
final class ServerPluginStatus {
  const ServerPluginStatus(this.state, {this.key = ''});
  static const missing = ServerPluginStatus(ServerPluginState.missing);
  final ServerPluginState state;
  final String key;
}

/// The connected Hermes's plugin installer. Tests supply a fake.
abstract class ServerPluginHost {
  /// Plugin name → status, for every plugin the server lists.
  Future<Map<String, ServerPluginStatus>> list();

  /// Completes when the server placed and enabled [spec]; throws with the
  /// server's own reason otherwise.
  Future<void> install(ServerPluginSpec spec);

  Future<void> enable(String key);
}

/// Core contracts are not plugins: only the connected runtime can attest them.
const groupCompletionHandoffFeature = 'kanban_completion_handoff_v1';

enum GroupCompletionSupport { unknown, coreUpdateRequired, supported }

GroupCompletionSupport groupCompletionSupport(Map<String, dynamic> result) {
  final features = result['features'];
  if (result['ok'] == false ||
      result['error'] != null ||
      result['driver'] is! bool ||
      features is! List ||
      features.any((feature) => feature is! String)) {
    return GroupCompletionSupport.unknown;
  }
  return result['driver'] == true &&
          features.contains(groupCompletionHandoffFeature)
      ? GroupCompletionSupport.supported
      : GroupCompletionSupport.coreUpdateRequired;
}

abstract interface class ServerCoreStatusHost {
  Future<GroupCompletionSupport> groupCompletion();
}

abstract interface class ServerPluginAuthority {
  bool get isCurrent;
}

final class GatewayServerPluginHost
    implements ServerPluginHost, ServerCoreStatusHost, ServerPluginAuthority {
  GatewayServerPluginHost(this._gateway, {this.mayUse});
  final NextGenGateway _gateway;
  final bool Function()? mayUse;

  @override
  bool get isCurrent =>
      _gateway.draftAccountCurrent && (mayUse?.call() ?? true);

  Future<Map<String, dynamic>> _call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (!isCurrent) throw StateError('stale_server_plugin_owner');
    final result = await _gateway.callGuarded(
      method,
      params,
      timeout: timeout,
      maySend: () => isCurrent,
    );
    if (!isCurrent) throw StateError('stale_server_plugin_owner');
    return result;
  }

  @override
  Future<GroupCompletionSupport> groupCompletion() async =>
      groupCompletionSupport(await _call('groups.capabilities', const {}));

  @override
  Future<Map<String, ServerPluginStatus>> list() async {
    final result = await _call('plugins.manage', const {'action': 'list'});
    final rows = result['plugins'];
    return {
      if (rows is List)
        for (final row in rows)
          if (row is Map && row['name'] is String)
            row['name'] as String: ServerPluginStatus(
              row['status'] == 'enabled'
                  ? ServerPluginState.on
                  : ServerPluginState.off,
              key: '${row['key'] ?? ''}',
            ),
    };
  }

  @override
  Future<void> install(ServerPluginSpec spec) async {
    final result = await _call(
      'plugins.manage',
      spec.installParams,
      timeout: const Duration(minutes: 3),
    );
    _requireOk(result);
  }

  @override
  Future<void> enable(String key) async {
    final result = await _call('plugins.manage', {
      'action': 'toggle',
      'key': key,
      'enable': true,
    }, timeout: const Duration(minutes: 3));
    _requireOk(result);
  }

  void _requireOk(Map<String, dynamic> result) {
    if (result['ok'] == false) {
      throw StateError('${result['error'] ?? result['message'] ?? ''}');
    }
  }
}
