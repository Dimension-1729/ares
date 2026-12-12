import '../../core/bots/agent_activity.dart';
import '../../core/services/remote_workspace.dart';

/// Current room-run state, not project completion or a global agent's activity.
enum SidebarRoomPhase {
  unknown,
  idle,
  working,
  waiting,
  finished,
  error,
  paused,
}

SidebarRoomPhase sidebarRoomPhase(
  RoomDriverStatus? driver, {
  required bool primary,
}) {
  if (driver == null) return SidebarRoomPhase.unknown;
  if (primary) {
    final observation = driver.observation;
    return switch (observation?.status) {
      RoomObservationStatus.queued ||
      RoomObservationStatus.running ||
      RoomObservationStatus.stopping => SidebarRoomPhase.working,
      RoomObservationStatus.waitingForApproval ||
      RoomObservationStatus.blocked => SidebarRoomPhase.waiting,
      RoomObservationStatus.bounded ||
      RoomObservationStatus.stopped => SidebarRoomPhase.paused,
      RoomObservationStatus.settled when observation!.eventSeq != null =>
        driver.lastError != null
            ? SidebarRoomPhase.error
            : SidebarRoomPhase.finished,
      _ => SidebarRoomPhase.unknown,
    };
  }
  if (!driver.running || !driver.memberActivityAvailable) {
    return SidebarRoomPhase.unknown;
  }
  if (driver.hasPendingApproval ||
      driver.memberActivity.any(
        (row) => const [
          'waiting',
          'blocked',
          'awaiting_approval',
        ].contains(row.status),
      )) {
    return SidebarRoomPhase.waiting;
  }
  if (driver.working ||
      driver.memberActivity.any(
        (row) => const [
          'queued',
          'running',
          'working',
          'starting',
          'stopping',
        ].contains(row.status),
      )) {
    return SidebarRoomPhase.working;
  }
  if (driver.lastError != null) return SidebarRoomPhase.error;
  // A legacy quiet snapshot is not proof that a run finished.
  return SidebarRoomPhase.idle;
}

AgentActivity sidebarRoomActivity(SidebarRoomPhase phase) => switch (phase) {
  SidebarRoomPhase.working => AgentActivity.working,
  SidebarRoomPhase.waiting => AgentActivity.waiting,
  SidebarRoomPhase.error => AgentActivity.error,
  _ => AgentActivity.idle,
};
