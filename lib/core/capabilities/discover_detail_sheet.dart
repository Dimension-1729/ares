import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/widgets.dart';
import '../l10n/l10n.dart';
import '../widgets/markdown_file_preview.dart';
import '../widgets/markdown_link_handler.dart';
import 'capability_admin.dart';
import 'discover_artwork.dart';
import 'discover_controller.dart';
import 'discover_models.dart';
import 'discover_operation_feedback.dart';

typedef DiscoverModalCloser = void Function();

/// Opens the readable detail/preview sheet for a [DiscoverSkillItem].
Future<void> showDiscoverSkillDetailSheet(
  BuildContext context, {
  required DiscoverController controller,
  required DiscoverSkillItem item,
  required void Function(DiscoverModalCloser closer) registerCloser,
  required Future<void> Function(DiscoverSkillItem item) onInstall,
  required Future<void> Function(DiscoverSkillItem item, bool enabled) onToggle,
  required Future<void> Function(DiscoverSkillItem item) onRemove,
  Future<bool> Function(Uri uri)? onLaunchUrl,
  bool? debugInlineVideoSupported,
}) async {
  final nav = Navigator.of(context);
  var closed = false;
  void close() {
    if (!closed && nav.canPop()) {
      closed = true;
      nav.pop();
    }
  }

  registerCloser(close);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _DiscoverSkillDetailSheet(
      controller: controller,
      item: item,
      onClose: close,
      onInstall: onInstall,
      onToggle: onToggle,
      onRemove: onRemove,
      onLaunchUrl: onLaunchUrl,
      debugInlineVideoSupported: debugInlineVideoSupported,
    ),
  );
  closed = true;
}

/// Opens the readable detail/preview sheet for a [DiscoverPluginItem].
Future<void> showDiscoverPluginDetailSheet(
  BuildContext context, {
  required DiscoverController controller,
  required DiscoverPluginItem item,
  required void Function(DiscoverModalCloser closer) registerCloser,
  required Future<void> Function(DiscoverPluginItem item) onInstall,
  required Future<void> Function(DiscoverPluginItem item, bool enabled)
  onToggle,
  required Future<void> Function(DiscoverPluginItem item) onUpdate,
  required Future<void> Function(DiscoverPluginItem item) onRemove,
  Future<bool> Function(Uri uri)? onLaunchUrl,
  bool? debugInlineVideoSupported,
}) async {
  final nav = Navigator.of(context);
  var closed = false;
  void close() {
    if (!closed && nav.canPop()) {
      closed = true;
      nav.pop();
    }
  }

  registerCloser(close);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _DiscoverPluginDetailSheet(
      controller: controller,
      item: item,
      onClose: close,
      onInstall: onInstall,
      onToggle: onToggle,
      onUpdate: onUpdate,
      onRemove: onRemove,
      onLaunchUrl: onLaunchUrl,
      debugInlineVideoSupported: debugInlineVideoSupported,
    ),
  );
  closed = true;
}

/// Explicit install confirmation naming selected gateway/profile, item,
/// source, optional 40-char commit SHA, and plugin/community warnings.
Future<bool> showDiscoverInstallConfirmDialog(
  BuildContext context, {
  required DiscoverOwnerSnapshot owner,
  required String itemName,
  required String source,
  required bool isPlugin,
  required void Function(DiscoverModalCloser closer) registerCloser,
  String? commitSha,
  List<String> components = const [],
  List<String> warnings = const [],
  List<String> setupEnv = const [],
  bool isCommunity = false,
  bool isUpdate = false,
  String version = '',
  List<String> permissions = const [],
  List<String> requirements = const [],
}) async {
  final nav = Navigator.of(context);
  var closed = false;
  void close() {
    if (!closed && nav.canPop()) {
      closed = true;
      nav.pop(false);
    }
  }

  registerCloser(close);
  final l10n = context.sharedL10n;
  final c = NgColors.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: c.surface,
      title: Text(
        isUpdate
            ? l10n.ng_discover_operation_confirm_update(itemName)
            : l10n.ng_discover_confirm_install_title(itemName),
        style: NgType.title.copyWith(color: c.text),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ng_discover_confirm_install_body(owner.targetLabel, source),
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            if (commitSha != null && commitSha.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(
                l10n.ng_discover_confirm_install_commit(commitSha),
                key: const Key('discover-confirm-sha'),
                style: NgType.code.copyWith(color: c.text),
              ),
            ],
            if (version.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${l10n.ng_discover_detail_version}: $version'),
            ],
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${l10n.ng_discover_detail_permissions}: ${permissions.join(', ')}',
              ),
            ],
            for (final requirement in requirements) ...[
              const SizedBox(height: 6),
              Text(requirement, style: NgType.caption.copyWith(color: c.text2)),
            ],
            if (isUpdate) ...[
              const SizedBox(height: 8),
              Text(
                l10n.ng_discover_operation_update_ref_notice,
                style: NgType.caption.copyWith(color: c.warning),
              ),
            ],
            if (components.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${l10n.ng_discover_detail_components}: ${components.join(', ')}',
                style: NgType.caption.copyWith(color: c.text2),
              ),
            ],
            if (setupEnv.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${l10n.ng_discover_detail_setup_env}: ${setupEnv.join(', ')}',
                style: NgType.caption.copyWith(color: c.warning),
              ),
            ],
            if (isCommunity) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('discover-confirm-community-warning'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.warningSoft,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                  border: Border.all(color: c.warning),
                ),
                child: Text(
                  l10n.ng_discover_community_warning,
                  style: NgType.bodySmall.copyWith(color: c.warning),
                ),
              ),
            ],
            if (isPlugin) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('discover-confirm-code-warning'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.warningSoft,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                  border: Border.all(color: c.warning),
                ),
                child: Text(
                  l10n.ng_discover_plugin_code_warning,
                  style: NgType.bodySmall.copyWith(color: c.warning),
                ),
              ),
            ],
            for (final warning in warnings) ...[
              const SizedBox(height: 8),
              Text(warning, style: NgType.caption.copyWith(color: c.warning)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('discover-confirm-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: Key(
            isUpdate ? 'discover-confirm-update' : 'discover-confirm-install',
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            isUpdate ? l10n.ng_discover_update : l10n.ng_discover_install,
          ),
        ),
      ],
    ),
  );
  closed = true;
  return confirmed == true;
}

