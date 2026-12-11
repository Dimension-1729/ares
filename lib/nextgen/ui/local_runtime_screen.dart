import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/services/connection_manager.dart';
import '../../core/services/local_runtime_platform.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'desktop_local_runtime_view.dart';
import 'install_progress_bar.dart';
import 'skate_game.dart';
import 'widgets.dart';

/// Pick and verify the same pinned GGUF without changing the resumable downloader.
/// FilePicker supplies a readable cache path on Android; publish atomically into
/// the native bridge's app-private `files/local-models` directory.
Future<bool> importPinnedLocalGguf(LocalRuntimeController controller) async {
  final model = controller.capabilities.model;
  if (model == null) throw StateError('This build has no pinned GGUF model.');
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['gguf'],
    allowMultiple: false,
    withData: false,
  );
  final sourcePath = picked?.files.single.path;
  if (sourcePath == null || sourcePath.isEmpty) return false;
  final source = File(sourcePath);
  if (await source.length() != model.expectedBytes) {
    throw const FormatException('Selected GGUF has the wrong file size.');
  }
  if ((await sha256.bind(source.openRead()).first).toString().toLowerCase() !=
      model.expectedSha256.toLowerCase()) {
    throw const FormatException(
      'Selected GGUF checksum does not match Qwen3 0.6B Q8_0.',
    );
  }
  final documents = Platform.isIOS
      ? await getApplicationSupportDirectory()
      : await getApplicationDocumentsDirectory();
  final models = Directory('${documents.path}/local-models');
  await models.create(recursive: true);
  final destination = File('${models.path}/${model.filename}');
  if (await destination.exists()) {
    throw StateError('A local model is already installed.');
  }
  final staging = File('${destination.path}.importing');
  await staging.delete().catchError((_) => staging);
  try {
    await source.copy(staging.path);
    if (await staging.length() != model.expectedBytes ||
        (await sha256.bind(staging.openRead()).first)
                .toString()
                .toLowerCase() !=
            model.expectedSha256.toLowerCase()) {
      throw const FormatException(
        'Imported GGUF copy failed size/checksum verification.',
      );
    }
    await staging.rename(destination.path);
    final modified = await destination.lastModified();
    await File('${destination.path}.verified.sha256').writeAsString(
      '${model.expectedSha256}:${model.expectedBytes}:${modified.millisecondsSinceEpoch}\n',
      flush: true,
    );
  } catch (_) {
    await staging.delete().catchError((_) => staging);
    await destination.delete().catchError((_) => destination);
    await File(
      '${destination.path}.verified.sha256',
    ).delete().catchError((_) => File('${destination.path}.verified.sha256'));
    rethrow;
  }
  await controller.refresh();
  return true;
}

/// Shared device-local Hermes setup and settings screen.
///
/// Reused by both first-run onboarding ([NgConnectScreen]) and
/// [NgSettingsPage]. Opening this screen only inspects device capabilities and
/// local disk state — it NEVER initiates a model download automatically.
class NgLocalRuntimeScreen extends StatefulWidget {
  const NgLocalRuntimeScreen({
    super.key,
    required this.connManager,
    required this.controller,
    required this.onConnected,
    this.importModel,
    this.pickDesktopGguf,
  });

  final ConnectionManager connManager;
  final LocalRuntimeController controller;
  final ValueChanged<SavedConnection> onConnected;
  final Future<bool> Function()? importModel;
  final Future<String?> Function()? pickDesktopGguf;

  @override
  State<NgLocalRuntimeScreen> createState() => _NgLocalRuntimeScreenState();
}

class _NgLocalRuntimeScreenState extends State<NgLocalRuntimeScreen> {
  bool _busyAction = false;
  String? _actionError;

  /// True from the Download press until the native side reports it, so a
  /// second press in that moment does not start another.
  bool _downloadStarting = false;
  final GlobalKey _downloadBarKey = GlobalKey(debugLabel: 'download-bar');

