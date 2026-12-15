import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/nextgen_scope.dart';
import '../free_models/free_models_entry.dart';
import '../l10n/l10n.dart';
import '../parked_automotive.dart';
import '../widgets/markdown_file_preview.dart';
import '../services/live_change_refresher.dart';
import '../services/ws_client.dart';
import 'capability_admin.dart';
import 'discover_models.dart';
import 'discover_view.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultLaunchExternalUrl(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Pushes [page] and runs [release] when the route is gone.
///
/// A Classic capability page opened without a shared gateway owns a REST
/// dashboard client. That client is [release]d here, including when the push
/// fails, and a shared gateway client is left open by passing null.
Future<void> pushAndRelease(
  BuildContext context,
  Widget page,
  void Function()? release,
) {
  return Navigator.of(
    context,
  ).push<void>(MaterialPageRoute<void>(builder: (_) => page)).whenComplete(() {
    release?.call();
  });
}

class CapabilityAdminScreen extends StatefulWidget {
  const CapabilityAdminScreen({
    required this.admin,
    this.events,
    this.launchExternalUrl,
    this.oauthPollInterval = const Duration(seconds: 1),
    this.initialTabIndex = 0,
    this.discoverOwner,
    this.discoverPublicPluginFeedFetcher,
    this.onOpenHost,
    this.automotiveOverride,
    super.key,
  });

  final CapabilityAdmin admin;
  final Stream<StreamEvent>? events;
  final ExternalUrlLauncher? launchExternalUrl;
  final Duration oauthPollInterval;
  final int initialTabIndex;
  final DiscoverOwnerSnapshot? discoverOwner;
  final DiscoverPublicPluginFeedFetcher? discoverPublicPluginFeedFetcher;
  final VoidCallback? onOpenHost;

  @visibleForTesting
  final bool? automotiveOverride;

  @override
  State<CapabilityAdminScreen> createState() => _CapabilityAdminScreenState();
}

class _CapabilityAdminScreenState extends State<CapabilityAdminScreen> {
  @override
  Widget build(BuildContext context) {
    final showDiscover = !(widget.automotiveOverride ?? isParkedAutomotive);
    return DefaultTabController(
      length: showDiscover ? 5 : 4,
      initialIndex: widget.initialTabIndex.clamp(0, showDiscover ? 4 : 3),
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.sharedL10n.rel_ops_cap_capabilities),
          actions: [
            if (NgScope.maybeOf(context) != null &&
                !(widget.automotiveOverride ?? isParkedAutomotive))
              IconButton(
                key: const ValueKey('cap-open-free-models'),
                tooltip: context.sharedL10n.ng_free_models_title,
                icon: const Icon(Icons.auto_awesome_outlined),
                onPressed: () => unawaited(openFreeModelsPage(context)),
              ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: context.sharedL10n.skills),
              Tab(text: context.sharedL10n.rel_ops_cap_plugins),
              Tab(text: context.sharedL10n.rel_ops_cap_connectors),
              Tab(text: context.sharedL10n.rel_ops_cap_backends),
              if (showDiscover)
                Tab(
                  key: const Key('cap-tab-discover'),
                  text: context.sharedL10n.ng_discover_title,
                ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _SkillsTab(admin: widget.admin, events: widget.events),
            _PluginsTab(admin: widget.admin),
            _ConnectorsTab(
              admin: widget.admin,
              launchExternalUrl:
                  widget.launchExternalUrl ?? _defaultLaunchExternalUrl,
              oauthPollInterval: widget.oauthPollInterval,
            ),
            _BackendsTab(admin: widget.admin),
            if (showDiscover)
              DiscoverCatalogueView(
                admin: widget.admin,
                owner: widget.discoverOwner,
                publicPluginFeedFetcher: widget.discoverPublicPluginFeedFetcher,
                onOpenHost: widget.onOpenHost,
              ),
          ],
        ),
      ),
    );
  }
}

class BrowserVaultScreen extends StatefulWidget {
  const BrowserVaultScreen({required this.admin, super.key});

  final CapabilityAdmin admin;

  @override
  State<BrowserVaultScreen> createState() => _BrowserVaultScreenState();
}

class AgentPolicyScreen extends StatefulWidget {
  const AgentPolicyScreen({required this.admin, super.key});

  final CapabilityAdmin admin;

  @override
  State<AgentPolicyScreen> createState() => _AgentPolicyScreenState();
}

class _SkillsTab extends StatefulWidget {
  const _SkillsTab({required this.admin, this.events});

  final CapabilityAdmin admin;
  final Stream<StreamEvent>? events;

  @override
  State<_SkillsTab> createState() => _SkillsTabState();
}

