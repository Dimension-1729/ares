// Desktop Local Hermes view: manages the Ares-owned official Hermes install
// and drives Hermes's own local-models REST API (hardware, catalog, downloads,
// server start/stop, Hugging Face GGUF browser, and local GGUF import).
import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/connection_manager.dart';
import '../../core/services/desktop_local_runtime/desktop_local_runtime_platform.dart';
import '../../core/services/desktop_local_runtime/hermes_install_progress.dart';
import '../../core/services/desktop_local_runtime/hermes_serve_supervisor.dart';
import '../../core/services/desktop_local_runtime/local_models_client.dart';
import '../../core/services/desktop_local_runtime/phone_models.dart';
import '../../core/services/local_runtime_platform.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'install_progress_bar.dart';
import 'skate_game.dart';
import 'widgets.dart';

/// Default file picker for desktop GGUF sideloading.
Future<String?> pickDesktopGgufFile() async {
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['gguf'],
    allowMultiple: false,
    withData: false,
  );
  final path = picked?.files.single.path;
  return (path == null || path.isEmpty) ? null : path;
}

class DesktopLocalRuntimeView extends StatefulWidget {
  const DesktopLocalRuntimeView({
    super.key,
    required this.connManager,
    required this.controller,
    required this.service,
    required this.onConnected,
    this.pickGgufPath,
    this.pollInterval = const Duration(milliseconds: 1500),
  });

  final ConnectionManager connManager;
  final LocalRuntimeController controller;
  final DesktopLocalHermesService service;
  final ValueChanged<SavedConnection> onConnected;
  final Future<String?> Function()? pickGgufPath;
  final Duration pollInterval;

  @override
  State<DesktopLocalRuntimeView> createState() =>
      _DesktopLocalRuntimeViewState();
}

class _DesktopLocalRuntimeViewState extends State<DesktopLocalRuntimeView> {
  final TextEditingController _hfQuery = TextEditingController();

  bool _busyAction = false;
  String? _actionError;

  // Local models API state (only populated while Hermes is running).
  LocalModelsApi? _boundApi;
  bool _modelsLoading = false;
  bool _modelsUnavailable = false;
  String? _modelsError;
  LocalModelsStatus? _modelsStatus;
  LocalHardware? _hardware;
  List<LocalCatalogEntry> _catalog = const [];
  List<LocalModelJob> _jobs = const [];
  Timer? _jobPollTimer;

  /// Downloads asked for but not yet showing as a job (a second press in
  /// that moment must not start another).
  final Set<String> _startingDownloads = {};

  /// Downloads cancelled here. Hermes's API can only pause a download, so a
  /// cancelled one is paused and no longer shown; its downloaded part stays
  /// with Hermes, so downloading the model again carries on from there.
  static final Set<String> _cancelledJobs = {};

  final ScrollController _scroll = ScrollController();
  final GlobalKey _downloadsKey = GlobalKey(debugLabel: 'downloads');

  /// Jobs shown here: everything Hermes reports except cancelled downloads.
  List<LocalModelJob> get _shownJobs => [
    for (final j in _jobs)
      if (!_cancelledJobs.contains(j.jobId)) j,
  ];

  /// Hermes's id for a model downloaded by file: the file name without
  /// `.gguf` or a split-part suffix (`download-browsed`).
  static String browsedModelId(String path) => path
      .split('/')
      .last
      .replaceFirst(
        RegExp(r'(?:-\d{5}-of-\d{5})?\.gguf$', caseSensitive: false),
        '',
      );

  bool _isDownloading(String modelId) {
    final id = modelId.toLowerCase();
    return _startingDownloads.contains(id) ||
        _shownJobs.any(
          (j) =>
              j.isActive &&
              j.kind == 'model-download' &&
              j.modelId?.toLowerCase() == id,
        );
  }

  /// Starts a download unless that model is already downloading, then
  /// brings the download into view.
  Future<void> _startDownload(
    String modelId,
    Future<void> Function(LocalModelsApi api) action,
  ) async {
    final id = modelId.toLowerCase();
    if (_isDownloading(id)) {
      ngToast(context, ngL.ng_local_already_downloading);
      _scrollToDownloads();
      return;
    }
    setState(() => _startingDownloads.add(id));
    try {
      await _runModelAction(action);
    } finally {
      if (mounted) setState(() => _startingDownloads.remove(id));
    }
    if (mounted) _scrollToDownloads();
  }

  /// Scrolls up so the download cards are at the top of the view.
  void _scrollToDownloads() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      var target = _downloadsKey.currentContext;
      if (target == null && _scroll.hasClients) {
        // Off screen and not built yet: go up first, then line it up.
        await _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
        if (!mounted) return;
        target = _downloadsKey.currentContext;
      }
      if (target == null || !target.mounted) return;
      await Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  Future<void> _cancelDownload(LocalModelJob job) async {
    setState(() => _cancelledJobs.add(job.jobId));
    _syncJobPolling();
    if (job.canPause) {
      await _runModelAction((api) => api.pauseDownload(job.jobId));
    }
  }

