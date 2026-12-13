import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../nextgen/theme/nextgen_theme.dart';
import '../bots/agent_activity.dart';
import '../bots/bot_face_builder.dart';
import '../bots/pantheon.dart';
import '../l10n/l10n.dart';
import '../services/remote_workspace.dart';
import 'room_message_body.dart';

/// Public room messages/activity only. Never renders raw task arguments,
/// results, exception bodies, hidden reasoning or another chat's activity.
class RoomConversationPresentation {
  RoomConversationPresentation({
    required this.room,
    required this.driver,
    required this.events,
    required this.roster,
    required this.avatars,
    required this.looks,
    required this.fresh,
    this.authoritativeObservation = false,
  });

  final RoomSummary room;
  final RoomDriverStatus? driver;
  final List<RoomLogEvent> events;
  final List<BotRosterProfile> roster;
  final Map<String, Uint8List> avatars;
  final Map<String, PantheonLook> looks;
  final bool fresh;
  final bool authoritativeObservation;

  RoomMember? memberFor(RoomLogEvent event) {
    final id = event.payload['member_id'];
    for (final member in room.members) {
      if (member.memberId == id || member.memberId == event.actor) {
        return member;
      }
    }
    // A peer's bare profile is not the identity of a local agent of that name.
    if (event.actorConnectionId.isEmpty) {
      for (final member in room.members) {
        if (!member.isPeer &&
            ((event.actorProfile.isNotEmpty &&
                    member.profile == event.actorProfile) ||
                (event.actorKind.isEmpty && member.profile == event.actor))) {
          return member;
        }
      }
    }
    return null;
  }

  AgentActivity activity(RoomMember member) {
    if (!activityKnown) return AgentActivity.idle;
    if (driver!.pendingActions.any(
      (a) =>
          a.memberId == member.memberId &&
          const ['approval', 'question'].contains(a.kind),
    )) {
      return AgentActivity.waiting;
    }
    // A member may own multiple task rows. An older idle row must not mask
    // another current task, and task ordering must not change the visible agent.
    final rows = driver!.memberActivity
        .where((row) => row.memberId == member.memberId)
        .toList();
    if (rows.any(
      (row) => const [
        'waiting',
        'blocked',
        'awaiting_approval',
      ].contains(row.status),
    )) {
      return AgentActivity.waiting;
    }
    if (rows.any(
      (row) => const [
        'queued',
        'running',
        'working',
        'starting',
        'stopping',
      ].contains(row.status),
    )) {
      return AgentActivity.working;
    }
    if (rows.any((row) => const ['failed', 'error'].contains(row.status))) {
      return AgentActivity.error;
    }
    if (rows.isNotEmpty) return AgentActivity.idle;
    for (final event in events.reversed) {
      if (memberFor(event)?.memberId != member.memberId) continue;
      if (event.kind == 'turn.failed') return AgentActivity.error;
      if (event.kind == 'message.member' ||
          event.kind == 'turn.settled' ||
          event.kind == 'turn.cancelled') {
        break;
      }
    }
    return AgentActivity.idle;
  }

  bool get activityKnown {
    final status = driver;
    if (!fresh || status == null || !status.memberActivityAvailable) {
      return false;
    }
    if (!authoritativeObservation) return status.running;
    return const [
      RoomObservationStatus.queued,
      RoomObservationStatus.running,
      RoomObservationStatus.stopping,
      RoomObservationStatus.waitingForApproval,
      RoomObservationStatus.blocked,
    ].contains(status.observation?.status);
  }

  List<RoomMember> get activeMembers => activityKnown
      ? room.members
            .where(
              (member) =>
                  activity(member) == AgentActivity.working ||
                  activity(member) == AgentActivity.waiting,
            )
            .toList()
      : const [];

  static String safeTool(Object? value) =>
      value is String &&
          RegExp(r'^[A-Za-z_][A-Za-z0-9_.:-]{0,95}$').hasMatch(value)
      ? value
      : '';

  String tool(RoomMember member) {
    if (!activityKnown) return '';
    final tools = driver!.memberActivity
        .where(
          (row) =>
              row.memberId == member.memberId &&
              const [
                'queued',
                'running',
                'working',
                'starting',
                'stopping',
                'waiting',
                'blocked',
                'awaiting_approval',
              ].contains(row.status),
        )
        .map((row) => safeTool(row.tool))
        .where((tool) => tool.isNotEmpty)
        .toSet();
    return tools.join(' · ');
  }

  List<RoomMemberActivity> activeTasksFor(RoomMember member) => activityKnown
      ? currentRoomMemberTaskRows(driver: driver, member: member)
      : const [];

