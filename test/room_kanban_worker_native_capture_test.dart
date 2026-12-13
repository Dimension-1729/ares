// Parser/resolver boundary over unmodified native producer captures. These are
// not synthetic successful wire payloads and do not claim an on-device live test.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';

import 'support/room_contract_fixture.dart';

const _root = 'test/fixtures/native_kanban_worker_links';
const _hashes = {
  'card_direct_tuple.json':
      'fc7bf437b9eea3b2546e2b921852ec48c6e1c147bb53f469f600b47cd597b666',
  'two_plus_simultaneous_workers.json':
      '8b41604d9469bb2ac1e5dd681e3d5383b206e67348bd4783405d19e9359d8c61',
  'blocked_after_settle.json':
      '7010705b7fd2fd6817e25a1a5d12ab4610f3f604c445114e326e09d050c4c040',
  'reattempt_new_generation.json':
      'f124f7306dabc92f794ab36380573122c407a75d56f89b7e32104b11022d2f16',
  'session_resume_worker.json':
      'f52c0febda11e42224f73783e1f280b951d529ccf60fff4847297c7e459a9fe8',
};

Map<String, dynamic> _load(String name) => Map<String, dynamic>.from(
  jsonDecode(File('$_root/$name').readAsStringSync()) as Map,
);

// Independently captured production capabilities; identity is not used here.
// Pointer, account and owner fencing is covered by the public-screen tests.
RoomCapabilities get _caps =>
    RoomCapabilities.fromJson(RoomContractFixture().capabilities);

({RoomMember member, RoomMemberSessionReference reference})? _resolve(
  Map<String, dynamic> snapshot,
  RoomKanbanReference card, {
  String status = 'running',
}) => currentRoomKanbanTaskSession(
  room: RoomSummary.fromJson(snapshot['room'] as Map),
  driver: RoomDriverStatus.fromJson(snapshot['driver_status'] as Map),
  capabilities: _caps,
  references: RoomKanbanReferences.parse(snapshot),
  board: card.board,
  taskId: card.taskId,
  status: status,
  confirmed: true,
  archived: false,
  assignee: card.sessionReference?.profile,
);

void main() {
  test('all five native captures retain their producer SHA-256', () {
    for (final item in _hashes.entries) {
      expect(
        sha256.convert(File('$_root/${item.key}').readAsBytesSync()).toString(),
        item.value,
        reason: item.key,
      );
    }
  });

  test('native same-profile worker matches canonical resume, not creator', () {
    final state = _load('card_direct_tuple.json');
    final refs = RoomKanbanReferences.parse(state);
    final linked = refs.cards.singleWhere((c) => c.sessionReference != null);
    final resolved = _resolve(state, linked)!;
    final resumed = _load('session_resume_worker.json');
    expect(resolved.reference.sessionId, resumed['stored_session_id']);
    expect(
      resolved.reference.profile,
      (resumed['info'] as Map)['profile_name'],
    );
    expect(resolved.reference.taskId, linked.taskId);
    for (final unstarted in refs.cards.where(
      (c) => c.sessionReference == null,
    )) {
      expect(_resolve(state, unstarted, status: 'ready'), isNull);
    }
  });

  test('native multiplex snapshot preserves three distinct actual workers', () {
    final state = _load('two_plus_simultaneous_workers.json');
    final refs = RoomKanbanReferences.parse(state);
    final linked = refs.cards.where((c) => c.sessionReference != null).toList();
    expect(linked, hasLength(3));
    expect(
      linked.map((c) => _resolve(state, c)!.reference.sessionId).toSet(),
      hasLength(3),
    );
    final activity = RoomDriverStatus.fromJson(state['driver_status'] as Map);
    final workers = activity.memberActivity
        .where((row) => linked.any((c) => c.taskId == row.taskId))
        .toList();
    expect(workers, hasLength(3));
    expect(
      workers.map((row) => row.sessionReference!.identity).toSet(),
      hasLength(3),
    );
  });

  test(
    'native retained blocked worker is navigable with no active discussion turn',
    () {
      final state = _load('blocked_after_settle.json');
      final activity = RoomDriverStatus.fromJson(state['driver_status'] as Map);
      expect(activity.memberActivity, isEmpty);
      final linked = RoomKanbanReferences.parse(
        state,
      ).cards.singleWhere((c) => c.sessionReference != null);
      expect(
        _resolve(state, linked, status: 'blocked')?.reference.identity,
        linked.sessionReference!.identity,
      );
    },
  );

  test(
    'native reattempt retires the old worker generation and canonical session',
    () {
      final old = _load('card_direct_tuple.json');
      final next = _load('reattempt_new_generation.json');
      final before = RoomKanbanReferences.parse(
        old,
      ).cards.singleWhere((c) => c.sessionReference != null);
      final after = RoomKanbanReferences.parse(
        next,
      ).cards.singleWhere((c) => c.sessionReference != null);
      expect(after.identity, before.identity);
      expect(
        after.sessionReference!.executionGeneration,
        greaterThan(before.sessionReference!.executionGeneration),
      );
      expect(
        after.sessionReference!.sessionId,
        isNot(before.sessionReference!.sessionId),
      );
      expect(
        _resolve(next, after)!.reference.identity,
        after.sessionReference!.identity,
      );
      // Pointer resolution always returns the current native reference, never the
      // row captured before the real worker reattempt.
      expect(
        _resolve(next, before)!.reference.identity,
        isNot(before.sessionReference!.identity),
      );
    },
  );
}
