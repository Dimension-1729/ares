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

const Set<String> _activeMemberTaskStatuses = {
  'queued',
  'running',
  'working',
  'starting',
  'stopping',
};

const Set<String> _blockedMemberTaskStatuses = {
  'waiting',
  'blocked',
  'awaiting_approval',
};

const Set<String> _activeKanbanTaskStatuses = {
  'triage',
  'todo',
  'scheduled',
  'ready',
  'running',
  'review',
};

bool isBlockedRoomMemberActivityStatus(String status) =>
    _blockedMemberTaskStatuses.contains(status);

bool isCurrentRoomMemberActivityStatus(String status) =>
    _activeMemberTaskStatuses.contains(status) ||
    _blockedMemberTaskStatuses.contains(status);

int roomMemberActivityPriority(String status) => switch (status) {
  'blocked' => 0,
  'awaiting_approval' || 'waiting' => 1,
  'running' || 'working' || 'starting' => 2,
  'stopping' => 3,
  'queued' => 4,
  _ => 5,
};

bool isRoomBlockedKanbanStatus(String status) => status == 'blocked';

bool isRoomActiveKanbanStatus(String status) =>
    _activeKanbanTaskStatuses.contains(status);

bool isRoomActiveOrBlockedKanbanStatus(String status) =>
    isRoomBlockedKanbanStatus(status) || isRoomActiveKanbanStatus(status);

bool _roomObservationAllowsNavigation({
  required RoomDriverStatus? driver,
  required RoomCapabilities? capabilities,
}) {
  if (driver == null ||
      capabilities?.features.contains(RoomObservationFeatures.navigation) !=
          true) {
    return false;
  }
  if (capabilities!.features.contains(RoomObservationFeatures.discussion)) {
    return const [
      RoomObservationStatus.queued,
      RoomObservationStatus.running,
      RoomObservationStatus.stopping,
      RoomObservationStatus.waitingForApproval,
      RoomObservationStatus.blocked,
    ].contains(driver.observation?.status);
  }
  return driver.running;
}

RoomMember? _uniqueLocalRoomMember(RoomSummary room, String memberId) {
  final members = room.members
      .where((row) => row.memberId == memberId)
      .toList();
  if (members.length != 1 || members.single.isPeer) return null;
  return members.single;
}

/// All current active/blocked task rows for [member], ordered so blocked and
/// running work always precedes queued siblings; idle/settled siblings are
/// excluded so they cannot mask active work.
List<RoomMemberActivity> currentRoomMemberTaskRows({
  required RoomDriverStatus? driver,
  required RoomMember member,
}) {
  if (driver == null || !driver.memberActivityAvailable) return const [];
  final rows = [
    for (final row in driver.memberActivity)
      if (row.memberId == member.memberId &&
          isCurrentRoomMemberActivityStatus(row.status))
        row,
  ];
  rows.sort(
    (a, b) => roomMemberActivityPriority(
      a.status,
    ).compareTo(roomMemberActivityPriority(b.status)),
  );
  return List.unmodifiable(rows);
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
      !_roomObservationAllowsNavigation(
        driver: driver,
        capabilities: capabilities,
      )) {
    return null;
  }
  final local = _uniqueLocalRoomMember(room, member.memberId);
  if (local == null || local.profile != member.profile) return null;
  final rows = currentRoomMemberTaskRows(driver: driver, member: local);
  // Multi-task members must expand exact task rows instead of ambiguous one-tap;
  // non-active (e.g. idle) siblings are excluded above so they cannot mask active work.
  if (rows.length != 1) return null;
  final reference = rows.single.sessionReference;
  if (reference == null || reference.profile != local.profile) return null;
  return reference;
}

/// Resolve a specific attested task row for a member (including when the
/// member owns several simultaneous tasks). Fails closed on conflicting rows
/// or generation drift.
RoomMemberSessionReference? currentRoomMemberTaskSession({
  required RoomSummary room,
  required RoomDriverStatus? driver,
  required RoomCapabilities? capabilities,
  required RoomMember member,
  required RoomMemberSessionReference reference,
}) {
  if (room.disbanded ||
      member.isPeer ||
      reference.memberId != member.memberId ||
      !_roomObservationAllowsNavigation(
        driver: driver,
        capabilities: capabilities,
      )) {
    return null;
  }
  final local = _uniqueLocalRoomMember(room, member.memberId);
  if (local == null ||
      local.profile != member.profile ||
      reference.profile != local.profile) {
    return null;
  }
  final matchingTaskRows = currentRoomMemberTaskRows(
    driver: driver,
    member: local,
  )
      .where(
        (row) =>
            row.taskId == reference.taskId ||
            row.sessionReference?.taskId == reference.taskId,
      )
      .toList();
  if (matchingTaskRows.length != 1) return null;
  final current = matchingTaskRows.single.sessionReference;
  if (current == null || current.identity != reference.identity) return null;
  return current;
}

