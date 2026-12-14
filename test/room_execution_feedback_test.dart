import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/screens/room_execution_feedback.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart'
    show loadResponsiveCaptureFonts, captureCacheWidget;

Map<String, dynamic> _event(
  int seq,
  String kind, {
  Map<String, dynamic> payload = const {},
}) => {
  'seq': seq,
  'event_id': 'feedback-$seq',
  'kind': kind,
  'actor': {
    'kind': kind == 'message.user' ? 'user' : 'gateway',
    'id': 'fixture',
  },
  'payload': payload,
};

class FeedbackGateway extends BotsReviewGateway {
  Map<String, dynamic> driver = {
    'running': true,
    'working': false,
    'blocked': false,
    'counts': <String, int>{},
    'pending_actions': [],
    'member_activity': [],
    'max_continues': 2,
  };
  List<Map<String, dynamic>> log = [];
  bool failState = false;
  Completer<Map<String, dynamic>>? heldState;

  FeedbackGateway() {
    roomMethods.add('groups.continue');
  }

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'groups.state') {
      calls.add(BotsReviewCall(method, params));
      if (heldState case final held?) return held.future;
      if (failState) {
        return {
          'error': {'code': -32000, 'message': 'PRIVATE_ERROR_FIXTURE'},
        };
      }
      return {
        'result': {
          'room': rooms[params['room_id']],
          'driver_status': Map<String, dynamic>.from(driver),
          'change_events': false,
        },
      };
    }
    if (method == 'groups.log') {
      calls.add(BotsReviewCall(method, params));
      final since = params['since_seq'] as int? ?? 0;
      final rows = log.where((event) => (event['seq'] as int) > since).toList();
      return {
        'result': {
          'events': rows,
          'cursor': log.isEmpty ? since : log.last['seq'],
          'latest_seq': log.isEmpty ? 0 : log.last['seq'],
          'has_more': false,
        },
      };
    }
    if (method == 'groups.continue') {
      calls.add(BotsReviewCall(method, params));
      final event = _event(
        log.length + 1,
        'room.continued',
        payload: {
          'discussion_event_id': params['discussion_event_id'],
          'thread_id': 'thread-1',
          'grant': 1,
        },
      );
      log = [...log, event];
      return {
        'result': {'continued': true, 'event': event},
      };
    }
    return super.handle(method, params);
  }

  void activity(String status) {
    driver = {
      ...driver,
      'working': true,
      'counts': {status: 1},
      'member_activity': [
        {
          'member_id': 'workbot',
          'status': status,
          'tool': 'terminal',
          'progress_at': 100,
        },
      ],
      'pending_actions': [],
    };
  }
}

Widget _app(
  RemoteWorkspaceOwner owner,
  FeedbackGateway gateway, {
  bool narrow = false,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(narrow ? 2 : 1),
      disableAnimations: true,
      viewInsets: EdgeInsets.only(bottom: narrow ? 200 : 0),
    ),
    child: Directionality(
      textDirection: narrow ? TextDirection.rtl : TextDirection.ltr,
      child: child!,
    ),
  ),
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: RoomSummary.fromJson(gateway.rooms['room-ops']!),
  ),
);

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  const directory = String.fromEnvironment('ROOM_CONVERSATION_CAPTURE_DIR');
  if (directory.isEmpty) return;
  final bytes = await captureCacheWidget(tester, boundary, name);
  await tester.runAsync(() async {
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(bytes);
  });
}

Future<void> _tick(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await botsStep(tester, 8);
}

RoomExecutionFeedback _feedback(
  Map<String, dynamic> driver,
  List<Map<String, dynamic>> events, {
  bool failed = false,
  bool old = false,
}) {
  final now = DateTime(2026, 1, 1, 12);
  return RoomExecutionFeedback(
    presentation: RoomConversationPresentation(
      room: const RoomSummary(roomId: 'room', name: 'Room'),
      driver: RoomDriverStatus.fromJson(driver),
      events: events.map(RoomLogEvent.fromJson).toList(),
      roster: const [],
      avatars: const {},
      looks: const {},
      fresh: !failed && !old,
    ),
    observedAt: old ? now.subtract(const Duration(minutes: 1)) : now,
    observationFailed: failed,
    foreground: true,
    now: now,
  );
}