/// Explicit remove confirmation naming selected gateway/profile and effect.
Future<bool> showDiscoverRemoveConfirmDialog(
  BuildContext context, {
  required DiscoverOwnerSnapshot owner,
  required String itemName,
  required void Function(DiscoverModalCloser closer) registerCloser,
}) async {
  final nav = Navigator.of(context);
  var closed = false;
  void close() {
    if (!closed && nav.canPop()) {
      closed = true;
      nav.pop(false);
    }
  }

  registerCloser(close);
  final l10n = context.sharedL10n;
  final c = NgColors.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: c.surface,
      title: Text(
        l10n.ng_discover_confirm_remove_title(itemName),
        style: NgType.title.copyWith(color: c.text),
      ),
      content: SingleChildScrollView(
        child: Text(
          l10n.ng_discover_confirm_remove_body(itemName, owner.targetLabel),
          style: NgType.bodySmall.copyWith(color: c.text2),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('discover-remove-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('discover-remove-confirm'),
          style: FilledButton.styleFrom(backgroundColor: c.danger),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.ng_discover_remove),
        ),
      ],
    ),
  );
  closed = true;
  return confirmed == true;
}

/// Sheet for inspecting & installing a custom Git plugin source, resolving and
/// pinning a full 40-character commit SHA before confirming install.
Future<void> showDiscoverGitPluginInstallSheet(
  BuildContext context, {
  required DiscoverController controller,
  required void Function(DiscoverModalCloser closer) registerCloser,
  required Future<void> Function({
    required String identifier,
    required String commitSha,
    List<String> components,
    List<String> warnings,
  })
  onConfirmedGitInstall,
}) async {
  final nav = Navigator.of(context);
  var closed = false;
  void close() {
    if (!closed && nav.canPop()) {
      closed = true;
      nav.pop();
    }
  }

  registerCloser(close);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _DiscoverGitPluginInstallSheet(
      controller: controller,
      onClose: close,
      onConfirmedGitInstall: onConfirmedGitInstall,
    ),
  );
  closed = true;
}

class _DiscoverSkillDetailSheet extends StatefulWidget {
  const _DiscoverSkillDetailSheet({
    required this.controller,
    required this.item,
    required this.onClose,
    required this.onInstall,
    required this.onToggle,
    required this.onRemove,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
  });

  final DiscoverController controller;
  final DiscoverSkillItem item;
  final VoidCallback onClose;
  final Future<void> Function(DiscoverSkillItem item) onInstall;
  final Future<void> Function(DiscoverSkillItem item, bool enabled) onToggle;
  final Future<void> Function(DiscoverSkillItem item) onRemove;
  final Future<bool> Function(Uri uri)? onLaunchUrl;
  final bool? debugInlineVideoSupported;

  @override
  State<_DiscoverSkillDetailSheet> createState() =>
      _DiscoverSkillDetailSheetState();
}

