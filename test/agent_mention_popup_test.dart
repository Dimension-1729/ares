import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/user_question.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/markdown_prose.dart';

void main() {
  tearDown(() {
    asksYouHighlightEnabled.value = true;
  });

  test('a question to the reader is marked, a question to an agent is not', () {
    expect(messageAsksTheUser('Can you check the build?'), isTrue);
    expect(messageAsksTheUser('Should I ship this?'), isTrue);
    expect(messageAsksTheUser('What do you think\uFF1F'), isTrue);
    expect(messageAsksTheUser('@ares can you check the build?'), isFalse);
    expect(messageAsksTheUser('The build is ready.'), isFalse);
    expect(messageAsksTheUser('See `can you?` in the sample.'), isFalse);
    expect(
      messageAsksTheUser('```\ncan you?\n```\nThe log is attached.'),
      isFalse,
    );
    expect(messageAsksTheUser('The log is attached.\n\nCan you look?'), isTrue);
    expect(messageAsksTheUser('Waiting on you.'), isTrue);
    expect(messageAsksTheUser('Waiting for you to pick one.'), isTrue);
    expect(messageAsksTheUser('This is a decision for you.'), isTrue);
    expect(messageAsksTheUser('This is your decision.'), isTrue);
    expect(messageAsksTheUser('Your call.'), isTrue);
    expect(messageAsksTheUser("It's up to you."), isTrue);
    expect(messageAsksTheUser('I need your approval.'), isTrue);
    expect(messageAsksTheUser('Need you to decide.'), isTrue);
    expect(messageAsksTheUser('I made the decision for you.'), isFalse);
    expect(messageAsksTheUser('Waiting on the build.'), isFalse);
    expect(messageAsksTheUser('Your call stack overflowed.'), isFalse);
    expect(messageAsksTheUser('@ares is waiting on you.'), isFalse);
    expect(
      messageAsksTheUser("I haven't touched anything \u2014 that's your call."),
      isTrue,
    );
    expect(messageAsksTheUser('Decisions for you:'), isTrue);
    expect(
      messageAsksTheUser('I still need your answer on the server.'),
      isTrue,
    );
    expect(messageAsksTheUser('Two things I need from you'), isTrue);
    expect(messageAsksTheUser('The choice is yours.'), isTrue);
    expect(messageAsksTheUser('The question is yours, Sam.'), isTrue);
    expect(
      messageAsksTheUser('That part is on hold until you answer.'),
      isTrue,
    );
    expect(messageAsksTheUser("This can't be finished without you."), isTrue);
    expect(
      messageAsksTheUser("Hera won't copy it without your say-so."),
      isTrue,
    );
    expect(messageAsksTheUser('One item was deferred to you.'), isTrue);
    expect(messageAsksTheUser('No action needed from you, Sam.'), isFalse);
    expect(
      messageAsksTheUser("The other items don't need a decision from you."),
      isFalse,
    );
    expect(messageAsksTheUser("You don't need to press Continue."), isFalse);
  });

  testWidgets('a known @ tag is accented and opens the agent card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NgMarkdownProse(
            text: 'Ask @ares about the mail ares@example.com and `@ares`.',
            isAgentMention: (handle) => handle.toLowerCase() == 'ares',
            onAgentMention: (handle) {
              showDialog<void>(
                context: tester.element(find.byType(Scaffold)),
                builder: (context) => AlertDialog(
                  key: ValueKey('opened-$handle'),
                  content: Text(handle),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('agent-mention-ares')), findsOneWidget);
    expect(find.byKey(const ValueKey('agent-mention-example')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('agent-mention-ares')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('opened-ares')), findsOneWidget);
  });

  testWidgets(
    'a group message asking you is marked, and the tag opens status',
    (tester) async {
      const members = [
        RoomMember(
          memberId: 'ares',
          profile: 'ares',
          handle: 'ares',
          displayName: 'Ares',
        ),
      ];
      final presentation = RoomConversationPresentation(
        room: const RoomSummary(
          roomId: 'room-1',
          name: 'Pantheon',
          members: members,
        ),
        driver: const RoomDriverStatus(
          running: true,
          memberActivityAvailable: true,
          observation: RoomDiscussionObservation(
            status: RoomObservationStatus.running,
          ),
          memberActivity: [
            RoomMemberActivity(memberId: 'ares', status: 'working', tool: ''),
          ],
        ),
        events: const [],
        roster: const [],
        avatars: const {},
        looks: const {},
        fresh: true,
        authoritativeObservation: true,
      );
      final asking = RoomLogEvent.fromJson({
        'seq': 1,
        'event_id': 'ask',
        'kind': 'message.member',
        'actor': {'id': 'ares', 'kind': 'member', 'profile': 'ares'},
        'payload': {'member_id': 'ares', 'text': 'Can you review this?'},
      });
      final tagging = RoomLogEvent.fromJson({
        'seq': 2,
        'event_id': 'tag',
        'kind': 'message.member',
        'actor': {'id': 'ares', 'kind': 'member', 'profile': 'ares'},
        'payload': {
          'member_id': 'ares',
          'text': '@ares can you take the next one?',
        },
      });
      final mine = RoomLogEvent.fromJson({
        'seq': 3,
        'event_id': 'mine',
        'kind': 'message.user',
        'actor': {'id': 'desktop', 'kind': 'user'},
        'payload': {'text': 'Can you see this?'},
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                RoomConversationEvent(
                  event: asking,
                  presentation: presentation,
                ),
                RoomConversationEvent(
                  event: tagging,
                  presentation: presentation,
                ),
                RoomConversationEvent(event: mine, presentation: presentation),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('asks-you-1')), findsOneWidget);
      expect(find.text('Asking you'), findsOneWidget);
      expect(find.byKey(const ValueKey('asks-you-2')), findsNothing);
      expect(find.byKey(const ValueKey('asks-you-3')), findsNothing);
      expect(find.byKey(const ValueKey('agent-mention-ares')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('agent-mention-ares')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('agent-mention-popup')), findsOneWidget);
      expect(find.text('Ares'), findsWidgets);
      expect(
        find.byKey(const ValueKey('agent-mention-status')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('agent-mention-status')))
            .data,
        'Working',
      );

      asksYouHighlightEnabled.value = false;
      await tester.pump();
      expect(find.byKey(const ValueKey('asks-you-1')), findsNothing);
      asksYouHighlightEnabled.value = true;
      await tester.pump();
      expect(find.byKey(const ValueKey('asks-you-1')), findsOneWidget);
    },
  );
}