class _SkillsTabState extends State<_SkillsTab> with WidgetsBindingObserver {
  final _identifier = TextEditingController();
  final _searchQuery = TextEditingController();
  List<SkillRecord> _skills = const [];
  List<SkillHubEntry> _officialSkills = const [];
  SkillHubSourcesCatalog? _sourcesCatalog;
  List<SkillHubEntry> _searchResults = const [];
  List<String> _searchTimedOut = const [];
  List<SkillHubUpdate>? _updates;
  String _selectedSource = 'all';
  String _hubTab = 'official';
  bool _hasSearched = false;
  bool _searching = false;
  bool _checkingUpdates = false;
  bool _officialSupported = true;
  bool _sourcesSupported = true;
  bool _searchSupported = true;
  bool _previewSupported = true;
  bool _updatesSupported = true;
  bool _createSupported = true;
  String? _error;
  bool _loading = true;
  StreamSubscription<StreamEvent>? _eventsSub;
  LiveChangeRefresher? _refresher;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _identifier.addListener(_onIdentifier);
    _refresher = LiveChangeRefresher(
      refresh: _load,
      isVisible: () => isWidgetRouteVisible(
        context,
        mounted: mounted,
        appActive: _appActive,
      ),
    );
    _eventsSub = widget.events?.listen((event) {
      if (event.type == 'skills.changed') _refresher?.notify();
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant _SkillsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events) {
      unawaited(_eventsSub?.cancel());
      _eventsSub = widget.events?.listen((event) {
        if (event.type == 'skills.changed') _refresher?.notify();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) _refresher?.cancelPending();
  }

  void _onIdentifier() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_eventsSub?.cancel());
    _refresher?.dispose();
    _identifier.removeListener(_onIdentifier);
    _identifier.dispose();
    _searchQuery.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final skills = await widget.admin.skills();
      if (!mounted) return;
      setState(() {
        _skills = skills;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _capabilityError(context, error);
        _loading = false;
      });
    }
    await _loadHubCatalogue();
  }

  Future<void> _loadHubCatalogue() async {
    if (_officialSupported) {
      try {
        final official = await widget.admin.officialHubSkills();
        if (!mounted) return;
        setState(() => _officialSkills = official);
      } on CapabilityException catch (error) {
        if (!mounted) return;
        if (error.notSupported) {
          setState(() {
            _officialSupported = false;
            if (_hubTab == 'official') _hubTab = 'search';
          });
        }
      } catch (_) {
        // Non-fatal hub catalogue fetch; installed skills stay usable.
      }
    }
    if (_sourcesSupported) {
      try {
        final catalog = await widget.admin.skillHubSources();
        if (!mounted) return;
        setState(() {
          _sourcesCatalog = catalog;
          final validIds = {'all', for (final src in catalog.sources) src.id};
          if (!validIds.contains(_selectedSource)) {
            _selectedSource = 'all';
          }
        });
      } on CapabilityException catch (error) {
        if (!mounted) return;
        if (error.notSupported) {
          setState(() => _sourcesSupported = false);
        }
      } catch (_) {
        // Non-fatal hub source fetch; installed skills stay usable.
      }
    }
  }

  Future<void> _checkUpdates() async {
    if (_checkingUpdates || !_updatesSupported) return;
    setState(() {
      _checkingUpdates = true;
      _error = null;
    });
    try {
      final updates = await widget.admin.skillHubUpdates();
      if (!mounted) return;
      setState(() {
        _updates = updates;
        _checkingUpdates = false;
      });
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        setState(() {
          _checkingUpdates = false;
          _updatesSupported = false;
          _updates = null;
        });
        return;
      }
      setState(() {
        _checkingUpdates = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checkingUpdates = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Future<void> _searchHub() async {
    final query = _searchQuery.text.trim();
    if (query.isEmpty || _searching || !_searchSupported) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await widget.admin.searchSkillsHub(
        query,
        source: _selectedSource,
      );
      if (!mounted) return;
      setState(() {
        _searching = false;
        _hasSearched = true;
        _searchResults = results.results;
        _searchTimedOut = results.timedOut;
      });
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        setState(() {
          _searching = false;
          _searchSupported = false;
        });
        return;
      }
      setState(() {
        _searching = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Future<void> _createSkill() async {
    final outcome = await Navigator.of(context).push<_SkillCreateOutcome>(
      MaterialPageRoute<_SkillCreateOutcome>(
        builder: (context) => _CreateSkillPage(admin: widget.admin),
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome == _SkillCreateOutcome.unsupported) {
      setState(() => _createSupported = false);
      return;
    }
    if (outcome == _SkillCreateOutcome.created) {
      await _load();
    }
  }

  Future<void> _previewSkill(
    String identifier, {
    required bool alreadyInstalled,
  }) async {
    final outcome = await showDialog<_SkillPreviewOutcome>(
      context: context,
      builder: (context) => _SkillHubPreviewDialog(
        admin: widget.admin,
        identifier: identifier,
        alreadyInstalled: alreadyInstalled,
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome == _SkillPreviewOutcome.unsupported) {
      setState(() => _previewSupported = false);
      return;
    }
    if (outcome == _SkillPreviewOutcome.install) {
      await _install(identifier: identifier);
    }
  }

  Future<void> _uninstallHub(SkillRecord skill) async {
    final l10n = context.sharedL10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.ng_h1ad_hub_uninstall_title(skill.name)),
        content: SingleChildScrollView(
          child: Text(l10n.ng_h1ad_hub_uninstall_body(skill.name)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-uninstall-skill'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ng_h1ad_hub_uninstall),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(widget.admin.uninstallHubSkill(skill.name));
    }
  }

  Future<void> _run(Future<void> action) async {
    try {
      await action;
      if (mounted) await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _install({String? identifier}) async {
    final requested = (identifier ?? _identifier.text).trim();
    try {
      final result = await widget.admin.installHubSkill(requested);
      if (!mounted) return;
      if (!result.installed) {
        final verdict = _capabilityValue(context, result.scan.verdict);
        final detail = result.scan.findings.join('; ');
        if (result.scan.caution && _identifier.text.trim() != requested) {
          _identifier.text = requested;
        }
        setState(() {
          _error = result.scan.blocked
              ? context.sharedL10n.rel_ops_cap_install_blocked(verdict, detail)
              : result.scan.caution
              ? context.sharedL10n.ng_discover_skill_caution_unavailable(
                  'hermes skills install $requested --force',
                )
              : context.sharedL10n.rel_ops_cap_install_unconfirmed(requested);
        });
        return;
      }
      _identifier.clear();
      setState(() {
        _error = null;
      });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _edit(SkillRecord skill) async {
    final content = await widget.admin.learningContent(skill.name);
    if (!mounted) return;
    final controller = TextEditingController(text: content);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.sharedL10n.rel_ops_cap_edit_skill(skill.name)),
        content: TextField(
          controller: controller,
          key: const Key('skill-editor'),
          maxLines: 8,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.sharedL10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.sharedL10n.rel_ops_cap_save_skill),
          ),
        ],
      ),
    );
    final next = controller.text;
    controller.dispose();
    if (saved == true) {
      await _run(widget.admin.saveLearningContent(skill.name, next));
    }
  }

  Future<void> _archive(SkillRecord skill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.sharedL10n.rel_ops_cap_archive_skill(skill.name)),
        content: Text(
          context.sharedL10n.rel_ops_cap_archive_explanation(
            'hermes curator restore',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.sharedL10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-archive'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.sharedL10n.rel_ops_cap_archive),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(widget.admin.archiveSkill(skill.name));
    }
  }

  Widget _buildHubEntryCard(BuildContext context, SkillHubEntry entry) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final badges = <String>[
      if (entry.category != null && entry.category!.isNotEmpty) entry.category!,
      if (entry.source.isNotEmpty) entry.source,
      if (entry.trustLevel.isNotEmpty) entry.trustLevel,
    ];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.name, style: NgType.label.copyWith(color: c.text)),
          if (entry.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              entry.description,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final badge in badges)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(NgRadii.xs),
                      border: Border.all(color: c.stroke),
                    ),
                    child: Text(
                      badge,
                      style: NgType.caption.copyWith(color: c.text3),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_previewSupported)
                TextButton(
                  key: Key('hub-preview-${entry.identifier}'),
                  onPressed: () => _previewSkill(
                    entry.identifier,
                    alreadyInstalled: entry.installed,
                  ),
                  child: Text(l10n.ng_h1ad_hub_preview),
                ),
              if (entry.installed)
                Text(
                  l10n.ng_h1ad_hub_installed,
                  style: NgType.caption.copyWith(color: c.success),
                )
              else
                TextButton(
                  key: Key('hub-install-${entry.identifier}'),
                  onPressed: () => _install(identifier: entry.identifier),
                  child: Text(l10n.rel_ops_cap_install),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUpdatesSection(BuildContext context) {
    final updates = _updates;
    if (updates == null) return const SizedBox.shrink();
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    if (updates.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          l10n.ng_h1ad_hub_no_updates,
          key: const Key('hub-updates-empty'),
          style: NgType.bodySmall.copyWith(color: c.text3),
        ),
      );
    }
    return Container(
      key: const Key('hub-updates-list'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ng_h1ad_hub_updates_available(updates.length),
            style: NgType.label.copyWith(color: c.warning),
          ),
          const SizedBox(height: 6),
          for (final update in updates)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                update.source.isNotEmpty
                    ? '${update.name} (${update.source})'
                    : update.name,
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSkillsHubSection(BuildContext context) {
    final canSearch = _sourcesSupported && _searchSupported;
    if (!_officialSupported && !canSearch) return const SizedBox.shrink();
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final activeTab = _hubTab == 'official' && _officialSupported
        ? 'official'
        : canSearch
        ? 'search'
        : 'official';
    final sources = _sourcesCatalog?.sources ?? const <SkillHubSource>[];
    final featured = _sourcesCatalog?.featured ?? const <SkillHubEntry>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          l10n.ng_h1ad_hub_section_title,
          style: NgType.heading.copyWith(color: c.text),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (_officialSupported)
              ChoiceChip(
                key: const Key('hub-tab-official'),
                label: Text(l10n.ng_h1ad_hub_tab_official),
                selected: activeTab == 'official',
                onSelected: (_) => setState(() => _hubTab = 'official'),
              ),
            if (canSearch)
              ChoiceChip(
                key: const Key('hub-tab-search'),
                label: Text(l10n.ng_h1ad_hub_tab_search),
                selected: activeTab == 'search',
                onSelected: (_) => setState(() => _hubTab = 'search'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (activeTab == 'official') ...[
          if (_officialSkills.isEmpty)
            Text(
              l10n.ng_h1ad_hub_empty_official,
              style: NgType.bodySmall.copyWith(color: c.text3),
            )
          else
            for (final entry in _officialSkills)
              _buildHubEntryCard(context, entry),
        ] else ...[
          if (sources.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              key: ValueKey('hub-source-filter-$_selectedSource'),
              initialValue: _selectedSource,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.ng_h1ad_hub_source_label,
              ),
              items: [
                DropdownMenuItem(
                  value: 'all',
                  child: Text(l10n.ng_h1ad_hub_source_all),
                ),
                for (final src in sources)
                  DropdownMenuItem(
                    value: src.id,
                    child: Text(
                      src.rateLimited
                          ? l10n.ng_h1ad_hub_source_rate_limited(src.label)
                          : src.label,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _selectedSource = value);
              },
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            key: const Key('hub-search-query'),
            controller: _searchQuery,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchHub(),
            decoration: InputDecoration(
              labelText: l10n.ng_h1ad_hub_search_label,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('hub-search-submit'),
              onPressed: _searching ? null : _searchHub,
              child: Text(l10n.ng_h1ad_hub_search_button),
            ),
          ),
          if (_searching) const LinearProgressIndicator(),
          if (_searchTimedOut.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                l10n.ng_h1ad_hub_timed_out(_searchTimedOut.join(', ')),
                key: const Key('hub-search-timeout'),
                style: NgType.caption.copyWith(color: c.warning),
              ),
            ),
          if (_hasSearched) ...[
            if (_searchResults.isEmpty)
              Text(
                l10n.ng_h1ad_hub_no_results,
                key: const Key('hub-search-empty'),
                style: NgType.bodySmall.copyWith(color: c.text3),
              )
            else
              for (final entry in _searchResults)
                _buildHubEntryCard(context, entry),
          ] else if (featured.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ng_h1ad_hub_featured,
              style: NgType.label.copyWith(color: c.text2),
            ),
            for (final entry in featured) _buildHubEntryCard(context, entry),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final updatableNames = {
      for (final update in _updates ?? const <SkillHubUpdate>[]) update.name,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) Text(_error!, key: const Key('capability-error')),
        TextField(
          key: const Key('hub-identifier'),
          controller: _identifier,
          decoration: InputDecoration(
            labelText: l10n.rel_ops_cap_hub_identifier,
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            if (_createSupported)
              TextButton(
                key: const Key('skill-create-open'),
                onPressed: _createSkill,
                child: Text(l10n.ng_h1ad_skill_new),
              ),
            TextButton(
              key: const Key('hub-install'),
              onPressed: () => _install(),
              child: Text(l10n.rel_ops_cap_install),
            ),
            if (_previewSupported && _identifier.text.trim().isNotEmpty)
              TextButton(
                key: const Key('hub-identifier-preview'),
                onPressed: () => _previewSkill(
                  _identifier.text.trim(),
                  alreadyInstalled: false,
                ),
                child: Text(l10n.ng_h1ad_hub_preview),
              ),
            if (_updatesSupported)
              TextButton(
                key: const Key('skill-check-updates'),
                onPressed: _checkingUpdates ? null : _checkUpdates,
                child: Text(
                  _checkingUpdates
                      ? l10n.ng_h1ad_hub_checking_updates
                      : l10n.ng_h1ad_hub_check_updates,
                ),
              ),
            TextButton(
              key: const Key('skill-update-all'),
              onPressed: () => _run(widget.admin.updateHubSkills()),
              child: Text(l10n.rel_ops_cap_update_all),
            ),
            if (!isParkedAutomotive)
              TextButton.icon(
                key: const Key('skills-open-discover'),
                onPressed: () =>
                    DefaultTabController.maybeOf(context)?.animateTo(4),
                icon: const Icon(Icons.explore_outlined, size: 16),
                label: Text(l10n.ng_discover_title),
              ),
          ],
        ),
        if (_checkingUpdates) const LinearProgressIndicator(),
        _buildUpdatesSection(context),
        if (_loading) const LinearProgressIndicator(),
        for (final skill in _skills)
          ListTile(
            title: Text(skill.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (skill.description.isNotEmpty) Text(skill.description),
                if (updatableNames.contains(skill.name))
                  Text(
                    l10n.ng_h1ad_hub_update_badge,
                    style: NgType.caption.copyWith(color: c.warning),
                  ),
              ],
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                Switch(
                  key: Key('skill-enable-${skill.name}'),
                  value: skill.enabled,
                  onChanged: (enabled) =>
                      _run(widget.admin.setSkillEnabled(skill.name, enabled)),
                ),
                IconButton(
                  key: Key('skill-lock-${skill.name}'),
                  tooltip: skill.locked
                      ? l10n.rel_ops_cap_unlock
                      : l10n.rel_ops_cap_lock,
                  onPressed: () => _run(
                    widget.admin.setSkillLocked(skill.name, !skill.locked),
                  ),
                  icon: Icon(skill.locked ? Icons.lock : Icons.lock_open),
                ),
                if (skill.editable) ...[
                  IconButton(
                    key: Key('skill-edit-${skill.name}'),
                    tooltip: l10n.edit,
                    onPressed: () => _edit(skill),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    key: Key('skill-archive-${skill.name}'),
                    tooltip: l10n.rel_ops_cap_archive,
                    onPressed: () => _archive(skill),
                    icon: const Icon(Icons.archive_outlined),
                  ),
                ],
                if (skill.provenance == 'hub')
                  IconButton(
                    key: Key('skill-uninstall-${skill.name}'),
                    tooltip: l10n.ng_h1ad_hub_uninstall,
                    onPressed: () => _uninstallHub(skill),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
          ),
        _buildSkillsHubSection(context),
      ],
    );
  }
}

enum _SkillPreviewOutcome { close, install, unsupported }

enum _SkillCreateOutcome { created, cancelled, unsupported }

class _CreateSkillPage extends StatefulWidget {
  const _CreateSkillPage({required this.admin});

  final CapabilityAdmin admin;

  @override
  State<_CreateSkillPage> createState() => _CreateSkillPageState();
}

class _CreateSkillPageState extends State<_CreateSkillPage> {
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _body = TextEditingController();

  String? _nameError;
  String? _categoryError;
  String? _descriptionError;
  String? _bodyError;
  String? _generalError;
  bool _creating = false;

  bool get _dirty =>
      _name.text.isNotEmpty ||
      _category.text.isNotEmpty ||
      _description.text.isNotEmpty ||
      _body.text.isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _description.dispose();
    _body.dispose();
    super.dispose();
  }

  String _failureMessage(BuildContext context, CapabilityFailure reason) =>
      _capabilityError(context, CapabilityException.reason(reason));

  Future<void> _submit() async {
    if (_creating) return;
    final nameFailure = validateSkillName(_name.text);
    final categoryFailure = validateSkillCategory(_category.text);
    final descFailure = validateSkillDescription(_description.text);
    final builtContent = buildSkillMarkdown(
      name: _name.text,
      description: _description.text,
      body: _body.text,
    );
    final bodyFailure = validateSkillBody(
      _body.text,
      builtContent: builtContent,
    );

    if (nameFailure != null ||
        categoryFailure != null ||
        descFailure != null ||
        bodyFailure != null) {
      setState(() {
        _nameError = nameFailure == null
            ? null
            : _failureMessage(context, nameFailure);
        _categoryError = categoryFailure == null
            ? null
            : _failureMessage(context, categoryFailure);
        _descriptionError = descFailure == null
            ? null
            : _failureMessage(context, descFailure);
        _bodyError = bodyFailure == null
            ? null
            : _failureMessage(context, bodyFailure);
        _generalError = null;
      });
      return;
    }

    setState(() {
      _creating = true;
      _nameError = null;
      _categoryError = null;
      _descriptionError = null;
      _bodyError = null;
      _generalError = null;
    });

    try {
      await widget.admin.createSkill(
        name: _name.text,
        category: _category.text,
        description: _description.text,
        body: _body.text,
      );
      if (!mounted) return;
      Navigator.pop(context, _SkillCreateOutcome.created);
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _SkillCreateOutcome.unsupported);
        return;
      }
      final message = _capabilityError(context, error);
      final target = classifySkillServerError(message);
      setState(() {
        _creating = false;
        _nameError = target == SkillFormField.name ? message : null;
        _categoryError = target == SkillFormField.category ? message : null;
        _descriptionError = target == SkillFormField.description
            ? message
            : null;
        _bodyError = target == SkillFormField.body ? message : null;
        _generalError = target == SkillFormField.general ? message : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _generalError = _capabilityError(context, error);
      });
    }
  }

  Future<void> _handleCancel() async {
    if (_creating) return;
    if (!_dirty) {
      Navigator.pop(context, _SkillCreateOutcome.cancelled);
      return;
    }
    await _confirmDiscard();
  }

  Future<void> _confirmDiscard() async {
    final l10n = context.sharedL10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.ng_h1ad_skill_discard_title),
        content: SingleChildScrollView(
          child: Text(l10n.ng_h1ad_skill_discard_body),
        ),
        actions: [
          TextButton(
            key: const Key('skill-create-keep-editing'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.ng_h1ad_mcp_config_keep_editing),
          ),
          TextButton(
            key: const Key('skill-create-confirm-discard'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ng_h1ad_mcp_config_discard),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.pop(context, _SkillCreateOutcome.cancelled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return PopScope(
      canPop: !_dirty || _creating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_creating) {
          _confirmDiscard();
        }
      },
      child: Scaffold(
        backgroundColor: c.background,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: Text(
            l10n.ng_h1ad_skill_create_title,
            overflow: TextOverflow.ellipsis,
          ),
          leading: IconButton(
            key: const Key('skill-create-back'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back),
            onPressed: _creating ? null : _handleCancel,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.ng_h1ad_skill_create_hint,
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                          if (_generalError != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              key: const Key('skill-create-error'),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.dangerSoft,
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                border: Border.all(color: c.danger),
                              ),
                              child: SelectableText(
                                _generalError!,
                                style: NgType.bodySmall.copyWith(
                                  color: c.danger,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('skill-create-name'),
                            controller: _name,
                            enabled: !_creating,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (_) {
                              if (_nameError != null) {
                                setState(() => _nameError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: l10n.ng_h1ad_skill_name_label,
                              hintText: l10n.ng_h1ad_skill_name_hint,
                              errorText: _nameError,
                              errorMaxLines: 4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('skill-create-category'),
                            controller: _category,
                            enabled: !_creating,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (_) {
                              if (_categoryError != null) {
                                setState(() => _categoryError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: l10n.ng_h1ad_skill_category_label,
                              hintText: l10n.ng_h1ad_skill_category_hint,
                              errorText: _categoryError,
                              errorMaxLines: 4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('skill-create-description'),
                            controller: _description,
                            enabled: !_creating,
                            maxLines: 2,
                            minLines: 1,
                            onChanged: (_) {
                              if (_descriptionError != null) {
                                setState(() => _descriptionError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: l10n.ng_h1ad_skill_description_label,
                              helperText: l10n.ng_h1ad_skill_description_helper,
                              helperMaxLines: 3,
                              errorText: _descriptionError,
                              errorMaxLines: 4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('skill-create-body'),
                            controller: _body,
                            enabled: !_creating,
                            keyboardType: TextInputType.multiline,
                            minLines: 6,
                            maxLines: null,
                            autocorrect: false,
                            enableSuggestions: false,
                            spellCheckConfiguration:
                                const SpellCheckConfiguration.disabled(),
                            style: NgType.code.copyWith(color: c.text),
                            onChanged: (_) {
                              if (_bodyError != null) {
                                setState(() => _bodyError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: l10n.ng_h1ad_skill_body_label,
                              alignLabelWithHint: true,
                              filled: true,
                              fillColor: c.input,
                              errorText: _bodyError,
                              errorMaxLines: 4,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                borderSide: BorderSide(color: c.stroke),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                borderSide: BorderSide(color: c.stroke),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(NgRadii.sm),
                                borderSide: BorderSide(color: c.accent),
                              ),
                              contentPadding: const EdgeInsets.all(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(top: BorderSide(color: c.stroke)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton(
                          key: const Key('skill-create-cancel'),
                          onPressed: _creating ? null : _handleCancel,
                          child: Text(l10n.cancel),
                        ),
                        FilledButton(
                          key: const Key('skill-create-submit'),
                          onPressed: _creating ? null : _submit,
                          child: Text(
                            _creating
                                ? l10n.ng_h1ad_skill_creating
                                : l10n.ng_h1ad_skill_create_button,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkillHubPreviewDialog extends StatefulWidget {
  const _SkillHubPreviewDialog({
    required this.admin,
    required this.identifier,
    required this.alreadyInstalled,
  });

  final CapabilityAdmin admin;
  final String identifier;
  final bool alreadyInstalled;

  @override
  State<_SkillHubPreviewDialog> createState() => _SkillHubPreviewDialogState();
}

class _SkillHubPreviewDialogState extends State<_SkillHubPreviewDialog> {
  SkillHubPreview? _preview;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final preview = await widget.admin.previewHubSkill(widget.identifier);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _loading = false;
      });
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _SkillPreviewOutcome.unsupported);
        return;
      }
      setState(() {
        _error = _capabilityError(context, error);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _capabilityError(context, error);
        _loading = false;
      });
    }
  }

  Widget _safeMarkdown(BuildContext context, String text) {
    final preview = MarkdownFilePreview(text: text);
    if (AppLocalizations.of(context) != null) return preview;
    return Localizations(
      locale: const Locale('en'),
      delegates: AppLocalizations.localizationsDelegates,
      child: preview,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final preview = _preview;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final markdownHeight = (viewportHeight * 0.4).clamp(160.0, 380.0);

    return AlertDialog(
      title: Text(preview?.name ?? widget.identifier),
      content: SizedBox(
        width: double.maxFinite,
        child: _loading
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.ng_h1ad_hub_preview_loading),
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
              )
            : _error != null
            ? SingleChildScrollView(
                child: Text(
                  _error!,
                  key: const Key('hub-preview-error'),
                  style: NgType.bodySmall.copyWith(color: c.danger),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      preview!.identifier,
                      style: NgType.code.copyWith(color: c.text3),
                    ),
                    if (preview.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        preview.description,
                        style: NgType.bodySmall.copyWith(color: c.text2),
                      ),
                    ],
                    if (preview.files.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        l10n.ng_h1ad_hub_preview_files(preview.files.length),
                        style: NgType.label.copyWith(color: c.text),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        key: const Key('hub-preview-files'),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: c.surface2,
                          borderRadius: BorderRadius.circular(NgRadii.xs),
                          border: Border.all(color: c.stroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final file in preview.files)
                              Text(
                                file,
                                style: NgType.code.copyWith(color: c.text2),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (preview.skillMd.trim().isEmpty)
                      Text(
                        l10n.ng_h1ad_hub_preview_empty_md,
                        style: NgType.bodySmall.copyWith(color: c.text3),
                      )
                    else
                      SizedBox(
                        key: const Key('hub-preview-markdown'),
                        height: markdownHeight,
                        child: _safeMarkdown(context, preview.skillMd),
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          key: const Key('hub-preview-close'),
          onPressed: () => Navigator.pop(context, _SkillPreviewOutcome.close),
          child: Text(l10n.close),
        ),
        if (preview != null && !widget.alreadyInstalled)
          TextButton(
            key: const Key('hub-preview-install'),
            onPressed: () =>
                Navigator.pop(context, _SkillPreviewOutcome.install),
            child: Text(l10n.rel_ops_cap_install),
          ),
      ],
    );
  }
}

class _PluginsTab extends StatefulWidget {
  const _PluginsTab({required this.admin});

  final CapabilityAdmin admin;

  @override
  State<_PluginsTab> createState() => _PluginsTabState();
}

class _PluginsTabState extends State<_PluginsTab> {
  final _identifier = TextEditingController();
  List<PluginRecord> _plugins = const [];
  String? _notice;
  List<String> _lines = const [];
  String? _pendingName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _identifier.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final plugins = await widget.admin.plugins();
      if (!mounted) return;
      setState(() => _plugins = plugins);
    } catch (error) {
      if (!mounted) return;
      setState(() => _notice = _capabilityError(context, error));
    }
  }

  bool _consent = false;
  bool _scanBlocked = false;

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      setState(() => _notice = _capabilityError(context, error));
    }
  }

  Future<void> _show(PluginMutation result, String name) async {
    if (!mounted) return;
    setState(() {
      _consent = result.consentRequired;
      _scanBlocked = result.scanBlocked;
      _pendingName = result.consentRequired || result.scanBlocked ? name : null;
      _lines = result.lines;
      _notice = result.ok
          ? null
          : result.consentRequired
          ? context
                .sharedL10n
                .rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet
          : result.scanBlocked
          ? context.sharedL10n.rel_ops_cap_the_scan_blocked_this_plugin
          : (result.message ??
                context.sharedL10n.rel_ops_cap_the_plugin_was_not_changed);
    });
    if (result.ok) await _load();
  }

  Future<void> _confirmScan(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.sharedL10n.rel_ops_cap_install_despite_scan(name)),
        content: Text(context.sharedL10n.rel_ops_cap_scan_warning(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.sharedL10n.cancel),
          ),
          TextButton(
            key: const Key('plugin-scan-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.sharedL10n.rel_ops_cap_install_anyway(name)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _guard(() async {
      await _show(await widget.admin.updatePlugin(name, force: true), name);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_notice != null) Text(_notice!, key: const Key('plugin-notice')),
        for (final line in _lines) Text(line),
        TextField(
          key: const Key('plugin-identifier'),
          controller: _identifier,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_repository,
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              key: const Key('plugin-install'),
              onPressed: () => _guard(() async {
                final result = await widget.admin.installPlugin(
                  _identifier.text,
                );
                await _show(result, _identifier.text.trim());
              }),
              child: Text(context.sharedL10n.rel_ops_cap_install_plugin),
            ),
            TextButton(
              onPressed: () => _guard(() async {
                await _show(await widget.admin.updateAllPlugins(), '');
              }),
              child: Text(context.sharedL10n.rel_ops_cap_update_plugins),
            ),
            if (!isParkedAutomotive)
              TextButton.icon(
                key: const Key('plugins-open-discover'),
                onPressed: () =>
                    DefaultTabController.maybeOf(context)?.animateTo(4),
                icon: const Icon(Icons.explore_outlined, size: 16),
                label: Text(context.sharedL10n.ng_discover_title),
              ),
            if (_pendingName != null)
              TextButton(
                key: const Key('plugin-accept'),
                onPressed: () {
                  final name = _pendingName!;
                  if (!_consent) {
                    setState(() {
                      _notice = context.sharedL10n
                          .rel_ops_cap_accept_scan_warning(name);
                    });
                    return;
                  }
                  _guard(() async {
                    final result = await widget.admin.updatePlugin(
                      name,
                      acceptCapabilities: true,
                    );
                    await _show(result, name);
                  });
                },
                child: Text(context.sharedL10n.rel_ops_cap_accept_capabilities),
              ),
            if (_scanBlocked && _pendingName != null)
              TextButton(
                key: const Key('plugin-scan-review'),
                onPressed: () => _confirmScan(_pendingName!),
                child: Text(
                  context.sharedL10n.rel_ops_cap_review_scan(_pendingName!),
                ),
              ),
          ],
        ),
        for (final plugin in _plugins) ...[
          ListTile(
            title: Text(plugin.name),
            subtitle: Text(
              plugin.hasDesktopHalf
                  ? context.sharedL10n.rel_ops_cap_desktop_grants(
                      plugin.description,
                    )
                  : plugin.description,
            ),
            trailing: Wrap(
              children: [
                if (plugin.key.isNotEmpty)
                  Switch(
                    key: Key('plugin-enable-${plugin.name}'),
                    value: plugin.enabled,
                    onChanged: (enabled) => _guard(() async {
                      await widget.admin.togglePlugin(plugin.key, enabled);
                      await _load();
                    }),
                  ),
                IconButton(
                  key: Key('plugin-update-${plugin.name}'),
                  tooltip: context.sharedL10n.rel_ops_cap_update,
                  onPressed: () => _guard(() async {
                    await _show(
                      await widget.admin.updatePlugin(plugin.name),
                      plugin.name,
                    );
                  }),
                  icon: const Icon(Icons.system_update_alt),
                ),
                IconButton(
                  key: Key('plugin-remove-${plugin.name}'),
                  tooltip: context.sharedL10n.ng_remove,
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(
                          context.sharedL10n.rel_ops_cap_remove_plugin(
                            plugin.name,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(context.sharedL10n.cancel),
                          ),
                          TextButton(
                            key: const Key('confirm-remove-plugin'),
                            onPressed: () => Navigator.pop(context, true),
                            child: Text(context.sharedL10n.ng_remove),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      await _guard(() async {
                        await widget.admin.removePlugin(plugin.name);
                        await _load();
                      });
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
          if (plugin.hasDesktopHalf)
            TextButton(
              key: Key('plugin-desktop-${plugin.name}'),
              onPressed: () => _guard(() async {
                await widget.admin.removePluginDesktopHalf(plugin.name);
                await _load();
              }),
              child: Text(context.sharedL10n.rel_ops_cap_remove_desktop_half),
            ),
        ],
      ],
    );
  }
}

class _ConnectorsTab extends StatefulWidget {
  const _ConnectorsTab({
    required this.admin,
    required this.launchExternalUrl,
    required this.oauthPollInterval,
  });

  final CapabilityAdmin admin;
  final ExternalUrlLauncher launchExternalUrl;
  final Duration oauthPollInterval;

  @override
  State<_ConnectorsTab> createState() => _ConnectorsTabState();
}

class _ConnectorsTabState extends State<_ConnectorsTab> {
  final _name = TextEditingController();
  final _command = TextEditingController();
  final _url = TextEditingController();
  final _connector = TextEditingController();
  final _alias = TextEditingController();
  final _toolConnector = TextEditingController();
  List<McpServerRecord> _servers = const [];
  List<ConnectorAccount> _accounts = const [];
  ConnectorToolGrant? _grant;
  String? _grantConnector;
  final Set<String> _disabled = {};
  String? _logs;
  String? _error;
  bool _removeSupported = true;
  bool _oauthSupported = true;
  bool _toolFilterSupported = true;
  bool _configEditorSupported = true;

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _removeServer(McpServerRecord server) async {
    final l10n = context.sharedL10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.ng_h1ad_mcp_remove_server_title(server.name)),
        content: SingleChildScrollView(
          child: Text(l10n.ng_h1ad_mcp_remove_server_body(server.name)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-remove-mcp'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ng_remove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.admin.removeMcpServer(server.name);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        setState(() => _removeSupported = false);
        return;
      }
      setState(() => _error = _capabilityError(context, error));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _startOAuth(McpServerRecord server) async {
    final result = await showDialog<_McpDialogOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _McpOAuthDialog(
        admin: widget.admin,
        serverName: server.name,
        launchExternalUrl: widget.launchExternalUrl,
        pollInterval: widget.oauthPollInterval,
      ),
    );
    if (!mounted || result == null) return;
    if (result == _McpDialogOutcome.unsupported) {
      setState(() => _oauthSupported = false);
      return;
    }
    if (result == _McpDialogOutcome.saved) {
      await _load();
    }
  }

  Future<void> _editConfig() async {
    final result = await Navigator.of(context).push<_McpDialogOutcome>(
      MaterialPageRoute<_McpDialogOutcome>(
        builder: (context) => _McpConfigEditorPage(admin: widget.admin),
      ),
    );
    if (!mounted || result == null) return;
    if (result == _McpDialogOutcome.unsupported) {
      setState(() => _configEditorSupported = false);
      return;
    }
    if (result == _McpDialogOutcome.saved) {
      await _load();
    }
  }

  Future<void> _editToolFilter(McpServerRecord server) async {
    final result = await showDialog<_McpDialogOutcome>(
      context: context,
      builder: (context) =>
          _McpToolFilterDialog(admin: widget.admin, server: server),
    );
    if (!mounted || result == null) return;
    if (result == _McpDialogOutcome.unsupported) {
      setState(() => _toolFilterSupported = false);
      return;
    }
    if (result == _McpDialogOutcome.saved) {
      await _load();
    }
  }

  String? _filterSummary(BuildContext context, McpToolsFilter? filter) {
    if (filter == null || filter.isEmpty) return null;
    final l10n = context.sharedL10n;
    if (filter.include != null) {
      return l10n.ng_h1ad_mcp_filter_summary_include(filter.include!.length);
    }
    if (filter.exclude != null && filter.exclude!.isNotEmpty) {
      return l10n.ng_h1ad_mcp_filter_summary_exclude(filter.exclude!.length);
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    _url.dispose();
    _connector.dispose();
    _alias.dispose();
    _toolConnector.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final servers = await widget.admin.mcpServers();
      if (!mounted) return;
      setState(() => _servers = servers);
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) Text(_error!, key: const Key('connector-error')),
        TextField(
          key: const Key('mcp-name'),
          controller: _name,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_server_name,
          ),
        ),
        TextField(
          key: const Key('mcp-command'),
          controller: _command,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_command,
          ),
        ),
        TextField(
          key: const Key('mcp-url'),
          controller: _url,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_http_url,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton(
              key: const Key('mcp-add'),
              onPressed: () async {
                final spec = _url.text.trim().isEmpty
                    ? McpServerSpec.stdio(command: _command.text.trim())
                    : McpServerSpec.http(url: _url.text.trim());
                try {
                  await widget.admin.addMcpServer(_name.text, spec);
                  _command.clear();
                  _url.clear();
                  await _load();
                } catch (error) {
                  if (mounted) {
                    setState(() => _error = _capabilityError(context, error));
                  }
                }
              },
              child: Text(context.sharedL10n.rel_ops_cap_add_server),
            ),
            if (_configEditorSupported)
              TextButton(
                key: const Key('mcp-edit-config'),
                onPressed: _editConfig,
                child: Text(context.sharedL10n.ng_h1ad_mcp_edit_config),
              ),
          ],
        ),
        for (final server in _servers) _buildMcpServerCard(context, server),
        if (_logs != null)
          SelectableText(_logs!, key: const Key('mcp-log-text')),
        TextButton(
          key: const Key('mcp-log-file'),
          onPressed: () => _guard(() async {
            final logs = await widget.admin.mcpLogs();
            if (!mounted) return;
            setState(() => _logs = logs);
          }),
          child: Text(context.sharedL10n.rel_ops_cap_mcp_log),
        ),
        TextField(
          key: const Key('connector-slug'),
          controller: _connector,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_connector,
          ),
        ),
        TextField(
          controller: _alias,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_account_alias,
          ),
        ),
        TextButton(
          key: const Key('connector-link'),
          onPressed: () => _guard(() async {
            await widget.admin.connectConnector(
              _connector.text,
              alias: _alias.text,
            );
            final accounts = await widget.admin.connectorAccounts();
            if (!mounted) return;
            setState(() => _accounts = accounts);
          }),
          child: Text(context.sharedL10n.rel_ops_cap_link_account),
        ),
        for (final account in _accounts)
          ListTile(
            title: Text(
              account.alias.isEmpty ? account.connector : account.alias,
            ),
            subtitle: Text(account.connector),
            trailing: IconButton(
              key: Key('account-remove-${account.connectionId}'),
              tooltip: context.sharedL10n.rel_ops_cap_remove_account,
              onPressed: () => _guard(() async {
                await widget.admin.removeConnectorAccount(account.connectionId);
                final accounts = await widget.admin.connectorAccounts();
                if (!mounted) return;
                setState(() => _accounts = accounts);
              }),
              icon: const Icon(Icons.link_off),
            ),
          ),
        TextField(
          key: const Key('tool-connector'),
          controller: _toolConnector,
          decoration: InputDecoration(
            labelText: context.sharedL10n.rel_ops_cap_tool_connector,
          ),
        ),
        TextButton(
          key: const Key('tool-load'),
          onPressed: () => _guard(() async {
            final connector = _toolConnector.text.trim();
            final grant = await widget.admin.connectorTools(connector);
            if (!mounted) return;
            setState(() {
              _grant = grant;
              _grantConnector = connector;
              _disabled
                ..clear()
                ..addAll(grant.disabled);
            });
          }),
          child: Text(context.sharedL10n.rel_ops_cap_load_tools),
        ),
        if (_grant != null)
          for (final tool in _grant!.tools)
            CheckboxListTile(
              key: Key('tool-$tool'),
              title: Text(tool),
              value: !_disabled.contains(tool),
              onChanged: _grant!.revision == null
                  ? null
                  : (allowed) {
                      setState(() {
                        if (allowed == true) {
                          _disabled.remove(tool);
                        } else {
                          _disabled.add(tool);
                        }
                      });
                    },
            ),
        if (_grant?.revision != null)
          TextButton(
            key: const Key('tool-save'),
            onPressed: () => _guard(() async {
              final connector = _grantConnector;
              final revision = _grant?.revision;
              if (connector == null || revision == null) return;
              await widget.admin.setDisabledTools(
                connector: connector,
                disabledTools: _disabled.toList(),
                expectedRevision: revision,
              );
            }),
            child: Text(
              _grantConnector == null
                  ? context.sharedL10n.rel_ops_cap_save_tool_grants
                  : context.sharedL10n.rel_ops_cap_save_tool_grants_for(
                      _grantConnector!,
                    ),
            ),
          ),
        if (_grant != null && _grant!.revision == null)
          Text(
            context
                .sharedL10n
                .rel_ops_cap_this_policy_has_no_member_revision_so_tool_grants_stay_unchanged,
          ),
      ],
    );
  }

  Widget _buildMcpServerCard(BuildContext context, McpServerRecord server) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final filterText = _filterSummary(context, server.toolsFilter);
    final badges = <String>[
      if (server.auth == 'oauth') l10n.ng_h1ad_mcp_oauth_badge,
      if (server.isPlugin)
        l10n.ng_h1ad_mcp_plugin_badge(server.plugin ?? server.source),
      ?filterText,
    ];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      server.name,
                      style: NgType.label.copyWith(color: c.text),
                    ),
                    if (server.detail.isNotEmpty)
                      Text(
                        server.detail,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                  ],
                ),
              ),
              Switch(
                key: Key('mcp-enable-${server.name}'),
                value: server.enabled,
                onChanged: (enabled) => _guard(() async {
                  await widget.admin.setMcpEnabled(server.name, enabled);
                  await _load();
                }),
              ),
            ],
          ),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final badge in badges)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(NgRadii.xs),
                      border: Border.all(color: c.stroke),
                    ),
                    child: Text(
                      badge,
                      style: NgType.caption.copyWith(color: c.text2),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              IconButton(
                key: Key('mcp-probe-${server.name}'),
                tooltip: l10n.rel_ops_cap_probe,
                onPressed: () => _guard(() async {
                  final probe = await widget.admin.probeMcpServer(server.name);
                  if (!mounted) return;
                  setState(() {
                    _error = probe.ok
                        ? l10n.rel_ops_cap_probe_result(
                            server.name,
                            probe.tools.join(', '),
                          )
                        : (probe.error ?? l10n.rel_ops_cap_probe_failed);
                  });
                }),
                icon: const Icon(Icons.network_check),
              ),
              IconButton(
                key: Key('mcp-logs-${server.name}'),
                tooltip: l10n.rel_ops_cap_logs,
                onPressed: () => _guard(() async {
                  final logs = await widget.admin.mcpLogs(server: server.name);
                  if (!mounted) return;
                  setState(() => _logs = logs);
                }),
                icon: const Icon(Icons.receipt_long),
              ),
              if (_oauthSupported && server.supportsOAuth)
                IconButton(
                  key: Key('mcp-oauth-${server.name}'),
                  tooltip: l10n.ng_h1ad_mcp_sign_in,
                  onPressed: () => _startOAuth(server),
                  icon: const Icon(Icons.login),
                ),
              if (_toolFilterSupported)
                IconButton(
                  key: Key('mcp-tools-${server.name}'),
                  tooltip: l10n.ng_h1ad_mcp_tool_filter,
                  onPressed: () => _editToolFilter(server),
                  icon: const Icon(Icons.tune),
                ),
              if (_removeSupported && server.canRemove)
                IconButton(
                  key: Key('mcp-remove-${server.name}'),
                  tooltip: l10n.ng_remove,
                  onPressed: () => _removeServer(server),
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _McpDialogOutcome { saved, cancelled, unsupported }

class _McpConfigEditorPage extends StatefulWidget {
  const _McpConfigEditorPage({required this.admin});

  final CapabilityAdmin admin;

  @override
  State<_McpConfigEditorPage> createState() => _McpConfigEditorPageState();
}

class _McpConfigEditorPageState extends State<_McpConfigEditorPage> {
  final _controller = TextEditingController();
  String _initialText = '';
  List<String> _initialRedactedPaths = const [];
  bool _loading = true;
  bool _saving = false;
  bool _loaded = false;
  String? _error;

  bool get _dirty => _loaded && _controller.text != _initialText;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _load();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final doc = await widget.admin.mcpServersConfig();
      if (!mounted) return;
      final formatted = formatMcpServersJson(doc.servers);
      _initialText = formatted;
      _controller.text = formatted;
      setState(() {
        _initialRedactedPaths = doc.redactedPaths;
        _loaded = true;
        _loading = false;
        _error = null;
      });
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _McpDialogOutcome.unsupported);
        return;
      }
      setState(() {
        _loading = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  String _formatParseError(
    BuildContext context,
    McpConfigParseException error,
  ) {
    final l10n = context.sharedL10n;
    return switch (error.kind) {
      McpConfigParseErrorKind.syntaxError =>
        l10n.ng_h1ad_mcp_config_parse_error(
          error.line ?? 1,
          error.column ?? 1,
          error.detail ?? '',
        ),
      McpConfigParseErrorKind.rootNotObject =>
        l10n.ng_h1ad_mcp_config_root_object,
      McpConfigParseErrorKind.unwrappedSingleServer =>
        l10n.ng_h1ad_mcp_config_wrap_server,
      McpConfigParseErrorKind.wrapperNotObject =>
        l10n.ng_h1ad_mcp_config_wrapper_object,
      McpConfigParseErrorKind.entryNameEmpty =>
        l10n.ng_h1ad_mcp_config_entry_name_empty,
      McpConfigParseErrorKind.entryNotObject =>
        l10n.ng_h1ad_mcp_config_entry_object(error.detail ?? ''),
    };
  }

  Future<void> _save() async {
    if (_saving || _loading || !_loaded) return;
    final l10n = context.sharedL10n;
    final Map<String, Map<String, Object?>> parsed;
    try {
      parsed = parseMcpServersJson(_controller.text);
    } on McpConfigParseException catch (error) {
      setState(() => _error = _formatParseError(context, error));
      return;
    }

    final redacted = findRedactedMcpCredentialPaths(parsed);
    if (redacted.isNotEmpty) {
      setState(
        () => _error = l10n.ng_h1ad_mcp_config_redacted_refuse(
          redacted.join(', '),
        ),
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.admin.replaceMcpServers(parsed);
      if (!mounted) return;
      Navigator.pop(context, _McpDialogOutcome.saved);
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _McpDialogOutcome.unsupported);
        return;
      }
      setState(() {
        _saving = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Future<void> _handleCancel() async {
    if (_saving) return;
    if (!_dirty) {
      Navigator.pop(context, _McpDialogOutcome.cancelled);
      return;
    }
    await _confirmDiscard();
  }

  Future<void> _confirmDiscard() async {
    final l10n = context.sharedL10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.ng_h1ad_mcp_config_discard_title),
        content: SingleChildScrollView(
          child: Text(l10n.ng_h1ad_mcp_config_discard_body),
        ),
        actions: [
          TextButton(
            key: const Key('mcp-config-keep-editing'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.ng_h1ad_mcp_config_keep_editing),
          ),
          TextButton(
            key: const Key('mcp-config-confirm-discard'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.ng_h1ad_mcp_config_discard),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.pop(context, _McpDialogOutcome.cancelled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) {
          _confirmDiscard();
        }
      },
      child: Scaffold(
        backgroundColor: c.background,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: Text(
            l10n.ng_h1ad_mcp_config_title,
            overflow: TextOverflow.ellipsis,
          ),
          leading: IconButton(
            key: const Key('mcp-config-back'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back),
            onPressed: _saving ? null : _handleCancel,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.ng_h1ad_mcp_config_hint,
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                          if (_loading) ...[
                            const SizedBox(height: 16),
                            const LinearProgressIndicator(),
                            const SizedBox(height: 8),
                            Text(
                              l10n.ng_h1ad_mcp_config_loading,
                              style: NgType.bodySmall.copyWith(color: c.text3),
                            ),
                          ] else ...[
                            if (_initialRedactedPaths.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                key: const Key('mcp-config-redacted-warning'),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: c.warningSoft,
                                  borderRadius: BorderRadius.circular(
                                    NgRadii.sm,
                                  ),
                                  border: Border.all(color: c.warning),
                                ),
                                child: Text(
                                  l10n.ng_h1ad_mcp_config_redacted_notice(
                                    _initialRedactedPaths.join(', '),
                                  ),
                                  style: NgType.bodySmall.copyWith(
                                    color: c.warning,
                                  ),
                                ),
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                key: const Key('mcp-config-error'),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: c.dangerSoft,
                                  borderRadius: BorderRadius.circular(
                                    NgRadii.sm,
                                  ),
                                  border: Border.all(color: c.danger),
                                ),
                                child: SelectableText(
                                  _error!,
                                  style: NgType.bodySmall.copyWith(
                                    color: c.danger,
                                  ),
                                ),
                              ),
                            ],
                            if (_loaded) ...[
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('mcp-config-editor'),
                                controller: _controller,
                                enabled: !_saving,
                                keyboardType: TextInputType.multiline,
                                maxLines: null,
                                minLines: 8,
                                autocorrect: false,
                                enableSuggestions: false,
                                spellCheckConfiguration:
                                    const SpellCheckConfiguration.disabled(),
                                style: NgType.code.copyWith(color: c.text),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: c.input,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      NgRadii.sm,
                                    ),
                                    borderSide: BorderSide(color: c.stroke),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      NgRadii.sm,
                                    ),
                                    borderSide: BorderSide(color: c.stroke),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      NgRadii.sm,
                                    ),
                                    borderSide: BorderSide(color: c.accent),
                                  ),
                                  contentPadding: const EdgeInsets.all(12),
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(top: BorderSide(color: c.stroke)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton(
                          key: const Key('mcp-config-cancel'),
                          onPressed: _saving ? null : _handleCancel,
                          child: Text(l10n.cancel),
                        ),
                        FilledButton(
                          key: const Key('mcp-config-save'),
                          onPressed: (_saving || _loading || !_dirty)
                              ? null
                              : _save,
                          child: Text(
                            _saving
                                ? l10n.ng_h1ad_mcp_config_saving
                                : l10n.ng_h1ad_mcp_config_save,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _McpOAuthDialog extends StatefulWidget {
  const _McpOAuthDialog({
    required this.admin,
    required this.serverName,
    required this.launchExternalUrl,
    required this.pollInterval,
  });

  final CapabilityAdmin admin;
  final String serverName;
  final ExternalUrlLauncher launchExternalUrl;
  final Duration pollInterval;

  @override
  State<_McpOAuthDialog> createState() => _McpOAuthDialogState();
}

class _McpOAuthDialogState extends State<_McpOAuthDialog> {
  static const _maxPollFailures = 3;
  static const _flowTimeout = Duration(seconds: 360);

  String? _flowId;
  String? _authUrl;
  bool _starting = true;
  bool _approved = false;
  bool _browserFailed = false;
  bool _cancelling = false;
  String? _errorMessage;
  int _toolCount = 0;
  int _pollFailures = 0;
  Timer? _pollTimer;
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    final flowId = _flowId;
    if (flowId != null && !_approved && !_cancelling && _errorMessage == null) {
      unawaited(widget.admin.cancelMcpOAuthFlow(flowId).catchError((_) => ''));
    }
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final flow = await widget.admin.startMcpOAuth(widget.serverName);
      if (!mounted) return;
      _flowId = flow.flowId.isNotEmpty ? flow.flowId : null;
      if (flow.isApproved) {
        setState(() {
          _starting = false;
          _approved = true;
          _toolCount = flow.tools.length;
        });
        return;
      }
      if (flow.isError) {
        setState(() {
          _starting = false;
          _errorMessage =
              flow.error ?? context.sharedL10n.ng_h1ad_mcp_error_oauth_missing;
        });
        return;
      }
      final url = flow.authorizationUrl;
      if (url == null || !validVaultOrigin(url)) {
        setState(() {
          _starting = false;
          _errorMessage = context.sharedL10n.ng_h1ad_mcp_error_invalid_auth_url;
        });
        return;
      }
      setState(() {
        _starting = false;
        _authUrl = url;
      });
      await _openBrowser(url);
      if (!mounted) return;
      _deadline = DateTime.now().add(_flowTimeout);
      _schedulePoll();
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _McpDialogOutcome.unsupported);
        return;
      }
      setState(() {
        _starting = false;
        _errorMessage = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _errorMessage = _capabilityError(context, error);
      });
    }
  }

  Future<void> _openBrowser(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !validVaultOrigin(rawUrl)) return;
    final opened = await widget.launchExternalUrl(uri);
    if (!mounted) return;
    setState(() => _browserFailed = !opened);
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    _pollTimer = Timer(widget.pollInterval, _pollOnce);
  }

  Future<void> _pollOnce() async {
    final flowId = _flowId;
    if (!mounted || flowId == null || _cancelling || _approved) return;
    final deadline = _deadline;
    if (deadline != null && DateTime.now().isAfter(deadline)) {
      unawaited(widget.admin.cancelMcpOAuthFlow(flowId).catchError((_) => ''));
      setState(() {
        _errorMessage = context.sharedL10n.ng_h1ad_mcp_oauth_timeout;
      });
      return;
    }
    try {
      final status = await widget.admin.pollMcpOAuthFlow(flowId);
      if (!mounted || _cancelling) return;
      _pollFailures = 0;
      if (status.isApproved) {
        setState(() {
          _approved = true;
          _toolCount = status.tools.length;
        });
        return;
      }
      if (status.isError) {
        setState(() {
          _errorMessage =
              status.error ?? context.sharedL10n.ng_h1ad_mcp_oauth_cancelled;
        });
        return;
      }
      _schedulePoll();
    } catch (error) {
      if (!mounted || _cancelling) return;
      _pollFailures += 1;
      if (_pollFailures >= _maxPollFailures) {
        setState(() => _errorMessage = _capabilityError(context, error));
        return;
      }
      _schedulePoll();
    }
  }

  Future<void> _cancel() async {
    if (_cancelling) return;
    _cancelling = true;
    _pollTimer?.cancel();
    final flowId = _flowId;
    if (flowId != null && !_approved) {
      try {
        await widget.admin.cancelMcpOAuthFlow(flowId);
      } catch (_) {
        // Best-effort server cleanup so the user can always dismiss the dialog.
      }
    }
    if (mounted) {
      Navigator.pop(context, _McpDialogOutcome.cancelled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final pending = !_approved && _errorMessage == null;
    return AlertDialog(
      title: Text(l10n.ng_h1ad_mcp_oauth_title(widget.serverName)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_starting) ...[
              Text(l10n.ng_h1ad_mcp_oauth_starting),
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ] else if (_approved) ...[
              Text(
                _toolCount > 0
                    ? l10n.ng_h1ad_mcp_oauth_approved_tools(
                        widget.serverName,
                        _toolCount,
                      )
                    : l10n.ng_h1ad_mcp_oauth_approved(widget.serverName),
                key: const Key('mcp-oauth-status-approved'),
                style: NgType.bodySmall.copyWith(color: c.success),
              ),
            ] else if (_errorMessage != null) ...[
              Text(
                l10n.ng_h1ad_mcp_oauth_failed(_errorMessage!),
                key: const Key('mcp-oauth-status-error'),
                style: NgType.bodySmall.copyWith(color: c.danger),
              ),
            ] else ...[
              Text(
                l10n.ng_h1ad_mcp_oauth_waiting,
                key: const Key('mcp-oauth-status-waiting'),
              ),
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
              if (_browserFailed && _authUrl != null) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.ng_h1ad_mcp_oauth_browser_failed,
                  style: NgType.caption.copyWith(color: c.warning),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  _authUrl!,
                  style: NgType.code.copyWith(color: c.text2),
                ),
              ],
              if (_authUrl != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('mcp-oauth-open-browser'),
                  onPressed: () => _openBrowser(_authUrl!),
                  child: Text(l10n.ng_h1ad_mcp_oauth_open_browser),
                ),
              ],
            ],
          ],
        ),
      ),
      actions: [
        if (pending)
          TextButton(
            key: const Key('mcp-oauth-cancel'),
            onPressed: _cancel,
            child: Text(l10n.cancel),
          )
        else
          TextButton(
            key: const Key('mcp-oauth-done'),
            onPressed: () => Navigator.pop(
              context,
              _approved ? _McpDialogOutcome.saved : _McpDialogOutcome.cancelled,
            ),
            child: Text(l10n.close),
          ),
      ],
    );
  }
}

class _McpToolFilterDialog extends StatefulWidget {
  const _McpToolFilterDialog({required this.admin, required this.server});

  final CapabilityAdmin admin;
  final McpServerRecord server;

  @override
  State<_McpToolFilterDialog> createState() => _McpToolFilterDialogState();
}

class _McpToolFilterDialogState extends State<_McpToolFilterDialog> {
  late String _mode;
  late final TextEditingController _names;
  List<String> _discovered = const [];
  bool _loadingTools = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final filter = widget.server.toolsFilter;
    if (filter?.include != null) {
      _mode = 'include';
      _names = TextEditingController(text: filter!.include!.join('\n'));
    } else if (filter?.exclude != null && filter!.exclude!.isNotEmpty) {
      _mode = 'exclude';
      _names = TextEditingController(text: filter.exclude!.join('\n'));
    } else {
      _mode = 'all';
      _names = TextEditingController();
    }
  }

  @override
  void dispose() {
    _names.dispose();
    super.dispose();
  }

  List<String> _parsedNames() {
    final seen = <String>{};
    final out = <String>[];
    for (final piece in _names.text.split(RegExp(r'[\n,]'))) {
      final trimmed = piece.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        out.add(trimmed);
      }
    }
    return out;
  }

  void _toggleDiscoveredTool(String tool, bool selected) {
    final current = _parsedNames();
    if (selected) {
      if (!current.contains(tool)) current.add(tool);
    } else {
      current.remove(tool);
    }
    setState(() => _names.text = current.join('\n'));
  }

  Future<void> _loadTools() async {
    setState(() {
      _loadingTools = true;
      _error = null;
    });
    try {
      final probe = await widget.admin.probeMcpServer(widget.server.name);
      if (!mounted) return;
      setState(() {
        _loadingTools = false;
        if (probe.ok) {
          _discovered = probe.tools;
        } else {
          _error = probe.error ?? context.sharedL10n.rel_ops_cap_probe_failed;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingTools = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final names = _parsedNames();
      await widget.admin.setMcpServerTools(
        widget.server.name,
        include: _mode == 'include' ? names : null,
        exclude: _mode == 'exclude' ? names : null,
      );
      if (!mounted) return;
      Navigator.pop(context, _McpDialogOutcome.saved);
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        Navigator.pop(context, _McpDialogOutcome.unsupported);
        return;
      }
      setState(() {
        _saving = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final selected = _parsedNames().toSet();
    return AlertDialog(
      title: Text(l10n.ng_h1ad_mcp_tool_filter_title(widget.server.name)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  key: const Key('mcp-filter-error'),
                  style: NgType.caption.copyWith(color: c.danger),
                ),
                const SizedBox(height: 8),
              ],
              DropdownButtonFormField<String>(
                key: const Key('mcp-filter-mode'),
                initialValue: _mode,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.ng_h1ad_mcp_filter_mode,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(l10n.ng_h1ad_mcp_filter_all),
                  ),
                  DropdownMenuItem(
                    value: 'include',
                    child: Text(l10n.ng_h1ad_mcp_filter_include),
                  ),
                  DropdownMenuItem(
                    value: 'exclude',
                    child: Text(l10n.ng_h1ad_mcp_filter_exclude),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _mode = value);
                      },
              ),
              if (_mode != 'all') ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('mcp-filter-names'),
                  controller: _names,
                  maxLines: 5,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.ng_h1ad_mcp_filter_names_label,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('mcp-filter-load-tools'),
                    onPressed: _loadingTools || _saving ? null : _loadTools,
                    child: Text(l10n.ng_h1ad_mcp_filter_load_tools),
                  ),
                ),
                if (_loadingTools) const LinearProgressIndicator(),
                for (final tool in _discovered)
                  CheckboxListTile(
                    key: Key('mcp-filter-tool-$tool'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(tool),
                    value: selected.contains(tool),
                    onChanged: _saving
                        ? null
                        : (checked) =>
                              _toggleDiscoveredTool(tool, checked == true),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => Navigator.pop(context, _McpDialogOutcome.cancelled),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const Key('mcp-filter-save'),
          onPressed: _saving ? null : _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _BackendsTab extends StatefulWidget {
  const _BackendsTab({required this.admin});

  final CapabilityAdmin admin;

  @override
  State<_BackendsTab> createState() => _BackendsTabState();
}

class _BackendsTabState extends State<_BackendsTab> {
  List<ToolsetSetup> _toolsets = const [];
  ToolsetSetup? _setup;
  ToolsetModelsCatalog? _models;
  List<TerminalBackendRecord> _backends = const [];
  final Map<String, TextEditingController> _envControllers = {};
  bool _toggleSupported = true;
  bool _envSaveSupported = true;
  bool _modelsSupported = true;
  bool _savingEnv = false;
  bool _savingModel = false;
  String? _notice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _clearAndDisposeEnvControllers();
    super.dispose();
  }

  void _clearAndDisposeEnvControllers() {
    for (final controller in _envControllers.values) {
      controller.clear();
      controller.dispose();
    }
    _envControllers.clear();
  }

  void _syncEnvControllers(ToolsetSetup? setup) {
    final needed = <String>{
      if (setup != null)
        for (final provider in setup.providers)
          for (final envVar in provider.envVars) envVar.key,
    };
    for (final key in _envControllers.keys.toList()) {
      if (!needed.contains(key)) {
        _envControllers[key]!.clear();
        _envControllers[key]!.dispose();
        _envControllers.remove(key);
      } else {
        // Never carry typed secret text across toolset switches or refreshes.
        _envControllers[key]!.clear();
      }
    }
    for (final key in needed) {
      _envControllers.putIfAbsent(key, TextEditingController.new);
    }
  }

  List<ToolsetEnvVar> _uniqueEnvVars(ToolsetSetup setup) {
    final seen = <String>{};
    final out = <ToolsetEnvVar>[];
    for (final provider in setup.providers) {
      for (final envVar in provider.envVars) {
        if (seen.add(envVar.key)) out.add(envVar);
      }
    }
    return out;
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _load() async {
    try {
      final toolsets = await widget.admin.toolsets();
      final backends = await widget.admin.terminalBackends();
      if (!mounted) return;
      setState(() {
        _toolsets = toolsets;
        _backends = backends;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _toggleToolset(ToolsetSetup toolset, bool enabled) async {
    try {
      await widget.admin.setToolsetEnabled(toolset.name, enabled);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        setState(() => _toggleSupported = false);
        return;
      }
      setState(() => _error = _capabilityError(context, error));
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _openToolset(String name) async {
    try {
      final setup = await widget.admin.toolsetSetup(name);
      ToolsetModelsCatalog? models;
      if (_modelsSupported) {
        try {
          models = await widget.admin.toolsetModels(name);
        } on CapabilityException catch (error) {
          if (error.notSupported) {
            _modelsSupported = false;
          } else {
            rethrow;
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _setup = setup;
        _models = models;
        _notice = null;
        _error = null;
        _syncEnvControllers(setup);
      });
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  Future<void> _saveEnvKeys() async {
    final setup = _setup;
    if (setup == null || _savingEnv) return;
    final pending = <String, String>{};
    for (final entry in _envControllers.entries) {
      final value = entry.value.text.trim();
      if (value.isNotEmpty) {
        pending[entry.key] = value;
      }
    }
    setState(() {
      _savingEnv = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.admin.saveToolsetEnv(setup.name, pending);
      for (final controller in _envControllers.values) {
        controller.clear();
      }
      final refreshed = await widget.admin.toolsetSetup(setup.name);
      if (!mounted) return;
      setState(() {
        _savingEnv = false;
        _setup = refreshed;
        _notice = context.sharedL10n.ng_h1ad_ts_keys_saved;
        _syncEnvControllers(refreshed);
      });
      await _load();
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        for (final controller in _envControllers.values) {
          controller.clear();
        }
        setState(() {
          _savingEnv = false;
          _envSaveSupported = false;
        });
        return;
      }
      setState(() {
        _savingEnv = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingEnv = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Future<void> _selectModel(String modelId) async {
    final setup = _setup;
    final catalog = _models;
    if (setup == null || catalog == null || _savingModel) return;
    setState(() {
      _savingModel = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.admin.selectToolsetModel(
        setup.name,
        modelId,
        provider: catalog.provider,
      );
      final refreshed = await widget.admin.toolsetModels(
        setup.name,
        provider: catalog.provider,
      );
      if (!mounted) return;
      setState(() {
        _savingModel = false;
        _models = refreshed;
        _notice = context.sharedL10n.ng_h1ad_ts_model_saved;
      });
    } on CapabilityException catch (error) {
      if (!mounted) return;
      if (error.notSupported) {
        setState(() {
          _savingModel = false;
          _modelsSupported = false;
          _models = null;
        });
        return;
      }
      setState(() {
        _savingModel = false;
        _error = _capabilityError(context, error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingModel = false;
        _error = _capabilityError(context, error);
      });
    }
  }

  Widget _buildToolsetCard(BuildContext context, ToolsetSetup toolset) {
    final c = NgColors.of(context);
    final selected = _setup?.name == toolset.name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: selected ? c.surface2 : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NgRadii.sm),
          side: BorderSide(color: selected ? c.accent : c.stroke),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: Key('toolset-row-${toolset.name}'),
          title: Text(
            toolset.displayName,
            style: NgType.label.copyWith(color: c.text),
          ),
          subtitle: toolset.description.isNotEmpty
              ? Text(
                  toolset.description,
                  style: NgType.caption.copyWith(color: c.text3),
                )
              : null,
          trailing: _toggleSupported
              ? Switch(
                  key: Key('toolset-enable-${toolset.name}'),
                  value: toolset.enabled,
                  onChanged: (enabled) => _toggleToolset(toolset, enabled),
                )
              : null,
          onTap: () => _openToolset(toolset.name),
        ),
      ),
    );
  }

  Widget _buildEnvKeysSection(BuildContext context, ToolsetSetup setup) {
    final envVars = _uniqueEnvVars(setup);
    if (!_envSaveSupported || envVars.isEmpty) return const SizedBox.shrink();
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.ng_h1ad_ts_api_keys,
            style: NgType.label.copyWith(color: c.text),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.ng_h1ad_ts_api_keys_note,
            style: NgType.caption.copyWith(color: c.text3),
          ),
          const SizedBox(height: 8),
          for (final envVar in envVars) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    envVar.prompt == envVar.key
                        ? envVar.key
                        : '${envVar.prompt} (${envVar.key})',
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  envVar.isSet
                      ? l10n.ng_h1ad_ts_key_set
                      : l10n.ng_h1ad_ts_key_not_set,
                  key: Key('toolset-env-status-${envVar.key}'),
                  style: NgType.caption.copyWith(
                    color: envVar.isSet ? c.success : c.text3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextField(
              key: Key('toolset-env-${envVar.key}'),
              controller: _envControllers.putIfAbsent(
                envVar.key,
                TextEditingController.new,
              ),
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_savingEnv,
              decoration: InputDecoration(
                hintText: envVar.isSet
                    ? l10n.ng_h1ad_ts_key_hint_replace
                    : l10n.ng_h1ad_ts_key_hint_enter,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('toolset-env-save'),
              onPressed: _savingEnv ? null : _saveEnvKeys,
              child: Text(l10n.ng_h1ad_ts_save_keys),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelPickerSection(
    BuildContext context,
    ToolsetModelsCatalog catalog,
  ) {
    if (!_modelsSupported || !catalog.hasModels || catalog.models.isEmpty) {
      return const SizedBox.shrink();
    }
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final currentId = catalog.models.any((m) => m.id == catalog.current)
        ? catalog.current
        : catalog.models.first.id;
    final selectedModel = catalog.models.firstWhere(
      (m) => m.id == currentId,
      orElse: () => catalog.models.first,
    );
    final meta = [
      if (selectedModel.speed.isNotEmpty) selectedModel.speed,
      if (selectedModel.strengths.isNotEmpty) selectedModel.strengths,
      if (selectedModel.price.isNotEmpty) selectedModel.price,
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.ng_h1ad_ts_model_section,
            style: NgType.label.copyWith(color: c.text),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('toolset-model-picker-${catalog.name}-$currentId'),
            initialValue: currentId,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.ng_h1ad_ts_model_label),
            items: [
              for (final model in catalog.models)
                DropdownMenuItem(
                  value: model.id,
                  child: Text(model.display, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _savingModel
                ? null
                : (value) {
                    if (value != null && value != catalog.current) {
                      _selectModel(value);
                    }
                  },
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              meta,
              key: const Key('toolset-model-meta'),
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          Text(
            _error!,
            key: const Key('backends-error'),
            style: NgType.bodySmall.copyWith(color: c.danger),
          ),
        if (_notice != null)
          Text(
            _notice!,
            key: const Key('backends-notice'),
            style: NgType.bodySmall.copyWith(color: c.success),
          ),
        for (final toolset in _toolsets) _buildToolsetCard(context, toolset),
        if (_setup != null) ...[
          const SizedBox(height: 8),
          Text(
            context.sharedL10n.rel_ops_cap_backends_for(_setup!.name),
            style: NgType.heading.copyWith(color: c.text),
          ),
          for (final provider in _setup!.providers) ...[
            ListTile(
              title: Text(provider.name),
              subtitle: Text(_capabilityValue(context, provider.status)),
              trailing: provider.active
                  ? Text(context.sharedL10n.rel_ops_cap_active)
                  : TextButton(
                      key: Key('provider-${provider.name}'),
                      onPressed: () => _guard(() async {
                        await widget.admin.selectToolsetProvider(
                          _setup!.name,
                          provider.name,
                        );
                        await _openToolset(_setup!.name);
                      }),
                      child: Text(context.sharedL10n.rel_ops_cap_use),
                    ),
            ),
            if (provider.setupKey != null)
              TextButton(
                key: Key('setup-${provider.name}'),
                onPressed: () => _guard(() async {
                  await widget.admin.runToolsetSetup(
                    _setup!.name,
                    provider.setupKey!,
                  );
                }),
                child: Text(context.sharedL10n.rel_ops_cap_run_setup),
              ),
          ],
          _buildEnvKeysSection(context, _setup!),
          if (_models != null) _buildModelPickerSection(context, _models!),
        ],
        const SizedBox(height: 12),
        Text(
          context.sharedL10n.rel_ops_cap_terminal_backends,
          style: NgType.heading.copyWith(color: c.text),
        ),
        for (final backend in _backends)
          ListTile(
            title: Text(backend.label),
            subtitle: Text(
              '${_capabilityValue(context, backend.status)} ${backend.detail}'
                  .trim(),
            ),
            trailing: backend.active
                ? Text(context.sharedL10n.rel_ops_cap_active)
                : TextButton(
                    key: Key('terminal-${backend.name}'),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(
                            context.sharedL10n
                                .rel_ops_cap_use_backend_confirmation(
                                  backend.label,
                                ),
                          ),
                          content: Text(
                            backend.detail.isEmpty
                                ? context
                                      .sharedL10n
                                      .rel_ops_cap_this_changes_the_terminal_backend_for_this_profile
                                : backend.detail,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: Text(context.sharedL10n.cancel),
                            ),
                            TextButton(
                              key: const Key('confirm-terminal'),
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(
                                context.sharedL10n.rel_ops_cap_use_backend,
                              ),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await _guard(() async {
                          await widget.admin.selectTerminalBackend(
                            backend.name,
                          );
                          await _load();
                        });
                      }
                    },
                    child: Text(context.sharedL10n.rel_ops_cap_select),
                  ),
          ),
      ],
    );
  }
}

class _BrowserVaultScreenState extends State<BrowserVaultScreen> {
  VaultInventory? _inventory;
  String? _error;
  final _label = TextEditingController();
  final _origin = TextEditingController();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _otp = TextEditingController();
  final _line1 = TextEditingController();
  final _city = TextEditingController();
  final _postal = TextEditingController();
  final _country = TextEditingController();
  final _cardNumber = TextEditingController();
  final _cardName = TextEditingController();
  final _expMonth = TextEditingController();
  final _expYear = TextEditingController();
  final _cvc = TextEditingController();
  String _kind = 'login';

  /// True while a vault change (or its confirmation) is in progress. Every
  /// mutating control is disabled meanwhile, so a repeated tap cannot send a
  /// duplicate `vault.*` request.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Runs one vault change under the busy guard. [action] returns false when
  /// the user cancelled before anything was sent. A failure is shown in the
  /// vault error line, and the inventory is re-read after any attempt so the
  /// screen reflects what the gateway actually holds.
  Future<void> _run(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    Object? failure;
    var attempted = false;
    try {
      attempted = await action();
    } catch (error) {
      attempted = true;
      failure = error;
    }
    if (attempted && mounted) await _load();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (failure != null) _error = _capabilityError(context, failure);
    });
  }

  Future<void> _remove(VaultItem item) => _run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.sharedL10n.rel_ops_cap_delete_this_item),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.sharedL10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-vault-remove'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.sharedL10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;
    await widget.admin.removeVaultItem(item.id);
    return true;
  });

  /// Locking needs no secret: a plain confirmation, never a password field.
  Future<void> _lock(VaultSource source) => _run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.sharedL10n.browser_vault_lock_source(source.label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.sharedL10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-lock'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.sharedL10n.rel_ops_cap_lock),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;
    await widget.admin.lockVaultSource(source.name);
    return true;
  });

  Future<void> _unlock(VaultSource source) => _run(() async {
    final secret = await showDialog<String>(
      context: context,
      builder: (context) => _VaultUnlockDialog(label: source.label),
    );
    if (secret == null || !mounted) return false;
    await widget.admin.unlockVaultSource(source.name, secret);
    return true;
  });

  @override
  void dispose() {
    for (final controller in [
      _label,
      _origin,
      _identifier,
      _password,
      _otp,
      _line1,
      _city,
      _postal,
      _country,
      _cardNumber,
      _cardName,
      _expMonth,
      _expYear,
      _cvc,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final inventory = await widget.admin.vaultInventory();
      if (!mounted) return;
      setState(() {
        _inventory = inventory;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
  }

  VaultDraft _draft() {
    switch (_kind) {
      case 'address':
        return VaultDraft.address(
          label: _label.text,
          origin: _origin.text,
          line1: _line1.text,
          city: _city.text,
          postal: _postal.text,
          country: _country.text,
        );
      case 'payment':
        return VaultDraft.payment(
          label: _label.text,
          origin: _origin.text,
          cardNumber: _cardNumber.text,
          cardName: _cardName.text,
          expMonth: _expMonth.text,
          expYear: _expYear.text,
          cvc: _cvc.text,
          postal: _postal.text,
        );
      default:
        return VaultDraft.login(
          label: _label.text,
          origin: _origin.text,
          identifier: _identifier.text,
          password: _password.text,
          otpSecret: _otp.text,
        );
    }
  }

  void _clearSecrets() {
    _password.clear();
    _otp.clear();
    _cardNumber.clear();
    _cvc.clear();
  }

  @override
  Widget build(BuildContext context) {
    final inventory = _inventory;
    return Scaffold(
      appBar: AppBar(title: Text(context.sharedL10n.rel_ops_cap_browser_vault)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null) Text(_error!, key: const Key('vault-error')),
          Text(
            context
                .sharedL10n
                .rel_ops_cap_saved_site_logins_addresses_and_cards_passwords_stay_in_the_secure_fields_and_are_not_listed_here,
          ),
          if (inventory != null)
            for (final item in inventory.items)
              ListTile(
                title: Text(item.label),
                subtitle: Text(
                  '${_capabilityValue(context, item.kind)} ${item.origin} ${item.backend}'
                      .trim(),
                ),
                trailing: item.removable
                    ? IconButton(
                        key: Key('vault-remove-${item.id}'),
                        tooltip:
                            context.sharedL10n.rel_ops_cap_remove_saved_item,
                        onPressed: _busy ? null : () => _remove(item),
                        icon: const Icon(Icons.delete_outline),
                      )
                    : null,
              ),
          if (inventory != null)
            for (final source in inventory.sources)
              SwitchListTile(
                key: Key('vault-source-${source.name}'),
                title: Text(source.label),
                subtitle: Text(
                  source.installed
                      ? (source.unlocked
                            ? context.sharedL10n.rel_ops_cap_unlocked
                            : context.sharedL10n.rel_ops_cap_locked)
                      : context.sharedL10n.rel_ops_cap_not_detected,
                ),
                value: source.enabled,
                onChanged: source.installed && !_busy
                    ? (enabled) => _run(() async {
                        await widget.admin.setVaultSourceEnabled(
                          source.name,
                          enabled,
                        );
                        return true;
                      })
                    : null,
                secondary: source.needsUnlock
                    ? TextButton(
                        key: Key(
                          source.unlocked
                              ? 'vault-lock-${source.name}'
                              : 'vault-unlock-${source.name}',
                        ),
                        onPressed: _busy
                            ? null
                            : () => source.unlocked
                                  ? _lock(source)
                                  : _unlock(source),
                        child: Text(
                          source.unlocked
                              ? context.sharedL10n.rel_ops_cap_lock
                              : context.sharedL10n.rel_ops_cap_unlock,
                        ),
                      )
                    : null,
              ),
          DropdownButton<String>(
            key: const Key('vault-kind'),
            value: _kind,
            items: [
              DropdownMenuItem(
                value: 'login',
                child: Text(context.sharedL10n.rel_ops_cap_login),
              ),
              DropdownMenuItem(
                value: 'address',
                child: Text(context.sharedL10n.rel_ops_cap_address),
              ),
              DropdownMenuItem(
                value: 'payment',
                child: Text(context.sharedL10n.rel_ops_cap_card),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _kind = value);
            },
          ),
          TextField(
            key: const Key('vault-label'),
            controller: _label,
            decoration: InputDecoration(
              labelText: context.sharedL10n.rel_ops_cap_label,
            ),
          ),
          TextField(
            key: const Key('vault-origin'),
            controller: _origin,
            decoration: InputDecoration(
              labelText: context.sharedL10n.rel_ops_cap_site_origin,
            ),
          ),
          if (_kind == 'login') ...[
            TextField(
              key: const Key('vault-identifier'),
              controller: _identifier,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_identifier,
              ),
            ),
            TextField(
              key: const Key('vault-password'),
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_password,
              ),
            ),
            TextField(
              key: const Key('vault-otp'),
              controller: _otp,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_authenticator_key,
              ),
            ),
          ],
          if (_kind == 'address') ...[
            TextField(
              controller: _line1,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_street,
              ),
            ),
            TextField(
              controller: _city,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_city,
              ),
            ),
            TextField(
              controller: _postal,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_postal_code,
              ),
            ),
            TextField(
              controller: _country,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_country,
              ),
            ),
          ],
          if (_kind == 'payment') ...[
            TextField(
              key: const Key('vault-card-name'),
              controller: _cardName,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_name_on_card,
              ),
            ),
            TextField(
              key: const Key('vault-card-number'),
              controller: _cardNumber,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_card_number,
              ),
            ),
            TextField(
              controller: _expMonth,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_expiry_month,
              ),
            ),
            TextField(
              controller: _expYear,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_expiry_year,
              ),
            ),
            TextField(
              key: const Key('vault-cvc'),
              controller: _cvc,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.sharedL10n.rel_ops_cap_security_code,
              ),
            ),
          ],
          TextButton(
            key: const Key('vault-save'),
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.admin.addVaultItem(_draft());
                    _clearSecrets();
                    return true;
                  }),
            child: Text(context.sharedL10n.save),
          ),
        ],
      ),
    );
  }
}

