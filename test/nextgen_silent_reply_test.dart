// #540: an assistant reply that is exactly `[SILENT]` (the cron prompt
// contract's "nothing to report" token) never shows in NextGen: not from
// history, not while it streams, not as a notification, not read aloud and
// not as an unread mark. A user-typed `[SILENT]` survives, and the
// controller's ingress items keep the row (projection only).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/auto_speak_replies.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/read_aloud.dart';
import 'package:hermes_android/nextgen/data/seen_chats.dart';
import 'package:hermes_android/nextgen/data/silent_reply.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/voice_live_harness.dart';

class _RecordingReadAloud extends NgReadAloud {
  _RecordingReadAloud() : super(speaker: HarnessReplySpeaker());
  final reads = <String>[];
  @override
  Future<void> read(String key, String text) async => reads.add(text);
}

NgAssistantItem _reply(String text, {bool open = false}) =>
    NgAssistantItem('a', open: open)..text = text;

Finder _silentText() => find.textContaining('[SILENT]', findRichText: true);

Session _session(String id, double lastActive) => Session(
  id: id,
  title: 'Cron',
  model: '',
  source: 'cron',
  messageCount: 2,
  isActive: false,
  preview: '',
  startedAt: 1,
  lastActive: lastActive,
);

void main() {
  group('silent reply rules', () {
    test('exact token after trimming, nothing else', () {
      expect(ngIsSilentText('[SILENT]'), isTrue);
      expect(ngIsSilentText('  [SILENT]\n'), isTrue);
      expect(ngIsSilentText('[SILENT] nothing new'), isFalse);
      expect(ngIsSilentText('[silent]'), isFalse);
      expect(ngIsSilentText('Status: [SILENT]'), isFalse);
      expect(ngIsSilentText(''), isFalse);
      expect(ngIsSilentText('${' ' * 100}[SILENT]'), isFalse);
    });

    test('a streaming prefix hides only while the reply is open', () {
      expect(ngSilentReplyText(_reply('[', open: true)), isTrue);
      expect(ngSilentReplyText(_reply('[SIL', open: true)), isTrue);
      expect(ngSilentReplyText(_reply('[SILENT]', open: true)), isTrue);
      expect(ngSilentReplyText(_reply('[SIX', open: true)), isFalse);
      expect(ngSilentReplyText(_reply('', open: true)), isFalse);
      // Finished: a prefix is real content.
      expect(ngSilentReplyText(_reply('[SIL')), isFalse);
      expect(ngSilentReplyText(_reply('[SILENT]')), isTrue);
    });

    test('a reply that also used tools or thought keeps its row', () {
      final tooled = _reply('[SILENT]')
        ..tools.add(NgTool(id: 't1', name: 'cron_check'));
      final thought = _reply('[SILENT]')..reasoning = 'Nothing changed.';
      expect(ngIsSilentReplyItem(tooled), isFalse);
      expect(ngIsSilentReplyItem(thought), isFalse);
      expect(ngSilentReplyText(tooled), isTrue);
      expect(ngIsSilentReplyItem(_reply('[SILENT]')), isTrue);
    });

    test('a user-typed token is never hidden', () {
      final user = NgUserItem('u', '[SILENT]');
      expect(ngIsSilentReplyItem(user), isFalse);
    });

    test('nothing to hide returns the same list', () {
      final items = <NgItem>[_reply('Hello')];
      expect(identical(ngWithoutSilentReplies(items), items), isTrue);
    });
  });

  group('controller projection', () {
    test('history keeps the row in items but projects it out', () {
      final gateway = HarnessGateway(harnessNextGenConnection());
      final chat = NgChatController(gateway, sessionId: 'cron');
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      chat.debugApplyHistory(const [
        {'role': 'user', 'content': '[SILENT]'},
        {'role': 'assistant', 'content': '[SILENT]'},
        {'role': 'user', 'content': 'Check again'},
        {'role': 'assistant', 'content': 'All good.'},
      ]);
      final assistants = chat.items.whereType<NgAssistantItem>().toList();
      expect(assistants.map((i) => i.text), ['[SILENT]', 'All good.']);
      final shown = chat.transcriptItems;
      expect(shown.whereType<NgAssistantItem>().map((i) => i.text), [
        'All good.',
      ]);
      expect(shown.whereType<NgUserItem>().map((i) => i.text), [
        '[SILENT]',
        'Check again',
      ]);
      expect(ngTurnEndedSilently(chat), isFalse);
    });

    test('a turn ending in the token is silent; a failed one is not', () {
      final gateway = HarnessGateway(harnessNextGenConnection());
      final chat = NgChatController(gateway, sessionId: 'cron');
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      chat.debugApplyHistory(const [
        {'role': 'user', 'content': 'Heartbeat'},
        {'role': 'assistant', 'content': ' [SILENT] '},
      ]);
      expect(ngTurnEndedSilently(chat), isTrue);
      chat.lastTurnFailed = true;
      expect(ngTurnEndedSilently(chat), isFalse);
    });
  });

  group('unread', () {
    test('a silent turn does not make a read chat unread', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = NgSeenStore(prefs, 'c1');
      final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
      store.markLooked('cron', now - 60);
      final after = _session('cron', now - 1);
      // Without the guard the new activity reads as unread.
      expect(store.chats.isUnread(after), isTrue);
      ngKeepSilentTurnSeen(store, 'cron', row: after, wasUnread: false);
      expect(store.chats.isUnread(after), isFalse);
    });

    test('a chat that already had unseen progress stays unread', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = NgSeenStore(prefs, 'c1');
      final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
      store.markLooked('cron', now - 60);
      final row = _session('cron', now - 1);
      ngKeepSilentTurnSeen(store, 'cron', row: row, wasUnread: true);
      expect(store.chats.isUnread(row), isTrue);
    });
  });

  group('NextGen view', () {
    late HarnessGateway gateway;
    late _RecordingReadAloud reader;

    setUp(() {
      SharedPreferences.setMockInitialValues({'verbose_mode': false});
      autoSpeakRepliesEnabled.value = true;
      AutoReadLedger.reset();
      gateway = HarnessGateway(harnessNextGenConnection());
      reader = _RecordingReadAloud();
    });

    tearDown(() => autoSpeakRepliesEnabled.value = false);

    Future<void> show(WidgetTester tester, NgChatController chat) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [gateway.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Scaffold(
              body: NgChatView(
                chat: chat,
                onOpenSidebar: () {},
                onNewChat: () {},
                readAloudFactory: () => reader,
              ),
            ),
          ),
        ),
      );
      await settleLive(tester);
    }

    void emit(String type, [Map<String, dynamic>? data]) => gateway.debugEmit(
      StreamEvent(type: type, data: data ?? const {}, sessionId: 'stored'),
    );

    NgChatController chatWith(List<Map<String, dynamic>> rows) =>
        NgChatController(gateway, sessionId: 'stored')
          ..runtimeId = 'stored'
          ..debugApplyHistory(rows);

    testWidgets('history reload hides the reply; a user token survives', (
      tester,
    ) async {
      final chat = chatWith(const [
        {'role': 'user', 'content': '[SILENT]'},
        {'role': 'assistant', 'content': '[SILENT]'},
        {'role': 'user', 'content': 'Next'},
        {'role': 'assistant', 'content': 'Visible answer.'},
      ]);
      await show(tester, chat);
      // Only the user's own bubble carries the token.
      expect(_silentText(), findsOneWidget);
      expect(
        find.textContaining('Visible answer.', findRichText: true),
        findsWidgets,
      );
      await unmountLive(tester);
    });

    testWidgets('a streaming [SILENT] never flashes and is never read', (
      tester,
    ) async {
      final chat = chatWith(const [
        {'role': 'user', 'content': 'Q'},
        {'role': 'assistant', 'content': 'Old reply.'},
      ]);
      await show(tester, chat);
      emit('message.start');
      await settleLive(tester);
      for (final piece in ['[', 'SIL', 'ENT', ']']) {
        emit('message.delta', {'text': piece});
        await settleLive(tester);
        expect(find.textContaining('[SIL', findRichText: true), findsNothing);
        expect(find.textContaining('[', findRichText: true), findsNothing);
      }
      emit('message.complete', {'status': 'complete'});
      await settleLive(tester);
      expect(_silentText(), findsNothing);
      expect(reader.reads, isEmpty);
      expect(ngTurnEndedSilently(chat), isTrue);
      expect(chat.items.whereType<NgAssistantItem>().last.text, '[SILENT]');
      await unmountLive(tester);
    });

    testWidgets('a reply that only starts like the token shows and reads', (
      tester,
    ) async {
      final chat = chatWith(const [
        {'role': 'user', 'content': 'Q'},
        {'role': 'assistant', 'content': 'Old reply.'},
      ]);
      await show(tester, chat);
      emit('message.start');
      await settleLive(tester);
      emit('message.delta', {'text': '[SI'});
      await settleLive(tester);
      expect(find.textContaining('[SI', findRichText: true), findsNothing);
      emit('message.delta', {'text': 'DE] note: disk is full.'});
      await settleLive(tester);
      expect(
        find.textContaining('[SIDE] note', findRichText: true),
        findsWidgets,
      );
      emit('message.complete', {'status': 'complete'});
      await settleLive(tester);
      expect(reader.reads, ['[SIDE] note: disk is full.']);
      expect(ngTurnEndedSilently(chat), isFalse);
      await unmountLive(tester);
    });
  });
}
