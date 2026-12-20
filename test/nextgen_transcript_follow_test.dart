// Transcript following for the reversed NextGen chat list:
//  * #549: no viewport oscillation while a reply streams past one screen, and
//    no kick when the timeline scrubber is released at the bottom.
//  * #494: a reader's place survives streamed text, and (setting on by
//    default) a streaming reply stops at its first line; Jump to latest and
//    scrolling back to the bottom resume following.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sticky_prompt_header.dart';
import 'package:hermes_android/nextgen/ui/timeline_scrubber.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Chat extends NgChatController {
  _Chat(super.gateway) : super(sessionId: 'stored');

  int _next = 0;

  void publish() => notifyListeners();

  @override
  Future<bool> send(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
    String? submissionId,
    String? display,
    bool hidden = false,
    WorkspaceTarget? fleetTarget,
    Map<String, Object> promptParams = const {},
  }) async {
    items.add(NgUserItem('prompt-${_next++}', text));
    running = true;
    publish();
    return true;
  }

  NgAssistantItem reply(String text) {
    final item = NgAssistantItem('reply-${_next++}')..text = text;
    items.add(item);
    publish();
    return item;
  }

  void finish() {
    items.whereType<NgAssistantItem>().last.open = false;
    running = false;
    publish();
  }
}

String _line(String label, int i) =>
    '$label paragraph $i. A readable line of reply text.';

String _paragraphs(String label, int count) =>
    List.generate(count, (i) => _line(label, i)).join('\n\n');

