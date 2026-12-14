import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/core/services/verbose_mode_preference.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/strict_authority_server.dart';

class _Fixture {
  late StrictAuthorityGateway server;
  late NextGenGateway gateway;
  late NgChatController chat;
  late ConnectionManager manager;
  final history = <String, List<Map<String, dynamic>>>{};
  final roster = <String, dynamic>{
    'profiles': [
      {'name': 'work'},
      {'name': 'ops', 'model': 'ops-model', 'display_name': 'Operations'},
      {'name': 'review', 'model': 'review-model', 'display_name': 'Reviewer'},
      {'name': 'foreign', 'connectionId': 'another-account'},
    ],
  };

  Future<void> start() async {
    server = await StrictAuthorityGateway.start(
      handler: (method, params) => method == 'profiles.list' ? roster : null,
      http: (request) {
        final parts = request.uri.pathSegments;
        if (parts.length >= 4 &&
            parts[1] == 'sessions' &&
            parts[3] == 'messages') {
          return (200, {'messages': history[parts[2]] ?? []});
        }
        return null;
      },
    );
    manager = ConnectionManager(await SharedPreferences.getInstance());
    gateway = NextGenGateway(server.connection(profile: 'work'));
    gateway.start();
    await gateway.connected();
    chat = NgChatController(gateway, sessionId: 'source');
    await chat.open();
    chat.model = 'selected-main';
  }

  void event(
    String type,
    String session,
    int seq, [
    Map<String, dynamic> payload = const {},
  ]) => server.emit(
    type,
    sessionId: session,
    payload: payload,
    envelope: {'seq': seq, 'replay_epoch': 'strict-epoch'},
  );

