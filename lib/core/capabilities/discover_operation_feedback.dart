import 'dart:async';

import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../l10n/l10n.dart';
import 'discover_controller.dart';
import 'discover_models.dart';

/// Pinned/list/detail projection of the SAME dispatched operation receipt.
/// No timer-based percentage or simulated backend stages are used here.
class DiscoverOperationFeedback extends StatefulWidget {
  const DiscoverOperationFeedback({
    super.key,
    required this.controller,
    this.keyId,
    this.placement = 'pinned',
    this.onOpenSetup,
  });
  final DiscoverController controller;
  final String? keyId;
  final String placement;
  final VoidCallback? onOpenSetup;

  @override
  State<DiscoverOperationFeedback> createState() =>
      _DiscoverOperationFeedbackState();
}

class _DiscoverOperationFeedbackState extends State<DiscoverOperationFeedback> {
  bool _checking = false;
  int? _checkingEpoch;
  DiscoverController? _checkingController;
  Object? _checkToken;
  DiscoverController get controller => widget.controller;
  String? get keyId => widget.keyId;
  String get placement => widget.placement;
  VoidCallback? get onOpenSetup => widget.onOpenSetup;

  Future<void> _check() async {
    final token = Object();
    setState(() {
      _checking = true;
      _checkingEpoch = controller.epoch;
      _checkingController = controller;
      _checkToken = token;
    });
    try {
      await controller.checkOperationState();
    } finally {
      if (mounted && identical(_checkToken, token)) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final operation = keyId == null
          ? controller.latestOperation
          : controller.operationFor(keyId!);
      if (operation == null) return const SizedBox.shrink();
      final l10n = context.sharedL10n;
      final c = NgColors.of(context);
      final checking =
          _checking &&
          identical(_checkingController, controller) &&
          _checkingEpoch == controller.epoch;
      final label = checking
          ? l10n.ng_discover_operation_verifying
          : switch (operation.stage) {
              DiscoverOperationStage.preparing =>
                l10n.ng_discover_operation_preparing,
              DiscoverOperationStage.awaitingConfirmation =>
                l10n.ng_discover_operation_confirm,
              DiscoverOperationStage.installing => l10n.ng_discover_installing,
              DiscoverOperationStage.updating =>
                l10n.ng_discover_operation_updating,
              DiscoverOperationStage.verifying =>
                l10n.ng_discover_operation_verifying,
              DiscoverOperationStage.ready => l10n.ng_discover_operation_ready,
              DiscoverOperationStage.needsSetup =>
                l10n.ng_discover_status_needs_setup,
              DiscoverOperationStage.restartRequired =>
                l10n.ng_discover_status_restart_required,
              DiscoverOperationStage.outcomeUnknown =>
                l10n.ng_discover_operation_unknown,
              DiscoverOperationStage.failed =>
                l10n.ng_discover_operation_failed,
            };
      final compact = placement == 'list';
      final error = operation.stage == DiscoverOperationStage.failed;
      final setup =
          operation.stage == DiscoverOperationStage.needsSetup ||
          operation.stage == DiscoverOperationStage.restartRequired;
      return Semantics(
        key: ValueKey('discover-operation-${operation.keyId}-$placement'),
        liveRegion: true,
        label: '${operation.itemName}: $label',
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: error ? c.dangerSoft : c.surface2,
            borderRadius: BorderRadius.circular(NgRadii.md),
            border: Border.all(color: error ? c.danger : c.stroke),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                operation.itemName,
                style: NgType.label.copyWith(color: c.text),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: NgType.bodySmall.copyWith(
                  color: error ? c.danger : c.text,
                ),
              ),
              if (operation.busy || checking) ...[
                const SizedBox(height: 8),
                TickerMode(
                  enabled: !MediaQuery.disableAnimationsOf(context),
                  child: LinearProgressIndicator(
                    key: ValueKey('discover-operation-bar-$placement'),
                    semanticsLabel: label,
                  ),
                ),
                const SizedBox(height: 4),
                if (!compact)
                  Text(
                    l10n.ng_discover_operation_no_percentage,
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
              ],
              if (operation.missingEnv.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${l10n.ng_discover_detail_setup_env}: ${operation.missingEnv.join(', ')}',
                  style: NgType.bodySmall.copyWith(color: c.warning),
                ),
              ],
              if (operation.missingDependencies.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.ng_discover_missing_deps_banner(
                    operation.itemName,
                    operation.missingDependencies.join(', '),
                  ),
                  style: NgType.bodySmall.copyWith(color: c.warning),
                ),
              ],
              if (setup) ...[
                const SizedBox(height: 6),
                if (!compact)
                  Text(
                    l10n.ng_discover_operation_setup_help,
                    style: NgType.bodySmall.copyWith(color: c.text2),
                  ),
                if (!operation.enabled)
                  Text(
                    l10n.ng_discover_status_disabled,
                    style: NgType.caption.copyWith(color: c.warning),
                  ),
              ],
              if (operation.error?.isNotEmpty ?? false) ...[
                const SizedBox(height: 6),
                Text(
                  operation.error!,
                  style: NgType.bodySmall.copyWith(color: c.danger),
                ),
              ],
              if (!operation.busy &&
                  operation.stage != DiscoverOperationStage.ready)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton(
                      onPressed: checking ? null : () => unawaited(_check()),
                      child: Text(l10n.ng_discover_operation_check),
                    ),
                    if (setup && onOpenSetup != null)
                      OutlinedButton(
                        onPressed: onOpenSetup,
                        child: Text(l10n.ng_host_browser_open_host),
                      ),
                  ],
                ),
              if (!compact)
                Material(
                  type: MaterialType.transparency,
                  child: ExpansionTile(
                    key: ValueKey(
                      'discover-operation-metadata-${operation.keyId}-$placement',
                    ),
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      l10n.ng_discover_details,
                      style: NgType.caption.copyWith(color: c.text2),
                    ),
                    children: [
                      if (operation.source.isNotEmpty)
                        Text(
                          '${l10n.ng_discover_detail_origin}: ${operation.source}',
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      if (operation.version.isNotEmpty ||
                          operation.installedVersion.isNotEmpty)
                        Text(
                          '${l10n.ng_discover_detail_version}: ${operation.installedVersion.isNotEmpty ? operation.installedVersion : operation.version}',
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      if (operation.ref.isNotEmpty)
                        Text(
                          '${l10n.ng_discover_detail_commit_ref}: ${operation.ref}',
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      if (operation.installedRef.isNotEmpty)
                        Text(
                          '${l10n.ng_discover_detail_installed_ref}: ${operation.installedRef}',
                          style: NgType.caption.copyWith(color: c.text2),
                        ),
                      if (operation.verb == 'update' &&
                          operation.ref.isNotEmpty)
                        Text(
                          l10n.ng_discover_operation_update_ref_notice,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