/// Asks for a vault source's master password. The dialog owns its
/// controller, so the field is never rebuilt against a disposed controller
/// while the route animates out. Pops the typed password, or null on cancel.
class _VaultUnlockDialog extends StatefulWidget {
  const _VaultUnlockDialog({required this.label});

  final String label;

  @override
  State<_VaultUnlockDialog> createState() => _VaultUnlockDialogState();
}

class _VaultUnlockDialogState extends State<_VaultUnlockDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.sharedL10n.rel_ops_cap_unlock_source(widget.label)),
      content: TextField(
        key: const Key('vault-master'),
        controller: _password,
        obscureText: true,
        decoration: InputDecoration(
          hintText: context.sharedL10n.rel_ops_cap_master_password,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.sharedL10n.cancel),
        ),
        TextButton(
          key: const Key('confirm-unlock'),
          onPressed: () => Navigator.pop(context, _password.text),
          child: Text(context.sharedL10n.rel_ops_cap_unlock),
        ),
      ],
    );
  }
}

class _AgentPolicyScreenState extends State<AgentPolicyScreen> {
  AgentPolicy? _policy;
  SharedMetricsConsent? _metrics;
  String? _metricsNote;
  final _allowlist = TextEditingController();
  final _timeout = TextEditingController();
  final _limit = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _allowlist.dispose();
    _timeout.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final policy = await widget.admin.agentPolicy();
      if (!mounted) return;
      _allowlist.text = policy.allowlist.join('\n');
      _timeout.text = '${policy.approvalTimeout}';
      _limit.text = '${policy.checkpointLimit}';
      setState(() => _policy = policy);
    } catch (error) {
      if (mounted) setState(() => _error = _capabilityError(context, error));
    }
    try {
      final metrics = await widget.admin.sharedMetrics();
      if (!mounted) return;
      setState(() => _metrics = metrics);
    } on CapabilityException catch (error) {
      if (!mounted) return;
      setState(() {
        _metricsNote = error.methodMissing
            ? context
                  .sharedL10n
                  .rel_ops_cap_this_gateway_has_no_shared_metrics_consent_method
            : _capabilityError(context, error);
      });
    }
  }

  AgentPolicy? _edited() {
    final current = _policy;
    if (current == null) return null;
    return AgentPolicy(
      approvalMode: current.approvalMode,
      approvalTimeout: int.tryParse(_timeout.text.trim()) ?? -1,
      confirmMcpReload: current.confirmMcpReload,
      allowlist: [
        for (final line in _allowlist.text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ],
      checkpointsEnabled: current.checkpointsEnabled,
      checkpointLimit: int.tryParse(_limit.text.trim()) ?? -1,
      browserPrivateUrls: current.browserPrivateUrls,
      realBrowserProfile: current.realBrowserProfile,
    );
  }

  Future<void> _save(AgentPolicy policy) async {
    await widget.admin.saveAgentPolicy(policy);
    if (!mounted) return;
    setState(() => _policy = policy);
  }

  @override
  Widget build(BuildContext context) {
    final policy = _policy;
    return Scaffold(
      appBar: AppBar(title: Text(context.sharedL10n.rel_ops_cap_agent_policy)),
      body: policy == null
          ? Center(
              child: Text(
                _error ?? context.sharedL10n.rel_ops_cap_loading_policy,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) Text(_error!),
                DropdownButton<String>(
                  key: const Key('approval-mode'),
                  value: policy.approvalMode,
                  items: [
                    for (final mode in AgentPolicy.modes)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(_capabilityValue(context, mode)),
                      ),
                  ],
                  onChanged: (mode) {
                    if (mode == null) return;
                    setState(() {
                      _policy = AgentPolicy(
                        approvalMode: mode,
                        approvalTimeout: policy.approvalTimeout,
                        confirmMcpReload: policy.confirmMcpReload,
                        allowlist: policy.allowlist,
                        checkpointsEnabled: policy.checkpointsEnabled,
                        checkpointLimit: policy.checkpointLimit,
                        browserPrivateUrls: policy.browserPrivateUrls,
                        realBrowserProfile: policy.realBrowserProfile,
                      );
                    });
                  },
                ),
                TextField(
                  key: const Key('approval-timeout'),
                  controller: _timeout,
                  decoration: InputDecoration(
                    labelText: context.sharedL10n.rel_ops_cap_approval_timeout,
                  ),
                ),
                SwitchListTile(
                  key: const Key('mcp-reload-confirm'),
                  title: Text(
                    context.sharedL10n.rel_ops_cap_confirm_mcp_reloads,
                  ),
                  value: policy.confirmMcpReload,
                  onChanged: (value) => setState(() {
                    _policy = AgentPolicy(
                      approvalMode: policy.approvalMode,
                      approvalTimeout: policy.approvalTimeout,
                      confirmMcpReload: value,
                      allowlist: policy.allowlist,
                      checkpointsEnabled: policy.checkpointsEnabled,
                      checkpointLimit: policy.checkpointLimit,
                      browserPrivateUrls: policy.browserPrivateUrls,
                      realBrowserProfile: policy.realBrowserProfile,
                    );
                  }),
                ),
                TextField(
                  key: const Key('command-allowlist'),
                  controller: _allowlist,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: context.sharedL10n.rel_ops_cap_command_allowlist,
                  ),
                ),
                SwitchListTile(
                  key: const Key('checkpoints-enabled'),
                  title: Text(context.sharedL10n.rel_ops_cap_file_checkpoints),
                  value: policy.checkpointsEnabled,
                  onChanged: (value) => setState(() {
                    _policy = AgentPolicy(
                      approvalMode: policy.approvalMode,
                      approvalTimeout: policy.approvalTimeout,
                      confirmMcpReload: policy.confirmMcpReload,
                      allowlist: policy.allowlist,
                      checkpointsEnabled: value,
                      checkpointLimit: policy.checkpointLimit,
                      browserPrivateUrls: policy.browserPrivateUrls,
                      realBrowserProfile: policy.realBrowserProfile,
                    );
                  }),
                ),
                TextField(
                  key: const Key('checkpoint-limit'),
                  controller: _limit,
                  decoration: InputDecoration(
                    labelText: context.sharedL10n.rel_ops_cap_checkpoint_limit,
                  ),
                ),
                SwitchListTile(
                  key: const Key('private-urls'),
                  title: Text(
                    context.sharedL10n.rel_ops_cap_browser_private_urls,
                  ),
                  value: policy.browserPrivateUrls,
                  onChanged: (value) => setState(() {
                    _policy = AgentPolicy(
                      approvalMode: policy.approvalMode,
                      approvalTimeout: policy.approvalTimeout,
                      confirmMcpReload: policy.confirmMcpReload,
                      allowlist: policy.allowlist,
                      checkpointsEnabled: policy.checkpointsEnabled,
                      checkpointLimit: policy.checkpointLimit,
                      browserPrivateUrls: value,
                      realBrowserProfile: policy.realBrowserProfile,
                    );
                  }),
                ),
                SwitchListTile(
                  key: const Key('real-browser-profile'),
                  title: Text(
                    context.sharedL10n.rel_ops_cap_use_my_real_browser_profile,
                  ),
                  value: policy.realBrowserProfile,
                  onChanged: (value) => setState(() {
                    _policy = AgentPolicy(
                      approvalMode: policy.approvalMode,
                      approvalTimeout: policy.approvalTimeout,
                      confirmMcpReload: policy.confirmMcpReload,
                      allowlist: policy.allowlist,
                      checkpointsEnabled: policy.checkpointsEnabled,
                      checkpointLimit: policy.checkpointLimit,
                      browserPrivateUrls: policy.browserPrivateUrls,
                      realBrowserProfile: value,
                    );
                  }),
                ),
                TextButton(
                  key: const Key('policy-save'),
                  onPressed: () async {
                    final edited = _edited();
                    if (edited == null) return;
                    try {
                      await _save(edited);
                    } catch (error) {
                      if (mounted) {
                        setState(
                          () => _error = _capabilityError(context, error),
                        );
                      }
                    }
                  },
                  child: Text(context.sharedL10n.rel_ops_cap_save_policy),
                ),
                if (_metricsNote != null) Text(_metricsNote!),
                if (_metrics != null) ...[
                  SwitchListTile(
                    key: const Key('metrics-enabled'),
                    title: Text(
                      context
                          .sharedL10n
                          .rel_ops_cap_shared_metrics_for_this_profile,
                    ),
                    value: _metrics!.enabled,
                    onChanged: (enabled) async {
                      final next = await widget.admin.setSharedMetrics(
                        enabled: enabled,
                        send: enabled && _metrics!.send,
                      );
                      if (!mounted) return;
                      setState(() => _metrics = next);
                    },
                  ),
                  SwitchListTile(
                    key: const Key('metrics-send'),
                    title: Text(
                      context.sharedL10n.rel_ops_cap_send_shared_metrics,
                    ),
                    value: _metrics!.send,
                    onChanged: _metrics!.enabled
                        ? (send) async {
                            final next = await widget.admin.setSharedMetrics(
                              enabled: true,
                              send: send,
                            );
                            if (!mounted) return;
                            setState(() => _metrics = next);
                          }
                        : null,
                  ),
                ],
              ],
            ),
    );
  }
}