  Widget view() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: preferredSupportedLocales(),
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (_, child) => NgLocalizationScope(child: child!),
    home: NgScope(
      connManager: manager,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: Scaffold(body: NgChatView(chat: chat)),
    ),
  );

  Future<void> close() async {
    chat.dispose();
    await chat.inlineBotShutdown;
    gateway.dispose();
    await server.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    AgentActivityBoard.instance.reset();
    verboseModeEnabled.value = false;
  });
  tearDown(() {
    HermesSignInVault.resetForTesting();
    HttpOverrides.global = previous;
    AgentActivityBoard.instance.reset();
  });

  testWidgets(
    'real dispatch, bot identity/live prose, waiting card and main reply coexist; reopen hydrates without sends',
    (tester) async {
      await tester.view.physicalSizeTestValueFix();
      final f = _Fixture();
      await tester.runAsync(() async {
        await f.start();
        expect(
          await f.chat.send('@ops @review help', submissionId: 'one'),
          isTrue,
        );
      });
      final turns = f.chat.inlineBotTurns;
      expect(turns, hasLength(2));
      final ops = turns.singleWhere((t) => t.bot.name == 'ops');
      final review = turns.singleWhere((t) => t.bot.name == 'review');
      expect(ops.session, isNot(review.session));
      expect(f.chat.model, 'selected-main');
      expect(f.server.calls('session.model'), isEmpty);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('inline-bot-proof'),
          child: f.view(),
        ),
      );
      await tester.runAsync(() async {
        // Bots can answer in the opposite order from mention order. An unrelated
        // canonical bot chat cannot contribute text or requests to this origin.
        f.event('message.start', review.session!, 1);
        f.event('message.delta', review.session!, 2, {'text': 'Review reply'});
        f.event('message.delta', review.session!, 2, {'text': 'DUPLICATE'});
        f.event('message.start', ops.session!, 1);
        f.event('message.delta', ops.session!, 2, {'text': 'Operations reply'});
        f.event('status.update', ops.session!, 3, {
          'text': 'Detailed bot activity',
        });
        f.event('message.delta', 'canonical-ops', 1, {
          'text': 'PRIVATE unrelated chat',
        });
        f.server.requestClarify('canonical-ops', 'foreign-question');
        f.event('message.start', 'source', 1);
        f.event('message.delta', 'source', 2, {'text': 'Selected model reply'});
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Operations'), findsOneWidget);
      expect(find.text('Reviewer'), findsOneWidget);
      expect(find.text('Operations reply'), findsOneWidget);
      expect(find.text('Review reply'), findsOneWidget);
      expect(find.text('Selected model reply'), findsOneWidget);
      expect(find.text('Detailed bot activity'), findsNothing);
      verboseModeEnabled.value = true;
      await tester.pump();
      expect(find.text('Detailed bot activity'), findsOneWidget);
      verboseModeEnabled.value = false;
      await tester.pump();
      expect(find.textContaining('PRIVATE unrelated chat'), findsNothing);
      expect(find.textContaining('DUPLICATE'), findsNothing);
      expect(find.byKey(ValueKey('inline-bot-face:${ops.id}')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agent-status-working')),
        findsNWidgets(2),
      );
      await tester.runAsync(() async {
        f.server.requestClarify(
          ops.session!,
          'ops-question',
          question: 'Which environment?',
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(ops.activity, AgentActivity.waiting);
      expect(find.text('Which environment?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agent-status-waiting')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('inline-bot-input:${ops.id}')),
        findsOneWidget,
      );
      final screenshot = Platform.environment['ARES_INLINE_BOT_SCREENSHOT'];
      if (screenshot != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('inline-bot-proof')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(screenshot).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('main'));
      await tester.tap(find.text(ngL.ng_answer));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final answer = f.server.calls('clarify.respond').single;
      expect(answer['session_id'], ops.session);
      expect(answer['profile'], 'ops');
      await tester.runAsync(() async {
        f.server.requestApproval(
          review.session!,
          'review-approval',
          command: 'inspect workspace',
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(review.activity, AgentActivity.waiting);
      expect(find.text('inspect workspace'), findsOneWidget);
      await tester.tap(find.text(ngL.ng_deny));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final approval = f.server.calls('approval.respond').single;
      expect(approval['session_id'], review.session);
      expect(approval['profile'], 'review');

      await tester.runAsync(() async {
        // Durable history is authoritative on reopen, not a copied prose cache.
        f.history['source'] = [
          {
            'role': 'user',
            'content': '@ops @review help',
            'timestamp': 1700000000,
          },
          {
            'role': 'assistant',
            'content': 'Saved selected reply',
            'timestamp': 1700000001,
          },
        ];
        f.history[ops.session!] = [
          {'role': 'user', 'content': '@ops @review help'},
          {'role': 'assistant', 'content': 'Saved operations reply'},
        ];
        f.history[review.session!] = [
          {'role': 'user', 'content': '@ops @review help'},
          {'role': 'assistant', 'content': 'Saved review reply'},
        ];
      });
      await tester.pumpWidget(const SizedBox.shrink());
      final sendsBefore = f.server.calls('prompt.submit').length;
      final createsBefore = f.server.calls('session.create').length;
      await tester.runAsync(() async {
        f.chat.dispose();
        await f.chat.inlineBotShutdown;
        f.chat = NgChatController(f.gateway, sessionId: 'source');
        await f.chat.open();
      });
      await tester.pumpWidget(f.view());
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Saved operations reply'), findsOneWidget);
      expect(find.text('Saved review reply'), findsOneWidget);
      expect(find.text('Saved selected reply'), findsOneWidget);
      expect(f.server.calls('prompt.submit'), hasLength(sendsBefore));
      expect(f.server.calls('session.create'), hasLength(createsBefore));
      expect(f.chat.inlineBotTurns.map((e) => e.id), turns.map((e) => e.id));
      expect(f.server.refused, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(f.close);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'out-of-order child replay is ordered and deduplicated on its own cursor',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.send('@ops help', submissionId: 'ordered');
      final child = f.chat.inlineBotTurns.single.chat!;
      final id = child.storedId!;
      f.server.handler = (method, params) {
        if (method == 'profiles.list') return f.roster;
        if (method == 'session.events.since' && params['session_id'] == id) {
          return {
            'snapshot_required': false,
            'truncated': false,
            'replay_epoch': 'strict-epoch',
            'last_sequence': 2,
            'events': [
              {
                'type': 'message.start',
                'session_id': id,
                'seq': 1,
                'replay_epoch': 'strict-epoch',
                'payload': <String, dynamic>{},
              },
              {
                'type': 'message.delta',
                'session_id': id,
                'seq': 2,
                'replay_epoch': 'strict-epoch',
                'payload': {'text': 'Ordered reply'},
              },
            ],
          };
        }
        return null;
      };
      f.event('message.delta', id, 2, {'text': 'Ordered reply'});
      await Future<void>.delayed(const Duration(milliseconds: 80));
      f.event('message.start', id, 1);
      f.event('message.delta', id, 2, {'text': 'DUPLICATE'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(
        child.items.whereType<NgAssistantItem>().single.text,
        'Ordered reply',
      );
      expect(f.chat.items.whereType<NgAssistantItem>(), isEmpty);
      expect(
        f.server
            .calls('session.events.since')
            .where((p) => p['session_id'] == id),
        isNotEmpty,
      );
      expect(f.server.calls('prompt.submit'), hasLength(2));
      expect(f.server.refused, isEmpty);
    },
  );

  test(
    'admitted child survives an authoritative runtime rebind without another paid send',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.send('@ops help', submissionId: 'reconnect');
      final turn = f.chat.inlineBotTurns.single;
      final child = turn.chat!;
      f.event('message.delta', child.storedId!, 1, {
        'text': 'Before reconnect',
      });
      await Future<void>.delayed(const Duration(milliseconds: 40));
      f.server.handler = (method, params) {
        if (method == 'profiles.list') return f.roster;
        if (method == 'session.resume' && params['session_id'] == 'source') {
          return {
            ...f.server.snapshot('resumed-source-runtime'),
            'stored_session_id': 'source',
          };
        }
        return null;
      };
      await f.chat.open();
      expect(f.chat.runtimeId, 'resumed-source-runtime');
      expect(child.isDisposed, isFalse);
      expect(
        f.chat.transcriptItems.whereType<NgInlineBotItem>().single,
        same(turn),
      );
      f.event('message.delta', child.storedId!, 2, {
        'text': ' and after reconnect',
      });
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(
        child.items.whereType<NgAssistantItem>().single.text,
        'Before reconnect and after reconnect',
      );
      expect(f.server.calls('prompt.submit'), hasLength(2));
      expect(f.server.calls('session.create'), hasLength(1));
      f.chat.viewingHistoryWindow = true;
      expect(f.chat.transcriptItems.whereType<NgInlineBotItem>(), isEmpty);
      f.chat.viewingHistoryWindow = false;
      expect(
        f.chat.transcriptItems.whereType<NgInlineBotItem>().single,
        same(turn),
      );
    },
  );

  test(
    'a physically submitted child can still ask for input after the pending-send lease is revoked',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      final entered = Completer<void>();
      final release = Completer<Map<String, dynamic>>();
      f.server.handler = (method, params) {
        if (method == 'profiles.list') return f.roster;
        if (method == 'prompt.submit' && params['profile'] == 'ops') {
          entered.complete();
          return release.future;
        }
        return null;
      };
      final sending = f.chat.send(
        '@ops help',
        submissionId: 'physical-before-rebind',
      );
      await entered.future;
      final turn = f.chat.inlineBotTurns.single;
      final child = turn.chat!;
      f.chat.runtimeId = 'reconnected-source';
      f.server.requestClarify(
        child.storedId!,
        'held-child-question',
        question: 'Still need input',
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(child.request, isNotNull);
      expect(turn.activity, AgentActivity.waiting);
      final params = f.server
          .calls('prompt.submit')
          .singleWhere((p) => p['profile'] == 'ops');
      release.complete(
        f.server.standardAnswer('prompt.submit', params)
            as Map<String, dynamic>,
      );
      expect(await sending, isTrue);
      expect(turn.phase, 'unknown');
      expect(child.request, isNotNull);
      expect(child.isDisposed, isFalse);
      expect(f.server.calls('prompt.submit'), hasLength(2));
    },
  );

  test(
    'canonical Bot Chat keeps its existing model-owned messaging path',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      f.chat.dispose();
      f.chat = NgChatController(
        f.gateway,
        sessionId: 'canonical-bot-chat',
        title: 'Bot Chat',
        dispatchInlineBotMentions: false,
      );
      await f.chat.open();
      expect(await f.chat.send('@ops help', submissionId: 'canonical'), isTrue);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(
        f.server.calls('prompt.submit').single['text'],
        contains('message_agent target: "ops"'),
      );
      expect(f.chat.inlineBotTurns, isEmpty);
    },
  );

  test(
    'false matches/foreign/unknown targets never create a turn; repeated tags and retries dedupe',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      expect(
        await f.chat.send(
          'user@ops `@review` @missing @foreign @ops@elsewhere @work',
          submissionId: 'none',
        ),
        isTrue,
      );
      expect(f.server.calls('session.create'), isEmpty);
      expect(await f.chat.send('@ops @OPS help', submissionId: 'same'), isTrue);
      final child = f.chat.inlineBotTurns.single;
      final childSends = f.server
          .calls('prompt.submit')
          .where((p) => p['session_id'] == child.session)
          .toList();
      expect(childSends, hasLength(1));
      expect(await f.chat.send('@ops @OPS help', submissionId: 'same'), isTrue);
      expect(f.server.calls('session.create'), hasLength(1));
      expect(
        f.server
            .calls('prompt.submit')
            .where((p) => p['session_id'] == child.session),
        hasLength(1),
      );
      expect(f.chat.inlineBotTurns, hasLength(1));
      expect(f.server.refused, isEmpty);
    },
  );

  test(
    'owned work is retained after the main model ends, then fenced and stopped on account mutation',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.send('@ops help', submissionId: 'account');
      final child = f.chat.inlineBotTurns.single.chat!;
      f.event('turn.end', 'source', 1);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(f.chat.running, isFalse);
      expect(child.running, isTrue);
      expect(f.gateway.hasRunningChat, isTrue);
      expect(f.gateway.hasOpenWork, isTrue);
      final lease = ConnectionMutationBarrier.begin([f.gateway.connection.id]);
      lease.release();
      await f.chat.inlineBotShutdown;
      expect(child.isDisposed, isTrue);
      expect(f.chat.transcriptItems.whereType<NgInlineBotItem>(), isEmpty);
      expect(await child.send('must not send after replacement'), isFalse);
      expect(f.server.calls('prompt.submit'), hasLength(2));
    },
  );

  test(
    'an uncertain child admission is held, never resubmitted by parent retry or reopen',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      f.server.handler = (method, params) {
        if (method == 'profiles.list') return f.roster;
        if (method == 'prompt.submit' && params['profile'] == 'ops') {
          return {
            'error': {'code': 5000, 'message': 'lost acknowledgement'},
          };
        }
        return null;
      };
      expect(await f.chat.send('@ops help', submissionId: 'uncertain'), isTrue);
      expect(f.chat.inlineBotTurns.single.phase, 'unknown');
      expect(f.chat.inlineBotTurns.single.failure, isNotNull);
      await f.chat.send('@ops help', submissionId: 'uncertain');
      expect(
        f.server.calls('prompt.submit').where((p) => p['profile'] == 'ops'),
        hasLength(1),
      );
      f.chat.dispose();
      await f.chat.inlineBotShutdown;
      f.chat = NgChatController(f.gateway, sessionId: 'source');
      await f.chat.open();
      expect(f.chat.inlineBotTurns.single.failure, isNotNull);
      expect(f.server.calls('session.create'), hasLength(1));
      expect(
        f.server.calls('prompt.submit').where((p) => p['profile'] == 'ops'),
        hasLength(1),
      );
    },
  );

  test(
    'late create cannot submit after source A-B-A replacement; reopening held intent never mints or replays',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      final entered = Completer<void>();
      final release = Completer<Map<String, dynamic>>();
      f.server.handler = (method, params) {
        if (method == 'profiles.list') return f.roster;
        if (method == 'session.create') {
          entered.complete();
          return release.future;
        }
        return null;
      };
      final sending = f.chat.send('@ops help', submissionId: 'held');
      await entered.future;
      f.chat.runtimeId = 'replacement';
      f.chat.runtimeId = 'source';
      release.complete(f.server.snapshot('held-child'));
      expect(
        await sending,
        isTrue,
      ); // The original selected-model prompt WAS admitted.
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.chat.inlineBotTurns.single.failure, isNotNull);
      expect(f.chat.inlineBotTurns.single.chat?.running, isNot(true));
      f.chat.dispose();
      await f.chat.inlineBotShutdown;
      f.chat = NgChatController(f.gateway, sessionId: 'source');
      await f.chat.open();
      expect(f.chat.inlineBotTurns.single.failure, isNotNull);
      expect(f.server.calls('session.create'), hasLength(1));
      expect(f.server.calls('prompt.submit'), hasLength(1));
    },
  );

  test(
    'origin, profile and connection scopes cannot restore each other; removed targets cannot attach',
    () async {
      final f = _Fixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.send('@ops help', submissionId: 'owned');
      final childSession = f.chat.inlineBotTurns.single.session;
      final other = NgChatController(f.gateway, sessionId: 'other-source');
      await other.open();
      expect(other.inlineBotTurns, isEmpty);
      other.dispose();
      final foreignGateway = NextGenGateway(
        f.server.connection(profile: 'review'),
      );
      final foreign = NgChatController(foreignGateway, sessionId: 'source');
      await foreign.open();
      expect(foreign.inlineBotTurns, isEmpty);
      foreign.dispose();
      foreignGateway.dispose();
      final otherConnectionGateway = NextGenGateway(
        f.server.connection(id: 'other-connection', profile: 'work'),
      );
      final otherConnection = NgChatController(
        otherConnectionGateway,
        sessionId: 'source',
      );
      await otherConnection.open();
      expect(otherConnection.inlineBotTurns, isEmpty);
      otherConnection.dispose();
      otherConnectionGateway.dispose();
      final changedCredentialGateway = NextGenGateway(
        f.gateway.connection.copyWith(apiKey: 'different-fixture-account'),
      );
      final changedCredential = NgChatController(
        changedCredentialGateway,
        sessionId: 'source',
      );
      await changedCredential.open();
      expect(changedCredential.inlineBotTurns, isEmpty);
      changedCredential.dispose();
      changedCredentialGateway.dispose();
      f.chat.dispose();
      await f.chat.inlineBotShutdown;
      final resumesBefore = f.server
          .calls('session.resume')
          .where((p) => p['session_id'] == childSession)
          .length;
      f.roster['profiles'] = [
        {'name': 'work'},
      ];
      f.chat = NgChatController(f.gateway, sessionId: 'source');
      await f.chat.open();
      expect(f.chat.inlineBotTurns.single.failure, isNotNull);
      expect(f.chat.inlineBotTurns.single.chat, isNull);
      expect(
        f.server
            .calls('session.resume')
            .where((p) => p['session_id'] == childSession),
        hasLength(resumesBefore),
      );
      expect(f.server.calls('prompt.submit'), hasLength(2));
    },
  );
}

extension on TestFlutterView {
  Future<void> physicalSizeTestValueFix() async {
    physicalSize = const Size(1100, 1800);
    devicePixelRatio = 1;
    addTearDown(resetPhysicalSize);
    addTearDown(resetDevicePixelRatio);
  }
}