  // Hugging Face search state.
  bool _searchingHf = false;
  bool _hasSearchedHf = false;
  String? _hfError;
  List<HfModelHit> _hfHits = const [];

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_onServiceChanged);
    unawaited(widget.service.refreshInstall(lookUpLatestHermes: true));
    _syncApiBinding();
  }

  @override
  void didUpdateWidget(covariant DesktopLocalRuntimeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.service, widget.service)) {
      oldWidget.service.removeListener(_onServiceChanged);
      widget.service.addListener(_onServiceChanged);
      _syncApiBinding();
    }
  }

  @override
  void dispose() {
    _jobPollTimer?.cancel();
    widget.service.removeListener(_onServiceChanged);
    _hfQuery.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    if (!mounted) return;
    _syncApiBinding();
    setState(() {});
  }

  void _syncApiBinding() {
    final api = widget.service.localModels;
    if (identical(api, _boundApi)) return;
    _boundApi = api;
    _jobPollTimer?.cancel();
    _jobPollTimer = null;
    if (api == null) {
      _modelsLoading = false;
      _modelsUnavailable = false;
      _modelsError = null;
      _modelsStatus = null;
      _hardware = null;
      _catalog = const [];
      _jobs = const [];
      return;
    }
    unawaited(_loadModels(api));
  }

  Future<void> _loadModels(LocalModelsApi api, {bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _modelsLoading = true;
        _modelsError = null;
        _modelsUnavailable = false;
      });
    }
    try {
      final results = await Future.wait<Object>([
        api.status(),
        api.hardware(),
        api.catalog(),
        api.jobs(),
      ]);
      if (!mounted || !identical(api, _boundApi)) return;
      final status = results[0] as LocalModelsStatus;
      final hardware = results[1] as LocalHardware;
      final catalog = results[2] as List<LocalCatalogEntry>;
      final jobs = results[3] as List<LocalModelJob>;
      setState(() {
        _modelsStatus = status;
        _hardware = hardware;
        _catalog = catalog;
        _jobs = jobs;
        _modelsLoading = false;
        _modelsUnavailable = false;
        _modelsError = null;
      });
      _syncJobPolling();
    } on LocalModelsApiException catch (e) {
      if (!mounted || !identical(api, _boundApi)) return;
      setState(() {
        _modelsLoading = false;
        _modelsUnavailable = e.notAvailable;
        _modelsError = e.notAvailable ? null : '$e';
      });
    } catch (e) {
      if (!mounted || !identical(api, _boundApi)) return;
      setState(() {
        _modelsLoading = false;
        _modelsError = '$e';
      });
    }
  }

  void _syncJobPolling() {
    // Keep polling while a cancelled download is still winding down.
    final hasActive =
        _shownJobs.any((j) => j.isActive) ||
        _jobs.any((j) => j.status == 'running');
    if (hasActive && _jobPollTimer == null) {
      _jobPollTimer = Timer.periodic(
        widget.pollInterval,
        (_) => unawaited(_pollJobs()),
      );
    } else if (!hasActive && _jobPollTimer != null) {
      _jobPollTimer?.cancel();
      _jobPollTimer = null;
    }
  }

  Future<void> _pollJobs() async {
    final api = _boundApi;
    if (api == null || !mounted) return;
    final hadActive = _shownJobs.any((j) => j.isActive);
    try {
      final jobs = await api.jobs();
      if (!mounted || !identical(api, _boundApi)) return;
      final stillActive = jobs.any(
        (j) => j.isActive && !_cancelledJobs.contains(j.jobId),
      );
      setState(() => _jobs = jobs);
      _syncJobPolling();
      if (hadActive && !stillActive) {
        await _loadModels(api, silent: true);
      }
    } catch (_) {
      // Transient poll failure; keep polling while server stays up.
    }
  }

  // ── Hermes actions ──────────────────────────────────────────────────────

  Future<void> _installOrUpdate() async {
    setState(() => _actionError = null);
    final res = await widget.service.install();
    if (!mounted) return;
    await widget.controller.refresh();
    if (!mounted) return;
    if (!res.ok && !res.cancelled && res.errorMessage != null) {
      setState(() => _actionError = res.errorMessage);
    }
  }

  Future<void> _cancelInstall() async {
    await widget.service.cancelInstall();
  }

  /// Puts the running server on the version `hermes update` just staged:
  /// stop, start, and refresh the saved This computer account's port and
  /// token (chats on it carry on) without switching away from the current
  /// account.
  Future<void> _restartToUpdate() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      await widget.controller.stopRuntime();
      if (!mounted) return;
      final hasLocalAccount = widget.connManager.getConnections().any(
        (c) => c.isLocalDevice,
      );
      if (hasLocalAccount) {
        await widget.controller.ensureRunningAndBind(
          widget.connManager,
          label: ngL.ng_desktop_local_account_label,
          isCurrent: () => mounted,
        );
      } else {
        final res = await widget.controller.startRuntime();
        if (mounted && !res.ok && !res.cancelled) {
          setState(
            () => _actionError =
                res.errorMessage ?? ngL.ng_desktop_local_error_spawn_failed,
          );
        }
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _startHermes() async {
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
              res.errorMessage ?? ngL.ng_desktop_local_error_spawn_failed,
        );
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _stopHermes() async {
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

  Future<void> _useThisComputer() async {
    setState(() {
      _busyAction = true;
      _actionError = null;
    });
    try {
      final saved = await widget.controller.ensureRunningAndBind(
        widget.connManager,
        label: ngL.ng_desktop_local_account_label,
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

  // ── Local models API actions ────────────────────────────────────────────

  Future<void> _runModelAction(
    Future<void> Function(LocalModelsApi api) action,
  ) async {
    final api = _boundApi;
    if (api == null) return;
    setState(() => _modelsError = null);
    try {
      await action(api);
      if (!mounted || !identical(api, _boundApi)) return;
      await _loadModels(api, silent: true);
    } catch (e) {
      if (mounted) setState(() => _modelsError = '$e');
    }
  }

  Future<void> _confirmDeleteModel(String modelId, String displayName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ngL.ng_desktop_local_action_delete),
        content: Text(ngL.ng_desktop_local_delete_confirm(displayName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(ngL.ng_local_cancel_download),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(ngL.ng_desktop_local_action_delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _runModelAction((api) => api.deleteModel(modelId));
  }

  Future<void> _searchHf() async {
    final api = _boundApi;
    final q = _hfQuery.text.trim();
    if (api == null || q.isEmpty) return;
    setState(() {
      _searchingHf = true;
      _hfError = null;
    });
    try {
      final hits = await api.search(q);
      if (!mounted || !identical(api, _boundApi)) return;
      setState(() {
        _hfHits = hits;
        _hasSearchedHf = true;
        _searchingHf = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hfError = '$e';
        _hasSearchedHf = true;
        _searchingHf = false;
      });
    }
  }

  Future<void> _openHfRepoFiles(HfModelHit hit) async {
    final api = _boundApi;
    if (api == null) return;
    await showNgSheet<void>(
      context,
      builder: (sheetContext) => _HfFilesSheet(
        api: api,
        repo: hit.repo,
        onDownload: (group) async {
          Navigator.of(sheetContext).pop();
          await _startDownload(
            browsedModelId(group.paths.first),
            (a) async => a.downloadBrowsed(hit.repo, group.paths),
          );
        },
      ),
    );
  }

  Future<void> _sideloadGguf() async {
    final api = _boundApi;
    if (api == null) return;
    try {
      final path = await (widget.pickGgufPath ?? pickDesktopGgufFile)();
      if (path == null || path.isEmpty || !mounted) return;
      String? modelId;
      await _runModelAction((a) async {
        modelId = await a.sideload(path);
      });
      if (!mounted) return;
      final imported = modelId;
      if (imported != null) {
        ngToast(context, ngL.ng_desktop_local_sideload_success(imported));
      }
    } catch (e) {
      if (mounted) setState(() => _modelsError = '$e');
    }
  }

  void _openLogs() {
    showNgSheet<void>(
      context,
      builder: (_) => _DesktopLogsSheet(service: widget.service),
    );
  }

  // ── Formatting helpers ──────────────────────────────────────────────────

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const gib = 1024 * 1024 * 1024;
    const mib = 1024 * 1024;
    if (bytes >= gib) return '${(bytes / gib).toStringAsFixed(1)} GB';
    if (bytes >= mib) return '${(bytes / mib).toStringAsFixed(0)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  static String _formatRate(double bytesPerSec) {
    const mib = 1024 * 1024;
    if (bytesPerSec >= mib) {
      return '${(bytesPerSec / mib).toStringAsFixed(1)} MB/s';
    }
    return '${(bytesPerSec / 1024).toStringAsFixed(0)} KB/s';
  }

  static String _formatEta(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m}m ${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(20.0, (width - 680) / 2);
    final snap = widget.service.snapshot;
    final serve = snap.serve;
    final isInstalling = snap.phase == DesktopHermesInstallPhase.installing;
    final isInstalled = snap.installed;
    final visibleError =
        _actionError ??
        (serve.state == HermesServeState.error
            ? describeHermesServeError(serve)
            : null);

    return ListView(
      key: const ValueKey('ng-desktop-local-list'),
      controller: _scroll,
      padding: EdgeInsetsDirectional.fromSTEB(side, 8, side, 36),
      children: [
        NgCard(
          key: const ValueKey('ng-desktop-local-notice'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NgPill(
                ngL.ng_desktop_local_badge_computer,
                icon: Icons.computer_rounded,
                tone: NgTone.accent,
              ),
              const SizedBox(height: 10),
              Text(
                ngL.ng_desktop_local_notice,
                style: NgType.bodySmall.copyWith(color: c.text),
              ),
            ],
          ),
        ),
        NgSectionLabel(ngL.ng_desktop_local_hermes_section),
        _buildHermesCard(
          c,
          snap: snap,
          serve: serve,
          isInstalling: isInstalling,
          isInstalled: isInstalled,
          visibleError: visibleError,
        ),
        NgSectionLabel(ngL.ng_desktop_local_models_section),
        if (!serve.running)
          NgCard(
            key: const ValueKey('ng-desktop-models-stopped-hint'),
            child: Text(
              ngL.ng_desktop_local_models_start_hint,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          )
        else if (_modelsLoading && _modelsStatus == null)
          const NgCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          )
        else if (_modelsUnavailable)
          NgCard(
            key: const ValueKey('ng-desktop-models-unavailable'),
            borderColor: c.warning,
            child: Text(
              ngL.ng_desktop_local_models_unavailable,
              style: NgType.bodySmall.copyWith(color: c.text),
            ),
          )
        else
          ..._buildModelsSection(c),
      ],
    );
  }

  Widget _buildHermesCard(
    NgColors c, {
    required DesktopLocalHermesSnapshot snap,
    required HermesServeStatus serve,
    required bool isInstalling,
    required bool isInstalled,
    required String? visibleError,
  }) {
    final installLog = widget.service.installLog;
    final hasAnyLog =
        installLog.isNotEmpty || widget.service.serverLog.isNotEmpty;

    final statusTitle = switch (snap.phase) {
      DesktopHermesInstallPhase.checking => ngL.ng_desktop_local_checking,
      DesktopHermesInstallPhase.notInstalled =>
        ngL.ng_desktop_local_not_installed,
      DesktopHermesInstallPhase.installing =>
        snap.updating
            ? ngL.ng_desktop_local_updating
            : ngL.ng_desktop_local_installing,
      DesktopHermesInstallPhase.failed =>
        snap.installExitCode != null
            ? ngL.ng_desktop_local_install_failed_code(
                '${snap.installExitCode}',
              )
            : ngL.ng_desktop_local_install_failed,
      DesktopHermesInstallPhase.installed => switch (serve.state) {
        HermesServeState.running => ngL.ng_desktop_local_running_on_port(
          '${serve.port}',
        ),
        HermesServeState.starting => ngL.ng_local_starting,
        HermesServeState.stopping => ngL.ng_local_stopping,
        HermesServeState.stopped || HermesServeState.error =>
          snap.version != null
              ? ngL.ng_desktop_local_installed_version(snap.version!)
              : ngL.ng_desktop_local_installed_unknown,
      },
    };

    final (pillText, pillTone) = switch (snap.phase) {
      DesktopHermesInstallPhase.checking => (
        ngL.ng_desktop_local_checking,
        NgTone.neutral,
      ),
      DesktopHermesInstallPhase.notInstalled => (
        ngL.ng_desktop_local_not_installed,
        NgTone.neutral,
      ),
      DesktopHermesInstallPhase.installing => (
        snap.updating
            ? ngL.ng_desktop_local_updating
            : ngL.ng_desktop_local_installing,
        NgTone.accent,
      ),
      DesktopHermesInstallPhase.failed => (
        ngL.ng_desktop_local_install_failed,
        NgTone.danger,
      ),
      DesktopHermesInstallPhase.installed =>
        serve.running
            ? (ngL.ng_running, NgTone.success)
            : (ngL.ng_stopped, NgTone.neutral),
    };

    return NgCard(
      key: const ValueKey('ng-desktop-hermes-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.computer_rounded, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusTitle,
                  style: NgType.heading.copyWith(color: c.text),
                ),
              ),
              NgPill(pillText, tone: pillTone),
            ],
          ),
          if (snap.phase == DesktopHermesInstallPhase.checking) ...[
            const SizedBox(height: 12),
            NgInstallBar(label: ngL.ng_desktop_local_checking, fraction: null),
          ],
          if (snap.phase == DesktopHermesInstallPhase.notInstalled) ...[
            const SizedBox(height: 8),
            Text(
              ngL.ng_desktop_local_not_installed_body,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 14),
            NgPrimaryButton(
              key: const ValueKey('ng-desktop-install-btn'),
              label: ngL.ng_desktop_local_install,
              icon: Icons.download_rounded,
              onPressed: _installOrUpdate,
            ),
          ],
          if (isInstalling) ...[
            const SizedBox(height: 12),
            NgInstallBar(
              key: const ValueKey('ng-desktop-install-bar'),
              label: snap.updating
                  ? ngL.ng_desktop_local_updating
                  : ngL.ng_desktop_local_installing,
              fraction: hermesInstallProgress(installLog),
            ),
            if (installLog.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                installLog.last,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: NgType.caption.copyWith(
                  color: c.text2,
                  fontFamily: 'GeistMono',
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: const ValueKey('ng-desktop-cancel-install-btn'),
                  onPressed: _cancelInstall,
                  child: Text(ngL.ng_desktop_local_cancel_install),
                ),
                TextButton.icon(
                  key: const ValueKey('ng-desktop-view-log-btn'),
                  onPressed: _openLogs,
                  icon: const Icon(Icons.article_outlined, size: 18),
                  label: Text(ngL.ng_desktop_local_view_log),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const SkateGame(key: ValueKey('ng-desktop-install-game')),
          ],
          if (snap.phase == DesktopHermesInstallPhase.failed) ...[
            if (snap.installError != null && snap.installError!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                snap.installError!,
                style: NgType.bodySmall.copyWith(color: c.danger),
              ),
            ],
            if (snap.installTail.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(NgRadii.sm),
                ),
                child: Text(
                  snap.installTail.take(6).join('\n'),
                  style: NgType.caption.copyWith(
                    color: c.text2,
                    fontFamily: 'GeistMono',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('ng-desktop-retry-install-btn'),
                  onPressed: _installOrUpdate,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(ngL.ng_desktop_local_retry_install),
                ),
                if (hasAnyLog)
                  TextButton.icon(
                    key: const ValueKey('ng-desktop-view-log-btn'),
                    onPressed: _openLogs,
                    icon: const Icon(Icons.article_outlined, size: 18),
                    label: Text(ngL.ng_desktop_local_view_log),
                  ),
              ],
            ),
          ],
          if (isInstalled && !isInstalling) ...[
            if (snap.restartPending && serve.running) ...[
              const SizedBox(height: 10),
              Text(
                ngL.ng_desktop_local_restart_pending(snap.version ?? ''),
                key: const ValueKey('ng-desktop-restart-pending'),
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('ng-desktop-restart-update-btn'),
                onPressed: _busyAction ? null : _restartToUpdate,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: Text(ngL.ng_desktop_local_restart_update),
              ),
            ] else if (snap.updateAvailable && snap.latestVersion != null) ...[
              const SizedBox(height: 10),
              NgPill(
                ngL.ng_desktop_local_update_available(snap.latestVersion!),
                icon: Icons.system_update_alt_rounded,
                tone: NgTone.accent,
              ),
            ],
            if (serve.state == HermesServeState.starting ||
                serve.state == HermesServeState.stopping) ...[
              const SizedBox(height: 12),
              NgInstallBar(
                label: serve.state == HermesServeState.starting
                    ? ngL.ng_local_starting
                    : ngL.ng_local_stopping,
                fraction: null,
              ),
            ],
            if (visibleError != null) ...[
              const SizedBox(height: 10),
              Text(
                visibleError,
                style: NgType.bodySmall.copyWith(color: c.danger),
              ),
            ],
            const SizedBox(height: 14),
            NgPrimaryButton(
              key: const ValueKey('ng-desktop-use-computer-btn'),
              label: ngL.ng_desktop_local_use_this_computer,
              busy: _busyAction,
              icon: Icons.chat_bubble_outline_rounded,
              onPressed: _busyAction ? null : _useThisComputer,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (serve.running)
                  OutlinedButton.icon(
                    key: const ValueKey('ng-desktop-stop-btn'),
                    onPressed: _busyAction ? null : _stopHermes,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: Text(ngL.ng_local_stop),
                  )
                else
                  OutlinedButton.icon(
                    key: const ValueKey('ng-desktop-start-btn'),
                    onPressed:
                        _busyAction || serve.state == HermesServeState.starting
                        ? null
                        : _startHermes,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(ngL.ng_local_start),
                  ),
                OutlinedButton.icon(
                  key: const ValueKey('ng-desktop-update-btn'),
                  onPressed: _busyAction ? null : _installOrUpdate,
                  icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                  label: Text(ngL.ng_desktop_local_update),
                ),
                TextButton.icon(
                  key: const ValueKey('ng-desktop-view-log-btn'),
                  onPressed: _openLogs,
                  icon: const Icon(Icons.article_outlined, size: 18),
                  label: Text(ngL.ng_desktop_local_view_log),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildModelsSection(NgColors c) {
    final status = _modelsStatus;
    final hw = _hardware;
    final shownJobs = _shownJobs;
    final activeJobs = shownJobs.where((j) => j.isActive || j.isError).toList();
    final catalogDownloadedIds = {
      for (final e in _catalog)
        if (e.downloadedModelId != null) e.downloadedModelId!,
    };
    final customStaged = (status?.models ?? const <StagedLocalModel>[])
        .where((m) => !catalogDownloadedIds.contains(m.id))
        .toList();
    // Catalogue models show once the engine that loads them is installed;
    // until then a note counts them.
    final engineReady = status?.runtimeInstalled ?? false;
    final ready = [
      for (final e in _catalog)
        if (engineReady && !e.needsEngine) e,
    ];
    final waitingForEngine = _catalog.length - ready.length;
    // Small models that Ares's catalogue carries (drafter, vision) show as
    // that catalogue row under Small models, not in the catalogue list.
    final smallCatalogIds = {
      for (final m in phoneLocalModels)
        if (m.catalogId != null) m.catalogId!,
    };
    final shownCatalog = [
      for (final e in ready)
        if (!smallCatalogIds.contains(e.id)) e,
    ];
    final readyById = {for (final e in ready) e.id: e};

    return [
      if (_modelsError != null) ...[
        NgCard(
          borderColor: c.danger,
          child: Text(
            _modelsError!,
            style: NgType.bodySmall.copyWith(color: c.danger),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (hw != null || status != null) _buildHardwareCard(c, hw, status),
      if (activeJobs.isNotEmpty) ...[
        const SizedBox(height: 12),
        for (final (i, job) in activeJobs.indexed) ...[
          if (i == 0)
            KeyedSubtree(key: _downloadsKey, child: _buildJobCard(c, job))
          else
            _buildJobCard(c, job),
          const SizedBox(height: 8),
        ],
        // One game for however many downloads are running.
        if (shownJobs.any((j) => j.isActive)) ...[
          const SkateGame(key: ValueKey('ng-desktop-jobs-game')),
          const SizedBox(height: 8),
        ],
      ],
      NgSectionLabel(ngL.ng_desktop_local_catalog_section),
      if (_catalog.isEmpty)
        NgCard(
          child: Text(
            ngL.ng_desktop_local_catalog_empty,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
        )
      else ...[
        for (final entry in shownCatalog) ...[
          _buildCatalogRow(c, entry, status),
          const SizedBox(height: 10),
        ],
        if (waitingForEngine > 0) ...[
          NgCard(
            key: const ValueKey('ng-desktop-catalog-engine-hint'),
            child: Text(
              ngL.ng_desktop_local_catalog_engine_hint(waitingForEngine),
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
      NgSectionLabel(ngL.ng_desktop_local_phone_section),
      for (final model in phoneLocalModels)
        if (model.catalogId == null) ...[
          _buildPhoneModelRow(c, model, status),
          const SizedBox(height: 10),
        ] else if (readyById[model.catalogId] case final entry?) ...[
          _buildCatalogRow(c, entry, status),
          const SizedBox(height: 10),
        ],
      if (customStaged.isNotEmpty) ...[
        NgSectionLabel(ngL.ng_desktop_local_custom_models_section),
        for (final staged in customStaged) ...[
          _buildCustomStagedRow(c, staged, status),
          const SizedBox(height: 10),
        ],
      ],
      NgSectionLabel(ngL.ng_desktop_local_hf_section),
      _buildHfSearchCard(c),
      const SizedBox(height: 12),
      NgCard(
        key: const ValueKey('ng-desktop-sideload-card'),
        child: NgRow(
          icon: Icons.folder_open_rounded,
          title: ngL.ng_desktop_local_sideload_title,
          subtitle: ngL.ng_desktop_local_sideload_subtitle,
          trailing: OutlinedButton(
            key: const ValueKey('ng-desktop-sideload-btn'),
            onPressed: _sideloadGguf,
            child: Text(ngL.ng_desktop_local_sideload_button),
          ),
        ),
      ),
    ];
  }

  Widget _buildHardwareCard(
    NgColors c,
    LocalHardware? hw,
    LocalModelsStatus? status,
  ) {
    return NgCard(
      key: const ValueKey('ng-desktop-hardware-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.memory_rounded, size: 20, color: c.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ngL.ng_desktop_local_hardware_title,
                  style: NgType.heading.copyWith(color: c.text),
                ),
              ),
              if (status != null)
                NgPill(
                  status.serverRunning
                      ? ngL.ng_desktop_local_server_running
                      : ngL.ng_desktop_local_server_stopped,
                  tone: status.serverRunning ? NgTone.success : NgTone.neutral,
                ),
            ],
          ),
          if (hw != null) ...[
            const SizedBox(height: 10),
            if (hw.gpuName != null && hw.gpuName!.isNotEmpty)
              Text(hw.gpuName!, style: NgType.label.copyWith(color: c.text)),
            if (hw.vramLabel.isNotEmpty)
              Text(
                hw.uma
                    ? ngL.ng_desktop_local_hardware_unified(hw.vramLabel)
                    : ngL.ng_desktop_local_hardware_vram(hw.vramLabel),
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
            if (hw.ramTotalBytes > 0)
              Text(
                ngL.ng_desktop_local_hardware_ram(
                  _formatBytes(hw.ramAvailableBytes),
                  _formatBytes(hw.ramTotalBytes),
                ),
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
          ],
          if (status != null) ...[
            const Divider(height: 20),
            Text(
              status.runtimeInstalled
                  ? ngL.ng_desktop_local_engine_installed(
                      status.runtimeBackend ?? 'llama.cpp',
                    )
                  : ngL.ng_desktop_local_engine_not_installed,
              style: NgType.bodySmall.copyWith(color: c.text),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!status.runtimeInstalled || status.updateAvailable)
                  FilledButton.icon(
                    key: const ValueKey('ng-desktop-engine-install-btn'),
                    onPressed: () =>
                        _runModelAction((api) => api.installRuntime()),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(ngL.ng_desktop_local_engine_install),
                  ),
                if (status.serverRunning)
                  OutlinedButton.icon(
                    key: const ValueKey('ng-desktop-model-server-stop-btn'),
                    onPressed: () =>
                        _runModelAction((api) => api.server(start: false)),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: Text(ngL.ng_desktop_local_server_stop),
                  )
                else if (status.runtimeInstalled)
                  OutlinedButton.icon(
                    key: const ValueKey('ng-desktop-model-server-start-btn'),
                    onPressed: () =>
                        _runModelAction((api) => api.server(start: true)),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(ngL.ng_desktop_local_server_start),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildJobCard(NgColors c, LocalModelJob job) {
    final metrics = <String>[
      if (job.percent != null) '${job.percent}%',
      if (job.totalBytes != null && job.totalBytes! > 0)
        '${_formatBytes(job.doneBytes)} / ${_formatBytes(job.totalBytes!)}',
      if (job.bytesPerSec != null && job.bytesPerSec! > 0)
        _formatRate(job.bytesPerSec!),
      if (job.etaSeconds != null) _formatEta(job.etaSeconds!),
    ];
    return NgCard(
      key: ValueKey('ng-desktop-job-${job.jobId}'),
      borderColor: job.isError ? c.danger : c.accent.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  job.target.isNotEmpty ? job.target : job.kind,
                  style: NgType.label.copyWith(color: c.text),
                ),
              ),
              if (job.isPaused)
                NgPill(ngL.ng_desktop_local_job_paused, tone: NgTone.warning),
            ],
          ),
          if (job.detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(job.detail, style: NgType.caption.copyWith(color: c.text2)),
          ],
          if (job.isError && job.error != null) ...[
            const SizedBox(height: 4),
            Text(job.error!, style: NgType.caption.copyWith(color: c.danger)),
          ],
          if (job.isActive) ...[
            const SizedBox(height: 8),
            NgInstallBar(
              key: ValueKey('ng-desktop-job-bar-${job.jobId}'),
              label: switch (job.phase) {
                'downloading' => ngL.ng_local_downloading,
                'verifying' => ngL.ng_local_verifying_model,
                '' => job.kind,
                final other => other,
              },
              fraction: job.fraction,
              moving: !job.isPaused,
            ),
          ],
          if (metrics.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              metrics.join(' · '),
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          if (job.canPause ||
              job.canResume ||
              (job.kind == 'model-download' && job.isPaused)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (job.canPause)
                  OutlinedButton(
                    key: ValueKey('ng-desktop-job-pause-${job.jobId}'),
                    onPressed: () =>
                        _runModelAction((api) => api.pauseDownload(job.jobId)),
                    child: Text(ngL.ng_local_pause_download),
                  ),
                if (job.canResume)
                  FilledButton(
                    key: ValueKey('ng-desktop-job-resume-${job.jobId}'),
                    onPressed: () =>
                        _runModelAction((api) => api.resumeDownload(job.jobId)),
                    child: Text(ngL.ng_local_resume_download),
                  ),
                if (job.kind == 'model-download' &&
                    (job.canPause || job.isPaused))
                  TextButton.icon(
                    key: ValueKey('ng-desktop-job-cancel-${job.jobId}'),
                    onPressed: () => unawaited(_cancelDownload(job)),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(ngL.ng_local_cancel_download),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhoneModelRow(
    NgColors c,
    PhoneLocalModel model,
    LocalModelsStatus? status,
  ) {
    final downloaded = (status?.models ?? const <StagedLocalModel>[]).any(
      (staged) => model.matchesStaged(staged.id),
    );
    return NgCard(
      key: ValueKey('ng-desktop-phone-${model.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            model.displayName,
            style: NgType.heading.copyWith(color: c.text),
          ),
          const SizedBox(height: 2),
          Text(
            [
              _phoneSize(model.bytes),
              ngL.ng_desktop_local_phone_ram(model.ramLabel),
              model.license,
            ].join(' · '),
            style: NgType.caption.copyWith(color: c.text3),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              NgPill(
                model.tools
                    ? ngL.ng_desktop_local_phone_tools
                    : ngL.ng_desktop_local_phone_chat,
                tone: NgTone.neutral,
              ),
              if (downloaded)
                NgPill(
                  ngL.ng_desktop_local_pill_downloaded,
                  tone: NgTone.neutral,
                ),
            ],
          ),
          if (!downloaded) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: ValueKey('ng-desktop-phone-download-${model.id}'),
              onPressed: () => _startDownload(
                browsedModelId(model.filename),
                (a) async => a.downloadBrowsed(model.repo, [model.filename]),
              ),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(ngL.ng_desktop_local_action_download),
            ),
          ],
        ],
      ),
    );
  }

  static String _phoneSize(int bytes) => bytes >= 1 << 30
      ? '${(bytes / (1 << 30)).toStringAsFixed(1)} GB'
      : '${(bytes / (1 << 20)).round()} MB';

  Widget _buildCatalogRow(
    NgColors c,
    LocalCatalogEntry entry,
    LocalModelsStatus? status,
  ) {
    final downloadedId = entry.downloadedModelId;
    final isActive =
        downloadedId != null && status?.activeModelId == downloadedId;
    final isLoaded =
        downloadedId != null &&
        (status?.loadedModels.containsKey(downloadedId) ?? false);
    final meta = <String>[
      if (entry.sizeLabel.isNotEmpty) entry.sizeLabel,
      if ((entry.downloadedQuant ?? entry.quant) != null)
        entry.downloadedQuant ?? entry.quant!,
      if (entry.nativeContextLabel.isNotEmpty) entry.nativeContextLabel,
    ];

    return NgCard(
      key: ValueKey('ng-desktop-catalog-${entry.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.displayName,
            style: NgType.heading.copyWith(color: c.text),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              meta.join(' · '),
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (entry.recommended)
                NgPill(
                  ngL.ng_desktop_local_pill_recommended,
                  tone: NgTone.accent,
                ),
              if (isActive)
                NgPill(ngL.ng_desktop_local_pill_active, tone: NgTone.success),
              if (isLoaded)
                NgPill(ngL.ng_desktop_local_pill_loaded, tone: NgTone.success),
              if (entry.downloaded)
                NgPill(
                  ngL.ng_desktop_local_pill_downloaded,
                  tone: NgTone.neutral,
                ),
              if (!entry.fits)
                NgPill(ngL.ng_desktop_local_pill_too_big, tone: NgTone.danger)
              else if (entry.spilled == true)
                NgPill(
                  ngL.ng_desktop_local_pill_needs_ram,
                  tone: NgTone.warning,
                ),
              if (entry.vision)
                NgPill(ngL.ng_desktop_local_pill_vision, tone: NgTone.neutral),
              if (entry.needsEngine)
                NgPill(
                  ngL.ng_desktop_local_pill_needs_engine,
                  tone: NgTone.warning,
                ),
            ],
          ),
          if (entry.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              entry.description,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
          if (entry.fitSummary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              entry.fitSummary,
              style: NgType.caption.copyWith(
                color: entry.fits ? c.text2 : c.danger,
              ),
            ),
          ],
          if (entry.fitDetail != null && entry.fitDetail!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              entry.fitDetail!,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!entry.downloaded && entry.fits && !entry.needsEngine)
                FilledButton.icon(
                  key: ValueKey('ng-desktop-download-${entry.id}'),
                  onPressed: () => _startDownload(
                    entry.id,
                    (api) async => api.download(entry.id),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(ngL.ng_desktop_local_action_download),
                ),
              if (downloadedId != null) ...[
                if (entry.downloaded && !isActive)
                  FilledButton(
                    key: ValueKey('ng-desktop-activate-${entry.id}'),
                    onPressed: () =>
                        _runModelAction((api) => api.activate(downloadedId)),
                    child: Text(ngL.ng_desktop_local_action_activate),
                  ),
                if (isLoaded)
                  OutlinedButton(
                    key: ValueKey('ng-desktop-eject-${entry.id}'),
                    onPressed: () =>
                        _runModelAction((api) => api.eject(downloadedId)),
                    child: Text(ngL.ng_desktop_local_action_eject),
                  ),
                if (entry.downloaded)
                  TextButton(
                    key: ValueKey('ng-desktop-delete-${entry.id}'),
                    onPressed: () =>
                        _confirmDeleteModel(downloadedId, entry.displayName),
                    child: Text(
                      ngL.ng_desktop_local_action_delete,
                      style: TextStyle(color: c.danger),
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomStagedRow(
    NgColors c,
    StagedLocalModel staged,
    LocalModelsStatus? status,
  ) {
    final isActive = status?.activeModelId == staged.id;
    final isLoaded = status?.loadedModels.containsKey(staged.id) ?? false;
    return NgCard(
      key: ValueKey('ng-desktop-staged-${staged.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(staged.id, style: NgType.label.copyWith(color: c.text)),
          if (staged.sizeLabel.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              staged.sizeLabel,
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (isActive)
                NgPill(ngL.ng_desktop_local_pill_active, tone: NgTone.success),
              if (isLoaded)
                NgPill(ngL.ng_desktop_local_pill_loaded, tone: NgTone.success),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!isActive)
                FilledButton(
                  key: ValueKey('ng-desktop-staged-activate-${staged.id}'),
                  onPressed: () =>
                      _runModelAction((api) => api.activate(staged.id)),
                  child: Text(ngL.ng_desktop_local_action_activate),
                ),
              if (isLoaded)
                OutlinedButton(
                  onPressed: () =>
                      _runModelAction((api) => api.eject(staged.id)),
                  child: Text(ngL.ng_desktop_local_action_eject),
                ),
              TextButton(
                onPressed: () => _confirmDeleteModel(staged.id, staged.id),
                child: Text(
                  ngL.ng_desktop_local_action_delete,
                  style: TextStyle(color: c.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHfSearchCard(NgColors c) {
    return NgCard(
      key: const ValueKey('ng-desktop-hf-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: NgField(
                  key: const ValueKey('ng-desktop-hf-input'),
                  controller: _hfQuery,
                  hint: ngL.ng_desktop_local_hf_hint,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchHf(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('ng-desktop-hf-search-btn'),
                onPressed: _searchingHf ? null : _searchHf,
                child: _searchingHf
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(ngL.ng_desktop_local_hf_search),
              ),
            ],
          ),
          if (_hfError != null) ...[
            const SizedBox(height: 8),
            Text(_hfError!, style: NgType.caption.copyWith(color: c.danger)),
          ],
          if (_hasSearchedHf && _hfHits.isEmpty && _hfError == null) ...[
            const SizedBox(height: 10),
            Text(
              ngL.ng_desktop_local_hf_no_results,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
          ],
          for (final hit in _hfHits) ...[
            const Divider(height: 16),
            NgRow(
              key: ValueKey('ng-desktop-hf-hit-${hit.repo}'),
              icon: hit.gated ? Icons.lock_outline_rounded : Icons.hub_outlined,
              title: hit.repo,
              subtitle: '${hit.downloads} ↓ · ${hit.likes} ♥',
              onTap: () => _openHfRepoFiles(hit),
            ),
          ],
        ],
      ),
    );
  }
}

class _HfFilesSheet extends StatefulWidget {
  const _HfFilesSheet({
    required this.api,
    required this.repo,
    required this.onDownload,
  });

  final LocalModelsApi api;
  final String repo;
  final Future<void> Function(HfFileGroup group) onDownload;

  @override
  State<_HfFilesSheet> createState() => _HfFilesSheetState();
}

class _HfFilesSheetState extends State<_HfFilesSheet> {
  bool _loading = true;
  String? _error;
  List<HfFileGroup> _groups = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final files = await widget.api.searchFiles(widget.repo);
      if (!mounted) return;
      setState(() {
        _groups = files;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ngL.ng_desktop_local_hf_files_title(widget.repo),
            style: NgType.heading.copyWith(color: c.text),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Text(_error!, style: NgType.bodySmall.copyWith(color: c.danger))
          else if (_groups.isEmpty)
            Text(
              ngL.ng_desktop_local_hf_no_files,
              style: NgType.bodySmall.copyWith(color: c.text2),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _groups.length,
                separatorBuilder: (_, _) => const Divider(height: 12),
                itemBuilder: (context, index) {
                  final group = _groups[index];
                  final (fitText, fitTone) = switch (group.fit) {
                    'fits-gpu' => (
                      ngL.ng_desktop_local_pill_fits_gpu,
                      NgTone.success,
                    ),
                    'needs-ram' => (
                      ngL.ng_desktop_local_pill_needs_ram,
                      NgTone.warning,
                    ),
                    'too-big' => (
                      ngL.ng_desktop_local_pill_too_big,
                      NgTone.danger,
                    ),
                    _ => ('', NgTone.neutral),
                  };
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.label,
                              style: NgType.label.copyWith(color: c.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _DesktopLocalRuntimeViewState._formatBytes(
                                group.totalBytes,
                              ),
                              style: NgType.caption.copyWith(color: c.text3),
                            ),
                          ],
                        ),
                      ),
                      if (fitText.isNotEmpty) ...[
                        NgPill(fitText, tone: fitTone),
                        const SizedBox(width: 8),
                      ],
                      FilledButton(
                        key: ValueKey('ng-desktop-hf-download-${group.label}'),
                        onPressed: () => widget.onDownload(group),
                        child: Text(ngL.ng_desktop_local_action_download),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _DesktopLogsSheet extends StatefulWidget {
  const _DesktopLogsSheet({required this.service});

  final DesktopLocalHermesService service;

  @override
  State<_DesktopLogsSheet> createState() => _DesktopLogsSheetState();
}

class _DesktopLogsSheetState extends State<_DesktopLogsSheet> {
  bool _showServer = false;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return ListenableBuilder(
      listenable: widget.service,
      builder: (context, _) {
        final lines = _showServer
            ? widget.service.serverLog
            : widget.service.installLog;
        final text = lines.join('\n');
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ngL.ng_desktop_local_log_title,
                      style: NgType.heading.copyWith(color: c.text),
                    ),
                  ),
                  if (text.isNotEmpty)
                    IconButton(
                      tooltip: ngL.ng_copy,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        unawaited(Clipboard.setData(ClipboardData(text: text)));
                        ngToast(context, ngL.ng_desktop_local_log_copied);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ngL.ng_desktop_local_log_install_tab),
                    selected: !_showServer,
                    onSelected: (_) => setState(() => _showServer = false),
                  ),
                  ChoiceChip(
                    label: Text(ngL.ng_desktop_local_log_server_tab),
                    selected: _showServer,
                    onSelected: (_) => setState(() => _showServer = true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(NgRadii.md),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      text.isEmpty ? ngL.ng_desktop_local_log_empty : text,
                      style: NgType.caption.copyWith(
                        color: text.isEmpty ? c.text3 : c.text,
                        fontFamily: 'GeistMono',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
