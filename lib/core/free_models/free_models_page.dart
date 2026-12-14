import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/widgets.dart' show NgCard;
import '../l10n/l10n.dart';
import '../parked_automotive.dart';
import '../theme/hermes_theme.dart';
import '../services/notification_prefs.dart';
import '../services/turn_notification_service.dart';
import 'free_models_models.dart';
import 'free_models_monitor_service.dart';
import 'free_models_pricing.dart';

enum FreeModelsFilter {
  allAvailable,
  newModels,
  assigned,
  removed,
  noLongerFree,
}

typedef FreeModelsExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultLaunchPricingUrl(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Shared app-native Free Models monitor page usable from NextGen (More,
/// Capabilities, Settings → Notifications, notification tap) and Classic.
class FreeModelsPage extends StatefulWidget {
  const FreeModelsPage({
    super.key,
    required this.monitor,
    this.initialProvider,
    this.initialModelId,
    this.initialFilter = FreeModelsFilter.allAvailable,
    this.automotiveOverride,
    this.onOpenNotificationSettings,
    this.onOpenModelsManagement,
    this.onOpenAgents,
    this.onOpenProviders,
    this.launchExternalUrl,
  });

  final FreeModelsMonitorService monitor;
  final String? initialProvider;
  final String? initialModelId;
  final FreeModelsFilter initialFilter;
  final bool? automotiveOverride;
  final VoidCallback? onOpenNotificationSettings;
  final VoidCallback? onOpenModelsManagement;
  final VoidCallback? onOpenAgents;
  final VoidCallback? onOpenProviders;
  final FreeModelsExternalUrlLauncher? launchExternalUrl;

  @override
  State<FreeModelsPage> createState() => _FreeModelsPageState();
}

class _FreeModelsPageState extends State<FreeModelsPage> {
  final TextEditingController _searchController = TextEditingController();
  late FreeModelsFilter _filter;
  String? _selectedProvider;
  String _query = '';
  bool _openedInitialDetail = false;

  bool get _isAutomotive => widget.automotiveOverride ?? isParkedAutomotive;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _selectedProvider = widget.initialProvider?.trim().isEmpty == true
        ? null
        : widget.initialProvider?.trim().toLowerCase();
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
    unawaited(
      TurnNotificationService.shared
          .ensureInitialized(refreshPermission: true)
          .then((_) {
            if (mounted) setState(() {});
          }),
    );
    if (!_isAutomotive &&
        widget.monitor.consentAccepted &&
        widget.monitor.state?.lastSuccessfulCheckAtUtc == null &&
        !widget.monitor.checking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(widget.monitor.runCheck(manual: false));
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeOpenInitialModelDetail();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _maybeOpenInitialModelDetail() {
    if (_openedInitialDetail || !mounted) return;
    final targetId = widget.initialModelId?.trim();
    if (targetId == null || targetId.isEmpty) return;
    final state = widget.monitor.state;
    if (state == null) return;
    for (final baseline in state.baselines.values) {
      if (_selectedProvider != null &&
          baseline.canonicalProvider.toLowerCase() != _selectedProvider) {
        continue;
      }
      final record = baseline.records[targetId];
      if (record != null) {
        _openedInitialDetail = true;
        _showModelDetail(record, state);
        return;
      }
    }
  }

  Future<void> _onToggleKind(HermesNotificationKind kind, bool value) async {
    await widget.monitor.setNotificationKindEnabled(
      kind,
      value,
      requestPermissionOnEnable: value,
    );
    if (mounted) setState(() {});
  }

  Future<void> _requestNotificationPermission() async {
    await TurnNotificationService.shared.ensureInitialized(
      requestPermission: true,
    );
    await TurnNotificationService.shared.refreshAuthorization();
    if (mounted) setState(() {});
  }

  Future<void> _openPricingUrl(String? rawUrl) async {
    final safe = safeHttpsPricingUrl(rawUrl);
    if (safe == null) return;
    final uri = Uri.tryParse(safe);
    if (uri == null) return;
    final launcher = widget.launchExternalUrl ?? _defaultLaunchPricingUrl;
    await launcher(uri);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final bg = ng?.background ?? theme.scaffoldBackgroundColor;
    final fg = ng?.text ?? theme.colorScheme.onSurface;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Text(l.ng_free_models_title),
        actions: [
          if (!_isAutomotive && widget.monitor.consentAccepted)
            IconButton(
              key: const ValueKey('free-models-refresh'),
              tooltip: l.ng_free_models_refresh,
              onPressed: widget.monitor.checking
                  ? null
                  : () => unawaited(widget.monitor.runCheck(manual: true)),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([widget.monitor, notificationPrefs]),
        builder: (context, _) {
          if (_isAutomotive) {
            return _buildAutomotiveBlocked(context, l, ng);
          }
          final state = widget.monitor.state;
          final scope = widget.monitor.scope;
          final nPrefs = notificationPrefs.value;

          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _HeaderStatusCard(
                  scopeLabel: scope?.label ?? '',
                  state: state,
                  checking: widget.monitor.checking,
                  consentAccepted: widget.monitor.consentAccepted,
                  onAcceptConsent: () async {
                    final accepted = await widget.monitor
                        .acceptCatalogConsent();
                    if (accepted) {
                      await widget.monitor.runCheck(manual: true);
                    }
                  },
                  onRefresh: () =>
                      unawaited(widget.monitor.runCheck(manual: true)),
                ),
                const SizedBox(height: 12),
                _NotificationControlsCard(
                  prefs: nPrefs,
                  permissionGranted:
                      TurnNotificationService.shared.permissionGranted,
                  onToggleNew: (v) =>
                      _onToggleKind(HermesNotificationKind.newFreeModels, v),
                  onToggleUnavailable: (v) => _onToggleKind(
                    HermesNotificationKind.assignedFreeModelUnavailable,
                    v,
                  ),
                  onRequestPermission: _requestNotificationPermission,
                  onOpenNotificationSettings: widget.onOpenNotificationSettings,
                ),
                if (widget.monitor.consentAccepted) ...[
                  const SizedBox(height: 16),
                  _ProvidersSection(state: state, onOpenUrl: _openPricingUrl),
                  const SizedBox(height: 16),
                  _SearchAndFilters(
                    controller: _searchController,
                    filter: _filter,
                    selectedProvider: _selectedProvider,
                    providers: _availableProviders(state),
                    onFilterChanged: (next) => setState(() => _filter = next),
                    onProviderChanged: (next) =>
                        setState(() => _selectedProvider = next),
                  ),
                  const SizedBox(height: 12),
                  ..._buildModelSections(context, l, state),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAutomotiveBlocked(
    BuildContext context,
    AppLocalizations l,
    NgColors? ng,
  ) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _SurfaceCard(
          key: const ValueKey('free-models-automotive-blocked'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.directions_car_outlined,
                size: 40,
                color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                l.ng_free_models_title,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l.ng_free_models_automotive_blocked,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _availableProviders(FreeModelsMonitorState? state) {
    if (state == null) return const [];
    final out = <String>[];
    for (final p in state.configuredProviders) {
      if (p.pricingSupported && !out.contains(p.canonicalProvider)) {
        out.add(p.canonicalProvider);
      }
    }
    for (final key in state.baselines.keys) {
      if (!out.contains(key)) out.add(key);
    }
    return out;
  }

  List<Widget> _buildModelSections(
    BuildContext context,
    AppLocalizations l,
    FreeModelsMonitorState? state,
  ) {
    if (state == null || state.baselines.isEmpty) {
      return [
        _SurfaceCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              widget.monitor.checking
                  ? l.ng_free_models_checking
                  : l.ng_free_models_empty_models,
            ),
          ),
        ),
      ];
    }

    final allRecords = <TrackedFreeModelRecord>[];
    for (final baseline in state.baselines.values) {
      if (_selectedProvider != null &&
          baseline.canonicalProvider.toLowerCase() != _selectedProvider) {
        continue;
      }
      allRecords.addAll(baseline.records.values);
    }

    List<FreeModelAssignment> assignmentsFor(TrackedFreeModelRecord r) => [
      for (final a in state.assignments)
        if (a.canonicalProvider.toLowerCase() ==
                r.entry.canonicalProvider.toLowerCase() &&
            (a.modelId.trim() == r.entry.modelId.trim() ||
                r.entry.explicitIdentityAliases.contains(a.modelId.trim())))
          a,
    ];

    bool matchesQuery(TrackedFreeModelRecord r) {
      if (_query.isEmpty) return true;
      final hay = [
        r.entry.modelId,
        r.entry.displayName ?? '',
        r.entry.canonicalProvider,
        r.entry.canonicalSlug ?? '',
        ...r.entry.aliases,
      ].join(' ').toLowerCase();
      return hay.contains(_query);
    }

    final filtered = allRecords.where((r) {
      if (!matchesQuery(r)) return false;
      final assigned = assignmentsFor(r).isNotEmpty;
      return switch (_filter) {
        FreeModelsFilter.allAvailable =>
          r.status == FreeModelStatus.available ||
              r.status == FreeModelStatus.newFree ||
              assigned,
        FreeModelsFilter.newModels => r.status == FreeModelStatus.newFree,
        FreeModelsFilter.assigned => assigned,
        FreeModelsFilter.removed => r.status == FreeModelStatus.removed,
        FreeModelsFilter.noLongerFree =>
          r.status == FreeModelStatus.noLongerFree,
      };
    }).toList();

    filtered.sort((a, b) {
      final aAssigned = assignmentsFor(a).isNotEmpty ? 0 : 1;
      final bAssigned = assignmentsFor(b).isNotEmpty ? 0 : 1;
      if (aAssigned != bAssigned) return aAssigned.compareTo(bAssigned);
      if (a.status != b.status) return a.status.index.compareTo(b.status.index);
      return a.entry.modelId.compareTo(b.entry.modelId);
    });

    if (filtered.isEmpty) {
      return [
        _SurfaceCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l.ng_free_models_empty_models),
          ),
        ),
      ];
    }

    if (_filter == FreeModelsFilter.allAvailable) {
      final assignedRecords = filtered
          .where((r) => assignmentsFor(r).isNotEmpty)
          .toList(growable: false);
      final unassignedAvailable = filtered
          .where(
            (r) =>
                assignmentsFor(r).isEmpty &&
                (r.status == FreeModelStatus.available ||
                    r.status == FreeModelStatus.newFree),
          )
          .toList(growable: false);

      return [
        if (assignedRecords.isNotEmpty) ...[
          _SectionTitle(l.ng_free_models_assigned_heading),
          const SizedBox(height: 8),
          for (final rec in assignedRecords) ...[
            _ModelCard(
              record: rec,
              assignments: assignmentsFor(rec),
              onTap: () => _showModelDetail(rec, state),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
        ],
        if (unassignedAvailable.isNotEmpty) ...[
          _SectionTitle(l.ng_free_models_available_heading),
          const SizedBox(height: 8),
          for (final rec in unassignedAvailable) ...[
            _ModelCard(
              record: rec,
              assignments: const [],
              onTap: () => _showModelDetail(rec, state),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ];
    }

    return [
      for (final rec in filtered) ...[
        _ModelCard(
          record: rec,
          assignments: assignmentsFor(rec),
          onTap: () => _showModelDetail(rec, state),
        ),
        const SizedBox(height: 8),
      ],
    ];
  }

  void _showModelDetail(
    TrackedFreeModelRecord record,
    FreeModelsMonitorState state,
  ) {
    final assignments = [
      for (final a in state.assignments)
        if (a.canonicalProvider.toLowerCase() ==
                record.entry.canonicalProvider.toLowerCase() &&
            (a.modelId.trim() == record.entry.modelId.trim() ||
                record.entry.explicitIdentityAliases.contains(
                  a.modelId.trim(),
                )))
          a,
    ];
    final baseline = state.baselines[record.entry.canonicalProvider];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => _ModelDetailSheet(
        record: record,
        assignments: assignments,
        coverage: state.coverage,
        lastSuccessfulCheckUtc: baseline?.lastSuccessfulCheckAtUtc,
        sourceUrl: baseline?.sourceUrl,
        onOpenPricing: record.entry.pricingUrl == null
            ? null
            : () => unawaited(_openPricingUrl(record.entry.pricingUrl)),
        onOpenModels: widget.onOpenModelsManagement == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                widget.onOpenModelsManagement!();
              },
        onOpenAgents: widget.onOpenAgents == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                widget.onOpenAgents!();
              },
        onOpenProviders: widget.onOpenProviders == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                widget.onOpenProviders!();
              },
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ng = Theme.of(context).extension<NgColors>();
    if (ng != null) {
      return NgCard(padding: const EdgeInsets.all(14), child: child);
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final ng = Theme.of(context).extension<NgColors>();
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: ng?.text2 ?? Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _HeaderStatusCard extends StatelessWidget {
  const _HeaderStatusCard({
    required this.scopeLabel,
    required this.state,
    required this.checking,
    required this.consentAccepted,
    required this.onAcceptConsent,
    required this.onRefresh,
  });

  final String scopeLabel;
  final FreeModelsMonitorState? state;
  final bool checking;
  final bool consentAccepted;
  final VoidCallback onAcceptConsent;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final last = state?.lastSuccessfulCheckAtUtc;
    final timeStr = last == null
        ? l.ng_free_models_never_checked
        : l.ng_free_models_last_checked(_formatLocalTime(context, last));

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (scopeLabel.isNotEmpty) ...[
            Text(
              scopeLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: ng?.accentText ?? theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            l.ng_free_models_subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: ng?.text ?? theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (!consentAccepted) ...[
            Container(
              key: const ValueKey('free-models-consent-banner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    ng?.surface2 ?? theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.ng_free_models_consent_title,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.ng_free_models_consent_body,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: const ValueKey('free-models-consent-accept'),
                    onPressed: onAcceptConsent,
                    child: Text(l.ng_free_models_consent_accept),
                  ),
                ],
              ),
            ),
          ] else ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  checking ? l.ng_free_models_checking : timeStr,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (state?.baselines.values.any((b) => b.isStale) == true)
                  _StatusBadge(
                    label: l.ng_free_models_stale,
                    color:
                        ng?.warning ??
                        theme.extension<HermesTokens>()?.warning ??
                        theme.colorScheme.error,
                  ),
              ],
            ),
            if (state != null &&
                state!.coverage.status != AssignmentCoverageStatus.complete &&
                state!.coverage.unavailableReasons.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                l.ng_free_models_coverage_partial(
                  state!.coverage.unavailableReasons.join('; '),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ng?.text3 ?? theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('free-models-manual-refresh'),
              onPressed: checking ? null : onRefresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(l.ng_free_models_refresh),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationControlsCard extends StatelessWidget {
  const _NotificationControlsCard({
    required this.prefs,
    required this.permissionGranted,
    required this.onToggleNew,
    required this.onToggleUnavailable,
    required this.onRequestPermission,
    this.onOpenNotificationSettings,
  });

  final NotificationPrefs prefs;
  final bool permissionGranted;
  final ValueChanged<bool> onToggleNew;
  final ValueChanged<bool> onToggleUnavailable;
  final VoidCallback onRequestPermission;
  final VoidCallback? onOpenNotificationSettings;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final masterOn = prefs.enabled;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            key: const ValueKey('free-models-notify-new'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.ng_free_models_notify_new_title),
            subtitle: Text(l.ng_free_models_notify_new_hint),
            value:
                masterOn &&
                prefs.kindEnabled(HermesNotificationKind.newFreeModels),
            onChanged: masterOn ? onToggleNew : null,
          ),
          const Divider(height: 1),
          SwitchListTile(
            key: const ValueKey('free-models-notify-unavailable'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.ng_free_models_notify_unavailable_title),
            subtitle: Text(l.ng_free_models_notify_unavailable_hint),
            value:
                masterOn &&
                prefs.kindEnabled(
                  HermesNotificationKind.assignedFreeModelUnavailable,
                ),
            onChanged: masterOn ? onToggleUnavailable : null,
          ),
          if (!masterOn) ...[
            const SizedBox(height: 6),
            Text(
              l.ng_free_models_master_off_hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ng?.warning ?? theme.colorScheme.error,
              ),
            ),
            if (onOpenNotificationSettings != null) ...[
              const SizedBox(height: 6),
              TextButton(
                key: const ValueKey('free-models-open-settings'),
                onPressed: onOpenNotificationSettings,
                child: Text(l.ng_free_models_open_settings),
              ),
            ],
          ],
          if (!permissionGranted) ...[
            const SizedBox(height: 6),
            Text(
              l.ng_free_models_permission_denied_hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ng?.danger ?? theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              key: const ValueKey('free-models-grant-permission'),
              onPressed: onRequestPermission,
              child: Text(l.ng_free_models_grant_permission),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            l.ng_free_models_schedule_note,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ng?.text3 ?? theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvidersSection extends StatelessWidget {
  const _ProvidersSection({required this.state, required this.onOpenUrl});

  final FreeModelsMonitorState? state;
  final ValueChanged<String?> onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final providers = state?.configuredProviders ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(l.ng_free_models_providers_heading),
        const SizedBox(height: 8),
        if (providers.isEmpty)
          _SurfaceCard(child: Text(l.ng_free_models_no_providers))
        else
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < providers.length; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  _ProviderMappingRow(
                    mapping: providers[i],
                    baseline: state?.baselines[providers[i].canonicalProvider],
                    onOpenUrl: onOpenUrl,
                  ),
                ],
                if (providers.isEmpty)
                  Text(
                    l.ng_free_models_no_providers,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProviderMappingRow extends StatelessWidget {
  const _ProviderMappingRow({
    required this.mapping,
    required this.baseline,
    required this.onOpenUrl,
  });

  final ConfiguredProviderMapping mapping;
  final ProviderCatalogBaseline? baseline;
  final ValueChanged<String?> onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final activeCount =
        baseline?.records.values
            .where(
              (r) =>
                  r.entry.price.isFree &&
                  (r.status == FreeModelStatus.available ||
                      r.status == FreeModelStatus.newFree),
            )
            .length ??
        0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              mapping.displayName,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (mapping.isAlias ||
                mapping.configuredSlug.toLowerCase() !=
                    mapping.canonicalProvider.toLowerCase())
              _StatusBadge(
                label: l.ng_free_models_alias_mapping(
                  mapping.configuredSlug,
                  mapping.canonicalProvider,
                ),
                color: ng?.accent ?? theme.colorScheme.primary,
              ),
            if (!mapping.pricingSupported)
              _StatusBadge(
                label: l.ng_free_models_unsupported_pricing,
                color: ng?.text3 ?? theme.colorScheme.outline,
              )
            else if (baseline?.lastStatus ==
                CatalogFetchStatus.incompleteOrError)
              _StatusBadge(
                label: l.ng_free_models_stale,
                color:
                    ng?.warning ??
                    theme.extension<HermesTokens>()?.warning ??
                    theme.colorScheme.error,
              )
            else if (baseline != null)
              _StatusBadge(
                label: '$activeCount ${l.ng_free_models_status_free}',
                color:
                    ng?.success ??
                    theme.extension<HermesTokens>()?.success ??
                    theme.colorScheme.tertiary,
              ),
          ],
        ),
        if (mapping.endpointUrl != null && mapping.endpointUrl!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            mapping.endpointUrl!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ng?.text3 ?? theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (baseline?.lastStatus == CatalogFetchStatus.incompleteOrError) ...[
          const SizedBox(height: 4),
          Text(
            l.ng_free_models_provider_error,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ng?.warning ?? theme.colorScheme.error,
            ),
          ),
        ] else if (!mapping.pricingSupported &&
            mapping.unsupportedReason != null) ...[
          const SizedBox(height: 4),
          Text(
            mapping.unsupportedReason!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (mapping.pricingUrl != null) ...[
          const SizedBox(height: 4),
          InkWell(
            onTap: () => onOpenUrl(mapping.pricingUrl),
            child: Text(
              mapping.pricingUrl!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ng?.accentText ?? theme.colorScheme.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.controller,
    required this.filter,
    required this.selectedProvider,
    required this.providers,
    required this.onFilterChanged,
    required this.onProviderChanged,
  });

  final TextEditingController controller;
  final FreeModelsFilter filter;
  final String? selectedProvider;
  final List<String> providers;
  final ValueChanged<FreeModelsFilter> onFilterChanged;
  final ValueChanged<String?> onProviderChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('free-models-search'),
          controller: controller,
          decoration: InputDecoration(
            hintText: l.ng_free_models_search_hint,
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const ValueKey('free-models-filter-all'),
              label: Text(l.ng_free_models_filter_all),
              selected: filter == FreeModelsFilter.allAvailable,
              onSelected: (_) => onFilterChanged(FreeModelsFilter.allAvailable),
            ),
            ChoiceChip(
              key: const ValueKey('free-models-filter-new'),
              label: Text(l.ng_free_models_filter_new),
              selected: filter == FreeModelsFilter.newModels,
              onSelected: (_) => onFilterChanged(FreeModelsFilter.newModels),
            ),
            ChoiceChip(
              key: const ValueKey('free-models-filter-assigned'),
              label: Text(l.ng_free_models_filter_assigned),
              selected: filter == FreeModelsFilter.assigned,
              onSelected: (_) => onFilterChanged(FreeModelsFilter.assigned),
            ),
            ChoiceChip(
              key: const ValueKey('free-models-filter-removed'),
              label: Text(l.ng_free_models_filter_removed),
              selected: filter == FreeModelsFilter.removed,
              onSelected: (_) => onFilterChanged(FreeModelsFilter.removed),
            ),
            ChoiceChip(
              key: const ValueKey('free-models-filter-paid'),
              label: Text(l.ng_free_models_filter_paid),
              selected: filter == FreeModelsFilter.noLongerFree,
              onSelected: (_) => onFilterChanged(FreeModelsFilter.noLongerFree),
            ),
          ],
        ),
        if (providers.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(l.ng_free_models_filter_all_providers),
                selected: selectedProvider == null,
                onSelected: (_) => onProviderChanged(null),
              ),
              for (final p in providers)
                ChoiceChip(
                  label: Text(p),
                  selected: selectedProvider == p.toLowerCase(),
                  onSelected: (_) => onProviderChanged(p.toLowerCase()),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.record,
    required this.assignments,
    required this.onTap,
  });

  final TrackedFreeModelRecord record;
  final List<FreeModelAssignment> assignments;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    final entry = record.entry;

    final (statusLabel, statusColor) = switch (record.status) {
      FreeModelStatus.available ||
      FreeModelStatus.newFree when !entry.price.isFree => (
        l.ng_free_models_status_unknown,
        ng?.warning ??
            theme.extension<HermesTokens>()?.warning ??
            theme.colorScheme.error,
      ),
      FreeModelStatus.available => (
        l.ng_free_models_status_free,
        ng?.success ??
            theme.extension<HermesTokens>()?.success ??
            theme.colorScheme.tertiary,
      ),
      FreeModelStatus.newFree => (
        l.ng_free_models_status_new,
        ng?.accent ?? theme.colorScheme.primary,
      ),
      FreeModelStatus.removed => (
        l.ng_free_models_status_removed,
        ng?.danger ?? theme.colorScheme.error,
      ),
      FreeModelStatus.noLongerFree => (
        entry.price.summaryLabel ?? l.ng_free_models_status_paid,
        ng?.warning ??
            theme.extension<HermesTokens>()?.warning ??
            theme.colorScheme.error,
      ),
    };

    return InkWell(
      key: ValueKey('free-model-card-${entry.modelId}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: _SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  entry.displayName ?? entry.modelId,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _StatusBadge(label: statusLabel, color: statusColor),
                if (entry.isRateLimited)
                  _StatusBadge(
                    label: l.ng_free_models_status_rate_limited,
                    color:
                        ng?.warning ??
                        theme.extension<HermesTokens>()?.warning ??
                        theme.colorScheme.error,
                  ),
                if (assignments.isNotEmpty)
                  _StatusBadge(
                    label:
                        '${l.ng_free_models_filter_assigned} (${assignments.length})',
                    color: ng?.accentText ?? theme.colorScheme.secondary,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${entry.canonicalProvider} · ${entry.modelId}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (entry.contextLength != null)
                  _MetaPill(
                    l.ng_free_models_context_tokens(
                      _formatContext(entry.contextLength!),
                    ),
                  ),
                if (entry.supportsTools == true)
                  _MetaPill(l.ng_free_models_tools),
                if (entry.supportsReasoning == true)
                  _MetaPill(l.ng_free_models_reasoning),
                if (entry.inputModalities.isNotEmpty ||
                    entry.outputModalities.isNotEmpty)
                  _MetaPill(
                    '${entry.inputModalities.join('+')} → ${entry.outputModalities.join('+')}',
                  ),
              ],
            ),
            if (assignments.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                assignments.map((a) => a.targetLabel).toSet().join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ng?.accentText ?? theme.colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModelDetailSheet extends StatelessWidget {
  const _ModelDetailSheet({
    required this.record,
    required this.assignments,
    required this.coverage,
    required this.lastSuccessfulCheckUtc,
    required this.sourceUrl,
    this.onOpenPricing,
    this.onOpenModels,
    this.onOpenAgents,
    this.onOpenProviders,
  });

  final TrackedFreeModelRecord record;
  final List<FreeModelAssignment> assignments;
  final AssignmentCoverage coverage;
  final DateTime? lastSuccessfulCheckUtc;
  final String? sourceUrl;
  final VoidCallback? onOpenPricing;
  final VoidCallback? onOpenModels;
  final VoidCallback? onOpenAgents;
  final VoidCallback? onOpenProviders;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final theme = Theme.of(context);
    final ng = Theme.of(context).extension<NgColors>();
    final entry = record.entry;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.displayName ?? entry.modelId,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              '${entry.canonicalProvider} / ${entry.modelId}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (entry.description != null) ...[
              const SizedBox(height: 10),
              Text(entry.description!, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _MetaPill(
                  entry.price.isFree
                      ? l.ng_free_models_status_free
                      : entry.price.isPaid
                      ? (entry.price.summaryLabel ??
                            l.ng_free_models_status_paid)
                      : l.ng_free_models_status_unknown,
                ),
                if (entry.contextLength != null)
                  _MetaPill(
                    l.ng_free_models_context_tokens(
                      _formatContext(entry.contextLength!),
                    ),
                  ),
                if (entry.supportsTools == true)
                  _MetaPill(l.ng_free_models_tools),
                if (entry.supportsReasoning == true)
                  _MetaPill(l.ng_free_models_reasoning),
                if (entry.isRateLimited)
                  _MetaPill(
                    entry.rateLimitSummary ??
                        l.ng_free_models_status_rate_limited,
                  ),
              ],
            ),
            if (lastSuccessfulCheckUtc != null) ...[
              const SizedBox(height: 10),
              Text(
                l.ng_free_models_last_checked(
                  _formatLocalTime(context, lastSuccessfulCheckUtc!),
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (sourceUrl != null) ...[
              const SizedBox(height: 4),
              Text(
                sourceUrl!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ng?.text3 ?? theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (assignments.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                l.ng_free_models_allocations_heading,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              for (final a in assignments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• ${a.targetLabel} (${a.configuredProvider})'),
                ),
            ],
            if (coverage.status != AssignmentCoverageStatus.complete &&
                coverage.unavailableReasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                l.ng_free_models_coverage_partial(
                  coverage.unavailableReasons.join('; '),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ng?.text3 ?? theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onOpenPricing != null)
                  OutlinedButton.icon(
                    key: const ValueKey('free-models-detail-open-pricing'),
                    onPressed: onOpenPricing,
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(l.ng_free_models_open_pricing),
                  ),
                if (onOpenModels != null)
                  FilledButton.tonal(
                    key: const ValueKey('free-models-detail-open-models'),
                    onPressed: onOpenModels,
                    child: Text(l.ng_free_models_open_models),
                  ),
                if (onOpenAgents != null &&
                    assignments.any(
                      (a) => a.kind == FreeModelAllocationKind.botProfile,
                    ))
                  FilledButton.tonal(
                    key: const ValueKey('free-models-detail-open-agents'),
                    onPressed: onOpenAgents,
                    child: Text(l.ng_free_models_open_agents),
                  ),
                if (onOpenProviders != null)
                  OutlinedButton(
                    key: const ValueKey('free-models-detail-open-providers'),
                    onPressed: onOpenProviders,
                    child: Text(l.ng_free_models_open_providers),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final ng = Theme.of(context).extension<NgColors>();
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ng?.surface2 ?? theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: ng?.text2 ?? theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

String _formatContext(int tokens) {
  if (tokens >= 1000000) {
    final m = tokens / 1000000.0;
    return '${m.toStringAsFixed(m.truncateToDouble() == m ? 0 : 1)}M';
  }
  if (tokens >= 1000) {
    return '${(tokens / 1000).round()}K';
  }
  return '$tokens';
}

String _formatLocalTime(BuildContext context, DateTime utc) {
  final local = utc.toLocal();
  final mat = MaterialLocalizations.of(context);
  final tod = mat.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${mat.formatShortDate(local)}, $tod';
}