class _DiscoverSkillDetailSheetState extends State<_DiscoverSkillDetailSheet> {
  SkillHubPreview? _preview;
  String? _localContent;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final epoch = widget.controller.epoch;
    final owner = widget.controller.owner;
    if (!widget.controller.isGatewayConnected) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.item.identifier.isNotEmpty) {
        final preview = await widget.controller.fetchSkillPreview(
          widget.item.identifier,
        );
        if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) {
          return;
        }
        setState(() {
          _preview = preview;
          _loading = false;
        });
        return;
      }
      final content = widget.item.editable
          ? await widget.controller.admin.learningContent(widget.item.name)
          : await widget.controller.admin.skillContent(widget.item.name);
      if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) {
        return;
      }
      setState(() {
        _localContent = content;
        _loading = false;
      });
    } on CapabilityException catch (error) {
      if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) {
        return;
      }
      if (error.notSupported && widget.item.description.isNotEmpty) {
        setState(() {
          _loading = false;
          _error = null;
        });
        return;
      }
      setState(() {
        _error = '$error';
        _loading = false;
      });
    } catch (error) {
      if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) {
        return;
      }
      setState(() {
        _error = '$error';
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
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final current =
            widget.controller
                .buildSkillItems()
                .where(
                  (e) =>
                      e.keyId == widget.item.keyId ||
                      e.name == widget.item.name,
                )
                .firstOrNull ??
            widget.item;
        final busy = widget.controller.isItemBusy(current.keyId);
        final installState =
            current.installState ??
            widget.controller.installRecordFor(current.keyId);
        final blocked =
            widget.controller.isInstallBlocked(current.keyId) ||
            (installState?.blocksNewInstall ?? false);
        final uncertain =
            widget.controller.uncertainMessageFor(current.keyId) ??
            (installState?.status == DiscoverInstallStatus.outcomeUnknown
                ? (installState?.errorMessage ?? 'Outcome unknown')
                : null);
        final isSpawned = installState?.status == DiscoverInstallStatus.spawned;
        final isFailed = installState?.status == DiscoverInstallStatus.failed;
        final preview = _preview;
        final markdownText = preview?.skillMd ?? _localContent ?? '';
        final viewportHeight = MediaQuery.sizeOf(context).height;
        final markdownHeight = (viewportHeight * 0.36).clamp(160.0, 360.0);
        final allowMedia = widget.controller.noticeAccepted;
        final statLabel = discoverPrimaryStatLabel(context, current.stats);
        final docsUrl = current.docsUrl;
        final canOpenDocs = docsUrl != null && isValidHttpsUrl(docsUrl);
        final youtubeDocs = isYouTubeUrl(docsUrl);

        return _SheetFrame(
          feedback: widget.controller.operationFor(current.keyId) == null
              ? null
              : DiscoverOperationFeedback(
                  controller: widget.controller,
                  keyId: current.keyId,
                  placement: 'detail',
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DiscoverArtwork(
                    name: current.displayName,
                    imageUrl: current.heroImageUrl,
                    width: 56,
                    height: 56,
                    cacheWidth: 224,
                    radius: NgRadii.lg,
                    allowNetworkImages: allowMedia,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SheetHeader(
                          title: preview?.name ?? current.displayName,
                          onClose: widget.onClose,
                        ),
                        if (current.maintainer != null ||
                            current.version != null ||
                            statLabel != null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (current.maintainer != null)
                                Text(
                                  l10n.ng_discover_by_maintainer(
                                    current.maintainer!,
                                  ),
                                  style: NgType.caption.copyWith(
                                    color: c.text2,
                                  ),
                                ),
                              if (current.version != null)
                                Text(
                                  l10n.ng_discover_version(current.version!),
                                  style: NgType.caption.copyWith(
                                    color: c.text3,
                                  ),
                                ),
                              if (statLabel != null)
                                Text(
                                  statLabel,
                                  style: NgType.caption.copyWith(
                                    color: c.text3,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  NgPill(
                    discoverTierLabel(context, current.discoverTier),
                    tone: discoverTierTone(current.discoverTier),
                  ),
                  _TagChip(
                    label: discoverDirectoryLabel(context, current.directory),
                  ),
                  if (current.source.isNotEmpty)
                    _TagChip(label: current.source),
                  if (current.trustLevel.isNotEmpty)
                    _TagChip(label: current.trustLevel),
                  if (current.category != null && current.category!.isNotEmpty)
                    _TagChip(label: current.category!),
                  for (final cat in current.effectiveTopicCategories)
                    _TagChip(label: discoverCategoryLabel(context, cat)),
                  if (current.installed)
                    _TagChip(
                      label: current.enabled
                          ? l10n.ng_discover_status_enabled
                          : l10n.ng_discover_status_disabled,
                      color: current.enabled ? c.success : c.warning,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                discoverTierDescription(context, current.discoverTier),
                style: NgType.caption.copyWith(color: c.text3),
              ),
              if ((preview?.description ?? current.description).isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  preview?.description ?? current.description,
                  style: NgType.bodySmall.copyWith(color: c.text2),
                ),
              ],
              const SizedBox(height: 10),
              _MetaBlock(
                label: l10n.ng_discover_detail_origin,
                value: [
                  if (current.identifier.isNotEmpty) current.identifier,
                  if (preview?.repo != null && preview!.repo!.isNotEmpty)
                    preview.repo!
                  else if (current.repo != null && current.repo!.isNotEmpty)
                    current.repo!,
                ].join(' · '),
              ),
              if (current.installed) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.ng_discover_not_running_note,
                  style: NgType.caption.copyWith(color: c.text3),
                ),
              ],
              if (isSpawned) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  text: l10n.ng_discover_install_spawned_pending(
                    widget.controller.owner.targetLabel,
                  ),
                  color: c.accentText,
                  bg: c.accentSoft,
                ),
              ] else if (uncertain != null) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  text: l10n.ng_discover_install_outcome_unknown,
                  color: c.warning,
                  bg: c.warningSoft,
                ),
              ] else if (isFailed &&
                  (installState?.errorMessage?.isNotEmpty ?? false)) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  text: l10n.ng_discover_install_failed(
                    installState!.errorMessage!,
                  ),
                  color: c.danger,
                  bg: c.dangerSoft,
                ),
              ],
              if (preview != null && preview.files.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.ng_discover_detail_files(preview.files.length),
                  style: NgType.label.copyWith(color: c.text),
                ),
                const SizedBox(height: 4),
                Container(
                  key: const Key('discover-detail-files'),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                    border: Border.all(color: c.stroke),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final file in preview.files)
                        Text(file, style: NgType.code.copyWith(color: c.text2)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                l10n.ng_discover_detail_instructions,
                style: NgType.label.copyWith(color: c.text),
              ),
              const SizedBox(height: 6),
              if (_loading)
                const LinearProgressIndicator(
                  key: Key('discover-detail-loading'),
                )
              else if (_error != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      key: const Key('discover-detail-error'),
                      style: NgType.bodySmall.copyWith(color: c.danger),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _load,
                      child: Text(l10n.ng_discover_retry),
                    ),
                  ],
                )
              else if (markdownText.trim().isEmpty)
                Text(
                  l10n.ng_h1ad_hub_preview_empty_md,
                  style: NgType.bodySmall.copyWith(color: c.text3),
                )
              else
                Container(
                  key: const Key('discover-detail-markdown'),
                  height: markdownHeight,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(NgRadii.sm),
                    border: Border.all(color: c.stroke),
                  ),
                  child: _safeMarkdown(context, markdownText),
                ),
              if (canOpenDocs) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const ValueKey('discover-open-docs'),
                    onPressed: () {
                      final uri = Uri.parse(docsUrl);
                      if (widget.onLaunchUrl != null) {
                        unawaited(widget.onLaunchUrl!(uri));
                      } else {
                        unawaited(
                          launchUrl(uri, mode: LaunchMode.externalApplication),
                        );
                      }
                    },
                    icon: Icon(
                      youtubeDocs
                          ? Icons.ondemand_video_outlined
                          : Icons.open_in_new,
                      size: 16,
                    ),
                    label: Text(
                      youtubeDocs
                          ? l10n.ng_discover_open_external_video
                          : l10n.ng_discover_open_docs,
                    ),
                  ),
                ),
              ],
              if (allowMedia && current.hasDemoVideo) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.ng_discover_demo,
                  style: NgType.label.copyWith(color: c.text),
                ),
                const SizedBox(height: 6),
                DiscoverDemoVideoSection(
                  videoUrls: current.videoUrls,
                  allowNetworkMedia: allowMedia,
                  onLaunchUrl: widget.onLaunchUrl,
                  debugInlineVideoSupported: widget.debugInlineVideoSupported,
                ),
              ],
              if (allowMedia && current.screenshots.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.ng_discover_screenshots,
                  style: NgType.label.copyWith(color: c.text),
                ),
                const SizedBox(height: 6),
                DiscoverScreenshotsStrip(
                  title: current.displayName,
                  screenshots: current.screenshots,
                  allowNetworkImages: allowMedia,
                ),
              ],
              if (!widget.controller.isGatewayConnected) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.ng_discover_disconnected_reason,
                  key: const ValueKey('discover-detail-disconnected'),
                  style: NgType.caption.copyWith(color: c.warning),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    key: const Key('discover-detail-close'),
                    onPressed: widget.onClose,
                    child: Text(l10n.close),
                  ),
                  if (!current.installed)
                    FilledButton(
                      key: const Key('discover-detail-install'),
                      onPressed:
                          busy ||
                              blocked ||
                              !widget.controller.isGatewayConnected
                          ? null
                          : () => widget.onInstall(current),
                      child: Text(
                        uncertain != null
                            ? l10n.ng_discover_outcome_unknown_button
                            : (busy || isSpawned)
                            ? l10n.ng_discover_pending_install
                            : l10n.ng_discover_install,
                      ),
                    )
                  else ...[
                    if (current.installedRecord != null)
                      OutlinedButton(
                        key: const Key('discover-detail-toggle'),
                        onPressed:
                            busy || !widget.controller.skillManagementEnabled
                            ? null
                            : () => widget.onToggle(current, !current.enabled),
                        child: Text(
                          current.enabled
                              ? l10n.ng_discover_disable
                              : l10n.ng_discover_enable,
                        ),
                      ),
                    if (current.hubUninstallable || current.editable)
                      OutlinedButton(
                        key: const Key('discover-detail-remove'),
                        onPressed:
                            busy || !widget.controller.skillManagementEnabled
                            ? null
                            : () => widget.onRemove(current),
                        child: Text(l10n.ng_discover_remove),
                      ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DiscoverPluginDetailSheet extends StatelessWidget {
  const _DiscoverPluginDetailSheet({
    required this.controller,
    required this.item,
    required this.onClose,
    required this.onInstall,
    required this.onToggle,
    required this.onUpdate,
    required this.onRemove,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
  });

  final DiscoverController controller;
  final DiscoverPluginItem item;
  final VoidCallback onClose;
  final Future<void> Function(DiscoverPluginItem item) onInstall;
  final Future<void> Function(DiscoverPluginItem item, bool enabled) onToggle;
  final Future<void> Function(DiscoverPluginItem item) onUpdate;
  final Future<void> Function(DiscoverPluginItem item) onRemove;
  final Future<bool> Function(Uri uri)? onLaunchUrl;
  final bool? debugInlineVideoSupported;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final current =
            controller
                .buildPluginItems()
                .where((e) => e.name == item.name)
                .firstOrNull ??
            item;
        final busy = controller.isItemBusy(current.keyId);
        final installState =
            current.installState ?? controller.installRecordFor(current.keyId);
        final blocked =
            controller.isInstallBlocked(current.keyId) ||
            (installState?.blocksNewInstall ?? false);
        final uncertain =
            controller.uncertainMessageFor(current.keyId) ??
            (installState?.status == DiscoverInstallStatus.outcomeUnknown
                ? (installState?.errorMessage ?? 'Outcome unknown')
                : null);
        final note = current.postInstallNote;
        final missingEnv = <String>{
          ...current.requiresEnv,
          ...?note?.missingEnv,
          ...?current.installedRecord?.missingRequiredSettings,
        }.toList();
        final capabilities = <String>[
          ...current.providesTools,
          ...current.providesHooks,
          ...current.providesMiddleware,
        ];
        final caveats = <String>[
          ...current.knownIssues,
          ...?note?.knownIssues,
          ...?note?.warnings,
        ];
        final allowMedia = controller.noticeAccepted;
        final docsUri = Uri.tryParse(current.docsUrl);
        final canOpenDocs =
            docsUri != null &&
            docsUri.scheme == 'https' &&
            docsUri.host.isNotEmpty;
        final youtubeDocs = isYouTubeUrl(current.docsUrl);

        return _SheetFrame(
          feedback: controller.operationFor(current.keyId) == null
              ? null
              : DiscoverOperationFeedback(
                  controller: controller,
                  keyId: current.keyId,
                  placement: 'detail',
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DiscoverArtwork(
                    name: current.displayName,
                    imageUrl: current.heroImageUrl,
                    width: 56,
                    height: 56,
                    cacheWidth: 224,
                    radius: NgRadii.lg,
                    allowNetworkImages: allowMedia,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SheetHeader(
                      title: current.displayName,
                      onClose: onClose,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  NgPill(
                    discoverTierLabel(context, current.discoverTier),
                    tone: discoverTierTone(current.discoverTier),
                  ),
                  _TagChip(
                    label: discoverKindSingularLabel(context, current.kind),
                  ),
                  if (current.tier.isNotEmpty) _TagChip(label: current.tier),
                  if (current.category.isNotEmpty)
                    _TagChip(label: current.category),
                  for (final cat in current.effectiveTopicCategories)
                    _TagChip(label: discoverCategoryLabel(context, cat)),
                  if (current.version.isNotEmpty)
                    _TagChip(label: 'v${current.version}'),
                  if (current.installed)
                    _TagChip(
                      label: current.enabled
                          ? l10n.ng_discover_status_enabled
                          : l10n.ng_discover_status_disabled,
                      color: current.enabled ? c.success : c.warning,
                    ),
                  if (current.restartRequired)
                    _TagChip(
                      label: l10n.ng_discover_status_restart_required,
                      color: c.warning,
                    ),
                  if (current.needsSetup)
                    _TagChip(
                      label: l10n.ng_discover_status_needs_setup,
                      color: c.warning,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                discoverTierDescription(context, current.discoverTier),
                style: NgType.caption.copyWith(color: c.text3),
              ),
              if (current.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  current.description,
                  style: NgType.bodySmall.copyWith(color: c.text2),
                ),
              ],
              const SizedBox(height: 10),
              _MetaBlock(
                label: l10n.ng_discover_detail_origin,
                value: [
                  if (current.installIdentifier.isNotEmpty)
                    current.installIdentifier,
                  if (current.maintainer.isNotEmpty) current.maintainer,
                ].join(' · '),
              ),
              if (current.sha.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_commit_ref,
                  value: current.sha,
                  monospace: true,
                ),
              ],
              if (current.installedSha != null &&
                  current.installedSha!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_installed_ref,
                  value: current.installedSha!,
                  monospace: true,
                ),
              ],
              if (current.platforms.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_platforms,
                  value: current.platforms.join(', '),
                ),
              ],
              if (current.requiresHermes.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_requires_hermes,
                  value: current.requiresHermes,
                ),
              ],
              if (capabilities.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_permissions,
                  value: capabilities.join(', '),
                ),
              ],
              if (missingEnv.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_setup_env,
                  value: missingEnv.join(', '),
                ),
              ],
              if (caveats.isNotEmpty) ...[
                const SizedBox(height: 8),
                _MetaBlock(
                  label: l10n.ng_discover_detail_known_issues,
                  value: caveats.join('\n'),
                ),
              ],
              const SizedBox(height: 10),
              _StatusCallout(
                text: l10n.ng_discover_plugin_code_warning,
                color: c.warning,
                bg: c.warningSoft,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.ng_discover_not_running_note,
                style: NgType.caption.copyWith(color: c.text3),
              ),
              if (current.disabledStillRunning) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  key: const Key('discover-detail-disabled-still-running'),
                  text: l10n.ng_discover_disabled_still_running_note,
                  color: c.warning,
                  bg: c.warningSoft,
                ),
              ],
              if (note != null && note.missingDependencies.isNotEmpty) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  key: const Key('discover-detail-missing-deps'),
                  text: l10n.ng_discover_missing_deps_banner(
                    current.displayName,
                    note.missingDependencies.join(', '),
                  ),
                  color: c.warning,
                  bg: c.warningSoft,
                ),
              ],
              if (note?.loadError?.isNotEmpty ?? false) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  key: const Key('discover-detail-load-error'),
                  text: note!.loadError!,
                  color: c.danger,
                  bg: c.dangerSoft,
                ),
              ],
              if (uncertain != null) ...[
                const SizedBox(height: 8),
                _StatusCallout(
                  text: l10n.ng_discover_install_outcome_unknown,
                  color: c.warning,
                  bg: c.warningSoft,
                ),
              ],
              if (canOpenDocs) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const ValueKey('discover-open-docs'),
                    onPressed: () {
                      if (onLaunchUrl != null) {
                        unawaited(onLaunchUrl!(docsUri));
                      } else {
                        unawaited(
                          openMarkdownWebLink(context, current.docsUrl),
                        );
                      }
                    },
                    icon: Icon(
                      youtubeDocs
                          ? Icons.ondemand_video_outlined
                          : Icons.open_in_new,
                      size: 16,
                    ),
                    label: Text(
                      youtubeDocs
                          ? l10n.ng_discover_open_external_video
                          : l10n.ng_discover_detail_docs,
                    ),
                  ),
                ),
              ],
              if (allowMedia && current.hasDemoVideo) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.ng_discover_demo,
                  style: NgType.label.copyWith(color: c.text),
                ),
                const SizedBox(height: 6),
                DiscoverDemoVideoSection(
                  videoUrls: current.videoUrls,
                  allowNetworkMedia: allowMedia,
                  onLaunchUrl: onLaunchUrl,
                  debugInlineVideoSupported: debugInlineVideoSupported,
                ),
              ],
              if (allowMedia && current.screenshots.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.ng_discover_screenshots,
                  style: NgType.label.copyWith(color: c.text),
                ),
                const SizedBox(height: 6),
                DiscoverScreenshotsStrip(
                  title: current.displayName,
                  screenshots: current.screenshots,
                  allowNetworkImages: allowMedia,
                ),
              ],
              if (!controller.isGatewayConnected) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.ng_discover_disconnected_reason,
                  key: const ValueKey('discover-detail-disconnected'),
                  style: NgType.caption.copyWith(color: c.warning),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    key: const Key('discover-detail-close'),
                    onPressed: onClose,
                    child: Text(l10n.close),
                  ),
                  if (!current.installed)
                    FilledButton(
                      key: const Key('discover-detail-install'),
                      onPressed:
                          busy || blocked || !controller.isGatewayConnected
                          ? null
                          : () => onInstall(current),
                      child: Text(
                        uncertain != null
                            ? l10n.ng_discover_outcome_unknown_button
                            : busy
                            ? l10n.ng_discover_pending_install
                            : l10n.ng_discover_install,
                      ),
                    )
                  else ...[
                    if ((current.installedRecord?.key ?? '').isNotEmpty)
                      OutlinedButton(
                        key: const Key('discover-detail-toggle'),
                        onPressed: busy || !controller.pluginManagementEnabled
                            ? null
                            : () => onToggle(current, !current.enabled),
                        child: Text(
                          current.enabled
                              ? l10n.ng_discover_disable
                              : l10n.ng_discover_enable,
                        ),
                      ),
                    if (current.updateAvailable)
                      FilledButton.tonal(
                        key: const Key('discover-detail-update'),
                        onPressed:
                            busy || blocked || !controller.pluginActionsEnabled
                            ? null
                            : () => onUpdate(current),
                        child: Text(
                          busy
                              ? l10n.ng_discover_operation_updating
                              : l10n.ng_discover_update,
                        ),
                      ),
                    if (current.removable)
                      OutlinedButton(
                        key: const Key('discover-detail-remove'),
                        onPressed: busy || !controller.pluginManagementEnabled
                            ? null
                            : () => onRemove(current),
                        child: Text(l10n.ng_discover_remove),
                      ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DiscoverGitPluginInstallSheet extends StatefulWidget {
  const _DiscoverGitPluginInstallSheet({
    required this.controller,
    required this.onClose,
    required this.onConfirmedGitInstall,
  });

  final DiscoverController controller;
  final VoidCallback onClose;
  final Future<void> Function({
    required String identifier,
    required String commitSha,
    List<String> components,
    List<String> warnings,
  })
  onConfirmedGitInstall;

  @override
  State<_DiscoverGitPluginInstallSheet> createState() =>
      _DiscoverGitPluginInstallSheetState();
}

class _DiscoverGitPluginInstallSheetState
    extends State<_DiscoverGitPluginInstallSheet> {
  final _sourceController = TextEditingController();
  final _refController = TextEditingController();
  bool _inspecting = false;
  PluginInspection? _inspection;
  String? _error;
  String? _inspectedForSource;

  @override
  void dispose() {
    _sourceController.dispose();
    _refController.dispose();
    super.dispose();
  }

  String? _resolvedSha() {
    final manual = _refController.text.trim();
    if (manual.isNotEmpty) {
      return isFullCommitSha(manual) ? manual.toLowerCase() : null;
    }
    final sha = _inspection?.sha;
    return (sha != null && isFullCommitSha(sha)) ? sha.toLowerCase() : null;
  }

  Future<void> _inspect() async {
    final l10n = context.sharedL10n;
    final source = _sourceController.text.trim();
    final manualRef = _refController.text.trim();
    if (source.isEmpty) {
      setState(() => _error = l10n.ng_discover_git_source_label);
      return;
    }
    if (manualRef.isNotEmpty && !isFullCommitSha(manualRef)) {
      setState(() => _error = l10n.ng_discover_git_ref_invalid);
      return;
    }
    final removed = widget.controller.findRemovedMatch(source);
    if (removed != null) {
      setState(
        () => _error = l10n.ng_discover_removed_blocked(
          removed.reason.isEmpty ? removed.name : removed.reason,
        ),
      );
      return;
    }

    final epoch = widget.controller.epoch;
    final owner = widget.controller.owner;
    setState(() {
      _inspecting = true;
      _error = null;
      _inspection = null;
      _inspectedForSource = null;
    });
    try {
      final result = await widget.controller.inspectPluginSource(source);
      if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) return;
      setState(() {
        _inspecting = false;
        _inspection = result;
        _inspectedForSource = source;
        if (!result.ok) {
          _error = result.error ?? l10n.ng_discover_error_title;
        }
      });
    } catch (error) {
      if (!mounted || !widget.controller.isEpochCurrent(epoch, owner)) return;
      setState(() {
        _inspecting = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final l10n = context.sharedL10n;
    final source = _sourceController.text.trim();
    final manualRef = _refController.text.trim();
    final refInvalid = manualRef.isNotEmpty && !isFullCommitSha(manualRef);
    final resolvedSha = _resolvedSha();
    final inspection = _inspection;
    final matchesSource = _inspectedForSource == source && source.isNotEmpty;
    final canProceedInstall =
        !_inspecting &&
        !refInvalid &&
        resolvedSha != null &&
        (isFullCommitSha(manualRef) ||
            (matchesSource && inspection != null && inspection.ok));

    final components = <String>[
      if (inspection?.agent == true) l10n.ng_discover_detail_component_agent,
      if (inspection?.desktop == true)
        l10n.ng_discover_detail_component_desktop,
    ];
    final warnings = <String>[
      if (isInsecurePluginSource(source))
        l10n.ng_discover_insecure_scheme_warning,
      ...?inspection?.warnings,
    ];

    return _SheetFrame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeader(
            title: l10n.ng_discover_install_from_git,
            onClose: widget.onClose,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('discover-git-source-field'),
            controller: _sourceController,
            enabled: !_inspecting,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {
              _error = null;
              if (_inspectedForSource != _sourceController.text.trim()) {
                _inspection = null;
              }
            }),
            decoration: InputDecoration(
              labelText: l10n.ng_discover_git_source_label,
              hintText: l10n.ng_discover_git_source_hint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('discover-git-ref-field'),
            controller: _refController,
            enabled: !_inspecting,
            autocorrect: false,
            enableSuggestions: false,
            style: NgType.code.copyWith(color: c.text),
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(
              labelText: l10n.ng_discover_git_ref_label,
              helperText: l10n.ng_discover_git_ref_hint,
              helperMaxLines: 3,
              errorText: refInvalid ? l10n.ng_discover_git_ref_invalid : null,
              errorMaxLines: 3,
            ),
          ),
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            _StatusCallout(
              text: warnings.join('\n'),
              color: c.warning,
              bg: c.warningSoft,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            _StatusCallout(
              key: const Key('discover-git-error'),
              text: _error!,
              color: c.danger,
              bg: c.dangerSoft,
            ),
          ],
          if (inspection != null && inspection.ok && matchesSource) ...[
            const SizedBox(height: 10),
            if (inspection.sha != null)
              _MetaBlock(
                label: l10n.ng_discover_detail_commit_ref,
                value: inspection.sha!,
                monospace: true,
              ),
            if (components.isNotEmpty) ...[
              const SizedBox(height: 8),
              _MetaBlock(
                label: l10n.ng_discover_detail_components,
                value: components.join(', '),
              ),
            ],
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: _inspecting ? null : widget.onClose,
                child: Text(l10n.cancel),
              ),
              OutlinedButton(
                key: const Key('discover-git-inspect-button'),
                onPressed: _inspecting || refInvalid ? null : _inspect,
                child: Text(
                  _inspecting
                      ? l10n.ng_discover_inspecting
                      : l10n.ng_discover_inspect_action,
                ),
              ),
              FilledButton(
                key: const Key('discover-git-sheet-install-button'),
                onPressed: canProceedInstall
                    ? () {
                        final sha = resolvedSha;
                        widget.onClose();
                        unawaited(
                          widget.onConfirmedGitInstall(
                            identifier: source,
                            commitSha: sha,
                            components: components,
                            warnings: warnings,
                          ),
                        );
                      }
                    : null,
                child: Text(l10n.ng_discover_install),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.child, this.feedback});
  final Widget child;
  final Widget? feedback;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final maxHeight = (MediaQuery.sizeOf(context).height * 0.9).clamp(
      320.0,
      900.0,
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(NgRadii.xl),
            ),
            border: Border.all(color: c.stroke),
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (feedback != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight * 0.4),
                  child: SingleChildScrollView(child: feedback),
                ),
              Flexible(child: SingleChildScrollView(child: child)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title, required this.onClose});
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(title, style: NgType.title.copyWith(color: c.text)),
        ),
        IconButton(
          onPressed: onClose,
          icon: Icon(Icons.close, color: c.text2),
          tooltip: context.sharedL10n.close,
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final fg = color ?? c.text2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(NgRadii.xs),
        border: Border.all(color: color ?? c.stroke),
      ),
      child: Text(label, style: NgType.caption.copyWith(color: fg)),
    );
  }
}

class _MetaBlock extends StatelessWidget {
  const _MetaBlock({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    final c = NgColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: NgType.caption.copyWith(color: c.text3)),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: (monospace ? NgType.code : NgType.bodySmall).copyWith(
            color: c.text,
          ),
        ),
      ],
    );
  }
}

class _StatusCallout extends StatelessWidget {
  const _StatusCallout({
    super.key,
    required this.text,
    required this.color,
    required this.bg,
  });

  final String text;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(NgRadii.sm),
        border: Border.all(color: color),
      ),
      child: Text(text, style: NgType.bodySmall.copyWith(color: color)),
    );
  }
}
