// Full-page Discover detail route sharing DiscoverController,
// DiscoverArtwork, DiscoverDemoVideoSection, and confirmed install flows.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/capabilities/capability_admin.dart';
import '../../core/capabilities/discover_artwork.dart';
import '../../core/capabilities/discover_controller.dart';
import '../../core/capabilities/discover_detail_sheet.dart';
import '../../core/capabilities/discover_models.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/markdown_file_preview.dart';
import '../data/discover/discover_models.dart' as ng_discover;
import '../theme/nextgen_theme.dart';
import 'widgets.dart';

export '../../core/capabilities/discover_artwork.dart'
    show
        DiscoverArtwork,
        DiscoverMonogram,
        discoverCategoryLabel,
        discoverDirectoryLabel,
        discoverKindSingularLabel,
        discoverPrimaryStatLabel,
        discoverTierDescription,
        discoverTierLabel,
        discoverTierTone;

/// Full-page detail view for one plugin, tool or skill backed by the unified
/// [DiscoverController] single mutation authority.
class NgDiscoverDetailPage extends StatefulWidget {
  const NgDiscoverDetailPage({
    super.key,
    required this.item,
    required this.controller,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
  });

  final ng_discover.DiscoverItem item;
  final DiscoverController controller;

  @visibleForTesting
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @visibleForTesting
  final bool? debugInlineVideoSupported;

  @override
  State<NgDiscoverDetailPage> createState() => _NgDiscoverDetailPageState();
}

