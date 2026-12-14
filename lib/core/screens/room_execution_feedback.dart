import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';
import 'room_conversation_widgets.dart';

enum RoomExecutionPhase {
  checking,
  unavailable,
  unknown,
  working,
  queued,
  stopping,
  waiting,
  needsAttention,
  pausedRounds,
  pausedMessages,
  pausedTime,
  pausedProvider,
  stopped,
  quiescent,
}

/// Read-only projection of canonical public room state/events. Quiet output is
/// not a stop and a settled Discussion is not proof the user's project is done.
class RoomExecutionFeedback {
  RoomExecutionFeedback({
    required this.presentation,
    required this.observedAt,
    required this.observationFailed,
    required this.foreground,
    DateTime? now,
  }) : now = now ?? DateTime.now();

  final RoomConversationPresentation presentation;
  final DateTime? observedAt;
  final bool observationFailed;
  final bool foreground;
  final DateTime now;

  bool get fresh =>
      foreground &&
      !observationFailed &&
      observedAt != null &&
      now.difference(observedAt!) <= const Duration(seconds: 12);

  RoomLogEvent? get pauseEvent {
    final events = presentation.events;
    if (presentation.authoritativeObservation) {
      final observation = presentation.driver?.observation;
      if (observation?.status != RoomObservationStatus.bounded ||
          observation?.eventSeq == null) {
        return null;
      }
      return events
          .where(
            (event) =>
                event.seq == observation!.eventSeq && event.isBoundedActivity,
          )
          .firstOrNull;
    }
    for (var i = events.length - 1; i >= 0; i--) {
      final event = events[i];
      if (!event.isBoundedActivity) continue;
      final superseded = events
          .skip(i + 1)
          .any(
            (later) =>
                const [
                  'room.stop_requested',
                  'room.members_changed',
                ].contains(later.kind) ||
                (later.discussionEventId.isNotEmpty &&
                    later.discussionEventId == event.discussionEventId &&
                    (later.isContinued || later.kind == 'room.activity')) ||
                (later.kind == 'message.user' &&
                    later.threadId.isNotEmpty &&
                    later.threadId == event.threadId),
          );
      if (!superseded) return event;
    }
    return null;
  }

  RoomLogEvent? get _recentFailure {
    for (final event in presentation.events.reversed) {
      if (const [
        'message.user',
        'room.activity',
        'turn.started',
        'turn.settled',
      ].contains(event.kind)) {
        return null;
      }
      if (event.kind == 'turn.failed') return event;
    }
    return null;
  }

