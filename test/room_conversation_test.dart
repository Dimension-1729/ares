import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:hermes_android/core/widgets/markdown_code_block.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';
import 'package:hermes_android/core/render/sandbox_webview.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_conversation_history.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart' show loadResponsiveCaptureFonts;

RoomLogEvent event(
  int seq, {
  String kind = 'message.member',
  String id = 'm-ops',
  String? text,
}) => RoomLogEvent(
  seq: seq,
  eventId: 'event-$seq',
  kind: kind,
  actor: id,
  actorKind: kind == 'message.user' ? 'user' : 'member',
  payload: {'text': text ?? 'Message $seq', 'member_id': id},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final bytes = await File(
      'assets/fonts/geist/GeistMono-Regular.ttf',
    ).readAsBytes();
    await (FontLoader(
      'monospace',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    // Flutter's headless engine has no Android system fallback. Supplement
    // Geist with the host's real Arabic font for the optional RTL capture.
    final arabic = File('/System/Library/Fonts/SFArabic.ttf');
    if (await arabic.exists()) {
      final fallback = await arabic.readAsBytes();
      await (FontLoader(
        'AresCaptureArabic',
      )..addFont(Future.value(ByteData.sublistView(fallback)))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'reads beyond first 60 events, then incrementally deduplicates replies',
    () async {
      final rows = List.generate(150, (i) => event(i + 1));
      final starts = <int>[];
      Future<RoomLog> read(int? since, int limit) async {
        starts.add(since ?? 0);
        final out = rows
            .where((e) => e.seq > (since ?? 0))
            .take(limit)
            .toList();
        final cursor = out.isEmpty ? since ?? 0 : out.last.seq;
        return RoomLog(
          events: out,
          cursor: cursor,
          latestSeq: rows.last.seq,
          hasMore: cursor < rows.last.seq,
        );
      }

      final first = await readRoomConversation(
        read: read,
        isCurrent: () => true,
      );
      expect(first.events.length, 150);
      expect(first.events.last.seq, 150);
      expect(starts, [0, 60, 120]);
      rows.add(event(151));
      final second = await readRoomConversation(
        read: read,
        isCurrent: () => true,
        previous: first.events,
      );
      expect(starts.last, 150);
      expect(second.events.length, 151);
      expect(second.events.last.seq, 151);
    },
  );

  test('long room opens at recent conversation with bounded reads', () async {
    final starts = <int>[];
    final result = await readRoomConversation(
      isCurrent: () => true,
      read: (since, limit) async {
        starts.add(since ?? 0);
        final rows = List.generate(
          limit,
          (i) => event((since ?? 0) + i + 1),
        ).where((e) => e.seq <= 10000).toList();
        final cursor = rows.isEmpty ? since ?? 0 : rows.last.seq;
        return RoomLog(
          events: rows,
          cursor: cursor,
          latestSeq: 10000,
          hasMore: cursor < 10000,
        );
      },
    );
    expect(starts, [0, 9820, 9880, 9940]);
    expect(result.events.first.seq, 9821);
    expect(result.events.last.seq, 10000);
    expect(result.events.length, 180);
  });

  test(
    'malformed cursor cannot loop and superseded owner cannot read next page',
    () async {
      var count = 0;
      await expectLater(
        readRoomConversation(
          isCurrent: () => true,
          read: (since, limit) async {
            count++;
            return const RoomLog(
              events: [],
              cursor: 0,
              latestSeq: 100,
              hasMore: true,
            );
          },
        ),
        throwsStateError,
      );
      expect(count, 1);
      count = 0;
      await expectLater(
        readRoomConversation(
          isCurrent: () => false,
          read: (since, limit) async {
            count++;
            return RoomLog(
              events: [event(1)],
              cursor: 1,
              latestSeq: 100,
              hasMore: true,
            );
          },
        ),
        throwsStateError,
      );
      expect(count, 1);
    },
  );

  test(
    'retry actions are not a currently working or approval-waiting agent',
    () {
      final presentation = RoomConversationPresentation(
        room: const RoomSummary(
          roomId: 'room',
          name: 'Room',
          members: [RoomMember(memberId: 'member', profile: 'ops')],
        ),
        driver: const RoomDriverStatus(
          running: true,
          pendingActions: [
            RoomPendingAction(
              kind: 'retry',
              memberId: 'member',
              taskId: 'attempt',
              executionGeneration: 1,
            ),
          ],
        ),
        events: const [],
        roster: const [],
        avatars: const {},
        looks: const {},
        fresh: true,
      );
      expect(presentation.activeMembers, isEmpty);
    },
  );

  test('room activity is per member and never borrowed from another chat', () {
    const members = [
      RoomMember(
        memberId: 'm-default',
        profile: 'default',
        displayName: 'Ares',
      ),
      RoomMember(memberId: 'm-ops', profile: 'ops', displayName: 'Artemis'),
    ];
    final view = RoomConversationPresentation(
      room: RoomSummary(roomId: 'r', name: 'Fixture', members: members),
      driver: const RoomDriverStatus(
        running: true,
        working: true,
        memberActivity: [
          RoomMemberActivity(
            memberId: 'm-default',
            status: 'running',
            tool: 'terminal',
          ),
        ],
      ),
      events: [],
      roster: [],
      avatars: {},
      looks: {},
      fresh: true,
    );
    expect(view.activity(members.first), AgentActivity.working);
    expect(view.activity(members.last), AgentActivity.idle);
    expect(view.tool(members.first), 'terminal');
    expect(view.tool(members.last), isEmpty);
    expect(
      RoomConversationPresentation.safeTool('https://private.invalid/token=x'),
      isEmpty,
    );
  });

  for (final narrow in [false, true]) {
    testWidgets(
      'conversation, avatars, tool activity and pinned input (narrow=$narrow)',
      (tester) async {
        final size = narrow ? const Size(320, 900) : const Size(430, 960);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final gateway = BotsReviewGateway();
        final room = {
          ...gateway.rooms['room-ops']!,
          'name': 'Fixture group conversation',
          'members': [
            {
              'member_id': 'm-default',
              'profile': 'default',
              'display_name': 'Ares',
            },
            {'member_id': 'm-ops', 'profile': 'ops', 'display_name': 'Artemis'},
          ],
        };
        final log = <Map<String, dynamic>>[
          {
            'seq': 1,
            'event_id': 'u1',
            'kind': 'message.user',
            'actor': {'kind': 'user', 'id': 'viewer'},
            'payload': {'text': 'Please review the release together.'},
          },
          {
            'seq': 2,
            'event_id': 'a1',
            'kind': 'message.member',
            'actor': {'kind': 'member', 'id': 'm-default'},
            'payload': {'text': 'Artemis, can you check the release tests?'},
          },
          {
            'seq': 3,
            'event_id': 'a2',
            'kind': 'message.member',
            'actor': {'kind': 'member', 'id': 'm-ops'},
            'payload': {
              'text':
                  '**Release checked**\n\n- Tests passed\n- Package next\n\n[Docs](https://example.com) · [unsafe](javascript:alert(1))\n\n```dart\nfinal release = "a deliberately long public code line that scrolls horizontally on a phone";\n```\n\n| Item | Status |\n| --- | --- |\n| Release | Checked |\n\n<script>alert(1)</script> ![blocked](file:///private/fixture.png)',
            },
          },
          {
            'seq': 4,
            'event_id': 't1',
            'kind': 'turn.tools',
            'actor': {'kind': 'gateway', 'id': 'gateway'},
            'payload': {
              'member_id': 'm-ops',
              'tools': [
                {
                  'name': 'search_files',
                  'status': 'ok',
                  'duration_s': .4,
                  'arguments': 'PRIVATE_ARGUMENT_NOT_FOR_ROOM',
                  'output': 'PRIVATE_OUTPUT_NOT_FOR_ROOM',
                },
              ],
            },
          },
        ];
        gateway.rooms['room-ops'] = room;
        gateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': room,
                'driver_status': {
                  'running': true,
                  'working': true,
                  'member_activity': [
                    {
                      'member_id': 'm-default',
                      'status': 'running',
                      'tool': 'terminal',
                    },
                    {
                      'member_id': 'm-ops',
                      'status': 'running',
                      'tool': 'search_files',
                    },
                  ],
                },
              },
            };
          }
          if (method == 'groups.log') {
            final rows = log
                .where(
                  (e) => (e['seq'] as int) > (params['since_seq'] as int? ?? 0),
                )
                .toList();
            return {
              'result': {
                'events': rows,
                'cursor': log.last['seq'],
                'latest_seq': log.last['seq'],
                'has_more': false,
              },
            };
          }
          return null;
        };
        final owner = botsReviewOwner(gateway);
        addTearDown(owner.close);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance).copyWith(
              textTheme: nextGenTheme(Brightness.dark, NextGenLook.instance)
                  .textTheme
                  .apply(fontFamilyFallback: const ['AresCaptureArabic']),
            ),
            locale: narrow ? const Locale('ar') : const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(narrow ? 2 : 1),
                disableAnimations: true,
                viewInsets: EdgeInsets.only(bottom: narrow ? 220 : 0),
              ),
              child: child!,
            ),
            home: RepaintBoundary(
              key: boundary,
              child: BotRoomScreen(
                owner: owner,
                route: owner.route(),
                connection: botsReviewConnection,
                room: RoomSummary.fromJson(room),
              ),
            ),
          ),
        );
        await botsShown(tester, find.byKey(const Key('room-message-input')));
        await botsStep(tester, 10);
        expect(
          find.byKey(const Key('room-working-agents-toggle')),
          findsOneWidget,
        );
        expect(find.byType(MarkdownCodeBlock), findsOneWidget);
        expect(find.byType(ResizableMarkdownTable), findsOneWidget);
        expect(find.byType(SandboxWebView), findsNothing);
        expect(
          find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(MarkdownCodeBlock),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is SingleChildScrollView &&
                  w.scrollDirection == Axis.horizontal,
            ),
          ),
          findsOneWidget,
        );
        expect(find.byType(MarkdownBody), findsWidgets);
        expect(find.textContaining('**Release checked**'), findsNothing);
        final rendered = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((w) => w.text.toPlainText())
            .join('\n');
        expect(rendered, contains('Release checked'));
        expect(rendered, contains('Tests passed'));
        final markdown = tester
            .widgetList<MarkdownBody>(find.byType(MarkdownBody))
            .firstWhere((w) => w.data.contains('javascript:'));
        markdown.onTapLink?.call('unsafe', 'javascript:alert(1)', '');
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('room-working-agents-toggle')));
        await botsStep(tester);
        expect(
          find.byKey(const Key('room-working-agent-m-default')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('room-working-agent-m-ops')),
          findsOneWidget,
        );
        expect(find.text('Ares'), findsWidgets);
        expect(find.text('Artemis'), findsWidgets);
        expect(
          find.byKey(const ValueKey('room-agent-avatar-m-default')),
          findsWidgets,
        );
        expect(
          find.byKey(const ValueKey('room-agent-avatar-m-ops')),
          findsWidgets,
        );
        expect(find.text('PRIVATE_ARGUMENT_NOT_FOR_ROOM'), findsNothing);
        expect(find.text('PRIVATE_OUTPUT_NOT_FOR_ROOM'), findsNothing);
        final composer = tester.getRect(
          find.byKey(const Key('room-pinned-composer')),
        );
        expect(composer.bottom, lessThanOrEqualTo(size.height + .1));
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('room-send-button')).hitTestable(),
          findsOneWidget,
        );
        const capture = String.fromEnvironment('ROOM_CONVERSATION_CAPTURE_DIR');
        if (capture.isNotEmpty) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final dir = Directory(capture)..createSync(recursive: true);
            await File(
              '${dir.path}/${narrow ? 'rtl-keyboard' : 'conversation'}.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        // Live polling appends a new reply instead of re-reading the first page.
        log.add({
          'seq': 5,
          'event_id': 'a3',
          'kind': 'message.member',
          'actor': {'kind': 'member', 'id': 'm-default'},
          'payload': {'text': 'New live reply'},
        });
        await tester.pump(const Duration(seconds: 4));
        await botsStep(tester, 8);
        expect(
          find.byKey(const ValueKey('room-conversation-event-5')),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
