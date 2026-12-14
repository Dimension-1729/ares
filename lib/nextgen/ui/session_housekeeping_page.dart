// NextGen Session housekeeping page: store stats, delete empty chats, prune by
// age (dry-run preview + confirmation), multi-select bulk delete, JSON export
// and JSON import over the existing [DashboardClient].
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/connection_manager.dart';
import '../../core/services/session_housekeeping.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'scheduled_page.dart' show ngWhen;
import 'sessions_sidebar.dart' show ngSessionTime, ngSessionTitle;
import 'widgets.dart';

class NgSessionHousekeepingPage extends StatefulWidget {
  const NgSessionHousekeepingPage({
    super.key,
    this.onSessionsMutated,
    this.saveExportFile = defaultSaveSessionExportFile,
    this.pickImportFile = defaultPickSessionImportFile,
  });

  /// Called after any mutation (bulk delete, empty sweep, prune, import) so
  /// the sidebar session list reads back too.
  final VoidCallback? onSessionsMutated;

  @visibleForTesting
  final SessionExportFileSaver saveExportFile;

  @visibleForTesting
  final SessionImportFilePicker pickImportFile;

  @override
  State<NgSessionHousekeepingPage> createState() =>
      _NgSessionHousekeepingPageState();
}

class _NgSessionHousekeepingPageState extends State<NgSessionHousekeepingPage> {
  SessionStoreStats? _stats;
  int? _emptyCount;
  List<Session> _sessions = const [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _busy = false;
  bool _statsSupported = false;
  bool _emptySupported = false;
  bool _housekeepingUnavailable = false;
  String? _error;

  SessionHousekeepingClient _client(BuildContext context) {
    final g = NgScope.of(context).gateway;
    return SessionHousekeepingClient(g.dashboard, profile: g.profile);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final scope = NgScope.of(context);
    final client = _client(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        client.getStats(),
        client.countEmptySessions(),
        scope.gateway.api.getSessionsPage(limit: 100),
      ]);
      if (!mounted) return;
      final stats = results[0] as SessionStoreStats?;
      final emptyCount = results[1] as int?;
      final page = results[2] as SessionListPage;
      final validIds = {for (final s in page.sessions) s.id};
      setState(() {
        _stats = stats;
        _statsSupported = stats != null;
        _emptyCount = emptyCount;
        _emptySupported = emptyCount != null;
        _housekeepingUnavailable = stats == null && emptyCount == null;
        _sessions = page.sessions;
        _selected.removeWhere((id) => !validIds.contains(id));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e'.replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _readBackAfterMutation() async {
    widget.onSessionsMutated?.call();
    await _load();
  }

  Future<void> _deleteEmpty() async {
    final count = _emptyCount;
    if (count == null || count <= 0 || _busy) return;
    final ok = await ngConfirm(
      context,
      title: ngL.ng_h1se_hk_delete_empty_confirm_title(count),
      body: ngL.ng_h1se_hk_delete_empty_confirm_body(count),
      confirm: ngL.ng_delete,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await _client(context).deleteEmptySessions();
      if (!mounted) return;
      ngToast(context, ngL.ng_h1se_hk_deleted_empty_result(result.deleted));
      await _readBackAfterMutation();
    } on SessionHousekeepingUnsupportedException {
      if (mounted) setState(() => _emptySupported = false);
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bulkDelete() async {
    final ids = _selected.toList();
    if (ids.isEmpty || _busy) return;
    final ok = await ngConfirm(
      context,
      title: ngL.ng_h1se_hk_bulk_confirm_title(ids.length),
      body: ngL.ng_h1se_hk_bulk_confirm_body(ids.length),
      confirm: ngL.ng_delete,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await _client(context).bulkDeleteSessions(ids);
      if (!mounted) return;
      _selected.clear();
      final msg = result.skippedActive.isEmpty
          ? ngL.ng_h1se_hk_bulk_deleted(result.deleted)
          : ngL.ng_h1se_hk_bulk_deleted_with_skipped(
              result.deleted,
              result.skippedActive.length,
            );
      ngToast(context, msg);
      await _readBackAfterMutation();
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPruneFlow() async {
    if (_busy) return;
    final config = await showNgSheet<({int days, bool includeArchived})>(
      context,
      builder: (_) => const _PruneConfigSheet(),
    );
    if (config == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final client = _client(context);
      final preview = await client.previewPrune(
        olderThanDays: config.days.toDouble(),
        includeArchived: config.includeArchived,
      );
      if (!mounted) return;
      if (preview.matched <= 0) {
        ngToast(context, ngL.ng_h1se_hk_prune_none_matched);
        return;
      }
      final body = preview.skippedOpen > 0
          ? '${ngL.ng_h1se_hk_prune_confirm_body(preview.matched, config.days)}\n'
                '${ngL.ng_h1se_hk_prune_confirm_skipped(preview.skippedOpen)}'
          : ngL.ng_h1se_hk_prune_confirm_body(preview.matched, config.days);
      final ok = await ngConfirm(
        context,
        title: ngL.ng_h1se_hk_prune_confirm_title(preview.matched),
        body: body,
        confirm: ngL.ng_delete,
      );
      if (!ok || !mounted) return;
      final result = await client.pruneSessions(
        olderThanDays: config.days.toDouble(),
        includeArchived: config.includeArchived,
      );
      if (!mounted) return;
      ngToast(context, ngL.ng_h1se_hk_prune_done(result.removed));
      await _readBackAfterMutation();
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportChat(Session session) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final json = await _client(context).exportSessionJson(session.id);
      if (!mounted) return;
      final safeId = session.id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final saved = await widget.saveExportFile(
        title: ngL.ng_h1se_hk_export_chat,
        filename: 'session-$safeId.json',
        content: json,
      );
      if (saved && mounted) {
        ngToast(context, ngL.ng_h1se_hk_export_saved);
      }
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importChats() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final raw = await widget.pickImportFile();
      if (raw == null || !mounted) return;
      final List<Map<String, dynamic>> sessions;
      try {
        sessions = parseSessionImportJson(raw);
      } on FormatException {
        if (mounted) ngToast(context, ngL.ng_h1se_hk_import_invalid);
        return;
      }
      final result = await _client(context).importSessions(sessions);
      if (!mounted) return;
      ngToast(
        context,
        ngL.ng_h1se_hk_import_done(result.imported, result.skipped),
      );
      await _readBackAfterMutation();
    } catch (e) {
      if (mounted) ngToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return NgPage(
      title: ngL.ng_h1se_hk_title,
      actions: [
        IconButton(
          key: const ValueKey('ng-hk-refresh'),
          tooltip: ngL.retry,
          onPressed: _loading || _busy ? null : _load,
          icon: Icon(Icons.refresh, color: c.text2),
        ),
      ],
      body: SafeArea(top: false, child: _body(context, c)),
    );
  }

  Widget _body(BuildContext context, NgColors c) {
    if (_loading && _stats == null && _sessions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return NgEmpty(
        icon: Icons.cloud_off,
        title: ngL.ng_h1se_hk_load_failed,
        body: _error,
        action: OutlinedButton(onPressed: _load, child: Text(ngL.retry)),
      );
    }
    if (_housekeepingUnavailable) {
      return NgEmpty(
        key: const ValueKey('ng-hk-unavailable'),
        icon: Icons.cleaning_services_outlined,
        title: ngL.ng_h1se_hk_unavailable,
        body: ngL.ng_h1se_hk_unavailable_body,
      );
    }

    final stats = _stats;
    final emptyCount = _emptyCount ?? 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 768),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LinearProgressIndicator(color: c.accent),
                ),
              if (_statsSupported && stats != null) ...[
                NgSectionLabel(ngL.ng_h1se_hk_stats_section),
                NgCard(
                  key: const ValueKey('ng-hk-stats-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          _StatTile(
                            label: ngL.ng_h1se_hk_stat_total,
                            value: '${stats.total}',
                          ),
                          _StatTile(
                            label: ngL.ng_h1se_hk_stat_active,
                            value: '${stats.activeStore}',
                          ),
                          _StatTile(
                            label: ngL.ng_h1se_hk_stat_archived,
                            value: '${stats.archived}',
                          ),
                          _StatTile(
                            label: ngL.ng_h1se_hk_stat_messages,
                            value: '${stats.messages}',
                          ),
                        ],
                      ),
                      if (stats.bySource.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final entry in stats.bySource.entries)
                              NgPill('${entry.key}: ${entry.value}'),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              NgSectionLabel(ngL.ng_h1se_hk_actions_section),
              NgCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    if (_emptySupported)
                      NgRow(
                        key: const ValueKey('ng-hk-delete-empty'),
                        icon: Icons.delete_sweep_outlined,
                        title: emptyCount > 0
                            ? ngL.ng_h1se_hk_delete_empty(emptyCount)
                            : ngL.ng_h1se_hk_delete_empty_none,
                        danger: emptyCount > 0,
                        onTap: emptyCount > 0 && !_busy ? _deleteEmpty : null,
                      ),
                    NgRow(
                      key: const ValueKey('ng-hk-prune'),
                      icon: Icons.auto_delete_outlined,
                      title: ngL.ng_h1se_hk_prune,
                      subtitle: ngL.ng_h1se_hk_prune_subtitle,
                      onTap: _busy ? null : _openPruneFlow,
                    ),
                    NgRow(
                      key: const ValueKey('ng-hk-import'),
                      icon: Icons.upload_file_outlined,
                      title: ngL.ng_h1se_hk_import,
                      subtitle: ngL.ng_h1se_hk_import_subtitle,
                      onTap: _busy ? null : _importChats,
                    ),
                  ],
                ),
              ),
              NgSectionLabel(ngL.ng_h1se_hk_chats_section),
              if (_sessions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton(
                        key: const ValueKey('ng-hk-select-all'),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                if (_selected.length == _sessions.length) {
                                  _selected.clear();
                                } else {
                                  _selected
                                    ..clear()
                                    ..addAll(_sessions.map((s) => s.id));
                                }
                              }),
                        child: Text(
                          _selected.length == _sessions.length
                              ? ngL.ng_h1se_hk_clear_selection
                              : ngL.ng_h1se_hk_select_all,
                        ),
                      ),
                      if (_selected.isNotEmpty)
                        FilledButton.icon(
                          key: const ValueKey('ng-hk-bulk-delete'),
                          style: FilledButton.styleFrom(
                            backgroundColor: c.danger,
                            foregroundColor: c.onAccent,
                          ),
                          onPressed: _busy ? null : _bulkDelete,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text(
                            ngL.ng_h1se_hk_delete_selected(_selected.length),
                          ),
                        ),
                    ],
                  ),
                ),
              if (_sessions.isEmpty)
                NgCard(
                  child: Text(
                    ngL.ng_no_chats_yet,
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                )
              else
                NgCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      for (final session in _sessions)
                        _SessionHousekeepingRow(
                          session: session,
                          selected: _selected.contains(session.id),
                          busy: _busy,
                          onToggle: (checked) => setState(() {
                            if (checked) {
                              _selected.add(session.id);
                            } else {
                              _selected.remove(session.id);
                            }
                          }),
                          onExport: () => unawaited(_exportChat(session)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(NgRadii.md),
        border: Border.all(color: c.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: NgType.heading.copyWith(color: c.text)),
          const SizedBox(height: 2),
          Text(label, style: NgType.caption.copyWith(color: c.text3)),
        ],
      ),
    );
  }
}

