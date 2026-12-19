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
import 'package:shared_preferences/shared_preferences.dart';

class _Chat extends NgChatController {
  _Chat(super.gateway) : super(sessionId: 'stored');

  int _next = 0;
  bool historyWindow = false;

  @override
  bool get viewingHistoryWindow => historyWindow;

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

  @override
  Future<void> steer(String text) async {
    await send(text);
  }

  @override
  Future<void> stopAndSend(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
  }) async {
    await send(
      text,
      attachments: attachments,
      composerImageText: composerImageText,
    );
  }

  Future<void> _reloadReturningToLatest() async {
    historyWindow = false;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    items
      ..clear()
      ..add(NgUserItem('tail-u', 'Tail prompt'))
      ..add(NgAssistantItem('tail-a')..text = _paragraphs('Tail', 40));
    publish();
  }

  @override
  Future<void> returnToLatest() => _reloadReturningToLatest();
}

String _paragraphs(String label, int count) => List.generate(
  count,
  (i) => '$label paragraph $i. A readable line of reply text.',
).join('\n\n');

Future<void> _pump(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

final _transcript = find.byKey(const ValueKey('ng-transcript'));

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send'));
  await _pump(tester);
}

void main() {
  late NextGenGateway gateway;
  late _Chat chat;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gateway = NextGenGateway(
      SavedConnection(
        id: 'scroll-fixture',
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
    chat.dispose();
    gateway.dispose();
  });

  Future<void> mount(WidgetTester tester, {bool offstage = false}) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final prefs = await SharedPreferences.getInstance();
    final view = NgChatView(chat: chat);
    await tester.pumpWidget(
      MaterialApp(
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
          child: offstage ? Offstage(offstage: true, child: view) : view,
        ),
      ),
    );
    await _pump(tester);
  }

  testWidgets('a long reply opens at its start and stays there while streaming', (
    tester,
  ) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    final reply = chat.reply('Short reply');
    await _pump(tester);
    expect(
      find.text('Short reply', findRichText: true).hitTestable(),
      findsOneWidget,
    );

    reply.text = _paragraphs('First', 40);
    chat.publish();
    await _pump(tester);
    final start = find.text(
      'First paragraph 0. A readable line of reply text.',
      findRichText: true,
    );
    final before = tester.getTopLeft(start).dy;
    expect(
      before,
      inInclusiveRange(
        tester.getTopLeft(_transcript).dy,
        tester.getTopLeft(_transcript).dy + 50,
      ),
    );

    reply.text = _paragraphs('First', 70);
    chat.publish();
    await _pump(tester);
    expect(tester.getTopLeft(start).dy, closeTo(before, 1));

    chat.finish();
    await _pump(tester);
    expect(tester.getTopLeft(start).dy, closeTo(before, 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a second explicit send reveals the next reply from its start', (
    tester,
  ) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    chat.reply(_paragraphs('First', 40));
    await _pump(tester);
    chat.finish();
    await _pump(tester);

    await _send(tester, 'Second prompt');
    chat.reply(_paragraphs('Second', 50));
    await _pump(tester);
    expect(
      find
          .text(
            'Second paragraph 0. A readable line of reply text.',
            findRichText: true,
          )
          .hitTestable(),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('scrolling within a reply preserves the passage across chunks', (
    tester,
  ) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    final reply = chat.reply(_paragraphs('First', 40));
    await _pump(tester);
    await tester.drag(_transcript, const Offset(0, -180));
    await _pump(tester, 40);
    final start = find.text(
      'First paragraph 0. A readable line of reply text.',
      findRichText: true,
    );
    final before = tester.getTopLeft(start).dy;
    expect(before, lessThan(tester.getTopLeft(_transcript).dy));

    for (final count in [45, 50, 60]) {
      reply.text = _paragraphs('First', count);
      chat.publish();
      await _pump(tester);
      expect(tester.getTopLeft(start).dy, closeTo(before, 1));
    }
    chat.finish();
    await _pump(tester);
    expect(tester.getTopLeft(start).dy, closeTo(before, 1));
    await tester.pumpWidget(const SizedBox());
  });

  for (final choice in ['idle', 'steer', 'stop']) {
    testWidgets('an explicit $choice send resumes reply-start following', (
      tester,
    ) async {
      await mount(tester);
      await _send(tester, 'First prompt');
      chat.reply(_paragraphs('First', 40));
      await _pump(tester);
      if (choice == 'idle') {
        chat.finish();
        await _pump(tester);
      }
      await tester.drag(_transcript, const Offset(0, 250));
      await _pump(tester, 40);

      await _send(tester, 'Second prompt');
      if (choice != 'idle') {
        await _pump(tester, 32);
        await tester.tap(
          find.byIcon(
            choice == 'steer' ? Icons.alt_route : Icons.stop_circle_outlined,
          ),
        );
        await _pump(tester, 32);
      }
      chat.reply(_paragraphs('Second', 50));
      await _pump(tester);
      expect(
        find
            .text(
              'Second paragraph 0. A readable line of reply text.',
              findRichText: true,
            )
            .hitTestable(),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('an incoming long reply does not displace a reader in history', (
    tester,
  ) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    chat.reply(_paragraphs('First', 40));
    await _pump(tester);
    await tester.drag(_transcript, const Offset(0, 250));
    await _pump(tester, 40);
    final prompt = find.text('First prompt');
    final before = tester.getTopLeft(prompt).dy;
    expect(prompt.hitTestable(), findsOneWidget);

    await chat.send('Remote prompt');
    chat.reply(_paragraphs('Remote', 100));
    await _pump(tester, 60);
    expect(tester.getTopLeft(prompt).dy, closeTo(before, 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('find navigation is not overridden by streaming', (tester) async {
    await mount(tester);
    await _send(tester, 'First prompt');
    final reply = chat.reply(_paragraphs('First', 40));
    await _pump(tester);
    // Default toolbar: Find is an overflow-menu command, not an icon.
    expect(find.byTooltip('Find in transcript'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find in transcript'));
    await _pump(tester);
    await tester.enterText(
      find.byKey(const Key('transcript-query')),
      'History answer 8',
    );
    await _pump(tester, 60);
    final match = find.descendant(
      of: _transcript,
      matching: find.text('History answer 8', findRichText: true),
    );
    expect(match.hitTestable(), findsOneWidget);
    final before = tester.getTopLeft(match).dy;

    reply.text = _paragraphs('First', 60);
    chat.publish();
    await _pump(tester, 60);
    expect(tester.getTopLeft(match).dy, closeTo(before, 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'history windows and offstage routes do not jump or throw on chat updates',
    (tester) async {
      await mount(tester);
      chat.historyWindow = true;
      chat.reply(_paragraphs('Windowed', 40));
      await _pump(tester);
      final scroll = tester.widget<ListView>(_transcript).controller!;
      expect(scroll.offset, 0);

      await mount(tester, offstage: true);
      chat.historyWindow = false;
      chat.reply(_paragraphs('Hidden', 20));
      await _pump(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'jump to latest pins the viewport to the true bottom after a history-window reload',
    (tester) async {
      await mount(tester);
      final scroll = tester.widget<ListView>(_transcript).controller!;
      chat.historyWindow = true;
      chat.publish();
      await _pump(tester);
      expect(find.byKey(const ValueKey('ng-history-window-banner')), findsOneWidget);
      final extent = scroll.position.maxScrollExtent;
      expect(extent, greaterThan(0));
      scroll.jumpTo(extent);
      await _pump(tester);
      expect(scroll.offset, greaterThan(0));
      await tester.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await _pump(tester, 60);
      expect(scroll.offset, 0);
      // A streamed reply after the reload keeps following at the bottom.
      chat.reply(_paragraphs('After', 20));
      await _pump(tester, 60);
      expect(scroll.offset, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
