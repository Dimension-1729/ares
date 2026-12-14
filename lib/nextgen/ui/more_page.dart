// "More": archived chats, the raw config editor, the Models page and every
// classic Hermes Android feature Kyllene doesn't have (memory, projects,
// provider sign-in, Nous Portal, the full cron editor...), opened in place.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/free_models/free_models_entry.dart';
import '../../core/l10n/l10n.dart';
import '../../core/parked_automotive.dart';
import '../../core/models/hermes_project.dart';
import '../../core/models/session.dart';
import '../../core/render/contributions_page.dart';
import '../../core/render/render_scope.dart';
import '../../core/screens/assets_screen.dart';
import '../../core/screens/cron_screen.dart';
import '../../core/screens/files_screen.dart';
import '../../core/screens/fleet_screen.dart';
import '../../core/screens/memory_screen.dart';
import '../../core/screens/model_admin_screen.dart';
import '../../core/screens/nous_portal_screen.dart';
import '../../core/screens/open_router_screen.dart';
import '../../core/screens/parallel_workspace_entry.dart';
import '../../core/screens/projects_root_screen.dart';
import '../../core/screens/provider_oauth_screen.dart';
import '../../core/screens/provider_screen.dart';
import '../../core/screens/skills_screen.dart';
import '../../core/services/provider_oauth_flow_store.dart';
import '../../core/capabilities/capability_admin.dart';
import '../../core/capabilities/capability_pages.dart';
import '../../core/capabilities/discover_models.dart';
import '../../core/screens/workspace_profiles_screen.dart';
import '../../core/services/chat_assets_client.dart';
import '../../core/screens/workspace_workers_screen.dart';
import '../../core/screens/host_operations_screen.dart';
import '../../core/screens/kanban_board_screen.dart';
import '../../core/screens/bots_screen.dart';
import '../../core/screens/memory_graph_screen.dart';
import '../../core/screens/schedule_desk_screen.dart';
import '../../core/services/dashboard_api_client.dart';
import '../../core/services/remote_files_client.dart';
import '../data/model_capabilities.dart';
import '../theme/nextgen_theme.dart';
import 'cli_page.dart';
import 'discover_page.dart';
import 'host_browser_page.dart';
import 'server_plugins_page.dart';
import 'models_page.dart';
import 'nextgen_scope.dart';
import 'parallel_workspace_page.dart';
import 'projects_page.dart';
import 'scheduled_page.dart';
import 'session_housekeeping_page.dart';
import 'sessions_sidebar.dart';
import 'skate_game.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';

CapabilityAdmin _capabilityAdmin(BuildContext context) =>
    NgScope.of(context).gateway.capabilityAdmin();

const _providerUsageEntries = <(String, String)>[
  ('openai', 'OpenAI'),
  ('anthropic', 'Claude (Anthropic)'),
  ('deepseek', 'DeepSeek'),
];

/// Only currently rendered/gated entries enter the searchable catalogue.
/// Metadata and the original navigation action live together, so they cannot
/// drift into a second, less restricted search-only menu.
class _MoreEntry {
  const _MoreEntry({
    this.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.aliases = '',
    this.onTap,
  });
  final Key? key;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String aliases;
  final VoidCallback? onTap;

  bool matches(String query, String? section) {
    final words = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final text = '$title ${subtitle ?? ''} ${section ?? ''} $aliases'
        .toLowerCase();
    return words.every(text.contains);
  }

  Widget build(bool Function() ownerIsCurrent) => NgRow(
    key: key,
    icon: icon,
    title: title,
    subtitle: subtitle,
    onTap: onTap == null
        ? null
        : () {
            if (ownerIsCurrent()) onTap!();
          },
  );
}

class _MoreSection {
  const _MoreSection({this.title, required this.entries});
  final String? title;
  final List<_MoreEntry> entries;
}

class NgMorePage extends StatefulWidget {
  const NgMorePage({
    super.key,
    required this.onOpenSession,
    this.onNewProjectChat,
    this.onSessionsMutated,
    this.onOpenDashboard,
  });
  final ValueChanged<Session> onOpenSession;
  final ValueChanged<HermesProject>? onNewProjectChat;
  final VoidCallback? onSessionsMutated;