class _SessionHousekeepingRow extends StatelessWidget {
  const _SessionHousekeepingRow({
    required this.session,
    required this.selected,
    required this.busy,
    required this.onToggle,
    required this.onExport,
  });

  final Session session;
  final bool selected;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final when = ngWhen(ngSessionTime(session));
    return InkWell(
      key: ValueKey('ng-hk-row-${session.id}'),
      borderRadius: BorderRadius.circular(NgRadii.md),
      onTap: busy ? null : () => onToggle(!selected),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            Checkbox(
              key: ValueKey('ng-hk-check-${session.id}'),
              value: selected,
              onChanged: busy ? null : (v) => onToggle(v == true),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ngSessionTitle(session),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.label.copyWith(color: c.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$when · ${session.messageCount}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NgType.caption.copyWith(color: c.text3),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('ng-hk-export-${session.id}'),
              tooltip: ngL.ng_h1se_hk_export_chat,
              icon: Icon(Icons.download_outlined, size: 18, color: c.text2),
              onPressed: busy ? null : onExport,
            ),
          ],
        ),
      ),
    );
  }
}

class _PruneConfigSheet extends StatefulWidget {
  const _PruneConfigSheet();

  @override
  State<_PruneConfigSheet> createState() => _PruneConfigSheetState();
}

