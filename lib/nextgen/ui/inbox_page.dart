// Routines Inbox destination (`inbox.list`, `inbox.read`): mirrors Desktop's
// `apps/desktop/src/app/inbox/index.tsx` for scheduled-job runs delivered to
// the built-in Inbox (`deliver=inbox`).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/models/session.dart';
import '../data/routines_inbox.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'scheduled_page.dart' show ngParseTime, ngWhen;
import 'widgets.dart';

class NgInboxPage extends StatefulWidget {
  const NgInboxPage({
    super.key,
    required this.model,
    required this.onOpenSession,
    this.onOpenScheduled,
  });

  final NgRoutinesInboxModel model;
  final ValueChanged<Session> onOpenSession;
  final VoidCallback? onOpenScheduled;

  @override
  State<NgInboxPage> createState() => _NgInboxPageState();
}

class _NgInboxPageState extends State<NgInboxPage> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    widget.model.addListener(_onModelChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.model.refresh());
    });
  }

  @override
  void didUpdateWidget(NgInboxPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.model, widget.model)) {
      oldWidget.model.removeListener(_onModelChanged);
      widget.model.addListener(_onModelChanged);
    }
  }

  @override
  void dispose() {
    widget.model.removeListener(_onModelChanged);
    _search.dispose();
    super.dispose();
  }

  void _onModelChanged() {
    if (mounted) setState(() {});
  }

  void _openItem(RoutinesInboxItem item) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onOpenSession(item.toSession());
    if (item.unread) {
      unawaited(
        widget.model
            .markRead(item.sessionId, read: true)
            .catchError((Object _) {}),
      );
    }
  }

  Future<void> _toggleRead(RoutinesInboxItem item) async {
    try {
      await widget.model.markRead(item.sessionId, read: item.unread);
    } catch (_) {
      if (mounted) ngToast(context, ngL.ng_h1se_inbox_mark_read_failed);
    }
  }

  List<RoutinesInboxItem> _filtered(List<RoutinesInboxItem> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return [
      for (final item in items)
        if (item.jobName.toLowerCase().contains(q) ||
            item.preview.toLowerCase().contains(q))
          item,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final model = widget.model;
    final items = model.items;
    final visible = _filtered(items);
    final unread = model.unreadCount;

    return NgPage(
      title: ngL.ng_h1se_inbox_title,
      actions: [
        if (unread > 0)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: NgPill(
                ngL.ng_h1se_inbox_unread_count(unread),
                tone: NgTone.accent,
              ),
            ),
          ),
        IconButton(
          key: const ValueKey('ng-inbox-refresh'),
          tooltip: ngL.ng_h1se_inbox_refresh,
          onPressed: model.loading ? null : () => unawaited(model.refresh()),
          icon: model.loading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.text2,
                  ),
                )
              : Icon(Icons.refresh, color: c.text2),
        ),
      ],
      body: SafeArea(
        top: false,
        child: _body(context, c, model, items, visible),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    NgColors c,
    NgRoutinesInboxModel model,
    List<RoutinesInboxItem> items,
    List<RoutinesInboxItem> visible,
  ) {
    if (!model.loaded && model.loadError != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: NgEmpty(
            icon: Icons.cloud_off,
            title: ngL.ng_h1se_inbox_load_failed,
            body: model.loadError,
            action: OutlinedButton(
              onPressed: model.loading
                  ? null
                  : () => unawaited(model.refresh()),
              child: Text(ngL.retry),
            ),
          ),
        ),
      );
    }

    if (!model.loaded) {
      return const Center(child: CircularProgressIndicator());
    }

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: model.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            NgEmpty(
              icon: Icons.inbox_outlined,
              title: ngL.ng_h1se_inbox_empty_title,
              body: ngL.ng_h1se_inbox_empty_body,
              action: widget.onOpenScheduled == null
                  ? null
                  : OutlinedButton(
                      key: const ValueKey('ng-inbox-open-scheduled'),
                      onPressed: widget.onOpenScheduled,
                      child: Text(ngL.ng_scheduled),
                    ),
            ),
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 768),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                key: const ValueKey('ng-inbox-search'),
                controller: _search,
                onChanged: (value) => setState(() => _query = value),
                style: NgType.bodySmall.copyWith(color: c.text),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: ngL.ng_h1se_inbox_search_hint,
                  hintStyle: NgType.bodySmall.copyWith(color: c.text3),
                  prefixIcon: Icon(Icons.search, size: 18, color: c.text3),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: ngL.clear_search,
                          icon: Icon(Icons.close, size: 18, color: c.text3),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: c.well,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(NgRadii.md),
                    borderSide: BorderSide(color: c.stroke),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(NgRadii.md),
                    borderSide: BorderSide(color: c.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(NgRadii.md),
                    borderSide: BorderSide(color: c.accent),
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: model.refresh,
                child: visible.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        children: [
                          NgEmpty(
                            icon: Icons.search_off,
                            title: ngL.palette_no_matches,
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) => _InboxRow(
                          item: visible[index],
                          onOpen: () => _openItem(visible[index]),
                          onToggleRead: () =>
                              unawaited(_toggleRead(visible[index])),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InboxRow extends StatelessWidget {
  const _InboxRow({
    required this.item,
    required this.onOpen,
    required this.onToggleRead,
  });

  final RoutinesInboxItem item;
  final VoidCallback onOpen;
  final VoidCallback onToggleRead;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final preview = item.preview.trim().isEmpty
        ? ngL.ng_h1se_inbox_no_preview
        : item.preview.trim();
    final when = ngWhen(ngParseTime(item.deliveredAt));

    return NgCard(
      key: ValueKey('ng-inbox-item-${item.sessionId}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 10),
            child: Semantics(
              label: item.unread ? ngL.ng_h1se_inbox_unread : null,
              child: Container(
                key: ValueKey('ng-inbox-dot-${item.sessionId}'),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.unread
                      ? c.success
                      : c.surface.withValues(alpha: 0),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.jobName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(
                        fontWeight: item.unread
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: item.unread ? c.text : c.text2,
                      ),
                    ),
                    if (item.running)
                      NgPill(
                        ngL.ng_h1se_inbox_running,
                        key: ValueKey('ng-inbox-running-${item.sessionId}'),
                        tone: NgTone.warning,
                      ),
                    Text(when, style: NgType.caption.copyWith(color: c.text3)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: NgType.bodySmall.copyWith(color: c.text3),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('ng-inbox-toggle-read-${item.sessionId}'),
            visualDensity: VisualDensity.compact,
            tooltip: item.unread
                ? ngL.ng_h1se_inbox_mark_read
                : ngL.ng_h1se_inbox_mark_unread,
            icon: Icon(
              item.unread
                  ? Icons.mark_email_read_outlined
                  : Icons.mark_email_unread_outlined,
              size: 18,
              color: c.text3,
            ),
            onPressed: onToggleRead,
          ),
        ],
      ),
    );
  }
}