  /// Brings the download bar into view once it shows.
  void _scrollToDownload() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _downloadBarKey.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: .1,
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    // Refresh device capabilities & disk status only — never auto-download.
    unawaited(widget.controller.refresh());
  }

  Future<void> _import() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      await (widget.importModel ??
          () => importPinnedLocalGguf(widget.controller))();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _selectModel(String modelId) async {
    setState(() => _actionError = null);
    final result = await widget.controller.selectModel(modelId);
    if (!mounted || result['ok'] == true) return;
    setState(() {
      _actionError = result['error']?.toString() ?? 'Could not select model.';
    });
  }

  Future<void> _download() async {
    if (_downloadStarting || widget.controller.status.isDownloading) {
      ngToast(context, ngL.ng_local_already_downloading);
      _scrollToDownload();
      return;
    }
    setState(() {
      _actionError = null;
      _downloadStarting = true;
    });
    final Map<String, Object?> res;
    try {
      res = await widget.controller.startDownload();
    } finally {
      if (mounted) setState(() => _downloadStarting = false);
    }
    if (!mounted) return;
    _scrollToDownload();
    if (res['ok'] != true && res['downloadState'] != 'paused') {
      final err = res['error']?.toString();
      if (err != null && err.isNotEmpty) {
        setState(() => _actionError = err);
      }
    }
  }

  Future<void> _startOnly() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      final res = await widget.controller.startRuntime();
      if (!mounted) return;
      if (!res.ok && !res.cancelled) {
        setState(
          () => _actionError =
              res.errorMessage ?? 'Could not start Local Hermes.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _loadModel() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      final result = await widget.controller.loadLocalModel();
      if (!mounted) return;
      if (result['ok'] != true) {
        setState(
          () => _actionError =
              result['error']?.toString() ??
              'Could not load the on-device model.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _stopOnly() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      await widget.controller.stopRuntime();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _useThisDevice() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      if (widget.controller.status.modelInstalled &&
          widget.controller.capabilities.memorySufficient &&
          !widget.controller.status.localModelLoaded) {
        final loaded = await widget.controller.loadLocalModel();
        if (loaded['ok'] != true) {
          throw StateError(
            loaded['error']?.toString() ??
                'Could not load the on-device model.',
          );
        }
      }
      if (!mounted) return;
      final saved = await widget.controller.ensureRunningAndBind(
        widget.connManager,
        label: ngL.ng_local_device_account_label,
        isCurrent: () => mounted,
      );
      if (!mounted || saved == null) return;
      widget.onConnected(saved);
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _deleteModel() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      await widget.controller.deleteModel();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  static String _modelMenuLabel(LocalRuntimeModelSpec model) {
    final suffix = model.ramRequirementLabel.isNotEmpty
        ? '${model.ramRequirementLabel} · ${model.capabilityLabel}'
        : model.capabilityLabel;
    return '${model.displayName} — $suffix';
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const gib = 1024 * 1024 * 1024;
    const mib = 1024 * 1024;
    if (bytes >= gib) {
      return '${(bytes / gib).toStringAsFixed(2)} GiB';
    }
    if (bytes >= mib) {
      return '${(bytes / mib).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(20.0, (width - 640) / 2);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        title: Text(ngL.ng_local_title),
      ),
      body: NgGlow(
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final ctrl = widget.controller;
              final caps = ctrl.capabilities;
              final status = ctrl.status;
              if (!ctrl.initialized) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!caps.supported) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: NgCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ngL.ng_local_title,
                            style: NgType.heading.copyWith(color: c.text),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            ngL.ng_local_unsupported_message,
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final desktopService = ctrl.desktopService;
              if (desktopService != null) {
                return DesktopLocalRuntimeView(
                  connManager: widget.connManager,
                  controller: ctrl,
                  service: desktopService,
                  onConnected: widget.onConnected,
                  pickGgufPath: widget.pickDesktopGguf,
                );
              }

              final models = caps.availableModels;
              var model = caps.model;
              for (final candidate in models) {
                if (candidate.id == status.modelId) model = candidate;
              }
              final selectionLocked =
                  _busyAction ||
                  status.running ||
                  status.isStarting ||
                  status.isDownloading;
              final dlError = status.downloadErrorMessage;
              final rtError = status.runtimeErrorMessage;
              final visibleError = _actionError ?? rtError ?? dlError;

              return ListView(
                key: const ValueKey('ng-local-runtime-list'),
                padding: EdgeInsetsDirectional.fromSTEB(side, 8, side, 32),
                children: [
                  // Native capability-driven: a text-only runtime keeps its
                  // honest restriction; the full profile states what the
                  // on-device model and cloud models can each do.
                  if (caps.basicChatTextOnly)
                    NgCard(
                      color: c.warningSoft,
                      borderColor: c.warning.withValues(alpha: 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NgPill(
                            ngL.ng_local_experimental_badge,
                            icon: Icons.science_outlined,
                            tone: NgTone.warning,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            ngL.ng_local_experimental_notice,
                            style: NgType.bodySmall.copyWith(color: c.text),
                          ),
                          if (caps.singlePinnedModelOnly) ...[
                            const SizedBox(height: 6),
                            Text(
                              ngL.ng_local_single_model_notice,
                              style: NgType.caption.copyWith(color: c.text2),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    NgCard(
                      key: const ValueKey('ng-local-full-notice'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NgPill(
                            ngL.ng_local_badge_on_device,
                            icon: Icons.phone_android_rounded,
                            tone: NgTone.accent,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            ngL.ng_local_full_notice,
                            style: NgType.bodySmall.copyWith(color: c.text),
                          ),
                        ],
                      ),
                    ),
                  NgSectionLabel(ngL.ng_local_runtime_section),
                  NgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.memory_rounded, color: c.accentText),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                status.running
                                    ? ngL.ng_local_running_status
                                    : status.isStarting
                                    ? ngL.ng_local_starting
                                    : status.isStopping
                                    ? ngL.ng_local_stopping
                                    : ngL.ng_local_stopped_status,
                                style: NgType.heading.copyWith(color: c.text),
                              ),
                            ),
                            NgPill(
                              status.running ? ngL.ng_running : ngL.ng_stopped,
                              tone: status.running
                                  ? NgTone.success
                                  : NgTone.neutral,
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _kv(
                          c,
                          ngL.ng_local_fork_commit,
                          caps.runtimeForkShort.isNotEmpty
                              ? '${caps.runtimeForkShort} (${caps.runtimeForkBranch}, local fork)'
                              : 'unknown',
                        ),
                        _kv(
                          c,
                          ngL.ng_local_upstream_base,
                          caps.runtimeUpstreamBaseShort.isNotEmpty
                              ? caps.runtimeUpstreamBaseShort
                              : 'unknown',
                        ),
                        _kv(
                          c,
                          ngL.ng_local_context_window,
                          caps.basicChatTextOnly
                              ? '${status.nCtx > 0 ? status.nCtx : caps.recommendedContextLength} tokens (no tools, non-thinking)'
                              : ngL.ng_local_context_tokens(
                                  '${status.nCtx > 0 ? status.nCtx : caps.recommendedContextLength}',
                                ),
                        ),
                      ],
                    ),
                  ),
                  NgSectionLabel(ngL.ng_local_device_preflight),
                  NgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ngL.ng_local_ram_summary(
                            _formatBytes(caps.availableRamBytes),
                            _formatBytes(caps.totalRamBytes),
                          ),
                          style: NgType.label.copyWith(color: c.text),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ngL.ng_local_storage_summary(
                            _formatBytes(caps.freeStorageBytes),
                          ),
                          style: NgType.label.copyWith(color: c.text2),
                        ),
                        if (!caps.storageSufficient &&
                            !status.modelInstalled) ...[
                          const SizedBox(height: 8),
                          Text(
                            ngL.ng_local_storage_insufficient,
                            style: NgType.caption.copyWith(color: c.danger),
                          ),
                        ],
                        if (!caps.memorySufficient) ...[
                          const SizedBox(height: 8),
                          Text(
                            ngL.ng_local_memory_low,
                            style: NgType.caption.copyWith(color: c.warning),
                          ),
                        ],
                      ],
                    ),
                  ),
                  NgSectionLabel(ngL.ng_local_model_section),
                  NgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (models.length > 1 && model != null) ...[
                          DropdownButtonFormField<String>(
                            key: const ValueKey('ng-local-model-picker'),
                            initialValue: model.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'On-device model',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final candidate in models)
                                DropdownMenuItem<String>(
                                  value: candidate.id,
                                  child: Text(
                                    _modelMenuLabel(candidate),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: selectionLocked
                                ? null
                                : (id) {
                                    if (id != null && id != model?.id) {
                                      unawaited(_selectModel(id));
                                    }
                                  },
                          ),
                          const SizedBox(height: 14),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                model?.displayName ?? 'Qwen3 0.6B (Q8_0)',
                                style: NgType.heading.copyWith(color: c.text),
                              ),
                            ),
                            NgPill(
                              status.modelInstalled
                                  ? ngL.ng_local_model_ready
                                  : ngL.ng_local_no_model_installed,
                              tone: status.modelInstalled
                                  ? NgTone.success
                                  : NgTone.neutral,
                            ),
                          ],
                        ),
                        if (model != null) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              NgPill(
                                model.capabilityLabel,
                                key: const ValueKey(
                                  'ng-local-basic-chat-badge',
                                ),
                                icon: Icons.chat_bubble_outline_rounded,
                                tone: NgTone.warning,
                              ),
                              NgPill(model.decodeBackend, tone: NgTone.neutral),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${model.filename} · ${model.license} · rev ${model.revision.length > 8 ? model.revision.substring(0, 8) : model.revision}',
                            style: NgType.caption.copyWith(color: c.text3),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${_formatBytes(model.effectiveDownloadBytes)} download. ${model.description}',
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                        ] else ...[
                          const SizedBox(height: 8),
                          Text(
                            ngL.ng_local_model_size_ram_note,
                            style: NgType.bodySmall.copyWith(color: c.text2),
                          ),
                        ],
                        if (status.isDownloading || status.isPaused) ...[
                          const SizedBox(height: 14),
                          KeyedSubtree(
                            key: _downloadBarKey,
                            child: NgInstallBar(
                              key: const ValueKey('ng-local-download-bar'),
                              label: status.downloadState == 'verifying'
                                  ? ngL.ng_local_verifying_model
                                  : status.isPaused
                                  ? ngL.ng_desktop_local_job_paused
                                  : ngL.ng_local_downloading,
                              fraction: status.downloadState == 'verifying'
                                  ? null
                                  : status.downloadFraction,
                              moving: !status.isPaused,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            status.downloadState == 'verifying'
                                ? ngL.ng_local_verifying_model
                                : '${_formatBytes(status.downloadedBytes)} / ${_formatBytes(status.totalBytes)}',
                            style: NgType.caption.copyWith(color: c.text2),
                          ),
                          if (status.isDownloading) ...[
                            const SizedBox(height: 10),
                            const SkateGame(key: ValueKey('ng-local-game')),
                          ],
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!status.modelInstalled && !status.isDownloading)
                              FilledButton.icon(
                                key: const ValueKey('ng-local-download-btn'),
                                onPressed:
                                    ((!caps.storageSufficient ||
                                            !caps.memorySufficient) &&
                                        !status.isPaused)
                                    ? null
                                    : _download,
                                icon: const Icon(Icons.download_rounded),
                                label: Text(
                                  status.isPaused
                                      ? ngL.ng_local_resume_download
                                      : status.downloadState == 'error'
                                      ? ngL.ng_local_retry_download
                                      : ngL.ng_local_download_offline(
                                          _formatBytes(
                                            model?.effectiveDownloadBytes ?? 0,
                                          ),
                                        ),
                                ),
                              ),
                            if (!status.modelInstalled && !status.isDownloading)
                              OutlinedButton.icon(
                                key: const ValueKey('ng-local-import-btn'),
                                onPressed: _busyAction ? null : _import,
                                icon: const Icon(Icons.upload_file_rounded),
                                label: Text(ngL.ng_local_import_model),
                              ),
                            if (status.downloadState == 'downloading')
                              OutlinedButton.icon(
                                key: const ValueKey('ng-local-pause-btn'),
                                onPressed: widget.controller.pauseDownload,
                                icon: const Icon(Icons.pause_rounded),
                                label: Text(ngL.ng_local_pause_download),
                              ),
                            if (status.isDownloading || status.isPaused)
                              TextButton.icon(
                                key: const ValueKey('ng-local-cancel-dl-btn'),
                                onPressed: widget.controller.cancelDownload,
                                icon: const Icon(Icons.close_rounded),
                                label: Text(ngL.ng_local_cancel_download),
                              ),
                            if (status.modelInstalled &&
                                !status.localModelLoaded &&
                                !_busyAction)
                              OutlinedButton.icon(
                                key: const ValueKey('ng-local-load-model-btn'),
                                onPressed: _loadModel,
                                icon: const Icon(Icons.memory_rounded),
                                label: Text(ngL.ng_local_load_model),
                              ),
                            if (status.modelInstalled &&
                                !status.isDownloading &&
                                !_busyAction)
                              TextButton.icon(
                                key: const ValueKey('ng-local-delete-btn'),
                                style: TextButton.styleFrom(
                                  foregroundColor: c.danger,
                                ),
                                onPressed: _deleteModel,
                                icon: const Icon(Icons.delete_outline),
                                label: Text(ngL.ng_local_delete_model),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (model != null && model.supportsTools) ...[
                    const SizedBox(height: 12),
                    NgCard(
                      key: const ValueKey('ng-local-device-requirements'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.fact_check_outlined, color: c.warning),
                              const SizedBox(width: 8),
                              Text(
                                'Device requirements',
                                style: NgType.heading.copyWith(color: c.text),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final requirement in [
                            (
                              Icons.memory_rounded,
                              'RAM',
                              '${model.ramRequirementLabel} required; ${model.recommendedRamLabel}. This device: ${_formatBytes(caps.totalRamBytes)}.',
                              caps.memorySufficient,
                            ),
                            (
                              Icons.sd_storage_rounded,
                              'Free storage',
                              '${_formatBytes(model.requiredFreeStorageBytes > 0 ? model.requiredFreeStorageBytes : model.effectiveDownloadBytes + 314572800)} required for ${model.draftFilename == null ? 'the model' : 'model + companion'} + verification headroom. Available: ${_formatBytes(caps.freeStorageBytes)}.',
                              caps.storageSufficient,
                            ),
                            (
                              Icons.auto_awesome_rounded,
                              'Runtime',
                              '${model.maxContextLength} tokens · tools enabled · text only · Android 7.0+ ARM64 · ${caps.recommendedThreads} CPU threads.',
                              caps.supported,
                            ),
                            (
                              Icons.speed_rounded,
                              'Acceleration',
                              model.accelerationDescription,
                              true,
                            ),
                          ]) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  requirement.$1,
                                  size: 18,
                                  color: requirement.$4 ? c.text2 : c.warning,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        requirement.$2,
                                        style: NgType.bodySmall.copyWith(
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        requirement.$3,
                                        style: NgType.caption.copyWith(
                                          color: c.text2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (requirement.$2 != 'Acceleration')
                              const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (visibleError != null && visibleError.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    NgCard(
                      color: c.dangerSoft,
                      borderColor: c.danger.withValues(alpha: 0.4),
                      child: Text(
                        visibleError,
                        key: const ValueKey('ng-local-error-text'),
                        style: NgType.bodySmall.copyWith(color: c.danger),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  NgPrimaryButton(
                    key: const ValueKey('ng-local-use-device-btn'),
                    label: status.modelInstalled
                        ? ngL.ng_local_use_this_device
                        : ngL.ng_local_start_without_model,
                    busy: _busyAction || status.isStarting,
                    onPressed: (_busyAction || status.isStarting)
                        ? null
                        : _useThisDevice,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (!status.running)
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('ng-local-start-btn'),
                            onPressed: (_busyAction || status.isStarting)
                                ? null
                                : _startOnly,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(ngL.ng_local_start),
                          ),
                        ),
                      if (status.running || status.isStarting)
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('ng-local-stop-btn'),
                            onPressed: _busyAction ? null : _stopOnly,
                            icon: const Icon(Icons.stop_rounded),
                            label: Text(ngL.ng_local_stop),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _kv(NgColors c, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(k, style: NgType.caption.copyWith(color: c.text3)),
        ),
        Expanded(
          child: Text(v, style: NgType.caption.copyWith(color: c.text)),
        ),
      ],
    ),
  );
}