/// Resolve the exact Core-attested direct local worker session for a
/// confirmed active/blocked room-associated Kanban card.
///
/// Never uses board `Task.session_id` (originating creator session), never
/// downgrades partial/malformed or conflicting tuples, and never guesses from
/// title, assignee alone, canonical chat, or unlinked board cards.
({RoomMember member, RoomMemberSessionReference reference})?
currentRoomKanbanTaskSession({
  required RoomSummary room,
  required RoomDriverStatus? driver,
  required RoomCapabilities? capabilities,
  required RoomKanbanReferences references,
  required String? board,
  required String taskId,
  required String status,
  required bool confirmed,
  required bool archived,
  required String? assignee,
}) {
  if (room.disbanded ||
      board == null ||
      !confirmed ||
      archived ||
      !isRoomActiveOrBlockedKanbanStatus(status) ||
      capabilities?.features.contains(RoomObservationFeatures.kanban) != true ||
      capabilities?.features.contains(RoomObservationFeatures.navigation) !=
          true ||
      references.status != RoomKanbanReferenceStatus.ready) {
    return null;
  }
  final linked = references.cards
      .where((ref) => ref.board == board && ref.taskId == taskId)
      .toList();
  if (linked.length != 1) return null;

  final entry = linked.single;
  if (entry.sessionStatus != RoomKanbanSessionStatus.attested) return null;
  final direct = entry.sessionReference;
  if (direct == null || direct.taskId != taskId) return null;
  final local = _uniqueLocalRoomMember(room, direct.memberId);
  if (local == null || local.profile != direct.profile) return null;
  if (assignee != null && assignee.isNotEmpty && assignee != direct.profile) {
    return null;
  }
  // Fail closed if live member_activity contradicts the same member and card
  // task with a different generation or session identity.
  if (driver != null && driver.memberActivityAvailable) {
    for (final row in driver.memberActivity) {
      if (!isCurrentRoomMemberActivityStatus(row.status)) continue;
      if (row.memberId != direct.memberId || row.taskId != direct.taskId) {
        continue;
      }
      if (row.executionGeneration != null &&
          row.executionGeneration != direct.executionGeneration) {
        return null;
      }
      final activityRef = row.sessionReference;
      if (activityRef != null && activityRef.identity != direct.identity) {
        return null;
      }
    }
  }
  return (member: local, reference: direct);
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

enum RoomKanbanSessionStatus {
  /// Valid legacy `{board, task_id}` reference with no worker tuple present.
  absent,

  /// Complete, valid, unambiguous Core-attested direct worker tuple.
  attested,

  /// Explicit optional worker tuple fields were present, but partial/malformed.
  malformed,

  /// Duplicate `(board, task_id)` rows disagreed on worker session/generation.
  conflicting,
}

final class RoomKanbanReference {
  const RoomKanbanReference({
    required this.board,
    required this.taskId,
    this.sessionReference,
    RoomKanbanSessionStatus? sessionStatus,
  }) : sessionStatus =
           sessionStatus ??
           (sessionReference != null
               ? RoomKanbanSessionStatus.attested
               : RoomKanbanSessionStatus.absent);
  final String board;
  final String taskId;
  final RoomMemberSessionReference? sessionReference;
  final RoomKanbanSessionStatus sessionStatus;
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

  static const _optionalWorkerTupleKeys = [
    'member_id',
    'execution_generation',
    'session_id',
    'session_profile',
  ];

  static RoomKanbanReferences parse(Map raw) {
    if (!raw.containsKey('kanban_tasks')) return const RoomKanbanReferences();
    final value = raw['kanban_tasks'];
    if (value is! List || value.length > maxReferences) {
      return const RoomKanbanReferences(
        status: RoomKanbanReferenceStatus.failed,
      );
    }
    final references = <RoomKanbanReference>[];
    final indexByKey = <(String, String), int>{};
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
      final hasTupleField = _optionalWorkerTupleKeys.any(row.containsKey);
      late final RoomKanbanSessionStatus rowStatus;
      RoomMemberSessionReference? rowRef;
      if (!hasTupleField) {
        rowStatus = RoomKanbanSessionStatus.absent;
      } else {
        final directRef = RoomMemberSessionReference.parse(row);
        if (directRef != null && directRef.taskId == id) {
          rowStatus = RoomKanbanSessionStatus.attested;
          rowRef = directRef;
        } else {
          rowStatus = RoomKanbanSessionStatus.malformed;
        }
      }
      final key = (board, id);
      final existingIndex = indexByKey[key];
      if (existingIndex == null) {
        indexByKey[key] = references.length;
        references.add(
          RoomKanbanReference(
            board: board,
            taskId: id,
            sessionReference: rowRef,
            sessionStatus: rowStatus,
          ),
        );
      } else {
        final existing = references[existingIndex];
        final identicalAbsent =
            existing.sessionStatus == RoomKanbanSessionStatus.absent &&
            rowStatus == RoomKanbanSessionStatus.absent;
        final identicalAttested =
            existing.sessionStatus == RoomKanbanSessionStatus.attested &&
            rowStatus == RoomKanbanSessionStatus.attested &&
            existing.sessionReference!.identity == rowRef!.identity;
        final identicalMalformed =
            existing.sessionStatus == RoomKanbanSessionStatus.malformed &&
            rowStatus == RoomKanbanSessionStatus.malformed;
        if (!identicalAbsent && !identicalAttested && !identicalMalformed) {
          references[existingIndex] = RoomKanbanReference(
            board: board,
            taskId: id,
            sessionReference: null,
            sessionStatus: RoomKanbanSessionStatus.conflicting,
          );
        }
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