  @visibleForTesting
  final Future<void> Function(String url)? onOpenDashboard;

  @override
  State<NgMorePage> createState() => _NgMorePageState();
}

class _NgMorePageState extends State<NgMorePage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  String _query = '';

  void _setQuery(String value) {
    setState(() => _query = value);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clearSearch() {
    _search.clear();
    _setQuery('');
  }

  void _dismissSearch() {
    if (_query.isNotEmpty) {
      _clearSearch();
      _searchFocus.unfocus();
    } else if (_searchFocus.hasFocus) {
      _searchFocus.unfocus();
    } else {
      unawaited(Navigator.of(context).maybePop());
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = NgScope.of(context);
    return ParallelWorkspaceEntryHost(
      owner: scope.gateway,
      connection: scope.connection,
      workspace: (_) => NgParallelWorkspacePage(gateway: scope.gateway),
      home: (openParallel) => _menu(context, scope, openParallel),
    );
  }

  Widget _menu(BuildContext context, NgScope scope, VoidCallback openParallel) {
    final conn = scope.connection;
    final workers = WorkspaceWorkersScreen.capture(
      scope.gateway.workspace,
      conn.label,
    );
    void push(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    final sections = <_MoreSection>[
      _MoreSection(
        title: ngL.ng_chats,
        entries: [
          _MoreEntry(
            icon: Icons.archive_outlined,
            title: ngL.ng_archived_chats,
            onTap: () =>
                push(NgArchivedPage(onOpenSession: widget.onOpenSession)),
          ),
          _MoreEntry(
            icon: Icons.view_week_outlined,
            title: ngL.ng_release_more_parallel_workspace,
            subtitle: ngL.ng_release_more_parallel_workspace_subtitle,
            onTap: openParallel,
          ),
          // Same origin rule as the gateway terminal itself: a
          // plain-HTTP LAN gateway can never open a host shell.
          if (scope.gateway.workspace.canOpenHostTerminal)
            _MoreEntry(
              icon: Icons.terminal,
              title: ngL.ng_release_more_cli,
              subtitle: ngL.ng_release_more_cli_subtitle,
              onTap: () => push(NgCliPage(gateway: scope.gateway)),
            )
          else
            _MoreEntry(
              key: const ValueKey('ng-more-cli-unavailable'),
              icon: Icons.terminal,
              title: ngL.ng_release_more_cli,
              subtitle: ngL.ng_release_more_cli_insecure,
            ),
          _MoreEntry(
            icon: Icons.folder_outlined,
            title: ngL.ng_projects,
            subtitle: ngL.ng_chats_grouped_by_project_and_workspace,
            onTap: () => push(
              NgProjectsPage(
                onOpenSession: widget.onOpenSession,
                onNewProjectChat: widget.onNewProjectChat,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.folder_open_outlined,
            title: context.l10n.files,
            onTap: () =>
                FilesScreen.open(context, scope.gateway.createFilesClient()),
          ),
          _MoreEntry(
            icon: Icons.perm_media_outlined,
            title: context.l10n.assets,
            onTap: () => push(
              AssetsScreen(
                source: ChatAssetsClient(
                  dashboard: scope.gateway.dashboard,
                  profile: scope.gateway.profile,
                ),
                filesClient: (session) => scope.gateway.createFilesClient(
                  sessionId: session.id,
                  maxDownloadBytes: maxAttachmentDownloadBytes,
                ),
                onOpenSession: (session) {
                  if (!context.mounted ||
                      !identical(NgScope.of(context).gateway, scope.gateway)) {
                    return;
                  }
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  widget.onOpenSession(session);
                },
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.drive_file_move_outline,
            title: context.l10n.projects_root_title,
            subtitle: context.l10n.projects_root_more_subtitle,
            onTap: () => push(ProjectsRootScreen(connection: conn)),
          ),
          _MoreEntry(
            icon: Icons.extension_outlined,
            title: ngL.render_contributions,
            subtitle: ngL.ng_release_more_contributions_subtitle,
            onTap: () => push(
              ContributionsPage(
                scope: renderConnectionKey(scope.gateway.connection),
              ),
            ),
          ),
        ],
      ),
      _MoreSection(
        title: ngL.ng_agent,
        entries: [
          _MoreEntry(
            icon: Icons.people_outline,
            title: ngL.ng_release_more_gateway_fleet,
            onTap: () => push(
              FleetScreen(serving: scope.gateway.workspace, label: conn.label),
            ),
          ),
          _MoreEntry(
            icon: Icons.people_outline,
            title: ngL.ng_profiles,
            subtitle: ngL.ng_agent_gateway,
            onTap: () => push(
              WorkspaceProfilesScreen(
                nextGen: true,
                owner: scope.gateway.workspace,
                connection: conn,
                label: conn.label,
                route: scope.gateway.workspace.route(),
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.account_tree_outlined,
            title: ngL.workspace_workers,
            subtitle: ngL.ng_show_subagents,
            onTap: () => workers.open(context),
          ),
          _MoreEntry(
            icon: Icons.view_kanban_outlined,
            title: ngL.ng_more_kanban,
            subtitle: ngL.ng_more_kanban_subtitle,
            onTap: () => push(
              KanbanBoardScreen(
                owner: scope.gateway.workspace,
                route: scope.gateway.workspace.route(),
                connection: conn,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.pets_outlined,
            title: ngL.ng_agents,
            aliases: 'agents bots',
            subtitle: ngL.ng_more_bots_subtitle,
            onTap: () => push(
              BotsScreen(
                owner: scope.gateway.workspace,
                route: scope.gateway.workspace.route(),
                connection: conn,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.memory,
            title: ngL.ng_memory,
            subtitle: ngL.ng_what_hermes_remembers_about_you,
            onTap: () => push(MemoryScreen(connection: conn)),
          ),
          _MoreEntry(
            icon: Icons.hub_outlined,
            title: ngL.ng_release_more_memory_graph,
            subtitle: ngL.ng_release_more_memory_graph_subtitle,
            onTap: () => push(
              MemoryGraphScreen(
                owner: scope.gateway.workspace,
                route: scope.gateway.workspace.route(),
                connection: conn,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.auto_fix_high_outlined,
            title: ngL.ng_skills_library,
            subtitle: ngL.ng_browse_and_read_installed_skills,
            onTap: () => push(
              SkillsScreen(connection: conn, events: scope.gateway.events),
            ),
          ),
          _MoreEntry(
            icon: Icons.extension_outlined,
            title: ngL.ng_capabilities,
            aliases: 'plugins tools mcp settings',
            subtitle: ngL.ng_release_more_capabilities_subtitle,
            onTap: () => push(
              CapabilityAdminScreen(
                admin: _capabilityAdmin(context),
                events: scope.gateway.events,
                discoverOwner: DiscoverOwnerSnapshot.fromConnection(
                  scope.gateway.connection,
                  gatewayIdentity: scope.gateway,
                  profileOverride: scope.gateway.profile,
                ),
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.vpn_key_outlined,
            title: ngL.ng_release_more_browser_vault,
            subtitle: ngL.ng_release_more_browser_vault_subtitle,
            onTap: () =>
                push(BrowserVaultScreen(admin: _capabilityAdmin(context))),
          ),
          _MoreEntry(
            key: const ValueKey('ng-more-host-browser'),
            icon: Icons.public_outlined,
            title: ngL.ng_host_browser_title,
            subtitle: ngL.ng_host_browser_more_subtitle,
            onTap: () => push(const NgHostBrowserPage()),
          ),
          if (!isParkedAutomotive)
            _MoreEntry(
              key: const ValueKey('ng-more-discover'),
              icon: Icons.explore_outlined,
              title: ngL.ng_discover_title,
              aliases: 'discover plugins tools skills',
              subtitle: ngL.ng_discover_more_subtitle,
              onTap: () => push(const NgDiscoverPage()),
            ),
          _MoreEntry(
            key: const ValueKey('ng-more-server-plugins'),
            icon: Icons.extension_outlined,
            title: ngL.ng_server_plugins_title,
            aliases: 'plugins settings',
            subtitle: ngL.ng_server_plugins_more_subtitle,
            onTap: () => push(const NgServerPluginsPage()),
          ),
          _MoreEntry(
            icon: Icons.admin_panel_settings_outlined,
            title: ngL.ng_release_more_agent_policy,
            aliases: 'settings permissions policy',
            subtitle: ngL.ng_release_more_agent_policy_subtitle,
            onTap: () =>
                push(AgentPolicyScreen(admin: _capabilityAdmin(context))),
          ),
          _MoreEntry(
            icon: Icons.event_repeat,
            title: ngL.ng_cron_editor,
            subtitle: ngL.ng_edit_schedules_prompts_and_delivery,
            onTap: () => push(
              CronScreen(
                connection: conn,
                events: scope.gateway.events,
                onOpenSession: (session) {
                  if (!context.mounted ||
                      !identical(NgScope.of(context).gateway, scope.gateway)) {
                    return;
                  }
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  widget.onOpenSession(session);
                },
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.event_note_outlined,
            title: ngL.ng_release_more_schedules,
            subtitle: ngL.ng_release_more_schedules_subtitle,
            onTap: () => push(
              ScheduleDeskScreen(
                owner: scope.gateway.workspace,
                route: scope.gateway.workspace.route(),
                connection: conn,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.monitor_heart_outlined,
            title: ngL.host,
            subtitle: ngL.ng_release_more_host_subtitle,
            onTap: () => push(
              HostOperationsScreen(
                owner: scope.gateway.workspace,
                route: scope.gateway.workspace.route(),
                connection: conn,
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.code,
            title: ngL.ng_config_file,
            aliases: 'settings configuration yaml',
            subtitle: ngL.ng_edit_config_yaml_on_the_gateway,
            onTap: () => push(const NgConfigPage()),
          ),
        ],
      ),
      _MoreSection(
        title: ngL.ng_models_and_providers,
        entries: [
          _MoreEntry(
            icon: Icons.tune,
            title: ngL.ng_model_management,
            subtitle: ngL.ng_default_fallback_and_auxiliary_models,
            onTap: () => push(
              NgModelsPage(connection: conn, client: scope.gateway.dashboard),
            ),
          ),
          _MoreEntry(
            key: const ValueKey('ng-more-free-models'),
            icon: Icons.auto_awesome_outlined,
            title: ngL.ng_free_models_title,
            aliases: 'free models',
            subtitle: ngL.ng_free_models_subtitle,
            onTap: () => unawaited(openFreeModelsPage(context)),
          ),
          _MoreEntry(
            icon: Icons.key_outlined,
            title: ngL.ng_provider_sign_in,
            subtitle: ngL.ng_connect_provider_accounts_with_oauth,
            onTap: () => push(
              ProviderOAuthScreen(
                connection: conn,
                dashboardClient: scope.gateway.dashboard,
                flowStore: ProviderOAuthFlowStore(scope.prefs),
                onProviderChanged: () {
                  unawaited(
                    NgModelCapabilities.of(
                      scope.gateway.dashboard,
                    ).invalidate(),
                  );
                },
              ),
            ),
          ),
          _MoreEntry(
            icon: Icons.account_balance_wallet_outlined,
            title: ngL.ng_nous_portal,
            subtitle: ngL.ng_subscription_credits_and_usage,
            onTap: () => push(NousPortalScreen(connection: conn)),
          ),
          _MoreEntry(
            icon: Icons.key_outlined,
            title: ngL.ng_release_more_providers_routes,
            subtitle: ngL.ng_release_more_providers_routes_subtitle,
            onTap: () {
              final socket = scope.gateway.socket;
              push(
                ModelAdminScreen(
                  connection: conn,
                  dashboard: scope.gateway.dashboard,
                  rpc: socket != null && socket.isConnected
                      ? (method, params) => socket.send(
                          method,
                          params,
                          timeout: method == 'billing.step_up'
                              ? const Duration(minutes: 6)
                              : const Duration(seconds: 30),
                        )
                      : null,
                  events: scope.gateway.events,
                ),
              );
            },
          ),
          _MoreEntry(
            icon: Icons.payments_outlined,
            title: ngL.ng_release_more_credits_plans,
            subtitle: ngL.ng_release_more_credits_plans_subtitle,
            onTap: () {
              final socket = scope.gateway.socket;
              push(
                ModelAdminScreen(
                  connection: conn,
                  dashboard: scope.gateway.dashboard,
                  initialSection: ModelAdminSection.billing,
                  rpc: socket != null && socket.isConnected
                      ? (method, params) => socket.send(
                          method,
                          params,
                          timeout: method == 'billing.step_up'
                              ? const Duration(minutes: 6)
                              : const Duration(seconds: 30),
                        )
                      : null,
                  events: scope.gateway.events,
                ),
              );
            },
          ),
          _MoreEntry(
            key: const ValueKey('ng-more-provider-openrouter'),
            icon: Icons.public,
            title: 'OpenRouter',
            subtitle: context.l10n.provider_usage,
            onTap: () => push(
              OpenRouterScreen(
                connection: conn,
                dashboardClient: scope.gateway.dashboard,
              ),
            ),
          ),
          for (final (providerId, title) in _providerUsageEntries)
            _MoreEntry(
              key: ValueKey('ng-more-provider-$providerId'),
              icon: Icons.public,
              title: title,
              subtitle: context.l10n.provider_usage,
              onTap: () => push(
                ProviderScreen(
                  connection: conn,
                  providerId: providerId,
                  title: title,
                  dashboardClient: scope.gateway.dashboard,
                ),
              ),
            ),
        ],
      ),
      _MoreSection(
        title: context.l10n.system,
        entries: [
          _MoreEntry(
            key: const ValueKey('ng-more-session-housekeeping'),
            icon: Icons.cleaning_services_outlined,
            title: ngL.ng_h1se_hk_title,
            subtitle: ngL.ng_h1se_hk_subtitle,
            onTap: () => push(
              NgSessionHousekeepingPage(
                onSessionsMutated: widget.onSessionsMutated,
              ),
            ),
          ),
          _MoreEntry(
            key: const Key('ng-more-open-dashboard'),
            icon: Icons.open_in_new,
            title: context.l10n.open_the_hermes_dashboard,
            subtitle: context
                .l10n
                .everything_not_yet_native_in_the_authenticated_web_dashboard,
            onTap: () => unawaited(
              _openDashboard(context, scope.gateway.dashboard.baseUrl),
            ),
          ),
        ],
      ),
      _MoreSection(
        entries: [
          _MoreEntry(
            key: const ValueKey('ng-more-skate'),
            icon: Icons.skateboarding,
            title: ngL.ng_skate,
            subtitle: ngL.ng_skate_subtitle,
            onTap: () => unawaited(openSkateFromMenu(context)),
          ),
        ],
      ),
    ];
    final visible = <_MoreSection>[
      for (final section in sections)
        if (section.entries.any(
          (entry) => entry.matches(_query, section.title),
        ))
          _MoreSection(
            title: section.title,
            entries: [
              for (final entry in section.entries)
                if (entry.matches(_query, section.title)) entry,
            ],
          ),
    ];
    final owner = scope.gateway;
    final profile = owner.profile;
    bool ownerIsCurrent() =>
        context.mounted &&
        identical(NgScope.of(context).gateway, owner) &&
        owner.profile == profile;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _dismissSearch,
      },
      child: PopScope(
        canPop: _query.trim().isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _clearSearch();
        },
        child: NgPage(
          title: ngL.ng_more,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  key: const ValueKey('ng-more-search'),
                  controller: _search,
                  focusNode: _searchFocus,
                  onChanged: _setQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: ngL.ng_more_search,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('ng-more-search-clear'),
                            tooltip: ngL.clear_search,
                            icon: const Icon(Icons.clear),
                            onPressed: _clearSearch,
                          ),
                  ),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? NgEmpty(
                        key: const ValueKey('ng-more-search-empty'),
                        icon: Icons.search_off,
                        title: ngL.ng_more_search_empty,
                        action: TextButton(
                          onPressed: _clearSearch,
                          child: Text(ngL.clear_search),
                        ),
                      )
                    : ListView.builder(
                        key: const ValueKey('ng-more-list'),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final section = visible[index];
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (section.title case final title?)
                                NgSectionLabel(title)
                              else
                                const SizedBox(height: 12),
                              NgCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                child: Column(
                                  children: [
                                    for (final entry in section.entries)
                                      entry.build(ownerIsCurrent),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDashboard(BuildContext context, String url) async {
    final launcher = widget.onOpenDashboard;
    if (launcher != null) {
      await launcher(url);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ngToast(context, context.l10n.could_not_open_the_hermes_dashboard);
    }
  }
}

class NgArchivedPage extends StatefulWidget {
  const NgArchivedPage({super.key, required this.onOpenSession});
  final ValueChanged<Session> onOpenSession;

  @override
  State<NgArchivedPage> createState() => _NgArchivedPageState();
}

class _NgArchivedPageState extends State<NgArchivedPage> {
  List<Session>? _sessions;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final g = NgScope.of(context).gateway;
    try {
      final rows = await g.dashboard.getArchivedSessions(
        maxPages: 5,
        gatewayProfile: g.profile,
      );
      if (mounted) setState(() => _sessions = rows);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _restore(Session s) async {
    try {
      await NgScope.of(
        context,
      ).gateway.api.setSessionArchived(sessionId: s.id, archived: false);
      if (!mounted) return;
      setState(() => _sessions?.removeWhere((x) => x.id == s.id));
      ngToast(context, ngL.ng_restored);
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final rows = _sessions;
    return NgPage(
      title: ngL.ng_archived,
      body: _error != null
          ? NgEmpty(
              icon: Icons.cloud_off,
              title: ngL.ng_couldn_t_load_archived_chats,
              body: _error,
            )
          : rows == null
          ? const Center(child: CircularProgressIndicator())
          : rows.isEmpty
          ? NgEmpty(
              icon: Icons.archive_outlined,
              title: ngL.ng_nothing_archived,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final s = rows[i];
                return NgRow(
                  icon: Icons.chat_bubble_outline,
                  title: ngSessionTitle(s),
                  subtitle: ngWhen(ngSessionTime(s)),
                  trailing: TextButton(
                    onPressed: () => _restore(s),
                    child: Text(
                      ngL.ng_restore,
                      style: TextStyle(color: c.accentText),
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    widget.onOpenSession(s);
                  },
                );
              },
            ),
    );
  }
}

class NgConfigPage extends StatefulWidget {
  const NgConfigPage({super.key});

  @override
  State<NgConfigPage> createState() => _NgConfigPageState();
}

class _NgConfigPageState extends State<NgConfigPage> {
  final _text = TextEditingController();
  String? _path;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  String _original = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Map<String, String>? _query() {
    final p = NgScope.of(context).gateway.profile;
    return p == null ? null : {'profile': p};
  }

  Future<void> _load() async {
    try {
      final res = await NgScope.of(context).gateway.dashboard.apiRequest(
        'GET',
        'config/raw',
        queryParameters: _query(),
      );
      if (res.statusCode != 200) {
        throw DashboardRequestException(
          res.statusCode,
          dashboardErrorMessage(res),
        );
      }
      final data = jsonDecode(res.body) as Map;
      _original = '${data['yaml'] ?? ''}';
      _text.text = _original;
      _path = data['path']?.toString();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await NgScope.of(context).gateway.dashboard.apiRequest(
        'PUT',
        'config/raw',
        queryParameters: _query(),
        body: {'yaml_text': _text.text},
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw DashboardRequestException(
          res.statusCode,
          dashboardErrorMessage(res),
        );
      }
      _original = _text.text;
      if (mounted) ngToast(context, ngL.ng_saved_new_chats_use_it);
    } catch (e) {
      if (mounted) ngToast(context, ngL.ng_couldn_t_save(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return NgPage(
      title: ngL.ng_config_file,
      actions: [
        TextButton(
          onPressed: _loading || _saving || _error != null ? null : _save,
          child: Text(_saving ? ngL.ng_saving : ngL.ng_save),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? NgEmpty(
              icon: Icons.code_off,
              title: ngL.ng_couldn_t_load,
              body: _error,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_path != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      _path!,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    decoration: BoxDecoration(
                      color: c.well,
                      borderRadius: BorderRadius.circular(NgRadii.md),
                      border: Border.all(color: c.stroke),
                    ),
                    child: TextField(
                      controller: _text,
                      expands: true,
                      maxLines: null,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.multiline,
                      style: NgType.code.copyWith(color: c.text),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