class _PruneConfigSheetState extends State<_PruneConfigSheet> {
  final _days = TextEditingController(text: '30');
  bool _includeArchived = false;
  String? _validationError;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_days.text.trim());
    if (parsed == null || parsed < 1) {
      setState(() => _validationError = ngL.ng_h1se_hk_prune_invalid_days);
      return;
    }
    Navigator.of(
      context,
    ).pop((days: parsed, includeArchived: _includeArchived));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ngL.ng_h1se_hk_prune,
              style: NgType.heading.copyWith(color: c.text),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in const [7, 30, 90])
                  ChoiceChip(
                    label: Text('$preset'),
                    selected: _days.text.trim() == '$preset',
                    onSelected: (_) => setState(() {
                      _days.text = '$preset';
                      _validationError = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('ng-hk-prune-days'),
              controller: _days,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: NgType.body.copyWith(color: c.text),
              decoration: InputDecoration(
                labelText: ngL.ng_h1se_hk_prune_days_label,
                errorText: _validationError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(NgRadii.md),
                ),
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              key: const ValueKey('ng-hk-prune-archived'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                ngL.ng_h1se_hk_prune_include_archived,
                style: NgType.bodySmall.copyWith(color: c.text),
              ),
              value: _includeArchived,
              onChanged: (v) => setState(() => _includeArchived = v),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('ng-hk-prune-preview-btn'),
              onPressed: _submit,
              child: Text(ngL.ng_h1se_hk_prune_preview),
            ),
          ],
        ),
      ),
    );
  }
}