// Gateway-authored diagnostics and unknown wire values remain unchanged.
String _capabilityError(BuildContext context, Object error) {
  final reason = switch (error) {
    CapabilityException e => e.reason,
    VaultFormException e => e.reason,
    _ => null,
  };
  if (reason == null) return error.toString();
  return switch (reason) {
    CapabilityFailure.enterALabel =>
      context.sharedL10n.rel_ops_cap_error_enter_a_label,
    CapabilityFailure.enterAValidUrlLikeHttpsExampleCom =>
      context
          .sharedL10n
          .rel_ops_cap_error_enter_a_valid_url_like_https_example_com,
    CapabilityFailure.enterTheIdentifierAndPassword =>
      context.sharedL10n.rel_ops_cap_error_enter_the_identifier_and_password,
    CapabilityFailure.enterTheCardNameNumberExpiryAndSecurityCode =>
      context
          .sharedL10n
          .rel_ops_cap_error_enter_the_card_name_number_expiry_and_security_code,
    CapabilityFailure.enterTheStreetCityPostalCodeAndCountry =>
      context
          .sharedL10n
          .rel_ops_cap_error_enter_the_street_city_postal_code_and_country,
    CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead =>
      context
          .sharedL10n
          .rel_ops_cap_error_the_gateway_returned_a_response_that_could_not_be_read,
    CapabilityFailure.theGatewayRefusedTheRequestStatus =>
      context.sharedL10n
          .rel_ops_cap_error_the_gateway_refused_the_request_status(
            (error as CapabilityException).statusCode!,
          ),
    CapabilityFailure.thisConnectionHasNoGatewaySocketSoMethodIsUnavailable =>
      context.sharedL10n
          .rel_ops_cap_error_this_connection_has_no_gateway_socket_so_method_is_unavailable(
            (error as CapabilityException).method!,
          ),
    CapabilityFailure.chooseASkill =>
      context.sharedL10n.rel_ops_cap_error_choose_a_skill,
    CapabilityFailure.theSkillTextWasNotReturned =>
      context.sharedL10n.rel_ops_cap_error_the_skill_text_was_not_returned,
    CapabilityFailure.theSkillWasNotSaved =>
      context.sharedL10n.rel_ops_cap_error_the_skill_was_not_saved,
    CapabilityFailure.theSkillWasNotArchived =>
      context.sharedL10n.rel_ops_cap_error_the_skill_was_not_archived,
    CapabilityFailure.theSkillWasNotInstalled =>
      context.sharedL10n.rel_ops_cap_error_the_skill_was_not_installed,
    CapabilityFailure.skillUpdatesDidNotStart =>
      context.sharedL10n.rel_ops_cap_error_skill_updates_did_not_start,
    CapabilityFailure.theSkillWasNotRemoved =>
      context.sharedL10n.rel_ops_cap_error_the_skill_was_not_removed,
    CapabilityFailure.enterASkillOrPluginIdentifier =>
      context.sharedL10n.rel_ops_cap_error_enter_a_skill_or_plugin_identifier,
    CapabilityFailure.chooseAPlugin =>
      context.sharedL10n.rel_ops_cap_error_choose_a_plugin,
    CapabilityFailure.thePluginWasNotRemoved =>
      context.sharedL10n.rel_ops_cap_error_the_plugin_was_not_removed,
    CapabilityFailure.theDesktopHalfWasNotRemoved =>
      context.sharedL10n.rel_ops_cap_error_the_desktop_half_was_not_removed,
    CapabilityFailure.thisGatewayDidNotGiveThePluginAStableKey =>
      context
          .sharedL10n
          .rel_ops_cap_error_this_gateway_did_not_give_the_plugin_a_stable_key,
    CapabilityFailure.thePluginWasNotChanged =>
      context.sharedL10n.rel_ops_cap_error_the_plugin_was_not_changed,
    CapabilityFailure.chooseAServer =>
      context.sharedL10n.rel_ops_cap_error_choose_a_server,
    CapabilityFailure.nameTheServer =>
      context.sharedL10n.rel_ops_cap_error_name_the_server,
    CapabilityFailure.giveTheServerACommandOrAnHttpSUrl =>
      context
          .sharedL10n
          .rel_ops_cap_error_give_the_server_a_command_or_an_http_s_url,
    CapabilityFailure.chooseAToolset =>
      context.sharedL10n.rel_ops_cap_error_choose_a_toolset,
    CapabilityFailure.toolBackendStatusWasNotReturned =>
      context.sharedL10n.rel_ops_cap_error_tool_backend_status_was_not_returned,
    CapabilityFailure.chooseAProvider =>
      context.sharedL10n.rel_ops_cap_error_choose_a_provider,
    CapabilityFailure.thisProviderHasNoSetupAction =>
      context.sharedL10n.rel_ops_cap_error_this_provider_has_no_setup_action,
    CapabilityFailure.setupDidNotStart =>
      context.sharedL10n.rel_ops_cap_error_setup_did_not_start,
    CapabilityFailure.chooseATerminalBackend =>
      context.sharedL10n.rel_ops_cap_error_choose_a_terminal_backend,
    CapabilityFailure.nameTheConnector =>
      context.sharedL10n.rel_ops_cap_error_name_the_connector,
    CapabilityFailure.chooseAnAccount =>
      context.sharedL10n.rel_ops_cap_error_choose_an_account,
    CapabilityFailure.reloadTheConnectorPolicyBeforeChangingToolGrants =>
      context
          .sharedL10n
          .rel_ops_cap_error_reload_the_connector_policy_before_changing_tool_grants,
    CapabilityFailure.chooseAnItem =>
      context.sharedL10n.rel_ops_cap_error_choose_an_item,
    CapabilityFailure.chooseASource =>
      context.sharedL10n.rel_ops_cap_error_choose_a_source,
    CapabilityFailure.enterTheMasterPassword =>
      context.sharedL10n.rel_ops_cap_error_enter_the_master_password,
    CapabilityFailure.gatewayConfigWasNotReturned =>
      context.sharedL10n.rel_ops_cap_error_gateway_config_was_not_returned,
    CapabilityFailure.chooseAKnownApprovalMode =>
      context.sharedL10n.rel_ops_cap_error_choose_a_known_approval_mode,
    CapabilityFailure.useAPositiveLimit =>
      context.sharedL10n.rel_ops_cap_error_use_a_positive_limit,
    CapabilityFailure.thePolicyWasNotSaved =>
      context.sharedL10n.rel_ops_cap_error_the_policy_was_not_saved,
    CapabilityFailure.theServerWasNotRemoved =>
      context.sharedL10n.ng_h1ad_mcp_error_not_removed,
    CapabilityFailure.oauthFlowWasNotReturned =>
      context.sharedL10n.ng_h1ad_mcp_error_oauth_missing,
    CapabilityFailure.invalidAuthorizationUrl =>
      context.sharedL10n.ng_h1ad_mcp_error_invalid_auth_url,
    CapabilityFailure.theToolFilterWasNotSaved =>
      context.sharedL10n.ng_h1ad_mcp_error_filter_not_saved,
    CapabilityFailure.enterAtLeastOneApiKey =>
      context.sharedL10n.ng_h1ad_ts_error_enter_key,
    CapabilityFailure.theToolsetWasNotUpdated =>
      context.sharedL10n.ng_h1ad_ts_error_toggle_failed,
    CapabilityFailure.theApiKeysWereNotSaved =>
      context.sharedL10n.ng_h1ad_ts_error_keys_not_saved,
    CapabilityFailure.chooseAModel =>
      context.sharedL10n.ng_h1ad_ts_error_choose_model,
    CapabilityFailure.theModelWasNotSaved =>
      context.sharedL10n.ng_h1ad_ts_error_model_not_saved,
    CapabilityFailure.theSkillPreviewWasNotReturned =>
      context.sharedL10n.ng_h1ad_hub_error_preview_missing,
    CapabilityFailure.theMcpConfigWasNotSaved =>
      context.sharedL10n.ng_h1ad_mcp_error_config_not_saved,
    CapabilityFailure.redactedMcpCredentials =>
      context.sharedL10n.ng_h1ad_mcp_error_redacted_credentials,
    CapabilityFailure.skillNameRequired =>
      context.sharedL10n.ng_h1ad_skill_err_name_required,
    CapabilityFailure.skillNameTooLong =>
      context.sharedL10n.ng_h1ad_skill_err_name_too_long(skillMaxNameLength),
    CapabilityFailure.skillNameInvalid =>
      context.sharedL10n.ng_h1ad_skill_err_name_invalid,
    CapabilityFailure.skillCategoryTooLong =>
      context.sharedL10n.ng_h1ad_skill_err_category_too_long(
        skillMaxNameLength,
      ),
    CapabilityFailure.skillCategoryInvalid =>
      context.sharedL10n.ng_h1ad_skill_err_category_invalid,
    CapabilityFailure.skillDescriptionRequired =>
      context.sharedL10n.ng_h1ad_skill_err_description_required,
    CapabilityFailure.skillDescriptionTooLong =>
      context.sharedL10n.ng_h1ad_skill_err_description_too_long(
        skillMaxDescriptionLength,
      ),
    CapabilityFailure.skillBodyRequired =>
      context.sharedL10n.ng_h1ad_skill_err_body_required,
    CapabilityFailure.skillContentTooLong =>
      context.sharedL10n.ng_h1ad_skill_err_content_too_long(
        skillMaxContentChars,
      ),
    CapabilityFailure.theSkillWasNotCreated =>
      context.sharedL10n.ng_h1ad_skill_error_not_created,
    CapabilityFailure.pluginRefMustBeFullSha =>
      context.sharedL10n.ng_discover_git_ref_invalid,
  };
}

