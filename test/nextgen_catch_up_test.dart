import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_approval_authority.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/canonical_replay_fixture.dart';
import 'support/recording_turn_notification_sink.dart';

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

// These cover LEGACY (non-authority) gateways: their seqs are numbered per
// process, so the replay epoch is the `gateway.ready` one and every session
// shares it. The ready frame and epoch are the legacy dispatcher's own
// (`canonical_replay_contract.json`); canonical per-session epochs are covered
// in nextgen_canonical_replay_test.dart.
final _legacyReady = fixtureMap(['legacy', 'ready_frame']);
final _e1 =
    ((_legacyReady['params'] as Map)['payload'] as Map)['replay_epoch']
        as String;

/// A legacy event's `params` (`tui_gateway` stamps only `seq`).
Map<String, dynamic> _frame(
  int seq,
  String type, [
  Map<String, dynamic>? p,
  String sessionId = 'rt',
]) => {'type': type, 'session_id': sessionId, 'payload': p ?? {}, 'seq': seq};

class _ReplayGateway extends NextGenGateway {
  _ReplayGateway(super.connection, {required this.onReplay}) {
    readyFrame = _legacyReady;
  }

  final Future<Map<String, dynamic>> Function(Map<String, dynamic> params)
  onReplay;
  final replayCalls = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) {
    if (method != 'session.events.since') {
      throw UnsupportedError('Unexpected call: $method');
    }
    replayCalls.add(Map<String, dynamic>.from(params));
    return onReplay(params);
  }
}

