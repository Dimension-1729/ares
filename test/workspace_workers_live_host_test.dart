// #451: Live workers always failed with "The gateway connection dropped" on
// a real host. The worker peer used to model an idealised host; these tests
// give it what a live Hermes reports (a runtime cwd on resume, a row with no
// or a differently spelled cwd, a Git metadata generation that moves while
// the agent works) and check every failure says what actually happened.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/workspace_workers_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';

import 'support/workspace_worker_peer.dart';

Matcher fails(WorkspaceFailure why) =>
    throwsA(isA<WorkspaceException>().having((e) => e.reason, 'reason', why));

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  late WorkerPeer peer;
  late NextGenGateway gateway;
  late WorkspacePane pane;

  setUp(() async {
    peer = await WorkerPeer.start();
    gateway = NextGenGateway(peer.connection);
    pane = gateway.workspace.pane();
  });
  tearDown(() async {
    pane.close();
    gateway.dispose();
    await peer.close();
  });

  Future<void> attach() async {
    await gateway.connected();
    await gateway.call('session.resume', {
      'session_id': 'stored-A',
      'omit_messages': true,
    });
  }

  Future<WorkspaceTarget> parent() =>
      pane.bind(gateway.workspace.route(storedSessionId: 'stored-A'));

  test('a Git metadata refresh between the fences does not fail the read '
      'or a steer', () async {
    peer.bumpGeneration = true;
    await attach();
    final workers = await (await parent()).workers();
    expect(workers.map((w) => w.id), ['first', 'second']);
    expect(await workers.last.steer('keep going'), WorkerSteerReceipt.queued);
  });

  test('a stored row with no cwd still lists the live workers', () async {
    peer
      ..infoCwd = '/srv/project'
      ..rowCwd = null;
    await attach();
    final target = await parent();
    expect(target.isCurrent, isTrue);
    expect(target.canonicalCwd, isNull);
    expect((await target.workers()).map((w) => w.id), ['first', 'second']);
  });

  test('one trailing separator is the same folder; another folder is a '
      'mismatch', () async {
    peer
      ..infoCwd = '/srv/project/'
      ..rowCwd = '/srv/project';
    await attach();
    expect((await (await parent()).workers()).map((w) => w.id), [
      'first',
      'second',
    ]);

    peer.rowCwd = '/srv/other';
    await expectLater(parent(), fails(WorkspaceFailure.mismatch));
  });

  test(
    'the row itself changing profile or folder is still a mismatch',
    () async {
      peer
        ..infoCwd = '/srv/project'
        ..rowCwd = '/srv/project';
      await attach();
      final target = await parent();
      peer.rowCwd = '/srv/elsewhere';
      await expectLater(target.workers(), fails(WorkspaceFailure.mismatch));
      peer
        ..rowCwd = '/srv/project'
        ..rowProfile = 'other';
      await expectLater(target.workers(), fails(WorkspaceFailure.mismatch));
    },
  );

  test('a Git-bound read still requires the same generation', () async {
    await attach();
    final target = await parent();
    peer.generation = 7;
    await expectLater(target.verifySession(), fails(WorkspaceFailure.mismatch));
    await target.verifySession(gitGeneration: false);
  });

  test(
    'a closed socket is reported as dropped, not as a changed chat',
    () async {
      await attach();
      final target = await parent();
      gateway.socket!.close();
      Object? error;
      try {
        target.checkCurrent();
      } catch (e) {
        error = e;
      }
      expect(error, isA<WorkspaceException>());
      expect((error! as WorkspaceException).socketGone, isTrue);
      expect(
        workspaceWorkersFailure(_en, error),
        _en.ng_the_gateway_connection_dropped_try_again,
      );
    },
  );

  test('stale, mismatch and socket-gone each have their own words', () {
    final stale = workspaceWorkersFailure(
      _en,
      const WorkspaceException(WorkspaceFailure.stale),
    );
    final mismatch = workspaceWorkersFailure(
      _en,
      const WorkspaceException(WorkspaceFailure.mismatch),
    );
    final gone = workspaceWorkersFailure(
      _en,
      const WorkspaceException(WorkspaceFailure.stale, socketGone: true),
    );
    expect(stale, _en.ng_cards_workers_stale);
    expect(mismatch, _en.ng_cards_workers_mismatch);
    expect(gone, _en.ng_the_gateway_connection_dropped_try_again);
    expect({stale, mismatch, gone}, hasLength(3));
  });
}