String _capabilityValue(BuildContext context, String value) => switch (value) {
  'manual' => context.sharedL10n.rel_ops_cap_value_manual,
  'smart' => context.sharedL10n.rel_ops_cap_value_smart,
  'off' => context.sharedL10n.rel_ops_cap_value_off,
  'safe' => context.sharedL10n.rel_ops_cap_value_safe,
  'caution' => context.sharedL10n.rel_ops_cap_value_caution,
  'dangerous' => context.sharedL10n.rel_ops_cap_value_dangerous,
  'blocked' => context.sharedL10n.rel_ops_cap_value_blocked,
  'clean' => context.sharedL10n.rel_ops_cap_value_clean,
  'ready' => context.sharedL10n.rel_ops_cap_value_ready,
  'available' => context.sharedL10n.rel_ops_cap_value_available,
  'unavailable' => context.sharedL10n.rel_ops_cap_value_unavailable,
  'enabled' => context.sharedL10n.rel_ops_cap_value_enabled,
  'disabled' => context.sharedL10n.rel_ops_cap_value_disabled,
  'active' => context.sharedL10n.rel_ops_cap_value_active,
  'inactive' => context.sharedL10n.rel_ops_cap_value_inactive,
  'installed' => context.sharedL10n.rel_ops_cap_value_installed,
  'missing' => context.sharedL10n.rel_ops_cap_value_missing,
  'configured' => context.sharedL10n.rel_ops_cap_value_configured,
  'not_configured' => context.sharedL10n.rel_ops_cap_value_not_configured,
  'error' => context.sharedL10n.rel_ops_cap_value_error,
  'unknown' => context.sharedL10n.rel_ops_cap_value_unknown,
  'login' => context.sharedL10n.rel_ops_cap_value_login,
  'address' => context.sharedL10n.rel_ops_cap_value_address,
  'payment' => context.sharedL10n.rel_ops_cap_value_payment,
  _ => value,
};