void main() {
  HttpOverrides? savedHttpOverrides;
  setUp(() {
    // Ordinary-chat recovery reads its device-local bot ledger on open.
    SharedPreferences.setMockInitialValues({});
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });
  tearDown(() => HttpOverrides.global = savedHttpOverrides);
  group('replay', () {
    test('a complete replay comes back in order, skipping what was seen', () {
      final events = ngParseReplay(
        {
          'events': [
            _frame(3, 'message.delta', {'text': 'old'}),
            _frame(4, 'message.delta', {'text': 'a'}),
            _frame(5, 'message.complete', {'status': 'complete'}),
          ],
          'latest_seq': 5,
          'truncated': false,
          'epoch': _e1,
        },
        'rt',
        3,
        _e1,
      )!;
      expect(events.map((e) => e.type), ['message.delta', 'message.complete']);
      expect(events.first.seq, 4);
      expect(events.first.data['text'], 'a');
    });

    test('a replay that cannot be trusted means reading the chat again', () {
      Map<String, dynamic> reply({
        List<Map<String, dynamic>>? events,
        bool truncated = false,
        String? epoch,
        int latest = 5,
      }) => {
        'events': events ?? [_frame(4, 'x'), _frame(5, 'y')],
        'latest_seq': latest,
        'truncated': truncated,
        'epoch': epoch ?? _e1,
      };
      expect(ngParseReplay(reply(truncated: true), 'rt', 3, _e1), isNull);
      expect(ngParseReplay(reply(epoch: 'e2'), 'rt', 3, _e1), isNull);
      final missingEpoch = reply()..remove('epoch');
      expect(ngParseReplay(missingEpoch, 'rt', 3, _e1), isNull);
      expect(ngParseReplay(reply(latest: 2), 'rt', 3, _e1), isNull);
      expect(
        ngParseReplay(
          reply(events: [_frame(4, 'only-a-prefix')]),
          'rt',
          3,
          _e1,
        ),
        isNull,
        reason: 'latest_seq=5 means event 5 is still missing',
      );
      expect(
        ngParseReplay(reply(events: [_frame(5, 'gap')]), 'rt', 3, _e1),
        isNull,
      );
      expect(
        ngParseReplay(
          reply(
            events: [
              {..._frame(4, 'x'), 'session_id': 'other'},
            ],
          ),
          'rt',
          3,
          _e1,
        ),
        isNull,
      );
      expect(ngParseReplay(const {}, 'rt', 3, _e1), isNull);
    });
  });

  group('live order', () {
    late NextGenGateway gateway;
    late NgChatController chat;
    setUp(() {
      gateway = NextGenGateway(_conn());
      chat = NgChatController(gateway, sessionId: 'stored')..runtimeId = 'rt';
    });
    tearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    StreamEvent ev(int seq, String type, [Map<String, dynamic>? p]) =>
        WsClient.parseGatewayEvent(_frame(seq, type, p))!;

    test('an event sent twice applies once', () async {
      gateway.debugEmit(ev(1, 'message.start'));
      gateway.debugEmit(ev(2, 'message.delta', {'text': 'Hel'}));
      gateway.debugEmit(ev(2, 'message.delta', {'text': 'Hel'}));
      gateway.debugEmit(ev(3, 'message.delta', {'text': 'lo'}));
      await pumpEventQueue();
      expect(chat.items.whereType<NgAssistantItem>().single.text, 'Hello');
    });

    test(
      'a gap holds live events until the catch-up, then applies them',
      () async {
        gateway.debugEmit(ev(1, 'message.start'));
        gateway.debugEmit(ev(2, 'message.delta', {'text': 'A'}));
        // 3 and 4 were missed; the replay fails offline, so the held events
        // still land rather than being lost.
        gateway.debugEmit(ev(5, 'message.delta', {'text': 'B'}));
        gateway.debugEmit(ev(6, 'message.complete', {'status': 'interrupted'}));
        await pumpEventQueue(times: 50);
        expect(chat.running, isFalse);
        expect(chat.lastTurnInterrupted, isTrue);
        expect(chat.lastTurnFailed, isFalse);
      },
    );

    test(
      'a successful replay applies missed rows before held live events',
      () async {
        final reply = Completer<Map<String, dynamic>>();
        final replayGateway = _ReplayGateway(
          _conn(),
          onReplay: (_) => reply.future,
        );
        final replayChat = NgChatController(replayGateway, sessionId: 'stored')
          ..runtimeId = 'rt';
        addTearDown(() {
          replayChat.dispose();
          replayGateway.dispose();
        });

        replayGateway.debugEmit(ev(1, 'message.start'));
        replayGateway.debugEmit(ev(2, 'message.delta', {'text': 'A'}));
        replayGateway.debugEmit(ev(5, 'message.delta', {'text': 'D'}));
        await pumpEventQueue();
        expect(replayGateway.replayCalls, hasLength(1));
        expect(replayGateway.replayCalls.single['last_seen'], 2);

        // This arrives while the replay RPC is in flight and must drain last.
        replayGateway.debugEmit(
          ev(6, 'message.complete', {'status': 'complete'}),
        );
        reply.complete({
          'events': [
            _frame(3, 'message.delta', {'text': 'B'}),
            _frame(4, 'message.delta', {'text': 'C'}),
          ],
          'latest_seq': 4,
          'truncated': false,
          'epoch': _e1,
        });
        await pumpEventQueue(times: 50);

        expect(
          replayChat.items.whereType<NgAssistantItem>().single.text,
          'ABCD',
        );
        expect(replayChat.running, isFalse);
        expect(replayGateway.replayCalls, hasLength(1));
      },
    );

    test('two active chats keep independent event and replay order', () async {
      final twoChatGateway = _ReplayGateway(
        _conn(),
        onReplay: (params) async {
          final id = params['session_id'] as String;
          await Future<void>.delayed(Duration.zero);
          return {
            'events': [
              _frame(3, 'message.delta', {'text': '+3'}, id),
            ],
            'latest_seq': 3,
            'truncated': false,
            'epoch': _e1,
          };
        },
      );
      final first = NgChatController(twoChatGateway, sessionId: 'stored-a')
        ..runtimeId = 'ra';
      final second = NgChatController(twoChatGateway, sessionId: 'stored-b')
        ..runtimeId = 'rb';
      addTearDown(() {
        first.dispose();
        second.dispose();
        twoChatGateway.dispose();
      });
      StreamEvent event(
        String id,
        int seq,
        String type, [
        Map<String, dynamic>? payload,
      ]) => WsClient.parseGatewayEvent(_frame(seq, type, payload, id))!;

      twoChatGateway.debugEmit(event('ra', 1, 'message.start'));
      twoChatGateway.debugEmit(event('rb', 1, 'message.start'));
      twoChatGateway.debugEmit(event('ra', 2, 'message.delta', {'text': 'A'}));
      twoChatGateway.debugEmit(event('rb', 2, 'message.delta', {'text': 'B'}));
      // Both chats miss event 3. Their replay replies and held events must not
      // be allowed to complete each other's turns or alter each other's text.
      twoChatGateway.debugEmit(event('ra', 4, 'message.delta', {'text': 'C'}));
      twoChatGateway.debugEmit(event('rb', 4, 'message.delta', {'text': 'c'}));
      twoChatGateway.debugEmit(
        event('ra', 5, 'message.complete', {'status': 'complete'}),
      );
      twoChatGateway.debugEmit(
        event('rb', 5, 'message.complete', {'status': 'complete'}),
      );
      await pumpEventQueue(times: 100);

      expect(first.items.whereType<NgAssistantItem>().single.text, 'A+3C');
      expect(second.items.whereType<NgAssistantItem>().single.text, 'B+3c');
      expect(first.running, isFalse);
      expect(second.running, isFalse);
      expect(twoChatGateway.replayCalls, hasLength(2));
      expect(twoChatGateway.replayCalls.map((c) => c['session_id']).toSet(), {
        'ra',
        'rb',
      });
      expect(
        twoChatGateway.replayCalls.map((c) => c['last_seen']),
        everyElement(2),
      );
    });

    test('a failed turn says so, for its notification', () async {
      gateway.debugEmit(ev(1, 'message.start'));
      gateway.debugEmit(ev(2, 'message.complete', {'status': 'error'}));
      await pumpEventQueue();
      expect(chat.lastTurnFailed, isTrue);
    });

    test('an error frame fails the turn, for its notification', () async {
      gateway.debugEmit(ev(1, 'message.start'));
      gateway.debugEmit(ev(2, 'error', {'message': 'upstream died'}));
      await pumpEventQueue();
      expect(chat.running, isFalse);
      expect(chat.lastTurnFailed, isTrue);
      expect(chat.lastTurnInterrupted, isFalse);
    });
  });

  test(
    'a legacy reload that found the turn over drops its held frames: one reply',
    () async {
      final frames = fixtureFrames(['legacy', 'frames']);
      final live = await greetingSocket(_legacyReady);
      addTearDown(() async {
        live.socket.close();
        await live.server.close(force: true);
      });
      var resumes = 0;
      final gateway = FixtureGateway(
        readyFrame: _legacyReady,
        liveSocket: live.socket,
        history: [
          {'id': 1, 'role': 'user', 'content': 'Say legacy'},
        ],
        handlers: {
          'session.resume': (_) => {
            'session_id': 'legacy-runtime-1',
            'running': resumes++ == 0,
          },
          // The link dropped again before the replay could answer.
          'session.events.since': (_) => throw StateError('Not connected'),
        },
      );
      final chat = NgChatController(gateway, sessionId: 'stored-legacy');
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await chat.open();
      gateway.debugEmit(fixtureEvent(frames[0]));
      gateway.debugEmit(fixtureEvent(frames[1]));
      await pumpEventQueue();
      expect(chat.items.whereType<NgAssistantItem>().map((i) => i.text), [
        'Le',
      ]);

      gateway.rest.rows = [
        {'id': 1, 'role': 'user', 'content': 'Say legacy'},
        {'id': 2, 'role': 'assistant', 'content': 'Legacy'},
      ];
      final hold = Completer<void>();
      gateway.rest.hold = hold;
      gateway.reconnects.add(null);
      await pumpEventQueue(times: 50);
      // The rest of the turn arrives while the reload is reading.
      gateway.debugEmit(fixtureEvent(frames[2]));
      gateway.debugEmit(fixtureEvent(frames[3]));
      await pumpEventQueue(times: 50);
      hold.complete();
      gateway.rest.hold = null;
      await pumpEventQueue(times: 100);

      expect(chat.items.whereType<NgAssistantItem>().map((i) => i.text), [
        'Legacy',
      ]);
      expect(chat.running, isFalse);
      expect(gateway.callsTo('session.events.since').single.params, {
        'session_id': 'legacy-runtime-1',
        'last_seen': 2,
      });
      expect(gateway.callsTo('prompt.submit'), isEmpty);
    },
  );

  test(
    'a turn that ended while away does not inherit the last failure',
    () async {
      final live = await greetingSocket(_legacyReady);
      addTearDown(() async {
        live.socket.close();
        await live.server.close(force: true);
      });
      var resumes = 0;
      final gateway = FixtureGateway(
        readyFrame: _legacyReady,
        liveSocket: live.socket,
        history: [
          {'id': 1, 'role': 'user', 'content': 'Say legacy'},
        ],
        handlers: {
          // Resume order: open's attach, the reconnect's attach (turn 2
          // still running), the reconnect's reconcile (it ended while away —
          // that gap is what catch-up settles).
          'session.resume': (_) => {
            'session_id': 'legacy-runtime-1',
            'running': resumes++ == 1,
          },
          // The link dropped again before the replay could answer.
          'session.events.since': (_) => throw StateError('Not connected'),
        },
      );
      var finished = 0;
      final chat = NgChatController(
        gateway,
        sessionId: 'stored-legacy',
        onTurnFinished: () => finished++,
      );
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await chat.open();

      // Turn 1 fails live.
      gateway.debugEmit(
        WsClient.parseGatewayEvent(
          _frame(1, 'message.start', null, 'legacy-runtime-1'),
        )!,
      );
      gateway.debugEmit(
        WsClient.parseGatewayEvent(
          _frame(2, 'message.complete', {
            'status': 'error',
          }, 'legacy-runtime-1'),
        )!,
      );
      await pumpEventQueue(times: 50);
      expect(chat.lastTurnFailed, isTrue);
      expect(finished, 1);

      // Turn 2 starts, then the link drops and the turn ends while away.
      gateway.debugEmit(
        WsClient.parseGatewayEvent(
          _frame(3, 'message.start', null, 'legacy-runtime-1'),
        )!,
      );
      await pumpEventQueue();
      expect(chat.running, isTrue);
      gateway.rest.rows = [
        {'id': 1, 'role': 'user', 'content': 'Say legacy'},
        {'id': 2, 'role': 'assistant', 'content': 'Legacy'},
      ];
      gateway.reconnects.add(null);
      await pumpEventQueue(times: 100);

      // Catch-up settled it: the notification must not report turn 1's
      // failure for turn 2.
      expect(chat.running, isFalse);
      expect(finished, 2);
      expect(chat.lastTurnFailed, isFalse);
      expect(chat.lastTurnInterrupted, isFalse);
    },
  );

  test('a posted request notification can be taken down again', () async {
    final sink = RecordingTurnNotificationSink()..permissionResult = true;
    final service = TurnNotificationService(sink: sink);
    await service.ensureInitialized();
    final posted = await service.showKind(
      kind: HermesNotificationKind.approval,
      title: 'Allow?',
      body: 'rm -rf build',
      eventId: 'req-1',
      sessionId: 's1',
      connectionId: 'c1',
      actions: const [
        TurnNotificationAction(id: 'approve', label: 'Allow once'),
        TurnNotificationAction(id: 'reject', label: 'Deny'),
      ],
    );
    expect(posted, isTrue);
    final id = sink.shown.single.id;
    expect(sink.shown.single.actions.map((a) => a.id), ['approve', 'reject']);
    await service.cancelKind(
      kind: HermesNotificationKind.approval,
      eventId: 'req-1',
      sessionId: 's1',
      connectionId: 'c1',
    );
    expect(sink.cancelled, contains(id));
  });

  test(
    'approval buttons route to NextGen only while it runs and with valid authority',
    () {
      final conn = SavedConnection(
        id: 'c1',
        label: 'c1',
        host: 'example.test',
        port: 443,
        apiKey: '',
      );
      final origin = NotificationApprovalAuthority.origin(conn);
      final authority = NotificationApprovalAuthority.capture(
        connection: conn,
        accountBinding: origin['approvalAccount'],
        originMutation: origin['approvalMutation'],
        owner: Object(),
        ownerIsCurrent: () => true,
        refresh: () async => true,
      )!;
      addTearDown(() {
        nextGenNotificationAnswer.value = null;
      });
      expect(
        routeNotificationAnswerToNextGen(
          connectionId: 'c1',
          sessionId: 's1',
          requestId: 'r1',
          choice: null,
          authority: authority,
        ),
        isFalse,
        reason: 'a body tap only opens the chat',
      );
      expect(
        routeNotificationAnswerToNextGen(
          connectionId: 'c1',
          sessionId: 's1',
          requestId: 'r1',
          choice: 'deny',
          authority: null,
        ),
        isFalse,
        reason: 'missing authority proof must be rejected',
      );
      expect(
        routeNotificationAnswerToNextGen(
          connectionId: 'c1',
          sessionId: 's1',
          requestId: 'r1',
          choice: 'deny',
          authority: authority,
        ),
        isTrue,
      );
      expect(nextGenNotificationAnswer.value?.choice, 'deny');
    },
  );

  testWidgets('notification settings switch kinds and fit a narrow phone', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final conn = _conn();
    final gateway = NextGenGateway(
      conn,
      dashboard: DashboardClient(
        host: conn.host,
        port: conn.port,
        httpClient: MockClient((_) async => http.Response('offline', 503)),
      ),
    );
    addTearDown(gateway.dispose);
    notificationPrefs.value = NotificationPrefs.defaults;
    addTearDown(() => notificationPrefs.value = NotificationPrefs.defaults);
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [conn],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 900),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: SingleChildScrollView(child: NgNotificationSettings()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final replies = find.byKey(const ValueKey('ng-notify-replies'));
    await tester.ensureVisible(replies);
    await tester.tap(replies);
    await tester.pumpAndSettle();
    expect(
      notificationPrefs.value.kindEnabled(HermesNotificationKind.turnDone),
      isFalse,
    );
    expect(
      notificationPrefs.value.kindEnabled(HermesNotificationKind.turnError),
      isFalse,
    );
    expect(
      notificationPrefs.value.kindEnabled(HermesNotificationKind.approval),
      isTrue,
    );
    final requests = find.byKey(const ValueKey('ng-notify-requests'));
    await tester.ensureVisible(requests);
    await tester.tap(requests);
    await tester.pumpAndSettle();
    expect(
      notificationPrefs.value.kindEnabled(HermesNotificationKind.input),
      isFalse,
    );
  });
}