class _NgDiscoverDetailPageState extends State<NgDiscoverDetailPage> {
  SkillHubPreview? _skillPreview;
  String? _banner;
  bool _bannerIsError = false;
  final List<DiscoverModalCloser> _closers = <DiscoverModalCloser>[];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    final req = widget.item.installRequest;
    if (req is ng_discover.DiscoverSkillInstallRequest &&
        widget.controller.isGatewayConnected) {
      unawaited(_loadSkillPreview(req.identifier));
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSkillPreview(String identifier) async {
    try {
      final preview = await widget.controller.fetchSkillPreview(identifier);
      if (mounted && preview != null) {
        setState(() => _skillPreview = preview);
      }
    } catch (_) {}
  }

  Future<void> _openExternal(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return;
    if (widget.onLaunchUrl != null) {
      await widget.onLaunchUrl!(uri);
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _handleInstall() async {
    final c = widget.controller;
    if (!c.isGatewayConnected) return;
    final item = widget.item;
    final req = item.installRequest;
    final l10n = context.sharedL10n;
    final capturedEpoch = c.epoch;
    final capturedOwner = c.owner;
    final isCommunity =
        item.tier == ng_discover.DiscoverTier.community ||
        item.tier == ng_discover.DiscoverTier.unknown;

    if (req is ng_discover.DiscoverPluginInstallRequest) {
      final pluginItem = c
          .buildPluginItems(applyFilters: false)
          .where((p) => p.name == req.catalogName || p.name == item.name)
          .firstOrNull;
      final identifier = pluginItem?.installIdentifier.isNotEmpty == true
          ? pluginItem!.installIdentifier
          : (item.subdir.isNotEmpty
                ? '${item.repo}#${item.subdir}'
                : item.repo);
      var commitSha = (pluginItem?.sha ?? item.sha).trim().toLowerCase();
      if (commitSha.isEmpty && identifier.isNotEmpty) {
        try {
          final inspected = await c.inspectPluginSource(
            identifier,
            catalogName: req.catalogName,
          );
          if (!mounted || !c.isEpochCurrent(capturedEpoch, capturedOwner)) {
            return;
          }
          if (!inspected.ok ||
              inspected.sha == null ||
              !isFullCommitSha(inspected.sha!)) {
            setState(() {
              _banner = inspected.error ?? l10n.ng_discover_git_ref_invalid;
              _bannerIsError = true;
            });
            return;
          }
          commitSha = inspected.sha!.toLowerCase();
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _banner = '$e';
            _bannerIsError = true;
          });
          return;
        }
      }
      if (!isFullCommitSha(commitSha) || identifier.isEmpty) {
        setState(() {
          _banner = l10n.ng_discover_git_ref_invalid;
          _bannerIsError = true;
        });
        return;
      }
      final confirmedSource = DiscoverConfirmedPluginSource(
        catalogName: req.catalogName,
        repo: item.repo,
        subdir: item.subdir,
        identifier: identifier,
        sha: commitSha,
      );
      final confirmed = await showDiscoverInstallConfirmDialog(
        context,
        owner: capturedOwner,
        itemName: item.title,
        source: identifier,
        isPlugin: true,
        isCommunity: isCommunity,
        commitSha: commitSha,
        setupEnv: item.capabilities.requiresEnv,
        warnings: item.capabilities.knownIssues,
        registerCloser: _closers.add,
      );
      if (!confirmed ||
          !mounted ||
          !c.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      try {
        await c.verifyCatalogSourceBeforeDispatch(
          confirmedSource,
          capturedEpoch: capturedEpoch,
          capturedOwner: capturedOwner,
        );
        final outcome = await c.installPlugin(
          identifier: identifier,
          catalogName: req.catalogName,
          ref: commitSha,
        );
        if (!mounted || outcome == null) return;
        if (outcome.ok) {
          setState(() {
            _banner = l10n.ng_discover_install_success(
              item.title,
              capturedOwner.targetLabel,
            );
            _bannerIsError = false;
          });
        } else {
          setState(() {
            _banner = outcome.scanBlocked
                ? l10n.ng_discover_scan_blocked
                : (outcome.message ?? l10n.ng_discover_install_refused);
            _bannerIsError = true;
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _banner = '$e';
          _bannerIsError = true;
        });
      }
      return;
    }

    if (req is ng_discover.DiscoverSkillInstallRequest) {
      final skillItem = DiscoverSkillItem(
        name: item.name,
        title: item.title,
        summary: item.summary,
        description: item.description,
        source: discoverDirectoryLabel(context, item.directory),
        identifier: req.identifier,
        trustLevel: item.tier.name,
      );
      final confirmed = await showDiscoverInstallConfirmDialog(
        context,
        owner: capturedOwner,
        itemName: item.title,
        source: req.identifier,
        isPlugin: false,
        isCommunity: isCommunity,
        registerCloser: _closers.add,
      );
      if (!confirmed ||
          !mounted ||
          !c.isEpochCurrent(capturedEpoch, capturedOwner)) {
        return;
      }
      try {
        final res = await c.installSkill(skillItem);
        if (!mounted || res == null) return;
        if (res.installed) {
          setState(() {
            _banner = l10n.ng_discover_install_success(
              item.title,
              capturedOwner.targetLabel,
            );
            _bannerIsError = false;
          });
        } else if (res.scan.blocked) {
          setState(() {
            _banner =
                '${l10n.ng_discover_scan_blocked}: ${res.scan.findings.join('; ')}';
            _bannerIsError = true;
          });
        } else if (res.scan.caution) {
          setState(() {
            _banner = l10n.ng_discover_skill_caution_unavailable(
              'hermes skills install ${req.identifier} --force',
            );
            _bannerIsError = true;
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _banner = '$e';
          _bannerIsError = true;
        });
      }
    }
  }

  bool _isInstalled() {
    final c = widget.controller;
    final req = widget.item.installRequest;
    if (req is ng_discover.DiscoverPluginInstallRequest) {
      return c
          .buildPluginItems(applyFilters: false)
          .any(
            (p) =>
                p.installed &&
                (p.name == req.catalogName || p.name == widget.item.name),
          );
    }
    if (req is ng_discover.DiscoverSkillInstallRequest) {
      return c.installedSkills.any(
            (s) => s.name.toLowerCase() == widget.item.name.toLowerCase(),
          ) ||
          (c.sourcesCatalog?.installedIdentifiers.contains(req.identifier) ??
              false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l = context.sharedL10n;
    final item = widget.item;
    final controller = widget.controller;
    final installed = _isInstalled();
    final connected = controller.isGatewayConnected;
    final allowMedia = controller.noticeAccepted;
    final statLabel = discoverPrimaryStatLabel(context, item.stats);
    final youtubeDocs = isYouTubeUrl(item.docsUrl);

    return NgPage(
      title: item.title,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DiscoverArtwork(
                  name: item.title,
                  imageUrl: item.heroImageUrl,
                  width: 72,
                  height: 72,
                  cacheWidth: 288,
                  radius: NgRadii.lg,
                  allowNetworkImages: allowMedia,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: NgType.title.copyWith(color: c.text)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (item.maintainer != null)
                            Text(
                              l.ng_discover_by_maintainer(item.maintainer!),
                              style: NgType.bodySmall.copyWith(color: c.text2),
                            ),
                          if (item.version != null)
                            Text(
                              l.ng_discover_version(item.version!),
                              style: NgType.caption.copyWith(color: c.text3),
                            ),
                          if (statLabel != null)
                            Text(
                              statLabel,
                              style: NgType.caption.copyWith(color: c.text3),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            NgCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.ng_discover_installs_go_to(
                            controller.owner.targetLabel,
                          ),
                          style: NgType.bodySmall.copyWith(color: c.text2),
                        ),
                        if (!connected)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              l.ng_discover_disconnected_reason,
                              key: const ValueKey('discover-detail-disconnected'),
                              style: NgType.caption.copyWith(color: c.warning),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (installed)
                    NgPill(
                      l.ng_discover_installed,
                      key: const ValueKey('discover-detail-installed'),
                      tone: NgTone.success,
                    )
                  else
                    FilledButton(
                      key: const ValueKey('discover-detail-install'),
                      onPressed: connected ? _handleInstall : null,
                      child: Text(l.ng_discover_install),
                    ),
                ],
              ),
            ),
            if (_banner != null) ...[
              const SizedBox(height: 12),
              NgCard(
                key: const ValueKey('discover-install-refusal'),
                borderColor: _bannerIsError ? c.danger : c.success,
                child: Text(
                  _banner!,
                  style: NgType.bodySmall.copyWith(
                    color: _bannerIsError ? c.danger : c.success,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            NgCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      NgPill(
                        discoverTierLabel(context, item.tier),
                        tone: discoverTierTone(item.tier),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          discoverDirectoryLabel(context, item.directory),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    discoverTierDescription(context, item.tier),
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  ),
                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      item.description,
                      style: NgType.body.copyWith(color: c.text),
                    ),
                  ],
                  if (item.categories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final cat in item.categories)
                          NgPill(discoverCategoryLabel(context, cat)),
                      ],
                    ),
                  ],
                  if (item.docsUrl != null) ...[
                    const SizedBox(height: 14),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        key: const ValueKey('discover-open-docs'),
                        onPressed: () => _openExternal(item.docsUrl!),
                        icon: Icon(
                          youtubeDocs
                              ? Icons.ondemand_video_outlined
                              : Icons.open_in_new,
                          size: 16,
                        ),
                        label: Text(
                          youtubeDocs
                              ? l.ng_discover_open_external_video
                              : l.ng_discover_open_docs,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (allowMedia && item.hasDemoVideo) ...[
              NgSectionLabel(l.ng_discover_demo),
              DiscoverDemoVideoSection(
                videoUrls: item.videoUrls,
                allowNetworkMedia: allowMedia,
                onLaunchUrl: widget.onLaunchUrl,
                debugInlineVideoSupported: widget.debugInlineVideoSupported,
              ),
            ],
            if (!item.capabilities.isEmpty) ...[
              NgSectionLabel(l.ng_discover_what_it_adds),
              NgCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.capabilities.providesTools.isNotEmpty)
                      _capGroup(c, l.ng_discover_adds_tools, item.capabilities.providesTools),
                    if (item.capabilities.providesHooks.isNotEmpty)
                      _capGroup(c, l.ng_discover_adds_hooks, item.capabilities.providesHooks),
                    if (item.capabilities.providesMiddleware.isNotEmpty)
                      _capGroup(c, l.ng_discover_adds_middleware, item.capabilities.providesMiddleware),
                    if (item.capabilities.requiresEnv.isNotEmpty)
                      _capGroup(c, l.ng_discover_requires_env, item.capabilities.requiresEnv),
                    if (item.capabilities.knownIssues.isNotEmpty)
                      _capGroup(c, l.ng_discover_known_issues, item.capabilities.knownIssues, isWarning: true),
                  ],
                ),
              ),
            ],
            if (allowMedia && item.screenshots.isNotEmpty) ...[
              NgSectionLabel(l.ng_discover_screenshots),
              DiscoverScreenshotsStrip(
                title: item.title,
                screenshots: item.screenshots,
                allowNetworkImages: allowMedia,
              ),
            ],
            if (_skillPreview?.skillMd.trim().isNotEmpty ?? false) ...[
              NgSectionLabel(l.ng_discover_skill_preview),
              NgCard(
                color: c.well,
                child: MarkdownFilePreview(text: _skillPreview!.skillMd),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _capGroup(
    NgColors c,
    String heading,
    List<String> entries, {
    bool isWarning = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: NgType.caption.copyWith(
            color: isWarning ? c.warning : c.text3,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in entries)
              NgPill(entry, tone: isWarning ? NgTone.warning : NgTone.neutral),
          ],
        ),
      ],
    ),
  );
}
