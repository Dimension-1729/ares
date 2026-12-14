// Agent avatars wear their live activity: green while working, yellow while
// waiting on you, red when the last turn failed; they move unless reduce
// motion is on.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/nextgen/data/agent_activity_feed.dart';
import 'package:hermes_android/core/bots/pantheon.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

Widget _wrap(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  final board = AgentActivityBoard.instance;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    board.reset();
  });

  group('board', () {
    test(
      'scoped source reports aggregate by profile, not transcript row key',
      () {
        final scoped = NgAgentActivityFeed.boardForConnection(
          botsReviewConnection,
        );
        scoped.reset();
        final first = Object(), second = Object();
        scoped.reportSource(
          'researchbot',
          source: first,
          running: true,
          waiting: false,
          failed: false,
        );
        scoped.reportSource(
          'researchbot',
          source: second,
          running: false,
          waiting: true,
          failed: false,
        );
        expect(scoped.of('researchbot', const []), AgentActivity.waiting);
        scoped.closeSource('researchbot', source: second);
        expect(scoped.of('researchbot', const []), AgentActivity.working);
        scoped.reportSource(
          'researchbot',
          source: first,
          running: false,
          waiting: false,
          failed: true,
        );
        scoped.closeSource('researchbot', source: first);
        expect(scoped.of('researchbot', const []), AgentActivity.error);
        expect(board.of('researchbot', const []), AgentActivity.idle);
        scoped.reset();
      },
    );

    test('reads Hermes session.active_list by stored session id', () {
      final live = AgentActivityBoard.parseActiveList({
        'sessions': [
          {'id': 'rt1', 'session_key': 'chat-a', 'status': 'working'},
          {'id': 'rt2', 'session_key': 'chat-b', 'status': 'waiting'},
          {'id': 'rt3', 'session_key': 'chat-c', 'status': 'idle'},
          {'id': 'rt4', 'session_key': 'chat-d', 'status': 'starting'},
        ],
      });
      expect(live['chat-a'], AgentActivity.working);
      expect(live['chat-b'], AgentActivity.waiting);
      expect(live.containsKey('chat-c'), isFalse);
      expect(live['chat-d'], AgentActivity.working);
      board.setLiveSessions(live);
      expect(board.of('alpha', ['chat-a']), AgentActivity.working);
      expect(board.of('beta', [null, 'chat-b']), AgentActivity.waiting);
      expect(board.of('gamma', ['chat-c']), AgentActivity.idle);
      // Waiting wins over working: it needs you.
      expect(board.of('both', ['chat-a', 'chat-b']), AgentActivity.waiting);
    });

    test('a failure seen here is red until the next turn', () {
      board.reportChat('alpha', running: true, waiting: false, failed: false);
      expect(board.of('alpha', const []), AgentActivity.working);
      board.reportChat('alpha', running: false, waiting: false, failed: true);
      expect(board.of('alpha', const []), AgentActivity.error);
      // Closing the chat keeps the failure.
      board.chatClosed('alpha');
      expect(board.of('alpha', const []), AgentActivity.error);
      // A new turn clears it.
      board.reportChat('alpha', running: true, waiting: false, failed: false);
      expect(board.of('alpha', const []), AgentActivity.working);
      board.reportChat('alpha', running: false, waiting: false, failed: false);
      expect(board.of('alpha', const []), AgentActivity.idle);
      // Agent Bubbles turns report too.
      board.reportTurn('Alpha', failed: true);
      expect(board.of('alpha', const []), AgentActivity.error);
      board.reportTurn('alpha', failed: false);
      expect(board.of('alpha', const []), AgentActivity.idle);
    });
  });

  group('halo', () {
    final god = pantheonGods.first;

    for (final (activity, label) in [
      (AgentActivity.working, 'Working'),
      (AgentActivity.waiting, 'Waiting for you'),
      (AgentActivity.error, 'Last turn failed'),
    ]) {
      testWidgets('${activity.name}: coloured ring, label and motion', (
        tester,
      ) async {
        await tester.pumpWidget(
          _wrap(PantheonMedallion(god: god, size: 64, activity: activity)),
        );
        final ctx = tester.element(find.byType(PantheonMedallion));
        final c = NgColors.of(ctx);
        final expected = switch (activity) {
          AgentActivity.working => c.success,
          AgentActivity.waiting => c.warning,
          _ => c.danger,
        };
        final halo = find.byKey(ValueKey('agent-halo-${activity.name}'));
        expect(halo, findsOneWidget);
        final ring =
            tester.widget<DecoratedBox>(halo).decoration as BoxDecoration;
        expect(
          (ring.border! as Border).top.color.toARGB32(),
          expected.withValues(alpha: .9).toARGB32(),
        );
        expect(find.byTooltip(label), findsOneWidget);
        // It animates: frames differ over time.
        final before = tester.getRect(find.byType(CustomPaint).last);
        await tester.pump(const Duration(milliseconds: 600));
        final after = tester.getRect(find.byType(CustomPaint).last);
        final moved = before != after || activity == AgentActivity.error;
        expect(moved, isTrue);
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('idle wears no halo and nothing runs', (tester) async {
      await tester.pumpWidget(_wrap(PantheonMedallion(god: god, size: 64)));
      expect(find.byKey(const ValueKey('agent-halo-idle')), findsNothing);
      expect(find.byType(AgentActivityHalo), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduce motion keeps the coloured ring but holds still', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PantheonMedallion(
            god: god,
            size: 64,
            activity: AgentActivity.working,
          ),
          reduceMotion: true,
        ),
      );
      expect(find.byKey(const ValueKey('agent-halo-working')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('preview of the four states', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 140));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrap(
          RepaintBoundary(
            key: const ValueKey('shot'),
            child: Container(
              color: const Color(0xff111318),
              padding: const EdgeInsets.all(24),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final a in AgentActivity.values) ...[
                    PantheonMedallion(
                      god: pantheonGods[a.index * 3],
                      size: 64,
                      activity: a,
                    ),
                    const SizedBox(width: 28),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final dir = Platform.environment['ARES_AGENT_ACTIVITY_PREVIEW'];
      if (dir != null) {
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('shot')),
          );
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$dir/agent-activity.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('the Agents roster shows each agent\'s live activity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final scopedBoard = NgAgentActivityFeed.boardForConnection(
      botsReviewConnection,
    );
    scopedBoard.reset();
    final gateway = BotsReviewGateway();
    final owner = botsReviewOwner(gateway);
    addTearDown(owner.close);
    await tester.pumpWidget(
      botsReviewApp(
        owner,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      ),
    );
    await botsShown(tester, find.text('ResearchBot'));
    PantheonMedallion face() => tester.widget<PantheonMedallion>(
      find.byKey(const Key('bots-face-researchbot')),
    );
    expect(face().activity, AgentActivity.idle);
    board.reportChat(
      'researchbot',
      running: true,
      waiting: false,
      failed: false,
    );
    await tester.pump();
    expect(
      face().activity,
      AgentActivity.idle,
      reason: 'unscoped activity cannot cross into this owner',
    );
    board.reset();
    scopedBoard.reportChat(
      'researchbot',
      running: true,
      waiting: false,
      failed: false,
    );
    await tester.pump();
    expect(face().activity, AgentActivity.working);
    scopedBoard.reportChat(
      'researchbot',
      running: false,
      waiting: true,
      failed: false,
    );
    await tester.pump();
    expect(face().activity, AgentActivity.waiting);
    scopedBoard.reportChat(
      'researchbot',
      running: false,
      waiting: false,
      failed: true,
    );
    await tester.pump();
    expect(face().activity, AgentActivity.error);
    scopedBoard.reset();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });
}
