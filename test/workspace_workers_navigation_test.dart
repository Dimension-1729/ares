import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mtls_fixture.dart';
import 'support/workspace_worker_peer.dart';
import 'support/queue_ledger.dart';

Future<void> visible(WidgetTester tester, Finder finder) async {
  final elapsed = Stopwatch()..start();
  while (finder.evaluate().isEmpty &&
      elapsed.elapsed < const Duration(seconds: 6)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(finder, findsWidgets);
}

/// Narrow panes keep Gateway queue and Live workers in More chat tools. The
/// items appear once the owner binds, so reopen the menu until [label] shows.
Future<void> openChatTool(WidgetTester tester, String label) async {
  final elapsed = Stopwatch()..start();
  while (elapsed.elapsed < const Duration(seconds: 6)) {
    if (find.byTooltip(label).evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip(label));
      return;
    }
    if (find.byTooltip('More chat tools').evaluate().isNotEmpty) {
      // The first frame starts the menu animation; the second completes it.
      Future<void> settleMenu() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tester.tap(find.byTooltip('More chat tools'));
      await settleMenu();
      if (find.text(label).evaluate().isNotEmpty) {
        await tester.tap(find.text(label).last);
        await settleMenu();
        return;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settleMenu();
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  fail('$label never became available');
}

void main() {
  for (final entry in [
    'NextGen More',
    'NextGen parent chat',
    'NextGen queue chat',
  ]) {
    testWidgets(
      '$entry: use the displayed owner, not a transcript or active chat',
      (tester) async {
        final parentChat = entry.endsWith('chat');
        SharedPreferences.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(420, 950);
        addTearDown(tester.view.reset);
        const picker = MethodChannel('plugins.flutter.io/image_picker');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          picker,
          (_) async => null,
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            picker,
            null,
          ),
        );
        final peer = (await tester.runAsync(WorkerPeer.start))!;
        final ledger = entry.contains('queue') ? QueueLedger(peer) : null;
        ledger?.add('Lost input', state: 'unknown');
        ledger?.add('Other client queued this');
        final c = peer.connection;
        final prefs = await SharedPreferences.getInstance();
        NextGenGateway? ng;
        NgChatController? ngChat;
        await withPlatformTrust(() async {
          try {
            ng = NextGenGateway(c);
            await tester.runAsync(() async {
              await ng!.connected();
              if (parentChat) {
                ngChat = NgChatController(ng!, sessionId: 'stored-A');
                await ngChat!.open();
                return;
              }
              await ng!.call('session.resume', {
                'session_id': 'stored-A',
                'omit_messages': true,
              });
            });
            await tester.pumpWidget(
              MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
                builder: (context, child) => NgLocalizationScope(
                  child: NgScope(
                    connManager: ConnectionManager(prefs),
                    gateway: ng!,
                    connections: [c],
                    switchTo: (_) async {},
                    addGateway: () async {},
                    signOut: (_) async {},
                    reload: () async {},
                    signInAgain: () async {},
                    child: child!,
                  ),
                ),
                home: ngChat != null
                    ? NgChatView(
                        chat: ngChat!,
                        onOpenSidebar: () {},
                        onNewChat: () {},
                      )
                    : NgMorePage(onOpenSession: (_) {}),
              ),
            );
            await tester.pump();
            if (ledger != null) {
              await openChatTool(tester, 'Gateway queue');
              await visible(tester, find.text('Queue paused: unknown outcome'));
              expect(find.text('Other client queued this'), findsOneWidget);
              expect(peer.calls('prompt.submit'), isEmpty);
              await tester.tap(find.text('Edit'));
              await tester.pump();
              await tester.enterText(
                find.byType(TextField).last,
                'my edited row',
              );
              await tester.tap(find.text('Save at queue end'));
              await visible(
                tester,
                find.text('Edited entry admitted at the end of the queue.'),
              );
              await visible(tester, find.text('Next prompt'));
              expect(find.text('my edited row'), findsOneWidget);
              await tester.tap(find.text('Discard…'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('Discard and resume'));
              await visible(
                tester,
                find.text('Lost admission resolved; it was not resent.'),
              );
              ledger.add('Arrived while open');
              ledger.notify();
              await visible(tester, find.text('Arrived while open'));
              expect(find.text('Queue paused: unknown outcome'), findsNothing);
              expect(peer.calls('prompt.submit'), isEmpty);
              ConnectionMutationBarrier.begin([c.id]).release();
              await visible(
                tester,
                find.text('This connection changed. Reopen its chat.'),
              );
              expect(find.text('my edited row'), findsNothing);
              return;
            }
            if (parentChat) {
              await openChatTool(tester, 'Live workers');
            } else {
              // More lists are built lazily on a phone; scroll to the row.
              await tester.scrollUntilVisible(
                find.text('Live workers'),
                200,
                scrollable: find.byType(Scrollable).last,
              );
              await tester.tap(find.text('Live workers'));
              await visible(tester, find.text('Stored session: stored-B'));
              expect(
                find.textContaining('Background process: 3'),
                findsWidgets,
              );
              expect(peer.calls('subagent.roster'), [
                {'profile': 'work'},
              ]);
              expect(peer.calls('subagent.list'), isEmpty);
              await tester.tap(find.text('Stored session: stored-A'));
            }
            await visible(tester, find.text('Task second'));
            expect(find.text('not live'), findsNothing);
            await tester.tap(find.text('Task second'));
            await tester.pump();
            final draft = find.byWidgetPredicate(
              (w) =>
                  w is TextField && w.decoration?.labelText == 'Steer · second',
            );
            await tester.enterText(draft, 'second worker only');
            await tester.pump();
            peer.receipt = 'rejected';
            await tester.tap(find.widgetWithText(FilledButton, 'Steer'));
            await visible(
              tester,
              find.text("the running turn didn't accept it"),
            );
            expect(
              tester.widget<TextField>(draft).controller!.text,
              'second worker only',
            );
            peer.receipt = 'queued';
            await tester.tap(find.widgetWithText(FilledButton, 'Steer'));
            await visible(tester, find.text('Queued'));
            expect(tester.widget<TextField>(draft).controller!.text, isEmpty);
            expect(peer.calls('subagent.steer'), [
              for (var i = 0; i < 2; i++)
                {
                  'session_id': 'runtime-A',
                  'subagent_id': 'second',
                  'text': 'second worker only',
                  'profile': 'work',
                },
            ]);
            expect(peer.calls('session.steer'), isEmpty);
            expect(peer.calls('prompt.submit'), isEmpty);
            ConnectionMutationBarrier.begin([c.id]).release();
            // An edited account is a changed connection, not a dropped
            // socket: it says so (#451).
            await visible(
              tester,
              find.text(
                lookupAppLocalizations(
                  const Locale('en'),
                ).ng_cards_workers_stale,
              ),
            );
            expect(
              find.text('The gateway connection dropped. Try again.'),
              findsNothing,
            );
            expect(find.text('Task second'), findsNothing);
          } finally {
            await tester.pumpWidget(const SizedBox());
            ngChat?.dispose();
            ng?.dispose();
            await tester.runAsync(peer.close);
            await tester.pump(const Duration(seconds: 35));
          }
        });
      },
    );
  }
}
