import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../nextgen/data/discover/directory_clients.dart' as ng_dir;
import '../../nextgen/data/discover/discover_models.dart' as ng_discover;
import '../../nextgen/data/discover/plugin_catalog_client.dart'
    as ng_cat_client;
import '../../nextgen/data/nextgen_gateway.dart' show NgConnectionPhase;
import '../../nextgen/nextgen_l10n.dart';
import '../../nextgen/ui/space_loading_bar.dart';
import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/nextgen_scope.dart';
import '../../nextgen/ui/widgets.dart';
import '../l10n/l10n.dart';
import '../parked_automotive.dart';
import 'capability_admin.dart';
import 'discover_artwork.dart';
import 'discover_controller.dart';
import 'discover_detail_sheet.dart';
import 'discover_models.dart';
import 'discover_operation_feedback.dart';

/// Shared reachable Discover Plugins, Tools & Skills view used by both
/// `NgMorePage` / sidebar (`NgDiscoverPage`) and `CapabilityAdminScreen`
/// (`Discover` tab).
class DiscoverCatalogueView extends StatefulWidget {
  const DiscoverCatalogueView({
    super.key,
    required this.admin,
    this.owner,
    this.publicPluginFeedFetcher,
    this.initialCategory = DiscoverCategory.skills,
    this.initialKindFilter,
    this.isGatewayConnected = true,
    this.onOpenHost,
    this.onSwitchTarget,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
    this.automotiveOverride,
    this.prefs,
    this.catalogClient,
    this.clawHubClient,
    this.browseShClient,
    this.controllerForTesting,
    this.cacheClock,
  });

  final CapabilityAdmin admin;
  final DiscoverOwnerSnapshot? owner;
  final DiscoverPublicPluginFeedFetcher? publicPluginFeedFetcher;
  final DiscoverCategory initialCategory;
  final DiscoverKindFilter? initialKindFilter;
  final bool isGatewayConnected;
  final VoidCallback? onOpenHost;
  final VoidCallback? onSwitchTarget;

  @visibleForTesting
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @visibleForTesting
  final bool? debugInlineVideoSupported;

  @visibleForTesting
  final bool? automotiveOverride;

  final SharedPreferences? prefs;
  final ng_cat_client.PluginCatalogClient? catalogClient;
  final ng_dir.ClawHubClient? clawHubClient;
  final ng_dir.BrowseShClient? browseShClient;

  @visibleForTesting
  final DiscoverController? controllerForTesting;

  @visibleForTesting
  final DateTime Function()? cacheClock;

  @override
  State<DiscoverCatalogueView> createState() => _DiscoverCatalogueViewState();
}

class _DiscoverCatalogueViewState extends State<DiscoverCatalogueView> {
  DiscoverController? _ownedController;
  late DiscoverController _controller;
  final _searchController = TextEditingController();
  late final ScrollController _catalogueScroll;
  final List<DiscoverModalCloser> _activeClosers = <DiscoverModalCloser>[];

  String? _actionBanner;
  bool _actionBannerIsError = false;
  bool _ownerChangedNotice = false;
  bool _noticeDismissed = false;
  bool _opening = true;

  bool get _isParked => widget.automotiveOverride ?? isParkedAutomotive;

