// The Models page's "Quota booster" section: what the gateway's booster is
// doing now, which allowances it watches, its recent changes, and pause or
// resume. Hidden on gateways without the plugin.
import 'package:flutter/material.dart';

import '../data/model_booster.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'model_sheet.dart' show ngEfforts;
import 'widgets.dart';

String _effort(String? wire) => wire == null
    ? '—'
    : ngEfforts.where((e) => e.$1 == wire).firstOrNull?.$2 ?? wire;

String _when(BuildContext context, DateTime? at) {
  if (at == null) return ngL.ng_booster_unknown;
  final local = at.toLocal();
  final m = MaterialLocalizations.of(context);
  final time = m.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat:
        MediaQuery.maybeOf(context)?.alwaysUse24HourFormat ?? false,
  );
  final now = DateTime.now();
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  return sameDay ? time : '${m.formatShortMonthDay(local)} $time';
}

String _pct(double? v) => v == null ? '—' : v.toStringAsFixed(v < 10 ? 1 : 0);

/// The section's widgets for [NgModelsPage]'s list. Empty while the gateway
/// is known not to have the plugin.
///
/// [onModelChanged] runs after a pause or resume the gateway accepted: either
/// can change the default model shown above this section.
List<Widget> ngModelBoosterSection(
  BuildContext context,
  NgModelBoosterController c, {
  VoidCallback? onModelChanged,
}) {
  if (c.notInstalled) return const [];
  final status = c.status;
  return [
    NgSectionLabel(ngL.ng_booster_title),
    _Intro(ngL.ng_booster_intro(status?.horizonHours ?? 24)),
    if (status == null && c.failed)
      _Unavailable(onRetry: c.loading || c.changing ? null : c.load)
    else if (status == null)
      const _LoadingCard()
    else
      NgCard(
        key: const ValueKey('ng-booster'),
        child: _BoosterCard(
          controller: c,
          status: status,
          onModelChanged: onModelChanged,
        ),
      ),
  ];
}

class _BoosterCard extends StatelessWidget {
  const _BoosterCard({
    required this.controller,
    required this.status,
    this.onModelChanged,
  });

  final NgModelBoosterController controller;
  final NgBoosterStatus status;
  final VoidCallback? onModelChanged;