  String taskStatusLabel(BuildContext context, String rawStatus) {
    final l = context.sharedL10n;
    return switch (rawStatus) {
      'blocked' => l.ng_kanban_status_blocked,
      'waiting' || 'awaiting_approval' => l.ng_agent_status_waiting,
      'running' || 'working' || 'starting' => l.ng_agent_status_working,
      'stopping' => l.ng_group_feedback_stopping,
      'queued' => l.ng_subagent_queued,
      _ => l.ng_bots_room_unknown,
    };
  }

  Color taskStatusColor(BuildContext context, String rawStatus) {
    final c = NgColors.of(context);
    return switch (rawStatus) {
      'blocked' => c.danger,
      'waiting' || 'awaiting_approval' => c.warning,
      'running' ||
      'working' ||
      'starting' ||
      'stopping' ||
      'queued' => c.success,
      _ => c.text3,
    };
  }

  String status(BuildContext context, RoomMember member) {
    if (fresh &&
        authoritativeObservation &&
        const [
          RoomObservationStatus.settled,
          RoomObservationStatus.stopped,
        ].contains(driver?.observation?.status)) {
      return driver!.observation!.status == RoomObservationStatus.stopped
          ? context.sharedL10n.ng_subagent_stopped
          : context.sharedL10n.ng_bots_room_idle;
    }
    if (!activityKnown) {
      return context.sharedL10n.ng_bots_room_unknown;
    }
    final rows = driver!.memberActivity
        .where((row) => row.memberId == member.memberId)
        .toList();
    if (activity(member) == AgentActivity.working) {
      if (rows.any(
        (row) => const ['running', 'working', 'starting'].contains(row.status),
      )) {
        return context.sharedL10n.ng_agent_status_working;
      }
      if (rows.any((row) => row.status == 'stopping')) {
        return context.sharedL10n.ng_group_feedback_stopping;
      }
      if (rows.any((row) => row.status == 'queued')) {
        return context.sharedL10n.ng_subagent_queued;
      }
    }
    if (activity(member) == AgentActivity.waiting) {
      final hasPendingApproval = driver!.pendingActions.any(
        (a) =>
            a.memberId == member.memberId &&
            const ['approval', 'question'].contains(a.kind),
      );
      if (!hasPendingApproval &&
          rows.any((row) => row.status == 'blocked') &&
          !rows.any(
            (row) => const ['waiting', 'awaiting_approval'].contains(row.status),
          )) {
        return context.sharedL10n.ng_kanban_status_blocked;
      }
    }
    return switch (activity(member)) {
      AgentActivity.working => context.sharedL10n.ng_agent_status_working,
      AgentActivity.waiting => context.sharedL10n.ng_agent_status_waiting,
      AgentActivity.error => context.sharedL10n.ng_agent_status_error,
      AgentActivity.idle => context.sharedL10n.ng_bots_room_idle,
    };
  }

  Color colour(BuildContext context, RoomMember member) {
    final c = NgColors.of(context);
    return switch (activity(member)) {
      AgentActivity.working => c.success,
      AgentActivity.waiting => c.warning,
      AgentActivity.error => c.danger,
      AgentActivity.idle => c.text3,
    };
  }

  Widget face(BuildContext context, RoomMember member, {double size = 36}) {
    BotRosterProfile? bot;
    if (!member.isPeer) {
      for (final value in roster) {
        if (value.name == member.profile) {
          bot = value;
          break;
        }
      }
    }
    final picture = member.isPeer ? null : avatars[member.profile];
    final look = bot == null
        ? PantheonLook(
            god: defaultPantheonGod(member.profile, title: member.title).id,
          )
        : botPantheonLook(bot, looks);
    final image = bot != null && botShowsPicture(bot, picture) ? picture : null;
    final label = '${member.title} · ${status(context, member)}';
    // Static rings on transcript avatars avoid hundreds of animation tickers
    // for a single working agent. Status is room-scoped, not a global session.
    return Semantics(
      label: label,
      child: Container(
        key: ValueKey('room-agent-avatar-${member.memberId}'),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: colour(context, member), width: 2),
        ),
        child: image != null
            ? ClipOval(
                child: Image.memory(
                  image,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              )
            : PantheonMedallion(
                god: pantheonGod(look.god) ?? pantheonGods.first,
                tone: look.tone,
                size: size,
              ),
      ),
    );
  }
}

