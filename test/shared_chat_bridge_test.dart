import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/agent_activity_feed.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/shared_chat_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/shared_chat_bridge_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    AgentActivityBoard.instance.reset();
  });
  tearDown(() {
    HttpOverrides.global = previous;
    HermesSignInVault.resetForTesting();
    AgentActivityBoard.instance.reset();
  });

  test(
    'typed native DTOs parse all captured e71 wire frames, including waiting_source and terminal receipts',
    () {
      expect(
        bridgeWire['core_commit'],
        'e71e564eb4db842e6bd6555649115b3cea978be8',
      );
      expect(bridgeWire['target_model_requests'], 1);
      final disabled = NgBridgeDescription.fromJson(
        bridgeResult('chat.bridge.describe')['value'],
      );
      expect(disabled.supportsShared, isTrue);
      expect(disabled.enabled, isFalse);
      final enabled = NgBridgeDescription.fromJson(
        bridgeResult('chat.bridge.describe', occurrence: 1)['value'],
      );
      expect(enabled.settings.targets, ['ops']);
      final queued = NgBridgePage.fromJson(
        bridgeResult('chat.bridge.stage')['value'],
        stage: true,
      ).jobs.single;
      expect(queued.phase, 'waiting_source');
      expect(queued.childSession, isNull);
      final terminal = NgBridgeJob.fromJson(
        bridgeResult('chat.bridge.get')['value']['job'],
      );
      expect(terminal.id, queued.id);
      expect(terminal.childSession, isNotNull);
      expect(terminal.snapshot!.includedRows, 3);
      expect(terminal.attachments, hasLength(2));
      expect(
        NgBridgePage.fromJson(
          bridgeResult('chat.bridge.list')['value'],
        ).jobs.single.id,
        terminal.id,
      );
    },
  );

  test(
    'closed DTOs refuse coercion, unknown fields, duplicate jobs and unsupported phases',
    () {
      final original = bridgeResult('chat.bridge.get')['value']['job'];
      for (final mutation in [
        {'revision': '6'},
        {'phase': 'probably_done'},
        {'job_id': '../not-an-id'},
        {'extra': true},
        {'revision': -1},
        {
          'snapshot': {'digest': 'fake'},
        },
      ]) {
        expect(
          () => NgBridgeJob.fromJson({...bridgeCopy(original), ...mutation}),
          throwsA(isA<NgBridgeException>()),
        );
      }
      expect(
        () => NgBridgePage.fromJson({
          'jobs': [original, original],
          'change_seq': 7,
          'next_cursor': null,
        }),
        throwsA(isA<NgBridgeException>()),
      );
    },
  );

  test(
    'native envelope is not plugin result; unsupported/refused/stale remain distinct, no retry',
    () async {
      var calls = 0;
      var owns = true;
      final client = NgSharedChatBridge(
        (method, params) async {
          calls++;
          return {'result': bridgeResult('chat.bridge.describe')};
        },
        'source',
        owns: () => owns,
      );
      await expectLater(
        client.describe(),
        throwsA(
          isA<NgBridgeException>().having(
            (e) => e.kind,
            'kind',
            NgBridgeFailure.invalid,
          ),
        ),
      );
      expect(calls, 1);
      final old = NgSharedChatBridge(
        (_, _) async => throw JsonRpcError.fromGateway('chat.bridge.describe', {
          'code': -32601,
          'message': 'unknown',
          'data': {'reason': 'unknown_method'},
        }, fallbackMessage: 'unsupported'),
        'source',
        owns: () => owns,
      );
      await expectLater(
        old.describe(),
        throwsA(
          isA<NgBridgeException>().having(
            (e) => e.kind,
            'kind',
            NgBridgeFailure.unsupported,
          ),
        ),
      );
      owns = false;
      await expectLater(
        client.describe(),
        throwsA(
          isA<NgBridgeException>().having(
            (e) => e.kind,
            'kind',
            NgBridgeFailure.stale,
          ),
        ),
      );
      expect(calls, 1);
    },
  );

  test(
    'authorised recorded image/document chunks are read and SHA-256 verified, not filename/URL grants',
    () async {
      final job = NgBridgeJob.fromJson(
        bridgeResult('chat.bridge.get')['value']['job'],
      );
      final requested = <String>[];
      final client = NgSharedChatBridge(
        (method, params) async {
          requested.add(method);
          expect(params.keys.toSet(), {
            'session_id',
            'protocol',
            'job_id',
            'attachment_id',
            'offset',
            'limit',
          });
          return bridgeCopy(
            (bridgeWire['frames'] as List).firstWhere(
              (f) =>
                  f['method'] == method &&
                  f['params']['attachment_id'] == params['attachment_id'],
            )['response']['result'],
          );
        },
        job.sourceSession,
        owns: () => true,
      );
      for (final attachment in job.attachments) {
        expect(
          await client.attachment(job.id, attachment),
          hasLength(attachment.size),
        );
      }
      expect(requested, ['chat.bridge.attachment', 'chat.bridge.attachment']);
      final wrong = NgBridgeAttachment.fromJson({
        ...bridgeCopy(
          (bridgeResult('chat.bridge.get')['value']['job']['attachments']
                  as List)
              .first,
        ),
        'sha256': '0' * 64,
      });
      await expectLater(
        client.attachment(job.id, wrong),
        throwsA(isA<NgBridgeException>()),
      );
    },
  );

  test(
    'shared send: one normal selected-model submit, stage after ACK, exact child resume, never local bot creates/submits',
    () async {
      final f = SharedBridgeFixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isTrue,
      );
      expect(f.server.calls('prompt.submit'), hasLength(1));
      final normal = f.server.calls('prompt.submit').single;
      expect(normal['session_id'], f.source);
      expect(normal['submission_id'], 'tagged');
      expect(normal['text'], contains('server-owned'));
      expect(f.chat.model, 'selected-main');
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('session.bot_chat'), isEmpty);
      final stage = f.server.calls('chat.bridge.stage').single;
      expect(stage['source_submission_id'], 'tagged');
      expect(stage['targets'], [
        {'profile_id': 'ops'},
      ]);
      expect(stage['consent'], {
        'share_history': true,
        'share_attachments': true,
        'extra_model_usage': true,
      });
      final turn = f.chat.inlineBotTurns.single;
      expect(turn.sharedJob!.id, f.completed['job_id']);
      expect(turn.session, f.child);
      expect(turn.chat!.model, 'ops-model');
      expect(turn.chat!.storedId, f.child);
      expect(f.chat.transcriptItems.whereType<NgInlineBotItem>(), hasLength(1));
      final methods = f.server.frames.map((v) => v.method).toList();
      expect(
        methods.indexOf('prompt.submit'),
        lessThan(methods.indexOf('chat.bridge.stage')),
      );
      await f.chat.reloadSharedBots();
      f.changed();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(f.chat.inlineBotTurns, hasLength(1));
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.server.calls('chat.bridge.stage'), hasLength(1));
    },
  );

  test(
    'second fresh device with empty prefs restores authoritative exact child and routes native approvals only there',
    () async {
      final f = SharedBridgeFixture()..published = true;
      await f.start();
      addTearDown(f.close);
      final first = f.chat.inlineBotTurns.single;
      expect(first.session, f.child);
      await f.closeDevice();
      SharedPreferences.setMockInitialValues({});
      await f.device();
      final restored = f.chat.inlineBotTurns.single;
      expect(restored.sharedJob!.id, f.completed['job_id']);
      expect(restored.session, f.child);
      expect(restored.chat!.storedId, f.child);
      expect(f.chat.transcriptItems, contains(restored));
      expect(f.server.calls('prompt.submit'), isEmpty);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('chat.bridge.stage'), isEmpty);
      f.server.requestApproval(f.child, 'ops-approval');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(restored.activity, AgentActivity.waiting);
      expect(f.chat.request, isNull);
      expect(
        restored.chat!.answerApproval('once', expected: restored.chat!.request),
        isTrue,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(f.server.calls('approval.respond').single['session_id'], f.child);
      expect(f.server.calls('approval.respond').single['profile'], 'ops');
      expect(f.server.calls('session.interrupt'), isEmpty);
    },
  );

  test(
    'queued source stays waiting_source without a child; hint/list reconciles one exact native child',
    () async {
      final f = SharedBridgeFixture()..waiting = true;
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isTrue,
      );
      expect(f.chat.inlineBotTurns.single.phase, 'waiting_source');
      expect(f.chat.inlineBotTurns.single.chat, isNull);
      f.waiting = false;
      f.changed();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await f.chat.reloadSharedBots();
      expect(f.chat.inlineBotTurns, hasLength(1));
      expect(f.chat.inlineBotTurns.single.session, f.child);
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.server.calls('chat.bridge.stage'), hasLength(1));
      expect(f.server.calls('session.create'), isEmpty);
    },
  );

  test(
    'unknown stage never falls back or retries; reopen reads server job rather than local child ids',
    () async {
      final f = SharedBridgeFixture()..incompatibleStage = true;
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isTrue,
      );
      expect(f.chat.inlineBotTurns.single.phase, 'held_unknown');
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.server.calls('session.create'), isEmpty);
      await f.closeDevice();
      await f.device();
      await f.chat.reloadSharedBots();
      expect(f.chat.inlineBotTurns.single.session, f.child);
      expect(f.server.calls('chat.bridge.stage'), hasLength(1));
      expect(f.server.calls('prompt.submit'), hasLength(1));
    },
  );

  test(
    'mode intent freezes before submit; a simultaneous switch cannot start legacy children for a shared intent',
    () async {
      final f = SharedBridgeFixture()..stageGate = Completer<void>();
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      final sending = f.chat.send(
        '@ops TAGGED_CURRENT_REQUEST',
        submissionId: 'tagged',
      );
      await f.gateReached.future;
      await f.chat.chooseBotTurnMode(NgBotTurnMode.legacyLocal);
      f.stageGate!.complete();
      expect(await sending, isTrue);
      expect(f.chat.botTurnMode, NgBotTurnMode.legacyLocal);
      expect(f.chat.inlineBotTurns.single.sharedMode, isTrue);
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.server.calls('session.create'), isEmpty);
    },
  );

  test(
    'old host / disabled / permission denied block explicit shared before paid source and never choose legacy silently',
    () async {
      for (final state in ['old', 'disabled', 'denied']) {
        final f = SharedBridgeFixture();
        await f.start();
        await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
        if (state == 'old') f.oldHost = true;
        if (state == 'disabled') f.enabled = false;
        if (state == 'denied') f.denied = true;
        expect(
          await f.chat.send(
            '@ops TAGGED_CURRENT_REQUEST',
            submissionId: 'tagged',
          ),
          isFalse,
          reason: state,
        );
        expect(f.chat.items.whereType<NgUserItem>().last.failure, isNotNull);
        expect(f.server.calls('prompt.submit'), isEmpty);
        expect(f.server.calls('session.create'), isEmpty);
        expect(f.chat.botTurnMode, NgBotTurnMode.serverShared);
        await f.close();
        SharedPreferences.setMockInitialValues({});
      }
    },
  );

  test(
    'native disabled describe is reachable; explicit settings verifies read-back and runtime capability; denied setup never claims enabled',
    () async {
      final f = SharedBridgeFixture()..enabled = false;
      await f.start();
      addTearDown(f.close);
      expect((await f.chat.describeSharedBots()).enabled, isFalse);
      await f.chat.configureSharedBots(['ops'], enabled: true);
      expect((await f.chat.describeSharedBots()).enabled, isTrue);
      expect(f.server.calls('chat.bridge.settings'), hasLength(1));
      expect(f.server.calls('runtime.describe'), isNotEmpty);
      f.denied = true;
      await expectLater(
        f.chat.configureSharedBots(['ops'], enabled: true),
        throwsA(isA<NgBridgeException>()),
      );
      expect(f.server.calls('prompt.submit'), isEmpty);
      expect(f.server.calls('plugins.manage'), isEmpty);
    },
  );

  test(
    'missing child/profile never creates replacement; detached anchors stay hidden',
    () async {
      final f = SharedBridgeFixture()..published = true;
      await f.start();
      addTearDown(f.close);
      await f.closeDevice();
      f.server.unknownSessions.add(f.child);
      await f.device();
      expect(f.chat.inlineBotTurns.single.chat!.error, isNotNull);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), isEmpty);
      f.chat.items.removeWhere((item) => item is NgUserItem && item.rowId == 3);
      expect(f.chat.transcriptItems.whereType<NgInlineBotItem>(), isEmpty);
      await f.closeDevice();
      f.missingTarget = true;
      await f.device();
      expect(f.chat.inlineBotTurns.single.chat, isNull);
    },
  );

  test(
    'merged activity reports use roster identity and close only their source on the original account board',
    () async {
      final f = SharedBridgeFixture()..published = true;
      await f.start();
      addTearDown(f.close);
      final board = NgAgentActivityFeed.boardForConnection(
        f.gateway.connection,
      );
      final turn = f.chat.inlineBotTurns.single;
      final other = Object();
      board.reportSource(
        'ops',
        source: other,
        running: true,
        waiting: false,
        failed: false,
      );
      f.server.requestApproval(f.child, 'board-approval');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(board.of('ops', const []), AgentActivity.waiting);
      expect(board.of(turn.key, const []), AgentActivity.idle);
      f.chat.dispose();
      await f.chat.inlineBotShutdown;
      expect(board.of('ops', const []), AgentActivity.working);
      final barrier = ConnectionMutationBarrier.begin([
        f.gateway.connection.id,
      ]);
      expect(
        NgAgentActivityFeed.boardForConnection(f.gateway.connection),
        isNot(same(board)),
      );
      expect(
        NgAgentActivityFeed.boardForConnection(
          f.gateway.connection,
        ).of('ops', const []),
        AgentActivity.idle,
      );
      barrier.release();
      board.closeSource('ops', source: other);
    },
  );

  test(
    'source focus fences approval after hide; delayed list cannot attach after account/connection barrier',
    () async {
      final f = SharedBridgeFixture()..published = true;
      await f.start();
      addTearDown(f.close);
      final turn = f.chat.inlineBotTurns.single;
      f.server.requestApproval(f.child, 'ops-hidden');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      f.chat.setSharedBotsVisible(false);
      expect(
        turn.chat!.answerApproval('once', expected: turn.chat!.request),
        isFalse,
      );
      expect(f.server.calls('approval.respond'), isEmpty);
      f.listGate = Completer<void>();
      final pending = f.chat.reloadSharedBots();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final barrier = ConnectionMutationBarrier.begin([
        f.gateway.connection.id,
      ]);
      addTearDown(barrier.release);
      f.listGate!.complete();
      await pending;
      expect(turn.chat?.isDisposed ?? true, isTrue);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), isEmpty);
    },
  );
}