  @override
  void initState() {
    super.initState();
    final initialOwner =
        widget.owner ??
        DiscoverOwnerSnapshot.fallback(
          profile: widget.admin.profile,
          gatewayIdentity: widget.admin,
        );
    final controller =
        widget.controllerForTesting ??
        DiscoverController(
          admin: widget.admin,
          owner: initialOwner,
          initialCategory: widget.initialCategory,
          initialKindFilter: widget.initialKindFilter,
          publicPluginFeedFetcher: widget.publicPluginFeedFetcher,
          prefs: widget.prefs,
          catalogClient: widget.catalogClient,
          clawHubClient: widget.clawHubClient,
          browseShClient: widget.browseShClient,
          isGatewayConnected: widget.isGatewayConnected,
          cacheClock: widget.cacheClock,
          cacheMetadata: true,
        );
    if (widget.controllerForTesting == null) {
      _ownedController = controller;
    }
    _controller = controller;
    _catalogueScroll = ScrollController(
      initialScrollOffset: controller.cachedScrollOffset,
    );
    _catalogueScroll.addListener(_rememberScroll);
    _searchController.text = controller.query;
    _opening = !controller.hasCachedMetadata;
    _controller.onOwnerInvalidated = _handleOwnerInvalidated;
    if (widget.controllerForTesting != null) {
      if (widget.initialKindFilter != null &&
          widget.initialKindFilter != _controller.kindFilter) {
        _controller.setKindFilter(widget.initialKindFilter!);
      } else if (widget.initialKindFilter == null &&
          widget.initialCategory != _controller.category) {
        _controller.setCategory(widget.initialCategory);
      }
    }
    if (!_isParked) {
      // Paint navigation and honest loading feedback before cache hydration.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadOpening());
      });
    }
  }

  void _rememberScroll() {
    if (_catalogueScroll.hasClients) {
      _controller.saveScrollOffset(_catalogueScroll.offset);
    }
  }

  Future<void> _loadOpening() async {
    try {
      await _controller.loadInitial();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncScopeBinding();
  }

  @override
  void didUpdateWidget(covariant DiscoverCatalogueView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.admin != widget.admin ||
        oldWidget.owner != widget.owner ||
        oldWidget.publicPluginFeedFetcher != widget.publicPluginFeedFetcher ||
        oldWidget.isGatewayConnected != widget.isGatewayConnected) {
      _syncScopeBinding(forceAdmin: true);
    }
  }

  void _syncScopeBinding({bool forceAdmin = false}) {
    final oldEpoch = _controller.epoch;
    final scope = NgScope.maybeOf(context);
    if (widget.owner != null) {
      _controller.updateBinding(
        admin: widget.admin,
        nextOwner: widget.owner!,
        publicPluginFeedFetcher: widget.publicPluginFeedFetcher,
        isGatewayConnected: widget.isGatewayConnected,
      );
      _syncRestoredPresentation(oldEpoch);
      return;
    }
    if (scope != null) {
      final gw = scope.gateway;
      DiscoverController.observeCatalogueChanges(
        gw,
        gw.events.map((event) => event.type),
        gw.reconnected,
      );
      final nextOwner = DiscoverOwnerSnapshot.fromConnection(
        gw.connection,
        gatewayIdentity: gw,
        profileOverride: gw.profile,
      );
      final nextAdmin = forceAdmin ? widget.admin : gw.capabilityAdmin();
      final gwConnected = !widget.isGatewayConnected
          ? false
          : (gw.state.phase != NgConnectionPhase.failed &&
                gw.state.phase != NgConnectionPhase.sessionExpired);
      _controller.updateBinding(
        admin: nextAdmin,
        nextOwner: nextOwner,
        publicPluginFeedFetcher: widget.publicPluginFeedFetcher,
        isGatewayConnected: gwConnected,
      );
      _syncRestoredPresentation(oldEpoch);
      return;
    }
    if (forceAdmin) {
      _controller.updateBinding(
        admin: widget.admin,
        nextOwner: DiscoverOwnerSnapshot.fallback(
          profile: widget.admin.profile,
          gatewayIdentity: widget.admin,
        ),
        publicPluginFeedFetcher: widget.publicPluginFeedFetcher,
        isGatewayConnected: widget.isGatewayConnected,
      );
      _syncRestoredPresentation(oldEpoch);
    }
  }

  void _syncRestoredPresentation(int previousEpoch) {
    if (previousEpoch == _controller.epoch) return;
    if (_searchController.text != _controller.query) {
      _searchController.text = _controller.query;
    }
    final offset = _controller.cachedScrollOffset;
    final epoch = _controller.epoch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          epoch != _controller.epoch ||
          !_catalogueScroll.hasClients) {
        return;
      }
      _catalogueScroll.jumpTo(
        offset.clamp(0, _catalogueScroll.position.maxScrollExtent),
      );
    });
  }

  void _handleOwnerInvalidated() {
    for (final closer in List<DiscoverModalCloser>.from(_activeClosers)) {
      closer();
    }
    _activeClosers.clear();
    if (!mounted) return;
    _searchController.clear();
    setState(() {
      // The new owner's own load statuses now drive progress. An outstanding
      // opening request for the previous owner must not hold this UI loading.
      _opening = false;
      _ownerChangedNotice = true;
      _actionBanner = null;
      _actionBannerIsError = false;
    });
  }

  void _registerCloser(DiscoverModalCloser closer) {
    _activeClosers.add(closer);
  }

  @override
  void dispose() {
    _controller.onOwnerInvalidated = null;
    _catalogueScroll.removeListener(_rememberScroll);
    _catalogueScroll.dispose();
    _ownedController?.releaseView();
    _searchController.dispose();
    super.dispose();
  }

  static final Object _feedbackZoneKey = Object();

  Future<void> _prepareAction({
    required String keyId,
    required String name,
    required String verb,
    String source = '',
    String version = '',
    String ref = '',
    required Future<void> Function() action,
  }) => _controller.prepareOperation(
    keyId: keyId,
    name: name,
    verb: verb,
    source: source,
    version: version,
    ref: ref,
    action: () => runZoned(action, zoneValues: {_feedbackZoneKey: keyId}),
  );

  void _setBanner(String? message, {bool isError = false}) {
    if (isError && message != null) message = redactLogText(message);
    final preparingKey = Zone.current[_feedbackZoneKey];
    if (isError && message != null && preparingKey is String) {
      _controller.failPreparation(preparingKey, message);
    }
    if (!mounted) return;
    setState(() {
      _actionBanner = message;
      _actionBannerIsError = isError;
      if (message != null) _ownerChangedNotice = false;
    });
  }

  Future<void> _submitSearch() async {
    _setBanner(null);
    final q = _searchController.text;
    _controller.setQuery(q);
    await Future.wait([
      if (_controller.showsSkills && _controller.isGatewayConnected)
        _controller.searchSkillsHub(q),
      _controller.searchExternalSkills(),
    ]);
  }

  Future<void> _installSkillFlow(DiscoverSkillItem item) => _prepareAction(
    keyId: item.keyId,
    name: item.displayName,
    verb: 'install',
    source: item.identifier,
    version: item.version ?? '',
    action: () => _installSkillFlowNow(item),
  );

  Future<void> _installSkillFlowNow(DiscoverSkillItem item) async {
    final l10n = context.sharedL10n;
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    if (!_controller.isGatewayConnected ||
        _controller.isInstallBlocked(item.keyId)) {
      return;
    }

    final sourceLabel = item.identifier.isNotEmpty
        ? item.identifier
        : item.name;
    final isCommunity =
        item.discoverTier == ng_discover.DiscoverTier.community ||
        item.discoverTier == ng_discover.DiscoverTier.unknown;
    final confirmed = await showDiscoverInstallConfirmDialog(
      context,
      owner: capturedOwner,
      itemName: item.displayName,
      source: sourceLabel,
      isPlugin: false,
      isCommunity: isCommunity,
      registerCloser: _registerCloser,
    );
    if (!confirmed ||
        !mounted ||
        !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
      return;
    }

    try {
      final result = await _controller.installSkill(item);
      if (!mounted ||
          result == null ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      if (result.installed) {
        if (_controller.operationFor(item.keyId)?.stage ==
            DiscoverOperationStage.ready) {
          _setBanner(
            l10n.ng_discover_install_success(
              item.name,
              capturedOwner.targetLabel,
            ),
          );
        } else {
          _setBanner(null);
        }
        return;
      }
      if (result.scan.blocked) {
        _setBanner(
          l10n.rel_ops_cap_install_blocked(
            result.scan.verdict,
            result.scan.findings.join('; '),
          ),
          isError: true,
        );
        return;
      }
      if (result.scan.caution) {
        await _showSkillCautionUnavailableDialog(
          item.name,
          sourceLabel,
          capturedOwner,
          result.scan.findings,
        );
        return;
      }
      final state = _controller.installRecordFor(item.keyId);
      if (state?.status == DiscoverInstallStatus.failed) {
        _setBanner(
          l10n.ng_discover_install_failed(state!.errorMessage ?? ''),
          isError: true,
        );
      } else if (state?.status == DiscoverInstallStatus.outcomeUnknown) {
        _setBanner(l10n.ng_discover_install_outcome_unknown, isError: true);
      } else {
        _setBanner(
          l10n.ng_discover_install_spawned_pending(capturedOwner.targetLabel),
        );
      }
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      final uncertain = _controller.uncertainMessageFor(item.keyId);
      _setBanner(
        uncertain != null ? l10n.ng_discover_install_outcome_unknown : '$error',
        isError: true,
      );
    }
  }

  Future<void> _showSkillCautionUnavailableDialog(
    String name,
    String identifier,
    DiscoverOwnerSnapshot owner,
    List<String> findings,
  ) async {
    final nav = Navigator.of(context);
    var closed = false;
    _registerCloser(() {
      if (!closed && nav.canPop()) {
        closed = true;
        nav.pop();
      }
    });
    final l10n = context.sharedL10n;
    final c = NgColors.of(context);
    final command = 'hermes skills install $identifier --force';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('discover-skill-caution-unavailable'),
        backgroundColor: c.surface,
        title: Text(l10n.ng_discover_skill_scan_caution_title(name)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.ng_discover_skill_caution_unavailable(command),
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
              if (findings.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  findings.join('; '),
                  style: NgType.caption.copyWith(color: c.warning),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('discover-skill-caution-close'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    closed = true;
  }

  Future<void> _toggleSkillFlow(DiscoverSkillItem item, bool enabled) async {
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    try {
      await _controller.setSkillEnabled(item, enabled);
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
    }
  }

  Future<void> _removeSkillFlow(DiscoverSkillItem item) async {
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    final confirmed = await showDiscoverRemoveConfirmDialog(
      context,
      owner: capturedOwner,
      itemName: item.name,
      registerCloser: _registerCloser,
    );
    if (!confirmed ||
        !mounted ||
        !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
      return;
    }
    try {
      await _controller.uninstallSkill(item);
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
    }
  }

  Future<void> _installPluginFlow(DiscoverPluginItem item) => _prepareAction(
    keyId: item.keyId,
    name: item.displayName,
    verb: 'install',
    source: item.installIdentifier,
    version: item.version,
    ref: item.sha,
    action: () => _installPluginFlowNow(item),
  );

  Future<void> _installPluginFlowNow(DiscoverPluginItem item) async {
    final l10n = context.sharedL10n;
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    if (!_controller.isGatewayConnected ||
        _controller.isInstallBlocked(item.keyId)) {
      return;
    }

    final confirmedIdentifier = item.installIdentifier.trim();
    if (confirmedIdentifier.isEmpty) {
      _setBanner(l10n.ng_discover_error_title, isError: true);
      return;
    }

    final removed =
        _controller.findRemovedMatch(item.name) ??
        _controller.findRemovedMatch(item.repo) ??
        _controller.findRemovedMatch(confirmedIdentifier);
    if (removed != null) {
      _setBanner(
        l10n.ng_discover_removed_blocked(
          removed.reason.isEmpty ? removed.name : removed.reason,
        ),
        isError: true,
      );
      return;
    }

    var commitSha = item.sha.trim().toLowerCase();
    final components = <String>[];
    final warnings = <String>[
      if (isInsecurePluginSource(confirmedIdentifier))
        l10n.ng_discover_insecure_scheme_warning,
      ...item.knownIssues,
    ];

    if (commitSha.isEmpty || !isFullCommitSha(commitSha)) {
      try {
        final inspected = await _controller.inspectPluginSource(
          confirmedIdentifier,
        );
        if (!mounted ||
            !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
          return;
        }
        if (!inspected.ok ||
            inspected.sha == null ||
            !isFullCommitSha(inspected.sha!)) {
          _setBanner(
            inspected.error ?? l10n.ng_discover_git_ref_invalid,
            isError: true,
          );
          return;
        }
        commitSha = inspected.sha!.toLowerCase();
        if (inspected.agent) {
          components.add(l10n.ng_discover_detail_component_agent);
        }
        if (inspected.desktop) {
          components.add(l10n.ng_discover_detail_component_desktop);
        }
        warnings.addAll(inspected.warnings);
      } catch (error) {
        if (!mounted ||
            !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
          return;
        }
        _setBanner('$error', isError: true);
        return;
      }
    }

    final confirmedSource = DiscoverConfirmedPluginSource(
      catalogName: item.name,
      repo: item.repo,
      subdir: item.subdir,
      identifier: confirmedIdentifier,
      sha: commitSha,
    );

    final isCommunity =
        item.discoverTier == ng_discover.DiscoverTier.community ||
        item.discoverTier == ng_discover.DiscoverTier.unknown;
    final confirmed = await showDiscoverInstallConfirmDialog(
      context,
      owner: capturedOwner,
      itemName: item.displayName,
      source: confirmedSource.identifier,
      isPlugin: true,
      isCommunity: isCommunity,
      commitSha: confirmedSource.sha,
      version: item.version,
      permissions: [
        ...item.providesTools,
        ...item.providesHooks,
        ...item.providesMiddleware,
      ],
      requirements: [
        if (item.requiresHermes.isNotEmpty)
          '${l10n.ng_discover_detail_requires_hermes}: ${item.requiresHermes}',
        if (item.platforms.isNotEmpty)
          '${l10n.ng_discover_detail_platforms}: ${item.platforms.join(', ')}',
      ],
      components: components,
      warnings: warnings,
      setupEnv: item.requiresEnv,
      registerCloser: _registerCloser,
    );
    if (!confirmed ||
        !mounted ||
        !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
      return;
    }

    // Re-verify immediately before dispatch so inspect/confirm -> dispatch
    // catalogue drift or kill-list additions refuse before any install RPC.
    try {
      await _controller.verifyCatalogSourceBeforeDispatch(
        confirmedSource,
        capturedEpoch: capturedEpoch,
        capturedOwner: capturedOwner,
      );
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
      return;
    }

    await _executePluginInstall(
      capturedEpoch: capturedEpoch,
      capturedOwner: capturedOwner,
      itemName: item.displayName,
      catalogName: item.name,
      identifier: confirmedSource.identifier,
      ref: confirmedSource.sha,
    );
  }

  Future<void> _executePluginInstall({
    required int capturedEpoch,
    required DiscoverOwnerSnapshot capturedOwner,
    required String itemName,
    String identifier = '',
    String? catalogName,
    required String ref,
  }) async {
    final l10n = context.sharedL10n;
    try {
      final outcome = await _controller.installPlugin(
        identifier: identifier,
        catalogName: catalogName,
        ref: ref,
      );
      if (!mounted ||
          outcome == null ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      if (!outcome.ok) {
        final msg = outcome.scanBlocked
            ? l10n.rel_ops_cap_the_scan_blocked_this_plugin
            : outcome.consentRequired
            ? l10n.rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet
            : (outcome.message ?? l10n.rel_ops_cap_the_plugin_was_not_changed);
        _setBanner(
          outcome.lines.isEmpty ? msg : '$msg (${outcome.lines.join('; ')})',
          isError: true,
        );
        return;
      }
      final name = outcome.pluginName ?? itemName;
      if (outcome.missingEnv.isNotEmpty) {
        _setBanner(
          l10n.ng_discover_setup_banner(name, outcome.missingEnv.join(', ')),
        );
      } else if (_controller
              .operationFor('plugin:${catalogName ?? identifier}')
              ?.stage ==
          DiscoverOperationStage.ready) {
        _setBanner(
          l10n.ng_discover_install_success(name, capturedOwner.targetLabel),
        );
      } else {
        _setBanner(null);
      }
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      final keyId = 'plugin:${catalogName ?? identifier}';
      final uncertain = _controller.uncertainMessageFor(keyId);
      _setBanner(
        uncertain != null ? l10n.ng_discover_install_outcome_unknown : '$error',
        isError: true,
      );
    }
  }

  Future<void> _openGitPluginInstallSheet() async {
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    await showDiscoverGitPluginInstallSheet(
      context,
      controller: _controller,
      registerCloser: _registerCloser,
      onConfirmedGitInstall:
          ({
            required String identifier,
            required String commitSha,
            List<String> components = const [],
            List<String> warnings = const [],
          }) async {
            if (!mounted ||
                !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
              return;
            }
            final confirmed = await showDiscoverInstallConfirmDialog(
              context,
              owner: capturedOwner,
              itemName: identifier,
              source: identifier,
              isPlugin: true,
              commitSha: commitSha,
              components: components,
              warnings: warnings,
              registerCloser: _registerCloser,
            );
            if (!confirmed ||
                !mounted ||
                !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
              return;
            }
            await _executePluginInstall(
              capturedEpoch: capturedEpoch,
              capturedOwner: capturedOwner,
              itemName: identifier,
              identifier: identifier,
              ref: commitSha,
            );
          },
    );
  }

  Future<void> _togglePluginFlow(DiscoverPluginItem item, bool enabled) async {
    final l10n = context.sharedL10n;
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    try {
      final outcome = await _controller.togglePlugin(item, enabled);
      if (!mounted ||
          outcome == null ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      if (!enabled && outcome.restartRequired) {
        _setBanner(l10n.ng_discover_disable_still_running(item.displayName));
      } else if (outcome.missingDependencies.isNotEmpty) {
        _setBanner(
          l10n.ng_discover_missing_deps_banner(
            item.displayName,
            outcome.missingDependencies.join(', '),
          ),
        );
      }
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
    }
  }

  Future<void> _updatePluginFlow(DiscoverPluginItem item) {
    final epoch = _controller.epoch;
    final owner = _controller.owner;
    final l10n = context.sharedL10n;
    return _prepareAction(
      keyId: item.keyId,
      name: item.displayName,
      verb: 'update',
      source: item.installIdentifier,
      version: _controller.catalogueVersionFor(item),
      ref: item.sha,
      action: () async {
        final confirmed = await showDiscoverInstallConfirmDialog(
          context,
          owner: owner,
          itemName: item.displayName,
          source: item.installIdentifier,
          isPlugin: true,
          isUpdate: true,
          commitSha: item.sha,
          version: _controller.catalogueVersionFor(item),
          permissions: [
            ...item.providesTools,
            ...item.providesHooks,
            ...item.providesMiddleware,
          ],
          setupEnv: item.requiresEnv,
          warnings: item.knownIssues,
          requirements: [
            if (item.requiresHermes.isNotEmpty)
              '${l10n.ng_discover_detail_requires_hermes}: ${item.requiresHermes}',
            if (item.platforms.isNotEmpty)
              '${l10n.ng_discover_detail_platforms}: ${item.platforms.join(', ')}',
          ],
          registerCloser: _registerCloser,
        );
        if (!confirmed || !mounted || !_controller.isEpochCurrent(epoch, owner)) {
          return;
        }
        await _updatePluginFlowNow(item);
      },
    );
  }

  Future<void> _updatePluginFlowNow(DiscoverPluginItem item) async {
    final l10n = context.sharedL10n;
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    try {
      final result = await _controller.updatePlugin(item);
      if (!mounted ||
          result == null ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      if (!result.ok) {
        if (result.consentRequired) {
          final accept = await _confirmPluginUpdateConsent(
            item.displayName,
            result.lines,
          );
          if (accept &&
              mounted &&
              _controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
            final accepted = await _controller.updatePlugin(
              item,
              acceptCapabilities: true,
            );
            if (accepted != null &&
                accepted.ok &&
                mounted &&
                _controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
              _announcePluginUpdateResult(l10n, item.displayName, accepted);
            }
          }
          return;
        }
        if (result.scanBlocked) {
          final force = await _confirmPluginScanBypass(
            item.displayName,
            result.lines,
          );
          if (force &&
              mounted &&
              _controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
            final forced = await _controller.updatePlugin(item, force: true);
            if (forced != null &&
                forced.ok &&
                mounted &&
                _controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
              _announcePluginUpdateResult(l10n, item.displayName, forced);
            }
          }
          return;
        }
        _setBanner(
          result.message ?? l10n.rel_ops_cap_the_plugin_was_not_changed,
          isError: true,
        );
        return;
      }
      _announcePluginUpdateResult(l10n, item.displayName, result);
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
    }
  }

  void _announcePluginUpdateResult(
    AppLocalizations l10n,
    String displayName,
    PluginMutation result,
  ) {
    if (result.loadError?.trim().isNotEmpty ?? false) {
      _setBanner(result.loadError!, isError: true);
      return;
    }
    if (result.missingDependencies.isNotEmpty) {
      _setBanner(
        l10n.ng_discover_missing_deps_banner(
          displayName,
          result.missingDependencies.join(', '),
        ),
      );
      return;
    }
    if (result.restartRequired ||
        (!result.unchanged && !result.gatewayReloaded)) {
      _setBanner(l10n.ng_discover_update_restart_banner(displayName));
    }
  }

  Future<bool> _confirmPluginUpdateConsent(
    String name,
    List<String> lines,
  ) async {
    final nav = Navigator.of(context);
    var closed = false;
    _registerCloser(() {
      if (!closed && nav.canPop()) {
        closed = true;
        nav.pop(false);
      }
    });
    final l10n = context.sharedL10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(name),
        content: SingleChildScrollView(
          child: Text(
            [
              l10n.rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet,
              ...lines,
            ].join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.rel_ops_cap_accept_capabilities),
          ),
        ],
      ),
    );
    closed = true;
    return confirmed == true;
  }

  Future<bool> _confirmPluginScanBypass(String name, List<String> lines) async {
    final nav = Navigator.of(context);
    var closed = false;
    _registerCloser(() {
      if (!closed && nav.canPop()) {
        closed = true;
        nav.pop(false);
      }
    });
    final l10n = context.sharedL10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.rel_ops_cap_install_despite_scan(name)),
        content: SingleChildScrollView(
          child: Text(
            [l10n.rel_ops_cap_scan_warning(name), ...lines].join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.rel_ops_cap_install_anyway(name)),
          ),
        ],
      ),
    );
    closed = true;
    return confirmed == true;
  }

  Future<void> _removePluginFlow(DiscoverPluginItem item) async {
    final capturedEpoch = _controller.epoch;
    final capturedOwner = _controller.owner;
    final confirmed = await showDiscoverRemoveConfirmDialog(
      context,
      owner: capturedOwner,
      itemName: item.displayName,
      registerCloser: _registerCloser,
    );
    if (!confirmed ||
        !mounted ||
        !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
      return;
    }
    try {
      await _controller.removePlugin(item);
    } catch (error) {
      if (!mounted ||
          !_controller.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      _setBanner('$error', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    if (_isParked) {
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: NgEmpty(
            key: const Key('discover-automotive-disabled'),
            icon: Icons.directions_car_outlined,
            title: l10n.ng_discover_title,
            body: l10n.ng_discover_disconnected_reason,
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final kind = _controller.kindFilter;
        final isAll = kind == DiscoverKindFilter.all;
        final isSkills = kind == DiscoverKindFilter.skills;
        final skillItems = (isSkills || isAll)
            ? _controller.buildSkillItems()
            : const <DiscoverSkillItem>[];
        final pluginItems = (!isSkills || isAll)
            ? _controller.buildPluginItems()
            : const <DiscoverPluginItem>[];

        final rows = <Widget>[
          _buildHeaderRow(c, l10n),
          if (!_controller.isGatewayConnected) ...[
            const SizedBox(height: 4),
            _BannerCard(
              key: const ValueKey('discover-disconnected-banner'),
              text: l10n.ng_discover_disconnected_banner,
              color: c.warning,
              background: c.warningSoft,
            ),
          ],
          if (!_controller.noticeAccepted &&
              (!_noticeDismissed || _controller.pluginCatalogNeedsConsent)) ...[
            const SizedBox(height: 4),
            _buildNoticeCard(c, l10n),
          ],
          const SizedBox(height: 4),
          _buildCategoryControls(c, l10n),
          const SizedBox(height: 4),
          _buildTopicCategoryChips(c),
          const SizedBox(height: 4),
          _buildSearchAndActions(c, l10n, isSkills, isAll),
          const SizedBox(height: 4),
          _buildFilterControls(c, l10n, isSkills, isAll),
          if (_ownerChangedNotice) ...[
            const SizedBox(height: 10),
            _BannerCard(
              key: const Key('discover-owner-changed-banner'),
              text: l10n.ng_discover_owner_changed,
              color: c.warning,
              background: c.warningSoft,
            ),
          ],
          if (_actionBanner != null) ...[
            const SizedBox(height: 10),
            _BannerCard(
              key: const Key('discover-action-banner'),
              text: _actionBanner!,
              color: _actionBannerIsError ? c.danger : c.accentText,
              background: _actionBannerIsError ? c.dangerSoft : c.accentSoft,
            ),
          ],
          if (_controller.pendingRestartKeys.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BannerCard(
              key: const Key('discover-restart-banner'),
              text: l10n.ng_discover_restart_banner,
              color: c.warning,
              background: c.warningSoft,
              actionLabel: widget.onOpenHost != null
                  ? l10n.ng_host_browser_open_host
                  : null,
              onAction: widget.onOpenHost,
            ),
          ],
          ..._buildUpdateBanner(c, l10n, isSkills, isAll),
          const SizedBox(height: 4),
          if (isAll)
            ..._buildHomeBody(c, l10n, skillItems, pluginItems)
          else if (isSkills)
            ..._buildSkillsBody(c, l10n, skillItems)
          else
            ..._buildPluginsBody(c, l10n, pluginItems),
        ];
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                if (_controller.latestOperation != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.38,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DiscoverOperationFeedback(
                        controller: _controller,
                        onOpenSetup: widget.onOpenHost,
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    key: const Key('discover-list'),
                    controller: _catalogueScroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: rows.length,
                    itemBuilder: (_, index) => rows[index],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNoticeCard(NgColors c, AppLocalizations l10n) {
    return NgCard(
      key: const ValueKey('discover-notice-card'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.explore_outlined, color: c.accentText, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.ng_discover_notice_title,
                  style: NgType.label.copyWith(color: c.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            l10n.ng_discover_notice_body,
            style: NgType.caption.copyWith(color: c.text2),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton(
                key: const ValueKey('discover-notice-continue'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  setState(() => _noticeDismissed = false);
                  unawaited(_controller.acceptNotice());
                },
                child: Text(l10n.ng_discover_notice_continue),
              ),
              TextButton(
                key: const ValueKey('discover-notice-not-now'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  setState(() => _noticeDismissed = true);
                  unawaited(_controller.revokeNotice());
                },
                child: Text(l10n.ng_discover_notice_not_now),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderRow(NgColors c, AppLocalizations l10n) {
    final sourceLabel = _controller.showsPluginsOrTools
        ? switch (_controller.pluginCatalogSource) {
            DiscoverPluginCatalogSource.gateway =>
              l10n.ng_discover_source_gateway,
            DiscoverPluginCatalogSource.desktopPublicFeed =>
              l10n.ng_discover_source_public_feed,
            DiscoverPluginCatalogSource.none => null,
          }
        : null;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        NgPill(
          _controller.owner.targetLabel,
          key: const Key('discover-target-pill'),
          icon: Icons.dns_outlined,
          tone: NgTone.neutral,
        ),
        if (widget.onSwitchTarget != null)
          TextButton(
            key: const ValueKey('discover-switch-target'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: widget.onSwitchTarget,
            child: Text(
              l10n.ng_discover_switch_target,
              style: NgType.caption.copyWith(
                color: c.accentText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (sourceLabel != null)
          NgPill(
            sourceLabel,
            key: const Key('discover-source-origin-pill'),
            icon: Icons.verified_outlined,
            tone: NgTone.accent,
          ),
        if (_controller.pluginCatalogIsStale)
          NgPill(
            l10n.ng_discover_stale_cache,
            key: const Key('discover-stale-pill'),
            icon: Icons.cloud_off_outlined,
            tone: NgTone.warning,
          ),
      ],
    );
  }

  Widget _buildCategoryControls(NgColors c, AppLocalizations l10n) {
    final kind = _controller.kindFilter;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const ValueKey('discover-kind-all'),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            label: Text(l10n.ng_discover_kind_all),
            selected: kind == DiscoverKindFilter.all,
            onSelected: (_) =>
                _controller.setKindFilter(DiscoverKindFilter.all),
          ),
          const SizedBox(width: 8),
          KeyedSubtree(
            key: const ValueKey('discover-kind-plugin'),
            child: ChoiceChip(
              key: const Key('discover-category-plugins'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(l10n.ng_discover_kind_plugins),
              selected: kind == DiscoverKindFilter.plugins,
              onSelected: (_) =>
                  _controller.setKindFilter(DiscoverKindFilter.plugins),
            ),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const ValueKey('discover-kind-tool'),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            label: Text(l10n.ng_discover_kind_tools),
            selected: kind == DiscoverKindFilter.tools,
            onSelected: (_) =>
                _controller.setKindFilter(DiscoverKindFilter.tools),
          ),
          const SizedBox(width: 8),
          KeyedSubtree(
            key: const ValueKey('discover-kind-skill'),
            child: ChoiceChip(
              key: const Key('discover-category-skills'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(l10n.ng_discover_kind_skills),
              selected: kind == DiscoverKindFilter.skills,
              onSelected: (_) =>
                  _controller.setKindFilter(DiscoverKindFilter.skills),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicCategoryChips(NgColors c) {
    return SingleChildScrollView(
      key: const ValueKey('discover-category-chips'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in DiscoverTopicCategory.values) ...[
            FilterChip(
              key: ValueKey('discover-cat-${category.name}'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(discoverCategoryLabel(context, category)),
              selected: _controller.selectedTopicCategories.contains(category),
              showCheckmark: false,
              labelStyle: NgType.caption.copyWith(
                color: _controller.selectedTopicCategories.contains(category)
                    ? c.accentText
                    : c.text2,
                fontWeight:
                    _controller.selectedTopicCategories.contains(category)
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
              selectedColor: c.accentSoft,
              backgroundColor: c.surface,
              side: BorderSide(
                color: _controller.selectedTopicCategories.contains(category)
                    ? c.accent
                    : c.stroke,
              ),
              shape: const StadiumBorder(),
              onSelected: (_) => _controller.toggleTopicCategory(category),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchAndActions(
    NgColors c,
    AppLocalizations l10n,
    bool isSkills,
    bool isAll,
  ) {
    final checking = (isSkills || isAll)
        ? _controller.checkingSkillUpdates
        : _controller.checkingPluginUpdates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('discover-search-input'),
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: (value) {
            _controller.setQuery(value);
          },
          onSubmitted: (_) => _submitSearch(),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            hintText: isAll
                ? l10n.ng_discover_search_hint
                : isSkills
                ? l10n.ng_discover_search_skills_hint
                : l10n.ng_discover_search_plugins_hint,
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    key: const Key('discover-search-clear'),
                    tooltip: l10n.clear_search,
                    onPressed: () {
                      _searchController.clear();
                      _controller.setQuery('');
                    },
                    icon: const Icon(Icons.close, size: 18),
                  )
                : IconButton(
                    key: const Key('discover-search-submit'),
                    tooltip: l10n.search,
                    onPressed: _submitSearch,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              key: const Key('discover-refresh-button'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _controller.refreshCatalogue,
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(l10n.ng_discover_refresh),
            ),
            if ((_controller.showsSkills &&
                    _controller.skillUpdatesSupported) ||
                (!_controller.showsSkills &&
                    _controller.pluginUpdatesSupported))
              OutlinedButton.icon(
                key: const Key('discover-check-updates'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: checking || !_controller.isGatewayConnected
                    ? null
                    : () => (_controller.showsSkills && (isSkills || isAll))
                          ? _controller.checkSkillUpdates()
                          : _controller.checkPluginUpdates(),
                icon: const Icon(Icons.system_update_alt, size: 16),
                label: Text(
                  checking
                      ? l10n.ng_discover_checking_updates
                      : l10n.ng_discover_check_updates,
                ),
              ),
            if (_controller.showsPluginsOrTools)
              FilledButton.tonalIcon(
                key: const Key('discover-git-install-button'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _controller.catalogueActionsEnabled
                    ? _openGitPluginInstallSheet
                    : null,
                icon: const Icon(Icons.add_link, size: 16),
                label: Text(l10n.ng_discover_install_from_git),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterControls(
    NgColors c,
    AppLocalizations l10n,
    bool isSkills,
    bool isAll,
  ) {
    final sources =
        _controller.sourcesCatalog?.sources ?? const <SkillHubSource>[];
    final pluginCategories = _controller.availablePluginCategories;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          key: const Key('discover-filter-all'),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          label: Text(l10n.ng_discover_filter_all),
          selected: _controller.filter == DiscoverFilterMode.all,
          onSelected: (_) => _controller.setFilter(DiscoverFilterMode.all),
        ),
        ChoiceChip(
          key: const Key('discover-filter-available'),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          label: Text(l10n.ng_discover_filter_available),
          selected: _controller.filter == DiscoverFilterMode.available,
          onSelected: (_) =>
              _controller.setFilter(DiscoverFilterMode.available),
        ),
        ChoiceChip(
          key: const Key('discover-filter-installed'),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          label: Text(l10n.ng_discover_filter_installed),
          selected: _controller.filter == DiscoverFilterMode.installed,
          onSelected: (_) =>
              _controller.setFilter(DiscoverFilterMode.installed),
        ),
        if ((isSkills || isAll) && sources.isNotEmpty)
          SizedBox(
            width: 210,
            child: DropdownButtonFormField<String>(
              key: ValueKey(
                'discover-skill-source-${_controller.selectedSkillSource}',
              ),
              initialValue: _controller.selectedSkillSource,
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                labelText: l10n.ng_discover_source_filter_label,
              ),
              items: [
                DropdownMenuItem(
                  value: 'all',
                  child: Text(l10n.ng_discover_source_all),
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
                if (value != null) _controller.setSelectedSkillSource(value);
              },
            ),
          ),
        if (!isSkills && !isAll) ...[
          SizedBox(
            width: 155,
            child: DropdownButtonFormField<String>(
              key: ValueKey(
                'discover-plugin-tier-${_controller.selectedPluginTier}',
              ),
              initialValue: _controller.selectedPluginTier,
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                labelText: l10n.ng_discover_tier_filter_label,
              ),
              items: [
                DropdownMenuItem(
                  value: 'all',
                  child: Text(l10n.ng_discover_tier_all),
                ),
                const DropdownMenuItem(
                  value: 'official',
                  child: Text('official'),
                ),
                const DropdownMenuItem(
                  value: 'verified',
                  child: Text('verified'),
                ),
                const DropdownMenuItem(
                  value: 'community',
                  child: Text('community'),
                ),
              ],
              onChanged: (value) {
                if (value != null) _controller.setSelectedPluginTier(value);
              },
            ),
          ),
          if (pluginCategories.isNotEmpty)
            SizedBox(
              width: 155,
              child: DropdownButtonFormField<String>(
                key: ValueKey(
                  'discover-plugin-cat-${_controller.selectedPluginCategory}',
                ),
                initialValue: _controller.selectedPluginCategory,
                isDense: true,
                isExpanded: true,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  labelText: l10n.ng_discover_category_filter_label,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(l10n.ng_discover_category_all),
                  ),
                  for (final cat in pluginCategories)
                    DropdownMenuItem(
                      value: cat,
                      child: Text(cat, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    _controller.setSelectedPluginCategory(value);
                  }
                },
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _buildHomeBody(
    NgColors c,
    AppLocalizations l10n,
    List<DiscoverSkillItem> hubSkills,
    List<DiscoverPluginItem> plugins,
  ) {
    final widgets = <Widget>[];
    final loading =
        _opening ||
        _controller.skillsInstalledStatus == DiscoverLoadStatus.loading ||
        _controller.skillsCatalogueStatus == DiscoverLoadStatus.loading ||
        _controller.pluginsCatalogueStatus == DiscoverLoadStatus.loading ||
        _controller.searchingSkills ||
        _controller.remoteExternalSearchLoading;
    if (loading) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: SpaceLoadingBar(key: Key('discover-loading')),
        ),
      );
    }

    if (_controller.pluginsCatalogueStatus ==
        DiscoverLoadStatus.permissionDenied) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-permission-denied'),
            icon: Icons.lock_outline,
            title: l10n.ng_discover_permission_denied_title,
            body:
                _controller.pluginsCatalogueError ??
                l10n.ng_discover_permission_denied_body,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadPluginsCatalogue,
            toneColor: c.danger,
          ),
        ),
      );
    }

    // Filtered, installed-only, or active search mode -> clean deduplicated list
    final hasActiveSearchOrFilter =
        _controller.isSearching ||
        _controller.filter != DiscoverFilterMode.all ||
        _controller.selectedTopicCategories.isNotEmpty ||
        _controller.selectedSkillSource != 'all';
    if (hasActiveSearchOrFilter) {
      final seenSkillKeys = <String>{};
      final combinedSkills = <DiscoverSkillItem>[];
      for (final s in [
        ...hubSkills,
        if (_controller.isSearching)
          ..._controller.combinedExternalSkillSearchResults
        else ...[
          ..._controller.popularSkillsItems,
          ..._controller.newSkillsItems,
          ..._controller.browseShSkillItems,
        ],
      ]) {
        if (seenSkillKeys.add(s.keyId)) {
          combinedSkills.add(s);
        }
      }
      if (plugins.isEmpty && combinedSkills.isEmpty && !loading) {
        widgets.add(
          NgEmpty(
            key: const ValueKey('discover-filtered-empty'),
            icon: Icons.filter_alt_off_outlined,
            title: l10n.ng_discover_no_results,
            action: FilledButton.tonal(
              key: const Key('discover-clear-filters'),
              onPressed: () {
                _searchController.clear();
                _controller.clearFilters();
              },
              child: Text(l10n.ng_discover_clear_filters),
            ),
          ),
        );
        return widgets;
      }
      for (final p in plugins) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildPluginCard(c, l10n, p),
          ),
        );
      }
      for (final s in combinedSkills) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildSkillCard(c, l10n, s),
          ),
        );
      }
      return widgets;
    }

    // Curated rich Discover home sections
    void addPluginSection({
      required Key key,
      required String title,
      required List<DiscoverPluginItem> items,
      Widget? trailing,
      String? error,
      VoidCallback? onRetry,
    }) {
      if (items.isEmpty && error == null) return;
      widgets.add(NgSectionLabel(title, key: key, trailing: trailing));
      if (error != null && items.isEmpty) {
        widgets.add(_sectionErrorCard(c, l10n, error, onRetry));
        return;
      }
      for (final item in items) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildPluginCard(c, l10n, item),
          ),
        );
      }
    }

    void addSkillSection({
      required Key key,
      required String title,
      required List<DiscoverSkillItem> items,
      bool isLoading = false,
      String? error,
      VoidCallback? onRetry,
    }) {
      if (items.isEmpty && !isLoading && error == null) return;
      widgets.add(NgSectionLabel(title, key: key));
      if (isLoading && items.isEmpty) {
        widgets.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        );
        return;
      }
      if (error != null && items.isEmpty) {
        widgets.add(_sectionErrorCard(c, l10n, error, onRetry));
        return;
      }
      for (final item in items) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildSkillCard(c, l10n, item),
          ),
        );
      }
    }

    // 1. For you (only when connected Hermes reports installed items)
    final forYou = _controller.forYouRecommendations;
    if (forYou.pluginsAndTools.isNotEmpty || forYou.skills.isNotEmpty) {
      widgets.add(
        NgSectionLabel(
          l10n.ng_discover_section_for_you,
          key: const ValueKey('discover-section-for-you'),
        ),
      );
      for (final p in forYou.pluginsAndTools) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildPluginCard(c, l10n, p),
          ),
        );
      }
      for (final s in forYou.skills) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildSkillCard(c, l10n, s),
          ),
        );
      }
    }

    // 2. Popular (ClawHub + browse.sh when notice accepted)
    if (_controller.noticeAccepted) {
      final popular = _controller.popularSkillsItems;
      final popularErr =
          _controller.clawHubPopularState.items.isEmpty &&
              _controller.browseShState.items.isEmpty
          ? (_controller.clawHubPopularState.error ??
                _controller.browseShState.error)
          : null;
      addSkillSection(
        key: const ValueKey('discover-section-popular'),
        title: l10n.ng_discover_section_popular,
        items: popular,
        isLoading: _controller.clawHubPopularState.loading && popular.isEmpty,
        error: popularErr,
        onRetry: () {
          unawaited(_controller.loadClawHubPopular());
          unawaited(_controller.loadBrowseSh(forceRefresh: true));
        },
      );
    }

    // 3. Official and verified (Hermes plugin/tool catalogue)
    final officialPlugins = _controller.officialAndVerifiedPluginItems;
    addPluginSection(
      key: const ValueKey('discover-section-official-verified'),
      title: l10n.ng_discover_section_official_verified,
      items: officialPlugins,
      trailing: _controller.pluginCatalogIsStale
          ? NgPill(l10n.ng_discover_stale_cache, tone: NgTone.warning)
          : null,
      error: _controller.pluginsCatalogueStatus == DiscoverLoadStatus.error
          ? _controller.pluginsCatalogueError
          : null,
      onRetry: () =>
          unawaited(_controller.loadPluginsCatalogue(forceRefresh: true)),
    );

    // 4. New (ClawHub sort=newest)
    if (_controller.noticeAccepted) {
      addSkillSection(
        key: const ValueKey('discover-section-new'),
        title: l10n.ng_discover_section_new,
        items: _controller.newSkillsItems,
        isLoading: _controller.clawHubNewState.loading,
        error: _controller.clawHubNewState.error,
        onRetry: () => unawaited(_controller.loadClawHubNew()),
      );
    }

    // 5. New since your last visit
    final newCat = _controller.newCataloguePluginItems;
    if (newCat.isNotEmpty) {
      addPluginSection(
        key: const ValueKey('discover-section-new-catalogue'),
        title: l10n.ng_discover_section_new_catalogue,
        items: newCat,
      );
    }

    // 6. Site skills (browse.sh)
    if (_controller.noticeAccepted) {
      addSkillSection(
        key: const ValueKey('discover-section-browse-sh'),
        title: l10n.ng_discover_section_browse_sh,
        items: _controller.browseShSkillItems,
        isLoading: _controller.browseShState.loading,
        error: _controller.browseShState.error,
        onRetry: () => unawaited(_controller.loadBrowseSh(forceRefresh: true)),
      );
    }

    // 7. Connected Hermes Skills Hub
    addSkillSection(
      key: const ValueKey('discover-section-hub'),
      title: l10n.ng_discover_section_hub,
      items: hubSkills,
      isLoading:
          _controller.skillsCatalogueStatus == DiscoverLoadStatus.loading,
      error: _controller.skillsCatalogueStatus == DiscoverLoadStatus.error
          ? _controller.skillsCatalogueError
          : null,
      onRetry: _controller.loadSkills,
    );

    // 8. Remaining community/installed plugins not shown in Official & Verified
    final officialNames = {for (final p in officialPlugins) p.name};
    final remainingPlugins = plugins
        .where((p) => !officialNames.contains(p.name))
        .toList(growable: false);
    if (remainingPlugins.isNotEmpty) {
      addPluginSection(
        key: const ValueKey('discover-section-plugins-other'),
        title: l10n.ng_discover_plugins_tab,
        items: remainingPlugins,
      );
    }

    return widgets;
  }

  Widget _sectionErrorCard(
    NgColors c,
    AppLocalizations l10n,
    String error,
    VoidCallback? onRetry,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NgCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: c.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.ng_discover_section_error,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                  Text(
                    error,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ],
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onRetry,
                child: Text(l10n.ng_discover_retry),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildUpdateBanner(
    NgColors c,
    AppLocalizations l10n,
    bool isSkills,
    bool isAll,
  ) {
    if (isSkills || isAll) {
      if (_controller.checkingSkillUpdates) {
        return const [
          SizedBox(height: 8),
          SpaceLoadingBar(key: Key('discover-updates-loading')),
        ];
      }
      if (_controller.skillUpdatesError != null) {
        return [
          const SizedBox(height: 10),
          _BannerCard(
            key: const Key('discover-updates-error'),
            text: l10n.ng_discover_update_check_failed(
              _controller.skillUpdatesError!,
            ),
            color: c.danger,
            background: c.dangerSoft,
            actionKey: const Key('discover-updates-retry'),
            actionLabel: l10n.ng_discover_retry,
            onAction:
                _controller.skillUpdatesSupported &&
                    _controller.isGatewayConnected
                ? _controller.checkSkillUpdates
                : null,
          ),
        ];
      }
      if (_controller.skillUpdatesChecked) {
        final count = _controller.skillUpdates.length;
        if (count == 0) {
          return [
            const SizedBox(height: 10),
            _BannerCard(
              key: const Key('discover-updates-empty'),
              text: l10n.ng_discover_no_updates,
              color: c.text2,
              background: c.surface2,
            ),
          ];
        }
        return [
          const SizedBox(height: 10),
          _BannerCard(
            key: const Key('discover-updates-available'),
            text: l10n.ng_discover_updates_found(count),
            color: c.warning,
            background: c.warningSoft,
            actionLabel: l10n.rel_ops_cap_update_all,
            onAction: () => _controller.updateAllHubSkills(),
          ),
        ];
      }
      return const [];
    }

    if (_controller.checkingPluginUpdates) {
      return const [
        SizedBox(height: 8),
        SpaceLoadingBar(key: Key('discover-updates-loading')),
      ];
    }
    if (_controller.pluginUpdatesError != null) {
      return [
        const SizedBox(height: 10),
        _BannerCard(
          key: const Key('discover-updates-error'),
          text: l10n.ng_discover_update_check_failed(
            _controller.pluginUpdatesError!,
          ),
          color: c.danger,
          background: c.dangerSoft,
          actionKey: const Key('discover-updates-retry'),
          actionLabel: l10n.ng_discover_retry,
          onAction:
              _controller.pluginUpdatesSupported &&
                  _controller.isGatewayConnected
              ? _controller.checkPluginUpdates
              : null,
        ),
      ];
    }
    if (_controller.pluginUpdatesChecked) {
      final count = _controller.pluginCheckRows
          .where((r) => r.updateAvailable == true)
          .length;
      final incomplete = _controller.pluginCheckRows.any(
        (row) => row.updateAvailable == null,
      );
      return [
        if (incomplete) ...[
          const SizedBox(height: 10),
          _BannerCard(
            key: const Key('discover-updates-partial'),
            text: l10n.ng_discover_update_check_partial,
            color: c.warning,
            background: c.warningSoft,
            actionKey: const Key('discover-updates-retry'),
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.isGatewayConnected
                ? _controller.checkPluginUpdates
                : null,
          ),
        ],
        if (count > 0 || !incomplete) ...[
          const SizedBox(height: 10),
          _BannerCard(
            key: Key(
              count == 0
                  ? 'discover-updates-empty'
                  : 'discover-updates-available',
            ),
            text: count == 0
                ? l10n.ng_discover_no_updates
                : l10n.ng_discover_updates_found(count),
            color: count == 0 ? c.text2 : c.warning,
            background: count == 0 ? c.surface2 : c.warningSoft,
          ),
        ],
      ];
    }
    return const [];
  }

  List<Widget> _buildSkillsBody(
    NgColors c,
    AppLocalizations l10n,
    List<DiscoverSkillItem> items,
  ) {
    final loading =
        _opening ||
        _controller.skillsInstalledStatus == DiscoverLoadStatus.loading ||
        _controller.skillsCatalogueStatus == DiscoverLoadStatus.loading ||
        _controller.searchingSkills;
    final widgets = <Widget>[];

    if (loading) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: SpaceLoadingBar(key: Key('discover-loading')),
        ),
      );
    }

    if (_controller.skillSearchTimedOut.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _BannerCard(
            key: const Key('discover-search-timeout'),
            text: l10n.ng_h1ad_hub_timed_out(
              _controller.skillSearchTimedOut.join(', '),
            ),
            color: c.warning,
            background: c.warningSoft,
          ),
        ),
      );
    }

    final catStatus = _controller.hasSearchedSkills
        ? _controller.skillSearchStatus
        : _controller.skillsCatalogueStatus;
    final catError = _controller.hasSearchedSkills
        ? _controller.skillSearchError
        : _controller.skillsCatalogueError;

    // Show discovery-level status banner whenever discovery failed/denied/
    // unsupported, while still rendering any installed skills below!
    if (catStatus == DiscoverLoadStatus.permissionDenied) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-permission-denied'),
            icon: Icons.lock_outline,
            title: l10n.ng_discover_permission_denied_title,
            body: catError ?? l10n.ng_discover_permission_denied_body,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadSkills,
            toneColor: c.danger,
          ),
        ),
      );
    } else if (catStatus == DiscoverLoadStatus.unsupported) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-unsupported'),
            icon: Icons.cloud_off_outlined,
            title: l10n.ng_discover_title,
            body: l10n.ng_discover_unsupported_skills,
            toneColor: c.text2,
          ),
        ),
      );
    } else if (catStatus == DiscoverLoadStatus.error && catError != null) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-error'),
            icon: Icons.error_outline,
            title: l10n.ng_discover_error_title,
            body: catError,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadSkills,
            toneColor: c.danger,
          ),
        ),
      );
    }

    if (_controller.skillsInstalledStatus == DiscoverLoadStatus.error &&
        _controller.skillsInstalledError != null) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-installed-error'),
            icon: Icons.error_outline,
            title: l10n.failed_to_load_skills,
            body: _controller.skillsInstalledError!,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadSkillsInventory,
            toneColor: c.danger,
          ),
        ),
      );
    }

    final allSkills = <DiscoverSkillItem>[];
    final seenIds = <String>{};
    void absorb(Iterable<DiscoverSkillItem> list) {
      for (final s in list) {
        if (seenIds.add(s.keyId)) allSkills.add(s);
      }
    }

    absorb(items);
    if (_controller.noticeAccepted) {
      if (_controller.isSearching) {
        absorb(_controller.combinedExternalSkillSearchResults);
      } else {
        absorb(_controller.popularSkillsItems);
        absorb(_controller.newSkillsItems);
        absorb(_controller.browseShSkillItems);
      }
    }

    if (allSkills.isEmpty && !loading) {
      final hasFilter =
          _controller.query.trim().isNotEmpty ||
          _controller.filter != DiscoverFilterMode.all ||
          _controller.selectedSkillSource != 'all' ||
          _controller.selectedTopicCategories.isNotEmpty;
      if (catStatus != DiscoverLoadStatus.permissionDenied &&
          catStatus != DiscoverLoadStatus.unsupported &&
          catStatus != DiscoverLoadStatus.error) {
        widgets.add(
          NgEmpty(
            key: const Key('discover-empty'),
            icon: Icons.explore_off_outlined,
            title: l10n.ng_discover_empty_title,
            body: hasFilter
                ? l10n.ng_discover_empty_filtered
                : l10n.ng_h1ad_hub_empty_official,
            action: hasFilter
                ? FilledButton.tonal(
                    key: const Key('discover-clear-filters'),
                    onPressed: () {
                      _searchController.clear();
                      _controller.clearFilters();
                    },
                    child: Text(l10n.ng_discover_clear_filters),
                  )
                : null,
          ),
        );
      }
      return widgets;
    }

    for (final item in allSkills) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildSkillCard(c, l10n, item),
        ),
      );
    }
    return widgets;
  }

  // Keep only lightweight row descriptors in the catalogue. Sliver layout
  // invokes the expensive card composition for visible/cache-extent rows only.
  Widget _buildSkillCard(
    NgColors c,
    AppLocalizations l10n,
    DiscoverSkillItem item,
  ) => Builder(builder: (_) => _composeSkillCard(c, l10n, item));

  Widget _composeSkillCard(
    NgColors c,
    AppLocalizations l10n,
    DiscoverSkillItem item,
  ) {
    final busy = _controller.isItemBusy(item.keyId);
    final installState =
        item.installState ?? _controller.installRecordFor(item.keyId);
    final blocked =
        _controller.isInstallBlocked(item.keyId) ||
        (installState?.blocksNewInstall ?? false);
    final uncertain =
        _controller.uncertainMessageFor(item.keyId) ??
        (installState?.status == DiscoverInstallStatus.outcomeUnknown
            ? (installState?.errorMessage ?? 'Outcome unknown')
            : null);
    final isSpawned = installState?.status == DiscoverInstallStatus.spawned;
    final isFailed = installState?.status == DiscoverInstallStatus.failed;
    final cardKey = Key(
      'discover-skill-card-${item.identifier.isNotEmpty ? item.identifier : item.name}',
    );
    return NgCard(
      key: cardKey,
      onTap: () => showDiscoverSkillDetailSheet(
        context,
        controller: _controller,
        item: item,
        registerCloser: _registerCloser,
        onInstall: _installSkillFlow,
        onToggle: _toggleSkillFlow,
        onRemove: _removeSkillFlow,
        onLaunchUrl: widget.onLaunchUrl,
        debugInlineVideoSupported: widget.debugInlineVideoSupported,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DiscoverArtwork(
                name: item.displayName,
                imageUrl: item.heroImageUrl,
                width: 40,
                height: 40,
                cacheWidth: 160,
                radius: NgRadii.md,
                allowNetworkImages: _controller.noticeAccepted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayName,
                      style: NgType.label.copyWith(color: c.text),
                    ),
                    if (item.displayName != item.name)
                      Text(
                        item.name,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                  ],
                ),
              ),
              if (item.installed)
                NgPill(
                  item.installedRecord != null
                      ? (item.enabled
                            ? l10n.ng_discover_status_enabled
                            : l10n.ng_discover_status_disabled)
                      : l10n.ng_discover_status_installed,
                  tone: item.installedRecord == null || item.enabled
                      ? NgTone.success
                      : NgTone.warning,
                ),
            ],
          ),
          if (_controller.operationFor(item.keyId) != null)
            DiscoverOperationFeedback(
              controller: _controller,
              keyId: item.keyId,
              placement: 'list',
              onOpenSetup: widget.onOpenHost,
            ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (item.source.isNotEmpty) NgPill(item.source),
              if (item.trustLevel.isNotEmpty) NgPill(item.trustLevel),
              if (item.category != null && item.category!.isNotEmpty)
                NgPill(item.category!),
              if (item.isFeatured)
                NgPill(l10n.ng_discover_badge_featured, tone: NgTone.accent),
              if (item.updateAvailable)
                NgPill(
                  l10n.ng_discover_status_update_available,
                  tone: NgTone.warning,
                ),
              if (discoverPrimaryStatLabel(context, item.stats) != null)
                NgPill(discoverPrimaryStatLabel(context, item.stats)!),
            ],
          ),
          if (isSpawned) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ng_discover_install_spawned_pending(
                _controller.owner.targetLabel,
              ),
              key: Key('discover-pending-${item.name}'),
              style: NgType.caption.copyWith(color: c.accentText),
            ),
          ] else if (uncertain != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ng_discover_install_outcome_unknown,
              key: Key('discover-uncertain-${item.name}'),
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ] else if (isFailed &&
              (installState?.errorMessage?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ng_discover_install_failed(installState!.errorMessage!),
              key: Key('discover-failed-${item.name}'),
              style: NgType.caption.copyWith(color: c.danger),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                key: Key('discover-skill-details-${item.name}'),
                onPressed: () => showDiscoverSkillDetailSheet(
                  context,
                  controller: _controller,
                  item: item,
                  registerCloser: _registerCloser,
                  onInstall: _installSkillFlow,
                  onToggle: _toggleSkillFlow,
                  onRemove: _removeSkillFlow,
                  onLaunchUrl: widget.onLaunchUrl,
                  debugInlineVideoSupported: widget.debugInlineVideoSupported,
                ),
                child: Text(l10n.ng_discover_details),
              ),
              if (!item.installed)
                FilledButton(
                  key: Key('discover-skill-install-${item.name}'),
                  onPressed:
                      busy || blocked || !_controller.catalogueActionsEnabled
                      ? null
                      : () => _installSkillFlow(item),
                  child: Text(
                    uncertain != null
                        ? l10n.ng_discover_outcome_unknown_button
                        : (busy || isSpawned)
                        ? l10n.ng_discover_pending_install
                        : l10n.ng_discover_install,
                  ),
                )
              else if (item.installedRecord != null) ...[
                FilledButton.tonal(
                  key: Key('discover-skill-toggle-${item.name}'),
                  onPressed: busy
                      ? null
                      : () => _toggleSkillFlow(item, !item.enabled),
                  child: Text(
                    item.enabled
                        ? l10n.ng_discover_disable
                        : l10n.ng_discover_enable,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPluginsBody(
    NgColors c,
    AppLocalizations l10n,
    List<DiscoverPluginItem> items,
  ) {
    final loading =
        _opening ||
        _controller.pluginsInstalledStatus == DiscoverLoadStatus.loading ||
        _controller.pluginsCatalogueStatus == DiscoverLoadStatus.loading;
    final widgets = <Widget>[];

    if (loading) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: SpaceLoadingBar(key: Key('discover-loading')),
        ),
      );
    }

    final catStatus = _controller.pluginsCatalogueStatus;
    final catError = _controller.pluginsCatalogueError;

    if (catStatus == DiscoverLoadStatus.permissionDenied) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-permission-denied'),
            icon: Icons.lock_outline,
            title: l10n.ng_discover_permission_denied_title,
            body: catError ?? l10n.ng_discover_permission_denied_body,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadPlugins,
            toneColor: c.danger,
          ),
        ),
      );
    } else if (catStatus == DiscoverLoadStatus.unsupported) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-unsupported'),
            icon: Icons.cloud_off_outlined,
            title: l10n.ng_discover_title,
            body: l10n.ng_discover_unsupported_plugins(
              catError ?? 'HTTP/RPC unsupported',
            ),
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadPluginsCatalogue,
            toneColor: c.text2,
          ),
        ),
      );
    } else if (catStatus == DiscoverLoadStatus.error && catError != null) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-error'),
            icon: Icons.error_outline,
            title: l10n.ng_discover_error_title,
            body: catError,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadPluginsCatalogue,
            toneColor: c.danger,
          ),
        ),
      );
    }

    if (_controller.pluginsInstalledStatus == DiscoverLoadStatus.error &&
        _controller.pluginsInstalledError != null) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StateBanner(
            key: const Key('discover-installed-error'),
            icon: Icons.error_outline,
            title: l10n.ng_discover_error_title,
            body: _controller.pluginsInstalledError!,
            actionLabel: l10n.ng_discover_retry,
            onAction: _controller.loadPluginsInventory,
            toneColor: c.danger,
          ),
        ),
      );
    }

    if (items.isEmpty && !loading) {
      final hasFilter =
          _controller.query.trim().isNotEmpty ||
          _controller.filter != DiscoverFilterMode.all ||
          _controller.selectedPluginTier != 'all' ||
          _controller.selectedPluginCategory != 'all' ||
          _controller.selectedTopicCategories.isNotEmpty;
      if (!_controller.pluginCatalogNeedsConsent &&
          catStatus != DiscoverLoadStatus.permissionDenied &&
          catStatus != DiscoverLoadStatus.unsupported &&
          catStatus != DiscoverLoadStatus.error) {
        widgets.add(
          NgEmpty(
            key: const Key('discover-empty'),
            icon: Icons.extension_off_outlined,
            title: l10n.ng_discover_empty_title,
            body: hasFilter
                ? l10n.ng_discover_empty_filtered
                : l10n.ng_discover_empty_title,
            action: hasFilter
                ? FilledButton.tonal(
                    key: const Key('discover-clear-filters'),
                    onPressed: () {
                      _searchController.clear();
                      _controller.clearFilters();
                    },
                    child: Text(l10n.ng_discover_clear_filters),
                  )
                : null,
          ),
        );
      }
      return widgets;
    }

    for (final item in items) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildPluginCard(c, l10n, item),
        ),
      );
    }
    return widgets;
  }

  Widget _buildPluginCard(
    NgColors c,
    AppLocalizations l10n,
    DiscoverPluginItem item,
  ) => Builder(builder: (_) => _composePluginCard(c, l10n, item));

  Widget _composePluginCard(
    NgColors c,
    AppLocalizations l10n,
    DiscoverPluginItem item,
  ) {
    final busy = _controller.isItemBusy(item.keyId);
    final installState =
        item.installState ?? _controller.installRecordFor(item.keyId);
    final blocked =
        _controller.isInstallBlocked(item.keyId) ||
        (installState?.blocksNewInstall ?? false);
    final uncertain =
        _controller.uncertainMessageFor(item.keyId) ??
        (installState?.status == DiscoverInstallStatus.outcomeUnknown
            ? (installState?.errorMessage ?? 'Outcome unknown')
            : null);
    final note = item.postInstallNote;
    final missingEnv = <String>{
      ...?note?.missingEnv,
      ...?item.installedRecord?.missingRequiredSettings,
    }.toList();
    final missingDeps = note?.missingDependencies ?? const <String>[];

    return NgCard(
      key: Key('discover-plugin-card-${item.name}'),
      onTap: () => showDiscoverPluginDetailSheet(
        context,
        controller: _controller,
        item: item,
        registerCloser: _registerCloser,
        onInstall: _installPluginFlow,
        onToggle: _togglePluginFlow,
        onUpdate: _updatePluginFlow,
        onRemove: _removePluginFlow,
        onLaunchUrl: widget.onLaunchUrl,
        debugInlineVideoSupported: widget.debugInlineVideoSupported,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DiscoverArtwork(
                name: item.displayName,
                imageUrl: item.heroImageUrl,
                width: 40,
                height: 40,
                cacheWidth: 160,
                radius: NgRadii.md,
                allowNetworkImages: _controller.noticeAccepted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.displayName,
                  style: NgType.label.copyWith(color: c.text),
                ),
              ),
              if (item.installed)
                NgPill(
                  item.installedRecord != null
                      ? (item.enabled
                            ? l10n.ng_discover_status_enabled
                            : l10n.ng_discover_status_disabled)
                      : l10n.ng_discover_status_installed,
                  tone: item.installedRecord == null || item.enabled
                      ? NgTone.success
                      : NgTone.warning,
                ),
            ],
          ),
          if (_controller.operationFor(item.keyId) != null)
            DiscoverOperationFeedback(
              controller: _controller,
              keyId: item.keyId,
              placement: 'list',
              onOpenSetup: widget.onOpenHost,
            ),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (item.tier.isNotEmpty) NgPill(item.tier),
              if (item.isTool)
                NgPill(
                  l10n.ng_discover_kind_tool_singular,
                  tone: NgTone.accent,
                ),
              if (item.isNewSinceLastVisit)
                NgPill(l10n.ng_discover_section_new, tone: NgTone.success),
              if (item.category.isNotEmpty) NgPill(item.category),
              if (item.version.isNotEmpty) NgPill('v${item.version}'),
              if (item.sha.length >= 8) NgPill(item.sha.substring(0, 8)),
              if (item.needsSetup)
                NgPill(
                  l10n.ng_discover_status_needs_setup,
                  tone: NgTone.warning,
                ),
              if (item.restartRequired)
                NgPill(
                  l10n.ng_discover_status_restart_required,
                  tone: NgTone.warning,
                ),
              if (item.updateAvailable)
                NgPill(
                  l10n.ng_discover_status_update_available,
                  tone: NgTone.warning,
                ),
            ],
          ),
          if (item.disabledStillRunning) ...[
            const SizedBox(height: 6),
            Text(
              l10n.ng_discover_disabled_still_running_note,
              key: Key('discover-disabled-still-running-${item.name}'),
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ],
          if (missingDeps.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              l10n.ng_discover_missing_deps_banner(
                item.displayName,
                missingDeps.join(', '),
              ),
              key: Key('discover-missing-deps-${item.name}'),
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ],
          if (note?.loadError?.isNotEmpty ?? false) ...[
            const SizedBox(height: 6),
            Text(
              note!.loadError!,
              key: Key('discover-load-error-${item.name}'),
              style: NgType.caption.copyWith(color: c.danger),
            ),
          ],
          if (missingEnv.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              l10n.ng_discover_setup_banner(
                item.displayName,
                missingEnv.join(', '),
              ),
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ],
          if (uncertain != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ng_discover_install_outcome_unknown,
              key: Key('discover-uncertain-${item.name}'),
              style: NgType.caption.copyWith(color: c.warning),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                key: Key('discover-plugin-details-${item.name}'),
                onPressed: () => showDiscoverPluginDetailSheet(
                  context,
                  controller: _controller,
                  item: item,
                  registerCloser: _registerCloser,
                  onInstall: _installPluginFlow,
                  onToggle: _togglePluginFlow,
                  onUpdate: _updatePluginFlow,
                  onRemove: _removePluginFlow,
                  onLaunchUrl: widget.onLaunchUrl,
                  debugInlineVideoSupported: widget.debugInlineVideoSupported,
                ),
                child: Text(l10n.ng_discover_details),
              ),
              if (!item.installed)
                FilledButton(
                  key: Key('discover-plugin-install-${item.name}'),
                  onPressed:
                      busy || blocked || !_controller.catalogueActionsEnabled
                      ? null
                      : () => _installPluginFlow(item),
                  child: Text(
                    uncertain != null
                        ? l10n.ng_discover_outcome_unknown_button
                        : busy
                        ? l10n.ng_discover_pending_install
                        : l10n.ng_discover_install,
                  ),
                )
              else ...[
                if ((item.installedRecord?.key ?? '').isNotEmpty)
                  FilledButton.tonal(
                    key: Key('discover-plugin-toggle-${item.name}'),
                    onPressed: busy
                        ? null
                        : () => _togglePluginFlow(item, !item.enabled),
                    child: Text(
                      item.enabled
                          ? l10n.ng_discover_disable
                          : l10n.ng_discover_enable,
                    ),
                  ),
                if (item.updateAvailable)
                  FilledButton.tonal(
                    key: Key('discover-plugin-update-${item.name}'),
                    onPressed: busy || blocked
                        ? null
                        : () => _updatePluginFlow(item),
                    child: Text(
                      busy
                          ? l10n.ng_discover_operation_updating
                          : l10n.ng_discover_update,
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Standalone screen wrapping [DiscoverCatalogueView] with [NgPage] chrome.
class DiscoverCatalogueScreen extends StatelessWidget {
  const DiscoverCatalogueScreen({
    super.key,
    required this.admin,
    this.owner,
    this.publicPluginFeedFetcher,
    this.initialCategory = DiscoverCategory.skills,
    this.initialKindFilter,
    this.isGatewayConnected = true,
    this.onOpenHost,
    this.onSwitchTarget,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
    this.automotiveOverride,
    this.prefs,
    this.catalogClient,
    this.clawHubClient,
    this.browseShClient,
    this.controllerForTesting,
    this.cacheClock,
  });

  final CapabilityAdmin admin;
  final DiscoverOwnerSnapshot? owner;
  final DiscoverPublicPluginFeedFetcher? publicPluginFeedFetcher;
  final DiscoverCategory initialCategory;
  final DiscoverKindFilter? initialKindFilter;
  final bool isGatewayConnected;
  final VoidCallback? onOpenHost;
  final VoidCallback? onSwitchTarget;
  final Future<bool> Function(Uri uri)? onLaunchUrl;
  final bool? debugInlineVideoSupported;
  final bool? automotiveOverride;
  final SharedPreferences? prefs;
  final ng_cat_client.PluginCatalogClient? catalogClient;
  final ng_dir.ClawHubClient? clawHubClient;
  final ng_dir.BrowseShClient? browseShClient;
  final DiscoverController? controllerForTesting;

  @visibleForTesting
  final DateTime Function()? cacheClock;

  @override
  Widget build(BuildContext context) {
    final title =
        AppLocalizations.of(context)?.ng_discover_title ??
        ngL.ng_discover_title;
    return NgPage(
      title: title,
      body: SafeArea(
        top: false,
        child: DiscoverCatalogueView(
          admin: admin,
          owner: owner,
          publicPluginFeedFetcher: publicPluginFeedFetcher,
          initialCategory: initialCategory,
          initialKindFilter: initialKindFilter,
          isGatewayConnected: isGatewayConnected,
          onOpenHost: onOpenHost,
          onSwitchTarget: onSwitchTarget,
          onLaunchUrl: onLaunchUrl,
          debugInlineVideoSupported: debugInlineVideoSupported,
          automotiveOverride: automotiveOverride,
          prefs: prefs,
          catalogClient: catalogClient,
          clawHubClient: clawHubClient,
          browseShClient: browseShClient,
          controllerForTesting: controllerForTesting,
          cacheClock: cacheClock,
        ),
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    super.key,
    required this.text,
    required this.color,
    required this.background,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  final String text;
  final Color color;
  final Color background;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(NgRadii.md),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: NgType.bodySmall.copyWith(color: color)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(
              key: actionKey,
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _StateBanner extends StatelessWidget {
  const _StateBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.toneColor,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color toneColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return NgCard(
      borderColor: toneColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: toneColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: NgType.label.copyWith(color: c.text)),
                const SizedBox(height: 4),
                Text(body, style: NgType.bodySmall.copyWith(color: c.text2)),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: onAction,
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