  RoomExecutionPhase get phase {
    if (!foreground || observationFailed || (observedAt != null && !fresh)) {
      return RoomExecutionPhase.unavailable;
    }
    if (observedAt == null) return RoomExecutionPhase.checking;
    final driver = presentation.driver;
    if (presentation.authoritativeObservation) {
      final observation = driver?.observation;
      return switch (observation?.status) {
        RoomObservationStatus.queued => RoomExecutionPhase.queued,
        RoomObservationStatus.running => RoomExecutionPhase.working,
        RoomObservationStatus.stopping => RoomExecutionPhase.stopping,
        RoomObservationStatus.waitingForApproval => RoomExecutionPhase.waiting,
        RoomObservationStatus.blocked => RoomExecutionPhase.needsAttention,
        RoomObservationStatus.settled => RoomExecutionPhase.quiescent,
        RoomObservationStatus.stopped => RoomExecutionPhase.stopped,
        RoomObservationStatus.bounded => switch (observation?.reasonCode) {
          'max_rounds' => RoomExecutionPhase.pausedRounds,
          'max_messages' => RoomExecutionPhase.pausedMessages,
          _ => RoomExecutionPhase.needsAttention,
        },
        _ => RoomExecutionPhase.unknown,
      };
    }
    if (driver == null || !driver.running) return RoomExecutionPhase.unknown;
    if (driver.hasPendingApproval ||
        driver.memberActivity.any(
          (row) => const ['waiting', 'awaiting_approval'].contains(row.status),
        )) {
      return RoomExecutionPhase.waiting;
    }
    int count(String status) => driver.counts[status] ?? 0;
    if (driver.memberActivity.any((row) => row.status == 'stopping') ||
        count('stopping') > 0) {
      return RoomExecutionPhase.stopping;
    }
    if (driver.memberActivity.any(
          (row) =>
              const ['running', 'working', 'starting'].contains(row.status),
        ) ||
        count('running') > 0) {
      return RoomExecutionPhase.working;
    }
    if (driver.memberActivity.any((row) => row.status == 'queued') ||
        count('queued') > 0) {
      return RoomExecutionPhase.queued;
    }
    final pause = pauseEvent;
    if (pause != null) {
      return switch (pause.payload['reason_code']) {
        'max_rounds' => RoomExecutionPhase.pausedRounds,
        'max_messages' => RoomExecutionPhase.pausedMessages,
        _ => RoomExecutionPhase.needsAttention,
      };
    }
    // Use the closed public reason vocabulary, never raw error/reason text.
    final failure = _recentFailure;
    if (failure != null) {
      final reason = failure.payload['reason_code'];
      if (const [
        'provider_quota_limit',
        'provider_rate_limit',
      ].contains(reason)) {
        return RoomExecutionPhase.pausedProvider;
      }
      if (const ['delivery_timeout', 'queued_expired'].contains(reason)) {
        return RoomExecutionPhase.pausedTime;
      }
      return RoomExecutionPhase.needsAttention;
    }
    if (driver.pendingActions.isNotEmpty ||
        driver.blocked ||
        driver.lastError != null ||
        count('indeterminate') > 0 ||
        count('deferred') > 0) {
      return RoomExecutionPhase.needsAttention;
    }
    if (!driver.memberActivityAvailable ||
        driver.working ||
        driver.memberActivity.isNotEmpty ||
        driver.counts.entries.any(
          (entry) =>
              entry.value > 0 &&
              !const [
                'queued',
                'running',
                'stopping',
                'indeterminate',
                'deferred',
                'settled',
                'failed',
                'cancelled',
              ].contains(entry.key),
        )) {
      return RoomExecutionPhase.unknown;
    }
    // A positive settled receipt, not an empty transcript/roster, is evidence
    // that this discussion has no more runnable turns.
    for (final event in presentation.events.reversed) {
      if (event.kind == 'message.user' ||
          event.isContinued ||
          event.kind == 'room.stop_requested') {
        break;
      }
      if (event.kind == 'room.activity') {
        if (event.status == 'settled') return RoomExecutionPhase.quiescent;
        break;
      }
    }
    return RoomExecutionPhase.unknown;
  }

  String label(BuildContext context) {
    final l = context.sharedL10n;
    return switch (phase) {
      RoomExecutionPhase.checking => l.ng_group_feedback_checking,
      RoomExecutionPhase.unavailable => l.ng_group_feedback_unavailable,
      RoomExecutionPhase.unknown => l.ng_bots_room_unknown,
      RoomExecutionPhase.working => l.ng_agent_status_working,
      RoomExecutionPhase.queued => l.ng_subagent_queued,
      RoomExecutionPhase.stopping => l.ng_group_feedback_stopping,
      RoomExecutionPhase.waiting => l.ng_agent_status_waiting,
      RoomExecutionPhase.needsAttention => l.ng_group_feedback_attention,
      RoomExecutionPhase.pausedRounds => l.ng_group_feedback_round_limit,
      RoomExecutionPhase.pausedMessages => l.ng_group_feedback_message_limit,
      RoomExecutionPhase.pausedTime => l.ng_group_feedback_time_limit,
      RoomExecutionPhase.pausedProvider => l.ng_group_feedback_provider_limit,
      RoomExecutionPhase.stopped => l.ng_subagent_stopped,
      RoomExecutionPhase.quiescent => l.ng_group_feedback_quiescent,
    };
  }

  String checkedLabel(BuildContext context) {
    final at = observedAt;
    if (at == null) return context.sharedL10n.ng_group_feedback_checking;
    final local = at.toLocal();
    final clock = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: true,
    );
    return context.sharedL10n.ng_group_feedback_checked(
      '$clock:${local.second.toString().padLeft(2, '0')}',
    );
  }

  String? get safeActivity {
    for (final member in presentation.activeMembers) {
      final tool = presentation.tool(member);
      if (tool.isNotEmpty) return tool;
    }
    for (final event in presentation.events.reversed) {
      if (event.kind != 'turn.tools') continue;
      final tools = event.payload['tools'];
      if (tools is! List) continue;
      for (final tool in tools.reversed.whereType<Map>()) {
        final name = RoomConversationPresentation.safeTool(tool['name']);
        if (name.isNotEmpty) return name;
      }
    }
    return null;
  }
}