class RoomAgentActivityStrip extends StatelessWidget {
  const RoomAgentActivityStrip({super.key, required this.presentation});
  final RoomConversationPresentation presentation;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return Material(
      color: c.surface2,
      child: SingleChildScrollView(
        key: const Key('room-live-agent-strip'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final member in presentation.room.members)
              Padding(
                key: ValueKey('room-live-agent-${member.memberId}'),
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: SizedBox(
                  width: 170,
                  child: Row(
                    children: [
                      presentation.face(context, member, size: 30),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.label.copyWith(color: c.text),
                            ),
                            Text(
                              [
                                presentation.status(context, member),
                                if (presentation.tool(member).isNotEmpty)
                                  presentation.tool(member),
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: NgType.caption.copyWith(
                                color: presentation.colour(context, member),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class RoomConversationEvent extends StatelessWidget {
  const RoomConversationEvent({
    super.key,
    required this.event,
    required this.presentation,
  });
  final RoomLogEvent event;
  final RoomConversationPresentation presentation;

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final c = NgColors.of(context);
    final member = presentation.memberFor(event);
    final user = event.kind == 'message.user';
    final message = user || event.kind == 'message.member';
    final name = user
        ? l.ng_release_signed_in_you
        : member?.title ??
              (event.actorDisplayName.isNotEmpty
                  ? event.actorDisplayName
                  : event.actorProfile.isNotEmpty
                  ? event.actorProfile
                  : l.activity);
    final timestamp = event.createdAt;
    final time =
        timestamp == null ||
            !timestamp.isFinite ||
            timestamp.abs() > 8640000000000
        ? ''
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(
              DateTime.fromMillisecondsSinceEpoch(
                (timestamp * 1000).round(),
              ).toLocal(),
            ),
          );
    final tools = event.kind == 'turn.tools' && event.payload['tools'] is List
        ? (event.payload['tools'] as List)
              .whereType<Map>()
              .take(32)
              .where(
                (row) => RoomConversationPresentation.safeTool(
                  row['name'],
                ).isNotEmpty,
              )
              .toList()
        : const <Map>[];
    final activityLabel = switch (event.kind) {
      'turn.failed' => context.sharedL10n.ng_agent_status_error,
      'turn.started' => context.sharedL10n.ng_agent_status_working,
      'turn.settled' || 'turn.cancelled' => l.ng_bots_room_idle,
      'turn.tools' => l.tool_activity,
      'authority.lost' => l.ng_h1xm_room_authority_lost,
      'authority.claimed' => l.ng_h1xm_room_authority_claimed,
      'room.stop_requested' => l.ng_bots_stop_room,
      _ => l.activity,
    };
    return Padding(
      key: ValueKey('room-conversation-event-${event.seq}'),
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (user) const Spacer(flex: 1),
          if (!user) ...[
            if (member != null)
              presentation.face(context, member)
            else
              CircleAvatar(
                radius: 20,
                backgroundColor: c.surface3,
                child: Icon(
                  message ? Icons.smart_toy_outlined : Icons.info_outline,
                  color: c.text2,
                  size: 20,
                ),
              ),
            const SizedBox(width: 9),
          ],
          Expanded(
            flex: 7,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: user ? c.accent.withValues(alpha: .12) : c.surface2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.stroke),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(name, style: NgType.label.copyWith(color: c.text)),
                      if (member != null)
                        Text(
                          presentation.status(context, member),
                          style: NgType.caption.copyWith(
                            color: presentation.colour(context, member),
                          ),
                        ),
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: NgType.caption.copyWith(color: c.text3),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  if (message && event.text.isNotEmpty)
                    RoomMessageBody(
                      key: ValueKey(('room-public-message', event.eventId)),
                      text: event.text,
                    )
                  else
                    Text(
                      activityLabel,
                      style: NgType.bodySmall.copyWith(color: c.text2),
                    ),
                  for (final tool in tools)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            tool['status'] == 'error'
                                ? Icons.error_outline
                                : Icons.check_circle_outline,
                            size: 16,
                            color: tool['status'] == 'error'
                                ? c.danger
                                : c.success,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              RoomConversationPresentation.safeTool(
                                tool['name'],
                              ),
                              style: NgType.caption.copyWith(color: c.text2),
                            ),
                          ),
                          if (tool['duration_s'] is num &&
                              (tool['duration_s'] as num).isFinite &&
                              (tool['duration_s'] as num) >= 0)
                            Text(
                              '${(tool['duration_s'] as num).toStringAsFixed(1)}s',
                              style: NgType.caption.copyWith(color: c.text3),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (user) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 18,
              backgroundColor: c.surface3,
              child: Icon(Icons.person_outline, size: 20, color: c.text2),
            ),
          ],
          if (!user) const Spacer(flex: 1),
        ],
      ),
    );
  }
}