Future<void> _pump(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

final _transcript = find.byKey(const ValueKey('ng-transcript'));
final _jump = find.byKey(const ValueKey('ng-jump-to-latest'));

Finder _text(String text) => find.text(text, findRichText: true);

ScrollController _scroll(WidgetTester tester) =>
    tester.widget<ListView>(_transcript).controller!;

double _transcriptTop(WidgetTester tester) => tester.getTopLeft(_transcript).dy;

double _transcriptBottom(WidgetTester tester) =>
    tester.getBottomLeft(_transcript).dy;

/// The newest streamed line sits inside the transcript viewport.
void _expectOnScreen(WidgetTester tester, Finder text) {
  expect(
    tester.getBottomLeft(text).dy,
    inInclusiveRange(_transcriptTop(tester), _transcriptBottom(tester)),
  );
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send'));
  await _pump(tester);
}

/// Layouts the tests run in: a normal phone, and a small phone at 2x text.
const _layouts = <({String name, Size size, double scale})>[
  (name: 'phone', size: Size(390, 700), scale: 1),
  (name: '320px 2x text', size: Size(320, 640), scale: 2),
];

void main() {
  late NextGenGateway gateway;
  late _Chat chat;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenReplyStartInView.value = true;
    gateway = NextGenGateway(
      SavedConnection(
        id: 'follow-fixture',
        label: 'Fixture',
        host: 'fixture.local',
        port: 9119,
        apiKey: '',
        desktopGatewayUrl: 'http://fixture.local:9119',
        singleLogin: true,
        signInMethod: 'none',
      ),
    );
    chat = _Chat(gateway);
    chat.items.addAll([
      for (var i = 0; i < 12; i++) ...[
        NgUserItem('history-user-$i', 'History prompt $i'),
        NgAssistantItem('history-reply-$i')..text = 'History answer $i',
      ],
    ]);
  });

  tearDown(() {
    nextGenReplyStartInView.value = true;
    chat.dispose();
    gateway.dispose();
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 700),
    double scale = 1,
    bool hold = true,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final prefs = await SharedPreferences.getInstance();
    NextGenPreferences.load(prefs);
    nextGenReplyStartInView.value = hold;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: NgChatView(chat: chat),
        ),
      ),
    );
    await _pump(tester);
  }

  /// Streams [reply] one paragraph at a time up to [to] paragraphs and
  /// returns the on-screen top of its first line after every frame.
  Future<List<double>> stream(
    WidgetTester tester,
    NgAssistantItem reply,
    String label, {
    int from = 1,
    required int to,
  }) async {
    final start = _text(_line(label, 0));
    final tops = <double>[];
    for (var count = from; count <= to; count++) {
      reply.text = _paragraphs(label, count);
      chat.publish();
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        tops.add(tester.getTopLeft(start).dy);
      }
    }
    return tops;
  }

  for (final layout in _layouts) {
    group('${layout.name}:', () {
      for (final hold in [true, false]) {
        testWidgets('a reply streaming past one screen never moves back '
            '(reply start ${hold ? 'held' : 'followed to the end'})', (
          tester,
        ) async {
          await mount(
            tester,
            size: layout.size,
            scale: layout.scale,
            hold: hold,
          );
          await _send(tester, 'First prompt');
          final reply = chat.reply(_line('First', 0));
          await _pump(tester);
          final tops = await stream(tester, reply, 'First', to: 30);
          // Content only ever moves up as the reply grows (or stays put
          // once held). A post-frame correction shows as a frame where the
          // reply's first line moves down again: the #549 flicker.
          for (var i = 1; i < tops.length; i++) {
            expect(
              tops[i],
              lessThanOrEqualTo(tops[i - 1] + 0.5),
              reason: 'frame $i moved back down: ${tops.sublist(0, i + 1)}',
            );
          }
          // The reply grew well past one screen.
          final scroll = _scroll(tester);
          expect(
            scroll.position.maxScrollExtent,
            greaterThan(scroll.position.viewportDimension),
          );
          final top = _transcriptTop(tester);
          if (hold) {
            // Its first line stopped at the top of the transcript.
            expect(tops.last, inInclusiveRange(top, top + 40));
            expect(
              tops.where((t) => (t - tops.last).abs() < 0.5).length,
              greaterThan(tops.length ~/ 3),
            );
          } else {
            // Followed to the end: the start is long gone above the top
            // and the newest line is on screen.
            expect(tops.last, lessThan(top - 200));
            _expectOnScreen(tester, _text(_line('First', 29)));
            expect(scroll.offset, 0);
          }
          chat.finish();
          await _pump(tester);
          await tester.pumpWidget(const SizedBox());
        });
      }

      testWidgets(
        'releasing the timeline scrubber at the bottom does not kick',
        (tester) async {
          await mount(tester, size: layout.size, scale: layout.scale);
          await _send(tester, 'Last prompt');
          chat.reply('Last short answer');
          chat.finish();
          await _pump(tester, 20);
          final scroll = _scroll(tester);
          expect(scroll.offset, 0);
          final prompt = _text('Last prompt');
          final before = tester.getTopLeft(prompt).dy;
          final rail = tester.getRect(
            find.byKey(const ValueKey('ng-timeline-scrubber')),
          );
          final drag = await tester.startGesture(
            Offset(rail.center.dx, rail.bottom - 4),
          );
          await tester.pump(const Duration(milliseconds: 16));
          // Up into history, then back to the newest marker, then release.
          for (var i = 0; i < 10; i++) {
            await drag.moveBy(Offset(0, -rail.height / 12));
            await tester.pump(const Duration(milliseconds: 16));
          }
          for (var i = 0; i < 14; i++) {
            await drag.moveBy(Offset(0, rail.height / 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await drag.up();
          for (var frame = 0; frame < 30; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(scroll.offset, 0, reason: 'frame $frame');
            expect(tester.getTopLeft(prompt).dy, closeTo(before, 0.5));
          }
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets('the scrubber brings an older prompt to the top', (
        tester,
      ) async {
        await mount(tester, size: layout.size, scale: layout.scale);
        await _send(tester, 'Last prompt');
        chat.reply(_paragraphs('Last', 20));
        chat.finish();
        await _pump(tester, 20);
        final rail = tester.getRect(
          find.byKey(const ValueKey('ng-timeline-scrubber')),
        );
        // The rail's top marker is the oldest loaded prompt.
        await tester.tapAt(Offset(rail.center.dx, rail.top + 12));
        await _pump(tester, 60);
        final prompt = _text('History prompt 0');
        expect(prompt.hitTestable(), findsOneWidget);
        final top = _transcriptTop(tester);
        expect(
          tester.getTopLeft(prompt).dy,
          lessThan(top + (_transcriptBottom(tester) - top) / 3),
        );
        await tester.pumpWidget(const SizedBox());
      });

      for (final hold in [true, false]) {
        testWidgets(
          'a reader scrolled into history keeps their place while a reply '
          'streams (reply start ${hold ? 'held' : 'followed'})',
          (tester) async {
            await mount(
              tester,
              size: layout.size,
              scale: layout.scale,
              hold: hold,
            );
            await _send(tester, 'First prompt');
            final reply = chat.reply(_line('First', 0));
            await _pump(tester);
            // Scroll up into history, then hold on to the lowest history row
            // on screen: a reversed list keeps its bottom edge fixed when the
            // composer changes height at the end of a run.
            final history = [
              for (var i = 11; i >= 0; i--) ...[
                _text('History answer $i'),
                _text('History prompt $i'),
              ],
            ];
            Finder? anchor;
            for (var i = 0; i < 12 && anchor == null; i++) {
              await tester.drag(_transcript, const Offset(0, 160));
              await _pump(tester, 40);
              anchor = history
                  .where((f) => f.hitTestable().evaluate().isNotEmpty)
                  .firstOrNull;
            }
            expect(anchor, isNotNull);
            expect(_scroll(tester).offset, greaterThan(0));
            double place() =>
                _transcriptBottom(tester) - tester.getTopLeft(anchor!).dy;
            final before = place();
            for (final count in [2, 5, 9, 14, 20, 30]) {
              reply.text = _paragraphs('First', count);
              chat.publish();
              for (var frame = 0; frame < 3; frame++) {
                await tester.pump(const Duration(milliseconds: 16));
                expect(
                  place(),
                  closeTo(before, 0.5),
                  reason: '$count paragraphs, frame $frame',
                );
              }
            }
            expect(_jump, hold ? findsOneWidget : findsNothing);
            chat.finish();
            await _pump(tester);
            expect(place(), closeTo(before, 0.5));
            await tester.pumpWidget(const SizedBox());
          },
        );
      }

      testWidgets(
        'Jump to latest shows while a reply is held and resumes following',
        (tester) async {
          await mount(tester, size: layout.size, scale: layout.scale);
          await _send(tester, 'First prompt');
          final reply = chat.reply(_line('First', 0));
          await _pump(tester);
          await stream(tester, reply, 'First', to: 25);
          await _pump(tester);
          // Held at its start; the affordance offers the newest text.
          expect(_text(_line('First', 0)).hitTestable(), findsOneWidget);
          expect(_jump, findsOneWidget);
          final button = tester.getSize(_jump);
          expect(button.width, greaterThanOrEqualTo(48));
          expect(button.height, greaterThanOrEqualTo(48));
          expect(find.byTooltip('Jump to latest'), findsOneWidget);

          await tester.tap(_jump);
          await _pump(tester);
          final scroll = _scroll(tester);
          expect(scroll.offset, 0);
          expect(_jump, findsNothing);
          // Following to the end: more text keeps the newest line in view.
          await stream(tester, reply, 'First', from: 26, to: 32);
          expect(scroll.offset, 0);
          _expectOnScreen(tester, _text(_line('First', 31)));
          chat.finish();
          await _pump(tester);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    });
  }

  testWidgets('a scrub released on the marker it started from is a cancel', (
    tester,
  ) async {
    final viewport = ValueNotifier(const NgTranscriptViewportState());
    addTearDown(viewport.dispose);
    final jumped = <String?>[];
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        home: Scaffold(
          body: NgTimelineScrubber(
            entries: [
              for (var i = 0; i < 6; i++)
                NgTimelinePrompt(itemKey: 'u$i', preview: 'Prompt $i'),
            ],
            viewportState: viewport,
            onJump: (entry) => jumped.add(entry.itemKey),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rail = tester.getRect(
      find.byKey(const ValueKey('ng-timeline-scrubber')),
    );
    Future<void> scrub(List<double> path) async {
      final drag = await tester.startGesture(Offset(rail.center.dx, path[0]));
      for (final y in path.skip(1)) {
        await drag.moveTo(Offset(rail.center.dx, y));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pump();
    }

    // Up into history and back down to the newest marker: no jump.
    await scrub([rail.bottom - 4, rail.center.dy, rail.top + 4, rail.bottom]);
    expect(jumped, isEmpty);
    // A real scrub still commits where it ends.
    await scrub([rail.bottom - 4, rail.center.dy, rail.top + 4]);
    expect(jumped, ['u0']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('scrolling back to the bottom resumes following', (tester) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    final reply = chat.reply(_line('First', 0));
    await _pump(tester);
    await stream(tester, reply, 'First', to: 25);
    final scroll = _scroll(tester);
    expect(scroll.offset, greaterThan(0));
    await tester.fling(_transcript, const Offset(0, -3000), 4000);
    await _pump(tester, 120);
    expect(scroll.offset, 0);
    await stream(tester, reply, 'First', from: 26, to: 30);
    expect(scroll.offset, 0);
    _expectOnScreen(tester, _text(_line('First', 29)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('switching the setting applies to the open chat both ways', (
    tester,
  ) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    var reply = chat.reply(_line('First', 0));
    await _pump(tester);
    await stream(tester, reply, 'First', to: 20);
    expect(_jump, findsOneWidget);

    // Off: the affordance goes and the next reply follows to the end.
    nextGenReplyStartInView.value = false;
    await _pump(tester);
    expect(_jump, findsNothing);
    chat.finish();
    await _send(tester, 'Second prompt');
    reply = chat.reply(_line('Second', 0));
    await _pump(tester);
    await stream(tester, reply, 'Second', to: 20);
    expect(_scroll(tester).offset, 0);
    _expectOnScreen(tester, _text(_line('Second', 19)));
    expect(_jump, findsNothing);

    // On again: the next reply stops at its start.
    nextGenReplyStartInView.value = true;
    await _pump(tester);
    chat.finish();
    await _send(tester, 'Third prompt');
    reply = chat.reply(_line('Third', 0));
    await _pump(tester);
    await stream(tester, reply, 'Third', to: 20);
    expect(_text(_line('Third', 0)).hitTestable(), findsOneWidget);
    expect(_scroll(tester).offset, greaterThan(0));
    expect(_jump, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    '#577: sending while the keyboard closes keeps the held line still',
    (tester) async {
      await mount(tester);
      addTearDown(tester.view.resetViewInsets);

      // Keyboard open while composing in an existing conversation.
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      await _pump(tester, 4);

      await tester.enterText(find.byType(TextField).last, 'Keyboard prompt');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await _pump(tester, 2);

      // The reply streams at ~100 tok/s while the keyboard animates closed.
      final reply = chat.reply(_line('Keyboard', 0));
      final tops = <double>[];
      for (var frame = 0; frame <= 40; frame++) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: (340 - frame * 24).clamp(0, 340).toDouble(),
        );
        if (frame % 2 == 0 && frame ~/ 2 + 1 <= 20) {
          reply.text = _paragraphs('Keyboard', frame ~/ 2 + 1);
          chat.publish();
        }
        await tester.pump(const Duration(milliseconds: 16));
        final first = _text(_line('Keyboard', 0));
        if (tester.any(first)) tops.add(tester.getTopLeft(first).dy);
      }

      // Once the held line reaches the top of the transcript it must stay
      // there: viewport growth from the closing keyboard may not push it
      // down again until the next correction (the #577 jitter).
      final top = _transcriptTop(tester);
      final pinned = tops.indexWhere((t) => t >= top && t <= top + 40);
      expect(
        pinned,
        greaterThanOrEqualTo(0),
        reason: 'reply start never held: $tops',
      );
      for (var i = pinned + 1; i < tops.length; i++) {
        expect(
          tops[i],
          lessThanOrEqualTo(tops[i - 1] + 0.5),
          reason: 'frame $i moved back down: $tops',
        );
      }
      expect(tops.last, inInclusiveRange(top, top + 40));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    '#577: a reply shorter than the full viewport never overscrolls past '
    'the end',
    (tester) async {
      await mount(tester);
      addTearDown(tester.view.resetViewInsets);

      // Keyboard open while composing in an existing conversation.
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      await _pump(tester, 4);

      await tester.enterText(find.byType(TextField).last, 'Short prompt');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await _pump(tester, 2);

      // The reply outgrows the keyboard-open viewport but ends shorter
      // than the full viewport: the pin must release at the end instead of
      // overscrolling into a blank gap below the last message.
      final reply = chat.reply(_line('Short', 0));
      for (var frame = 0; frame <= 40; frame++) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: (340 - frame * 24).clamp(0, 340).toDouble(),
        );
        if (frame % 2 == 0 && frame ~/ 2 + 1 <= 4) {
          reply.text = _paragraphs('Short', frame ~/ 2 + 1);
          chat.publish();
        }
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          _scroll(tester).position.pixels,
          greaterThanOrEqualTo(-0.5),
          reason: 'frame $frame overscrolled past the end',
        );
      }
      expect(_scroll(tester).position.pixels, lessThanOrEqualTo(0.5));
      await tester.pumpWidget(const SizedBox());
    },
  );
}
