import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_agent_mentions.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart' show loadResponsiveCaptureFonts;

TextEditingValue draft(String text, [int? caret]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: caret ?? text.length),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadResponsiveCaptureFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('cursor-local boundaries, selection, composing and replacement', () {
    for (final text in [
      'mail@ops',
      'x@',
      r'\@ops',
      '@@ops',
      '@ops ',
      'plain',
    ]) {
      expect(activeRoomMention(draft(text)), isNull, reason: text);
    }
    for (final text in ['@', 'hi @Op', '(@ops', '\n@peer:ops']) {
      expect(activeRoomMention(draft(text)), isNotNull, reason: text);
    }
    expect(
      activeRoomMention(
        draft('@ops').copyWith(
          selection: const TextSelection(baseOffset: 0, extentOffset: 3),
        ),
      ),
      isNull,
    );
    expect(
      activeRoomMention(
        draft('@ops').copyWith(composing: const TextRange(start: 1, end: 4)),
      ),
      isNotNull,
    );
    final value = draft('before @opZZ after @other', 10);
    final token = activeRoomMention(value)!;
    expect(token.query, 'op');
    final next = replaceRoomMention(value, token, 'peer:canonical');
    expect(next.text, 'before @peer:canonical after @other');
    expect(next.selection.extentOffset, 'before @peer:canonical '.length);
    final typedAfterSelection = next.text.replaceRange(
      next.selection.extentOffset,
      next.selection.extentOffset,
      'please ',
    );
    expect(typedAfterSelection, 'before @peer:canonical please after @other');
    expect(
      replaceRoomMention(
        draft('@'),
        activeRoomMention(draft('@'))!,
        'ops',
      ).text,
      '@ops ',
    );
  });

  test(
    'matches only room identities and canonical handles, title insensitive',
    () {
      const members = [
        RoomMember(
          memberId: 'local',
          profile: 'ops',
          handle: 'canonical',
          displayName: 'Artemis',
        ),
        RoomMember(
          memberId: 'peer',
          profile: 'ops',
          handle: 'peer:ops',
          displayName: 'Remote',
        ),
        RoomMember(
          memberId: 'legacy',
          profile: 'default',
          displayName: 'Artemis',
        ),
      ];
      expect(
        roomMentionMatches(
          members,
          const RoomMentionToken(0, 1, ''),
        ).map((m) => m.memberId),
        ['local', 'peer'],
      );
      expect(
        roomMentionMatches(
          members,
          const RoomMentionToken(0, 3, 'ART'),
        ).single.handle,
        'canonical',
      );
      expect(
        roomMentionMatches(
          members,
          const RoomMentionToken(0, 3, 'PEER'),
        ).single.memberId,
        'peer',
      );
    },
  );

  for (final narrow in [false, true]) {
    testWidgets('BotRoomScreen mention selection and scope narrow=$narrow', (
      tester,
    ) async {
      tester.view.physicalSize = narrow
          ? const Size(320, 900)
          : const Size(430, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gateway = BotsReviewGateway();
      final room = {
        ...gateway.rooms['room-ops']!,
        'members': [
          {
            'member_id': 'local',
            'profile': 'ops',
            'handle': 'canonical',
            'display_name': 'Artemis',
          },
          {
            'member_id': 'peer',
            'profile': 'ops',
            'handle': 'peer:ops',
            'display_name': 'Remote',
            'target': {
              'kind': 'peer',
              'installation_id': 'other',
              'profile': 'ops',
            },
          },
          {
            'member_id': 'legacy',
            'profile': 'default',
            'display_name': 'No handle',
          },
        ],
      };
      gateway.rooms['room-ops'] = room;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      Future<void> mount(Map<String, dynamic> current) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            locale: narrow ? const Locale('ar') : const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(narrow ? 2 : 1),
                viewInsets: EdgeInsets.only(bottom: narrow ? 220 : 0),
              ),
              child: child!,
            ),
            home: BotRoomScreen(
              owner: owner,
              route: owner.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(current),
            ),
          ),
        );
        await botsShown(tester, find.byKey(const Key('room-message-input')));
        await botsStep(tester, 8);
      }

      await mount(room);
      final input = find.byKey(const Key('room-message-input'));
      await tester.enterText(input, '@');
      await tester.pump();
      expect(find.byKey(const Key('room-mention-local')), findsOneWidget);
      expect(find.byKey(const Key('room-mention-peer')), findsOneWidget);
      expect(find.byKey(const Key('room-mention-legacy')), findsNothing);
      expect(
        find.byKey(const Key('room-send-button')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      final picker = find.byKey(const Key('room-mention-picker'));
      expect(tester.getSize(picker).height, lessThanOrEqualTo(180));
      await tester.enterText(input, '@aRt');
      final composingController = tester.widget<TextField>(input).controller!;
      composingController.value = composingController.value.copyWith(
        composing: const TextRange(start: 1, end: 4),
      );
      await tester.pump();
      expect(find.byKey(const Key('room-mention-local')), findsOneWidget);
      expect(
        composingController.value.composing,
        const TextRange(start: 1, end: 4),
      );
      expect(find.byKey(const Key('room-mention-peer')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('room-mention-local')));
      await tester.tap(find.byKey(const Key('room-mention-local')));
      await tester.pump();
      final field = tester.widget<TextField>(input);
      expect(field.controller!.text, '@canonical ');
      expect(field.controller!.value.composing.isCollapsed, isTrue);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(picker, findsNothing);
      field.controller!.selection = const TextSelection.collapsed(offset: 4);
      await tester.pump();
      expect(picker, findsNothing, reason: 'completed token stays dismissed');
      await tester.enterText(input, '@canonical and @PE');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('room-mention-peer')));
      await tester.tap(find.byKey(const Key('room-mention-peer')));
      await tester.pump();
      expect(field.controller!.text, '@canonical and @peer:ops ');
      field.controller!.selection = const TextSelection.collapsed(offset: 4);
      await tester.pump();
      expect(
        picker,
        findsNothing,
        reason: 'earlier completed tags stay dismissed',
      );
      await tester.enterText(input, 'before @arZZ after @peer:ops');
      field.controller!.selection = const TextSelection.collapsed(offset: 10);
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('room-mention-local')));
      await tester.tap(find.byKey(const Key('room-mention-local')));
      await tester.pump();
      expect(field.controller!.text, 'before @canonical after @peer:ops');
      await tester.enterText(input, 'mail@ar');
      await tester.pump();
      expect(picker, findsNothing);
      await tester.enterText(input, '@');
      field.controller!.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 1,
      );
      await tester.pump();
      expect(picker, findsNothing);
      field.controller!.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();
      expect(picker, findsOneWidget);
      final replacement = {
        ...room,
        'room_id': 'replacement',
        'members': [
          {
            'member_id': 'new',
            'profile': 'new',
            'handle': 'new',
            'display_name': 'New room',
          },
        ],
      };
      gateway.rooms['replacement'] = replacement;
      await mount(replacement);
      await tester.enterText(input, '@');
      await tester.pump();
      expect(find.byKey(const Key('room-mention-local')), findsNothing);
      expect(find.byKey(const Key('room-mention-new')), findsOneWidget);
      final disbanded = {
        ...replacement,
        'room_id': 'closed',
        'disbanded_at': 123.0,
      };
      gateway.rooms['closed'] = disbanded;
      await mount(disbanded);
      final disabled = tester.widget<TextField>(input);
      disabled.controller!.value = draft('@');
      await tester.pump();
      expect(disabled.enabled, isFalse);
      expect(picker, findsNothing);
      expect(gateway.calls.where((c) => c.method == 'groups.send'), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