  Future<void> _toggle(BuildContext context) async {
    final pause = !status.paused;
    final ok = await controller.setPaused(pause);
    if (ok) onModelChanged?.call();
    if (!context.mounted) return;
    ngToast(
      context,
      !ok
          ? ngL.ng_booster_action_failed
          : pause
          ? ngL.ng_booster_paused_toast
          : ngL.ng_booster_resumed_toast,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final active = status.active;
    final (stateText, tone) = switch (status.state) {
      NgBoosterState.boosting => (ngL.ng_booster_state_boosting, NgTone.accent),
      NgBoosterState.watching => (
        ngL.ng_booster_state_watching,
        NgTone.neutral,
      ),
      NgBoosterState.observing => (
        ngL.ng_booster_state_observe,
        NgTone.neutral,
      ),
      NgBoosterState.paused => (ngL.ng_booster_state_paused, NgTone.warning),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              NgPill(
                stateText,
                key: const ValueKey('ng-booster-state'),
                tone: tone,
                icon: status.state == NgBoosterState.boosting
                    ? Icons.bolt
                    : null,
              ),
              OutlinedButton(
                key: const ValueKey('ng-booster-toggle'),
                onPressed: controller.changing || !status.hasRun
                    ? null
                    : () => _toggle(context),
                child: Text(
                  status.paused ? ngL.ng_booster_resume : ngL.ng_booster_pause,
                ),
              ),
            ],
          ),
        ),
        if (active != null) ...[
          const SizedBox(height: 12),
          Text(
            ngL.ng_booster_active(active.target, _effort(active.effort)),
            key: const ValueKey('ng-booster-active'),
            style: NgType.label.copyWith(color: c.text),
          ),
          const SizedBox(height: 4),
          Text(
            ngL.ng_booster_active_reason(
              active.windowLabel,
              _pct(active.remainingPercent),
              _when(context, active.resetsAt),
            ),
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          if (status.baselineModel case final back?) ...[
            const SizedBox(height: 2),
            Text(
              ngL.ng_booster_returns_to(back),
              style: NgType.caption.copyWith(color: c.text3),
            ),
          ],
        ],
        if (!status.hasRun)
          _Note(ngL.ng_booster_not_run)
        else ...[
          if (status.observeOnly) _Note(ngL.ng_booster_observe_note),
          if (!status.usageFresh) _Note(ngL.ng_booster_usage_stale),
          if (status.error case final error?)
            _Note(ngL.ng_booster_error(error), warning: true),
        ],
        if (status.rules.isNotEmpty) ...[
          const SizedBox(height: 14),
          Divider(color: c.stroke, height: 1),
          const SizedBox(height: 8),
          Text(
            ngL.ng_booster_watched,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          for (final rule in status.rules)
            _RuleRow(
              key: ValueKey('ng-booster-rule-${rule.id}'),
              rule: rule,
              // A row is only "boosting" while the card itself is.
              boosting: rule.active && status.state == NgBoosterState.boosting,
            ),
        ],
        if (status.events.isNotEmpty) ...[
          const SizedBox(height: 14),
          Divider(color: c.stroke, height: 1),
          const SizedBox(height: 8),
          Text(
            ngL.ng_booster_recent,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
          for (final (i, e) in status.events.take(5).indexed)
            _EventRow(key: ValueKey('ng-booster-event-$i'), event: e),
        ],
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({super.key, required this.rule, required this.boosting});
  final NgBoosterRule rule;
  final bool boosting;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final detail = [
      ngL.ng_booster_left(_pct(rule.remainingPercent)),
      ngL.ng_booster_resets(_when(context, rule.resetsAt)),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A Wrap, not a Row: at large text a pill can be wider than what a
          // narrow phone leaves beside the label, so it moves below instead.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(rule.window, style: NgType.label.copyWith(color: c.text)),
              if (boosting)
                NgPill(ngL.ng_booster_state_boosting, tone: NgTone.accent)
              else if (rule.eligible)
                NgPill(ngL.ng_booster_eligible, tone: NgTone.success),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${rule.target} · ${_effort(rule.effort)}',
            style: NgType.caption.copyWith(color: c.text3),
          ),
          Text(detail, style: NgType.caption.copyWith(color: c.text3)),
          if (rule.remainingPercent case final left?) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: left / 100,
                minHeight: 3,
                backgroundColor: c.stroke,
              ),
            ),
          ],
          if (!rule.eligible && !boosting && rule.reason != null) ...[
            const SizedBox(height: 6),
            Text(rule.reason!, style: NgType.caption.copyWith(color: c.text3)),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({super.key, required this.event});
  final NgBoosterEvent event;

  String get _label => switch (event.action) {
    'start' => ngL.ng_booster_event_start,
    'switch' => ngL.ng_booster_event_switch,
    'revert' => ngL.ng_booster_event_revert,
    'abandon' => ngL.ng_booster_event_abandon,
    'heal' => ngL.ng_booster_event_heal,
    'would_start' || 'would_switch' => ngL.ng_booster_event_would,
    'error' => ngL.ng_booster_event_error,
    final other => other,
  };

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final route = [
      if (event.from != null) event.from!,
      if (event.to != null) event.to!,
    ].join(' → ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_when(context, event.at)} · $_label',
            style: NgType.label.copyWith(
              color: event.action == 'error' ? c.warning : c.text,
            ),
          ),
          if (route.isNotEmpty)
            Text(route, style: NgType.caption.copyWith(color: c.text3)),
          if (event.reason != null)
            Text(event.reason!, style: NgType.caption.copyWith(color: c.text3)),
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(
      text,
      style: NgType.bodySmall.copyWith(color: NgColors.of(context).text3),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.warning = false});
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        text,
        style: NgType.bodySmall.copyWith(color: warning ? c.warning : c.text2),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) => const NgCard(
    child: Center(
      child: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return NgCard(
      key: const ValueKey('ng-booster-unavailable'),
      borderColor: c.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ngL.ng_booster_unavailable,
            style: NgType.bodySmall.copyWith(color: c.text),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onRetry, child: Text(ngL.ng_retry)),
        ],
      ),
    );
  }
}
