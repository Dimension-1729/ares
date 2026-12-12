part of 'remote_workspace.dart';

/// Ready-service capabilities from core 2a125e4b. Presence of unadvertised
/// fields never grants navigation or task provenance authority.
abstract final class RoomObservationFeatures {
  static const navigation = 'member_session_navigation_v1';
  static const kanban = 'room_kanban_provenance_v1';
  static const discussion = 'discussion_observation_v1';
}

String? _roomReferenceToken(Object? value, {int max = 256}) =>
    value is String &&
        value.isNotEmpty &&
        value.length <= max &&
        RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.:-]*$').hasMatch(value)
    ? value
    : null;

/// All four coordinates are atomic. A newly decoded row with missing/bad
/// fields has no reference; no previous session is merged into a new attempt.
final class RoomMemberSessionReference {
  const RoomMemberSessionReference({
    required this.memberId,
    required this.taskId,
    required this.executionGeneration,
    required this.sessionId,
    required this.profile,
  });
  final String memberId;
  final String taskId;
  final int executionGeneration;
  final String sessionId;
  final String profile;

  (String, String, int, String, String) get identity =>
      (memberId, taskId, executionGeneration, sessionId, profile);

  static RoomMemberSessionReference? parse(Map raw) {
    final member = _roomReferenceToken(raw['member_id']);
    final task = _roomReferenceToken(raw['task_id'], max: 512);
    final session = _roomReferenceToken(raw['session_id']);
    final profile = raw['session_profile'];
    final generation = raw['execution_generation'];
    if (member == null ||
        task == null ||
        session == null ||
        profile is! String ||
        profile.length > 128 ||
        !RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.-]*$').hasMatch(profile) ||
        generation is! int ||
        generation < 1) {
      return null;
    }
    return RoomMemberSessionReference(
      memberId: member,
      taskId: task,
      executionGeneration: generation,
      sessionId: session,
      profile: profile,
    );
  }
}

/// Resolve only an unambiguous current local member/attempt reference. The
/// ordinary session-read RPC still decides whether this viewer may attach.
RoomMemberSessionReference? currentRoomMemberSession({
  required RoomSummary room,
  required RoomDriverStatus? driver,
  required RoomCapabilities? capabilities,
  required RoomMember member,
}) {
  if (room.disbanded ||
      member.isPeer ||
      driver == null ||
      capabilities?.features.contains(RoomObservationFeatures.navigation) !=
          true) {
    return null;
  }
  final members = room.members
      .where((row) => row.memberId == member.memberId)
      .toList();
  if (members.length != 1 ||
      members.single.isPeer ||
      members.single.profile != member.profile) {
    return null;
  }
  if (capabilities!.features.contains(RoomObservationFeatures.discussion)) {
    if (!const [
      RoomObservationStatus.queued,
      RoomObservationStatus.running,
      RoomObservationStatus.stopping,
      RoomObservationStatus.waitingForApproval,
      RoomObservationStatus.blocked,
    ].contains(driver.observation?.status)) {
      return null;
    }
  } else if (!driver.running) {
    return null;
  }
  final rows = driver.memberActivity
      .where((row) => row.memberId == member.memberId)
      .toList();
  if (rows.length != 1 ||
      !const ['queued', 'running', 'stopping'].contains(rows.single.status)) {
    return null;
  }
  final reference = rows.single.sessionReference;
  if (reference == null || reference.profile != members.single.profile) {
    return null;
  }
  return reference;
}

enum RoomObservationStatus {
  queued,
  running,
  stopping,
  waitingForApproval,
  blocked,
  settled,
  bounded,
  stopped,
  unknown,
}

final class RoomDiscussionObservation {
  const RoomDiscussionObservation({
    required this.status,
    this.reasonCode,
    this.eventSeq,
  });
  final RoomObservationStatus status;
  final String? reasonCode;
  final int? eventSeq;

  static RoomDiscussionObservation? parse(Object? raw) {
    if (raw is! Map) return null;
    final status = switch (raw['status']) {
      'queued' => RoomObservationStatus.queued,
      'running' => RoomObservationStatus.running,
      'stopping' => RoomObservationStatus.stopping,
      'waiting_for_approval' => RoomObservationStatus.waitingForApproval,
      'blocked' => RoomObservationStatus.blocked,
      'settled' => RoomObservationStatus.settled,
      'bounded' => RoomObservationStatus.bounded,
      'stopped' => RoomObservationStatus.stopped,
      _ => RoomObservationStatus.unknown,
    };
    final seq = raw['event_seq'];
    final eventSeq = seq is int && seq > 0 ? seq : null;
    if (const [
          RoomObservationStatus.settled,
          RoomObservationStatus.bounded,
          RoomObservationStatus.stopped,
        ].contains(status) &&
        eventSeq == null) {
      return const RoomDiscussionObservation(
        status: RoomObservationStatus.unknown,
      );
    }
    final reason = raw['reason_code'];
    return RoomDiscussionObservation(
      status: status,
      eventSeq: eventSeq,
      reasonCode:
          const [
            'silent_round',
            'max_rounds',
            'max_messages',
            'manual_stop',
            'member_recovery_required',
          ].contains(reason)
          ? reason as String
          : null,
    );
  }
}

enum RoomKanbanReferenceStatus { unsupported, failed, ready }

final class RoomKanbanReference {
  const RoomKanbanReference({required this.board, required this.taskId});
  final String board;
  final String taskId;
  (String, String) get identity => (board, taskId);
}

final class RoomKanbanReferences {
  const RoomKanbanReferences({
    this.status = RoomKanbanReferenceStatus.unsupported,
    this.cards = const [],
  });
  final RoomKanbanReferenceStatus status;
  final List<RoomKanbanReference> cards;
  // Match the existing dock's bounded entry budget; never silently truncate.
  static const maxReferences = 200;

  static RoomKanbanReferences parse(Map raw) {
    if (!raw.containsKey('kanban_tasks')) return const RoomKanbanReferences();
    final value = raw['kanban_tasks'];
    if (value is! List || value.length > maxReferences) {
      return const RoomKanbanReferences(
        status: RoomKanbanReferenceStatus.failed,
      );
    }
    final references = <RoomKanbanReference>[];
    final seen = <(String, String)>{};
    for (final row in value) {
      if (row is! Map) {
        return const RoomKanbanReferences(
          status: RoomKanbanReferenceStatus.failed,
        );
      }
      final board = row['board'];
      final id = _roomReferenceToken(row['task_id'], max: 128);
      if (board is! String ||
          !RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(board) ||
          id == null ||
          !RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$').hasMatch(id)) {
        return const RoomKanbanReferences(
          status: RoomKanbanReferenceStatus.failed,
        );
      }
      if (seen.add((board, id))) {
        references.add(RoomKanbanReference(board: board, taskId: id));
      }
    }
    return RoomKanbanReferences(
      status: RoomKanbanReferenceStatus.ready,
      cards: List.unmodifiable(references),
    );
  }
}

final class RoomSessionReadReceipt {
  const RoomSessionReadReceipt({
    required this.sessionId,
    required this.profile,
    required this.title,
  });
  final String sessionId;
  final String profile;
  final String title;
}