void main() {
  setUpAll(loadResponsiveCaptureFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'canonical state distinguishes quiet, bounded, deferred, provider/time and stale observations',
    () {
      final driver = {
        'running': true,
        'working': false,
        'counts': {},
        'member_activity': [],
        'pending_actions': [],
      };
      expect(_feedback(driver, []).phase, RoomExecutionPhase.unknown);
      expect(
        _feedback(
          {
            ...driver,
            'counts': {'future_state': 1},
          },
          [
            _event(
              1,
              'room.activity',
              payload: {'status': 'settled', 'reason_code': 'silent_round'},
            ),
          ],
        ).phase,
        RoomExecutionPhase.unknown,
      );
      expect(
        _feedback(driver, [
          _event(
            1,
            'room.activity',
            payload: {'status': 'settled', 'reason_code': 'silent_round'},
          ),
        ]).phase,
        RoomExecutionPhase.quiescent,
      );
      for (final (reason, phase) in [
        ('max_rounds', RoomExecutionPhase.pausedRounds),
        ('max_messages', RoomExecutionPhase.pausedMessages),
      ]) {
        expect(
          _feedback(driver, [
            _event(
              1,
              'room.activity',
              payload: {'status': 'bounded', 'reason_code': reason},
            ),
          ]).phase,
          phase,
        );
      }
      expect(
        _feedback({
          ...driver,
          'counts': {'deferred': 1},
        }, []).phase,
        RoomExecutionPhase.needsAttention,
      );
      for (final (reason, phase) in [
        ('provider_quota_limit', RoomExecutionPhase.pausedProvider),
        ('provider_rate_limit', RoomExecutionPhase.pausedProvider),
        ('delivery_timeout', RoomExecutionPhase.pausedTime),
        ('queued_expired', RoomExecutionPhase.pausedTime),
        ('unknown', RoomExecutionPhase.needsAttention),
      ]) {
        expect(
          _feedback(driver, [
            _event(
              1,
              'turn.failed',
              payload: {
                'reason_code': reason,
                'error': 'PRIVATE_ERROR_FIXTURE',
              },
            ),
          ]).phase,
          phase,
        );
      }
      expect(
        _feedback(driver, [], failed: true).phase,
        RoomExecutionPhase.unavailable,
      );
      expect(
        _feedback(driver, [], old: true).phase,
        RoomExecutionPhase.unavailable,
      );
      expect(
        _feedback({...driver, 'running': false}, []).phase,
        RoomExecutionPhase.unknown,
      );
    },
  );

  for (final narrow in [false, true]) {
    testWidgets(
      'quiet log still updates live feedback and resumes polling narrow=$narrow',
      (tester) async {
        tester.view.physicalSize = Size(narrow ? 320 : 600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final gateway = FeedbackGateway()..activity('queued');
        final owner = botsReviewOwner(gateway);
        addTearDown(owner.close);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: _app(owner, gateway, narrow: narrow),
          ),
        );
        await botsShown(tester, find.byKey(const Key('room-execution-queued')));
        final observations = gateway.named('groups.state').length;
        final firstCheck = tester
            .widget<Text>(
              find.byKey(const Key('room-execution-last-observation')),
            )
            .data;
        expect(firstCheck, startsWith('Checked'));
        gateway.activity('running');
        await _tick(tester);
        expect(find.byKey(const Key('room-execution-working')), findsOneWidget);
        expect(gateway.named('groups.state').length, greaterThan(observations));
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('room-execution-last-observation')),
              )
              .data,
          startsWith('Checked'),
        );
        gateway.activity('stopping');
        await _tick(tester);
        expect(
          find.byKey(const Key('room-execution-stopping')),
          findsOneWidget,
        );
        gateway.driver = {
          ...gateway.driver,
          'pending_actions': [
            {
              'kind': 'approval',
              'member_id': 'workbot',
              'task_id': 'attempt',
              'execution_generation': 1,
            },
          ],
        };
        await _tick(tester);
        expect(find.byKey(const Key('room-execution-waiting')), findsOneWidget);
        gateway.driver = {
          ...gateway.driver,
          'working': false,
          'counts': {},
          'member_activity': [],
          'pending_actions': [],
        };
        gateway.log = [
          _event(
            1,
            'room.activity',
            payload: {'status': 'settled', 'reason_code': 'silent_round'},
          ),
        ];
        await _tick(tester);
        expect(
          find.byKey(const Key('room-execution-quiescent')),
          findsOneWidget,
        );
        await _capture(tester, boundary, 'feedback-quiet-$narrow');
        gateway.failState = true;
        await _tick(tester);
        expect(
          find.byKey(const Key('room-execution-unavailable')),
          findsOneWidget,
        );
        expect(find.textContaining('PRIVATE_ERROR_FIXTURE'), findsNothing);
        await _capture(tester, boundary, 'feedback-unavailable-$narrow');
        gateway.failState = false;
        gateway.activity('running');
        await _tick(tester);
        expect(find.byKey(const Key('room-execution-working')), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        final before = gateway.named('groups.state').length;
        await tester.pump(const Duration(seconds: 10));
        expect(gateway.named('groups.state').length, before);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await botsStep(tester, 10);
        expect(gateway.named('groups.state').length, greaterThan(before));
        expect(
          find.byKey(const Key('room-send-button')).hitTestable(),
          findsOneWidget,
        );
        expect(gateway.named('groups.send'), isEmpty);
        expect(gateway.named('groups.continue'), isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'bottom paused feedback exposes only explicit capability-gated Continue',
    (tester) async {
      final gateway = FeedbackGateway();
      gateway.log = [
        _event(
          1,
          'message.user',
          payload: {'text': 'Fixture', 'thread_id': 'thread-1'},
        ),
        _event(
          2,
          'room.activity',
          payload: {
            'status': 'bounded',
            'reason_code': 'max_rounds',
            'discussion_event_id': 'feedback-1',
            'thread_id': 'thread-1',
          },
        ),
      ];
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      await tester.pumpWidget(_app(owner, gateway));
      await botsShown(
        tester,
        find.byKey(const Key('room-execution-pausedRounds')),
      );
      await _tick(tester);
      expect(gateway.named('groups.continue'), isEmpty);
      await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
      await botsStep(tester);
      expect(find.byKey(const Key('room-feedback-continue')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('room-feedback-continue')),
      );
      await tester.tap(find.byKey(const Key('room-feedback-continue')));
      await botsStep(tester, 10);
      expect(gateway.named('groups.continue'), hasLength(1));
      expect(
        gateway.named('groups.continue').single.params['discussion_event_id'],
        'feedback-1',
      );
      expect(gateway.named('groups.send'), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('late old-owner state cannot overwrite replacement feedback', (
    tester,
  ) async {
    final old = FeedbackGateway()..activity('running');
    final next = FeedbackGateway()..activity('queued');
    final ownerA = botsReviewOwner(old), ownerB = botsReviewOwner(next);
    addTearDown(ownerA.close);
    addTearDown(ownerB.close);
    await tester.pumpWidget(_app(ownerA, old));
    await botsShown(tester, find.byKey(const Key('room-execution-working')));
    final held = Completer<Map<String, dynamic>>();
    old.heldState = held;
    await _tick(tester);
    await tester.pumpWidget(_app(ownerB, next));
    await botsShown(tester, find.byKey(const Key('room-execution-queued')));
    held.complete({
      'result': {'room': old.rooms['room-ops'], 'driver_status': old.driver},
    });
    await botsStep(tester, 10);
    expect(find.byKey(const Key('room-execution-queued')), findsOneWidget);
    expect(find.byKey(const Key('room-execution-working')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
