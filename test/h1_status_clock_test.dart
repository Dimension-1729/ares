import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/ui/status_clock.dart';

void main() {
  test(
    'usage reads fractional epoch seconds and distinguishes cold from unknown',
    () {
      const seconds = 1800000000.125;
      final end = DateTime.fromMillisecondsSinceEpoch(
        1800000000125,
        isUtc: true,
      );
      final nested = NgUsage.cacheDeadline({
        'usage': {'calls': 1, 'context_used': 512, 'cache_warm_until': seconds},
      }, null);
      expect(nested, end);
      expect(
        NgUsage.cacheDeadline({'prompt_cache_warm_until': seconds}, null),
        end,
      );
      final cold = NgUsage.cacheDeadline({
        'prompt_cache_warm_until': 0.0,
      }, nested);
      expect(cold, DateTime.utc(1970));
      expect(
        NgUsage.cacheDeadline({'prompt_cache_warm_until': 946684800}, end),
        DateTime.utc(2000),
      );
      expect(
        NgUsage.cacheDeadline({
          'usage': {'calls': 2},
        }, nested),
        isNull,
      );
      expect(
        NgUsage.cacheDeadline({
          'usage': {'calls': 1},
        }, null),
        isNull,
      );
      expect(
        NgUsage.cacheDeadline({
          'usage': {'output': 5},
        }, nested),
        end,
      );
      expect(
        NgUsage.cacheDeadline({'prompt_cache_warm_until': 'unavailable'}, null),
        isNull,
      );
    },
  );

  testWidgets(
    'cache reaches cold at the deadline while turn time keeps advancing',
    (tester) async {
      final now = tester.binding.clock.now;
      final start = now();
      await tester.pumpWidget(
        MaterialApp(
          home: PromptCacheStatus(
            until: start.add(const Duration(seconds: 2)),
            turnStartedAt: start,
            now: now,
          ),
        ),
      );
      expect(find.text('Cache warm · 0:02'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Cache warm · 0:01'), findsOneWidget);
      expect(find.text('Turn: 0:01'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Cache cold'), findsOneWidget);
      expect(find.text('Turn: 0:03'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a fractional deadline expires between second ticks', (
    tester,
  ) async {
    final now = tester.binding.clock.now;
    await tester.pumpWidget(
      MaterialApp(
        home: PromptCacheStatus(
          until: now().add(const Duration(milliseconds: 250)),
          now: now,
        ),
      ),
    );
    expect(find.text('Cache warm · 0:01'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Cache cold'), findsOneWidget);
    expect(find.textContaining('Turn:'), findsNothing);
  });

  testWidgets('an absent deadline shows neither label, even during a turn', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PromptCacheStatus(
          until: null,
          turnStartedAt: tester.binding.clock.now(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(VisibleStatusClock), findsNothing);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets(
    'covered and background clocks stop, then read the current time',
    (tester) async {
      final nav = GlobalKey<NavigatorState>();
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: VisibleStatusClock(
            running: true,
            now: tester.binding.clock.now,
            builder: (now) {
              builds++;
              return Text(now.toIso8601String());
            },
          ),
        ),
      );
      nav.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const Scaffold(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      final covered = builds;
      await tester.pump(const Duration(seconds: 4));
      expect(builds, covered);
      nav.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final paused = builds;
      await tester.pump(const Duration(seconds: 4));
      expect(builds, paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(tester.binding.clock.now().toIso8601String()),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
