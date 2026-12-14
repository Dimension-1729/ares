import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/nextgen/data/sidebar_room_status.dart';

import 'support/room_contract_fixture.dart';

void main() {
  RoomDriverStatus? driver(Map<String, dynamic> wire) =>
      RoomReadResult.fromJson(wire).driverStatus;

  test(
    'captured native run maps to working and captured settlement to finished',
    () {
      final fixture = RoomContractFixture();
      expect(
        sidebarRoomPhase(driver(fixture.active), primary: true),
        SidebarRoomPhase.working,
      );
      expect(
        sidebarRoomPhase(driver(fixture.settled), primary: true),
        SidebarRoomPhase.finished,
      );
    },
  );

  test('missing primary observation never falls back to legacy activity', () {
    final wire = RoomContractFixture().active;
    (wire['driver_status'] as Map).remove('observation');
    expect(
      sidebarRoomPhase(driver(wire), primary: true),
      SidebarRoomPhase.unknown,
    );
    expect(
      sidebarRoomPhase(driver(wire), primary: false),
      SidebarRoomPhase.working,
    );
    expect(sidebarRoomPhase(null, primary: false), SidebarRoomPhase.unknown);
  });

  test(
    'a terminal observation without a committed sequence cannot turn green',
    () {
      for (final seq in [null, 0, -1, '5']) {
        final wire = RoomContractFixture().settled;
        ((wire['driver_status'] as Map)['observation'] as Map)['event_seq'] =
            seq;
        expect(
          sidebarRoomPhase(driver(wire), primary: true),
          SidebarRoomPhase.unknown,
        );
      }
    },
  );

  test('waiting and bounded/stopped are not successful completion', () {
    for (final entry in {
      'waiting_for_approval': SidebarRoomPhase.waiting,
      'blocked': SidebarRoomPhase.waiting,
      'bounded': SidebarRoomPhase.paused,
      'stopped': SidebarRoomPhase.paused,
      'unknown': SidebarRoomPhase.unknown,
    }.entries) {
      final wire = RoomContractFixture().settled;
      ((wire['driver_status'] as Map)['observation'] as Map)['status'] =
          entry.key;
      expect(sidebarRoomPhase(driver(wire), primary: true), entry.value);
    }
  });

  test('legacy quiet state is idle, never a proof of completion', () {
    final wire = RoomContractFixture().active;
    final status = wire['driver_status'] as Map;
    status['member_activity'] = [];
    status['working'] = false;
    expect(
      sidebarRoomPhase(driver(wire), primary: false),
      SidebarRoomPhase.idle,
    );
    status.remove('member_activity');
    expect(
      sidebarRoomPhase(driver(wire), primary: false),
      SidebarRoomPhase.unknown,
    );
  });

  test(
    'task row order cannot hide active members or their current safe tools',
    () {
      final fixture = RoomContractFixture();
      for (final reverse in [false, true]) {
        final wire = fixture.active;
        final rows = [
          {...fixture.row, 'status': 'idle', 'tool': 'old_private_command'},
          {...fixture.row, 'tool': 'terminal'},
          {'member_id': 'two', 'status': 'queued'},
        ];
        (wire['driver_status'] as Map)['member_activity'] = reverse
            ? rows.reversed.toList()
            : rows;
        final read = RoomReadResult.fromJson(wire);
        final view = RoomConversationPresentation(
          room: read.room,
          driver: read.driverStatus,
          events: const [],
          roster: const [],
          avatars: const {},
          looks: const {},
          fresh: true,
          authoritativeObservation: true,
        );
        expect(view.activeMembers.map((member) => member.memberId).toSet(), {
          'one',
          'two',
        });
        final first = read.room.members.firstWhere(
          (member) => member.memberId == 'one',
        );
        expect(view.activity(first), AgentActivity.working);
        expect(view.tool(first), 'terminal');
      }
    },
  );
}
