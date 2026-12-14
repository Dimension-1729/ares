// Tests for Item 2: sticky prompt header in NextGen chat transcripts.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sticky_prompt_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

String _longReply(String tag) => List.generate(
  40,
  (i) => '$tag paragraph $i with enough detail to span a tall agent turn.',
).join('\n\n');

void main() {
  testWidgets(
    'pins the owning human prompt below the AppBar while reading a long agent reply, and tapping jumps back to it',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final gateway = NextGenGateway(_conn());
      final chat = NgChatController(gateway, sessionId: 's1', title: 'Sticky');
      addTearDown(gateway.dispose);
      addTearDown(chat.dispose);

      const promptText =
          'Build a streaming JSON parser with strict error recovery and line numbers';
      chat.debugApplyHistory([
        {'id': 1, 'role': 'user', 'content': promptText},
        {'id': 2, 'role': 'assistant', 'content': _longReply('Parser')},
      ]);

      await t.pumpWidget(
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
            child: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      // At the bottom of a long reply, the human prompt is scrolled off top.
      final header = find.byKey(const ValueKey('ng-sticky-prompt-header'));
      expect(header, findsOneWidget);
      expect(
        find.descendant(of: header, matching: find.text(promptText)),
        findsOneWidget,
      );

      // Must sit below the AppBar, never covering it.
      final appBarRect = t.getRect(find.byType(AppBar));
      final headerRect = t.getRect(header);
      expect(headerRect.top, greaterThanOrEqualTo(appBarRect.bottom - 0.5));

      // Semantics label exposes the jump action and prompt text.
      expect(
        find.bySemanticsLabel('Jump to prompt: $promptText'),
        findsOneWidget,
      );

      // Tapping jumps back to the prompt bubble; sticky header then hides.
      await t.tap(header);
      await t.pumpAndSettle();
      expect(header, findsNothing);
    },
  );

  testWidgets(
    'scrolling through turns does not rebuild the transcript list widget',
    (t) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final items = <NgItem>[
        NgUserItem('u1', 'First prompt'),
        NgAssistantItem('a1', open: false)..text = _longReply('One'),
        NgUserItem('u2', 'Second prompt'),
        NgAssistantItem('a2', open: false)..text = _longReply('Two'),
      ];

      var listBuilds = 0;
      String? jumped;

      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: Scaffold(
            body: NgStickyPromptOverlay(
              scroll: scroll,
              items: items,
              running: false,
              onJumpToPrompt: (key) => jumped = key,
              child: Builder(
                builder: (_) {
                  listBuilds++;
                  return ListView.builder(
                    controller: scroll,
                    reverse: true,
                    itemCount: items.length,
                    itemBuilder: (_, index) {
                      final item = items[items.length - 1 - index];
                      return SizedBox(
                        height: item is NgUserItem ? 60 : 900,
                        child: Text(
                          item is NgUserItem
                              ? item.text
                              : (item as NgAssistantItem).text,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final initialBuilds = listBuilds;
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-sticky-prompt-header')),
          matching: find.text('Second prompt'),
        ),
        findsOneWidget,
      );

      // Scroll through multiple frames across both turns, stopping mid-turn in
      // a1 (total height 1920, viewport 600, so offset 800 places u1 well above
      // the top edge while a1 fills the viewport).
      for (final offset in [100.0, 250.0, 500.0, 700.0, 800.0]) {
        scroll.jumpTo(offset);
        await t.pump();
        await t.pump();
      }
      expect(listBuilds, initialBuilds);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-sticky-prompt-header')),
          matching: find.text('First prompt'),
        ),
        findsOneWidget,
      );

      await t.tap(find.byKey(const ValueKey('ng-sticky-prompt-header')));
      await t.pump();
      expect(jumped, 'u1');
    },
  );

  testWidgets(
    'sticky prompt bar fits 320px phone at 2.0x text scale and wide desktop',
    (t) async {
      for (final size in [const Size(320, 640), const Size(1280, 800)]) {
        await t.binding.setSurfaceSize(size);
        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: size.width <= 320
                    ? const TextScaler.linear(2.0)
                    : TextScaler.noScaling,
              ),
              child: Scaffold(
                body: NgStickyPromptBar(
                  prompt: const NgStickyPrompt(
                    itemKey: 'u1',
                    text:
                        'A very long human prompt that must stay on one single line and ellipsis neatly without overflowing',
                  ),
                  onTap: () {},
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final text = t.widget<Text>(find.byType(Text));
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
      await t.binding.setSurfaceSize(null);
    },
  );
}
