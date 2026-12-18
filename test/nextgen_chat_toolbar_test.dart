import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/presentation/presentation_scope.dart';
import 'package:hermes_android/core/presentation/presentation_chrome.dart';
import 'package:hermes_android/core/presentation/petdex.dart';
import 'package:hermes_android/core/presentation/transcript_reading.dart';
import 'package:hermes_android/core/presentation/reading_controls.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/chat_toolbar_selection.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/core/widgets/voice_live_controls.dart';

import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/parallel_workspace_fixture.dart';
import 'support/pump_chat_updates.dart';
import 'support/settings_fixture.dart';
import 'support/voice_live_harness.dart';

class _ToolbarChat extends NgChatController {
  _ToolbarChat(super.gateway);
  bool simulatedRunning = true;
  @override
  bool get running => simulatedRunning;
  void finishTurn() {
    simulatedRunning = false;
    notifyListeners();
  }
}

void main() {
  setUp(mockChatImageRecovery);

  testWidgets(
    'unselected offered Wake and Voice rows invoke their actual controllers',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);
      final wake = HarnessWake();
      addTearDown(wake.dispose);
      final fixture = NextGenLiveFixture(wake: wake.controller);
      await tester.pumpWidget(await fixture.app());
      await wake.controller.refreshStatus();
      await fixture.mode.refresh();
      await settleLive(tester);

      expect(find.byKey(const ValueKey('gateway-wake-toggle')), findsNothing);
      expect(find.byKey(const ValueKey('voice-engine-toolbar')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
      await settleLive(tester);
      expect(
        find.byKey(const ValueKey('chat-tools-wake-word')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('chat-tools-voice-engine')),
        findsOneWidget,
      );
      final before = wake.calls.length;
      await tester.tap(find.byKey(const ValueKey('chat-tools-wake-word')));
      await settleLive(tester);
      expect(wake.calls.length, greaterThan(before));
      await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
      await settleLive(tester);
      await tester.tap(find.byKey(const ValueKey('chat-tools-voice-engine')));
      await settleLive(tester);
      expect(find.byType(VoiceEngineSettingsPanel), findsOneWidget);
      Navigator.of(tester.element(find.byType(VoiceEngineSettingsPanel))).pop();
      await settleLive(tester);
      final prefs = await SharedPreferences.getInstance();
      final selected = NgChatToolbarSelection.forPrefs(prefs);
      expect(
        await selected.setSelected(NgChatToolbarAction.wake, true),
        isTrue,
      );
      expect(
        await selected.setSelected(NgChatToolbarAction.voice, true),
        isTrue,
      );
      tester.view.physicalSize = const Size(1100, 900);
      await settleLive(tester);
      expect(find.byKey(const ValueKey('gateway-wake-toggle')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('voice-engine-toolbar')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('voice-engine-toolbar')));
      await settleLive(tester);
      expect(find.byType(VoiceEngineSettingsPanel), findsOneWidget);
      await unmountLive(tester);
    },
  );

  testWidgets('Chat settings selection persists when reopened', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    final prefs = await SharedPreferences.getInstance();
    final fixture = SettingsFixture(prefs);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app(category: SettingsCategory.chat));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('ng-toolbar-history'));
    final list = find.descendant(
      of: find.byKey(const ValueKey('settings-list-chat')),
      matching: find.byType(Scrollable),
    );
    // The card also holds the two toolbar switches; scroll the row clear of
    // the viewport edge instead of relying on ensureVisible's minimum scroll.
    await tester.scrollUntilVisible(row, 150, scrollable: list);
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(prefs.getStringList(NextGenPreferences.chatToolbarActionsKey), [
      'history',
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(fixture.app(category: SettingsCategory.chat));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(row, 150, scrollable: list);
    expect(tester.widget<CheckboxListTile>(row).value, isTrue);
  });

  testWidgets(
    'settings update two simultaneously mounted chats on one prefs identity',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      SettingsFixture.platforms();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1700, 900);
      addTearDown(tester.view.reset);
      final prefs = await SharedPreferences.getInstance();
      final fixture = ParallelFixture();
      final gateway = ParallelFixtureGateway(fixture);
      final first = NgChatController(gateway);
      final second = NgChatController(gateway);
      addTearDown(() {
        first.dispose();
        second.dispose();
        gateway.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [fixture.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Row(
              children: [
                Expanded(
                  child: NgChatView(chat: first, onOpenSidebar: () {}),
                ),
                Expanded(
                  child: NgChatView(chat: second, onOpenSidebar: () {}),
                ),
                const Expanded(
                  child: NgSettingsPage(initialCategory: SettingsCategory.chat),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('session-history')), findsNothing);
      expect(find.byKey(const ValueKey('chat-tools-menu')), findsNWidgets(2));
      final row = find.byKey(const ValueKey('ng-toolbar-history'));
      await tester.scrollUntilVisible(
        row,
        150,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('settings-list-chat')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(row);
      await tester.pump(const Duration(milliseconds: 300));
      expect(prefs.getStringList(NextGenPreferences.chatToolbarActionsKey), [
        'history',
      ]);
      expect(find.byKey(const ValueKey('session-history')), findsNWidgets(2));
      final bars = tester.widgetList<PopupMenuButton<String>>(
        find.byKey(const ValueKey('chat-tools-menu')),
      );
      expect(bars.every((bar) => !bar.enabled), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'default narrow and wide: title, New, one overflow, history in menu',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      addTearDown(tester.view.reset);
      final prefs = await SharedPreferences.getInstance();
      final fixture = ParallelFixture();
      final gateway = ParallelFixtureGateway(fixture);
      final chat = NgChatController(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [fixture.connection],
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
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('chat-tools-menu')), findsOneWidget);
      expect(find.byTooltip('New chat'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-history')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
      await tester.pump();
      expect(find.text('Import Claude or Codex'), findsOneWidget);
      await tester.tapAt(const Offset(10, 200));
      await tester.pump();
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pump();
      expect(find.byKey(const ValueKey('chat-tools-menu')), findsOneWidget);
      expect(find.byKey(const ValueKey('session-history')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('320dp pet and radio fold into one menu and restore on resize', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final host = PresentationHost(prefs);
    final fixture = ParallelFixture();
    final gateway = ParallelFixtureGateway(fixture);
    final chat = _ToolbarChat(gateway);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
      host.dispose();
    });
    await host.pet.setEnabled(true);
    await host.radio.setEnabled(true);
    await host.reading.setCelebrationHearts(true);
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: ReadingScope(
          controls: host.reading,
          child: PresentationScope(
            host: host,
            child: NgScope(
              connManager: ConnectionManager(prefs),
              gateway: gateway,
              connections: [fixture.connection],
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
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    chat.finishTurn();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(
      tester.getSize(find.byWidget(appBar.title!)).width,
      greaterThanOrEqualTo(120),
    );
    expect(find.byType(PresentationChrome), findsNothing);
    await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Compose'), findsOneWidget);
    expect(find.text('Radio'), findsOneWidget);
    await tester.tap(find.text('Compose'));
    await tester.pumpAndSettle();
    expect(host.pet.enabled, isTrue);
    expect(host.radio.enabled, isTrue);
    expect(find.byType(PresentationChrome), findsNothing);
    tester.view.physicalSize = const Size(900, 900);
    await tester.pump();
    expect(find.byType(PresentationChrome), findsOneWidget);
    expect(find.byType(PetCompanion), findsOneWidget);
    expect(tester.getSize(find.byType(CelebrationHearts)).width, 0);
    await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Compose'), findsNothing);
    expect(find.text('Radio'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'selection updates an already mounted chat and falls back on resize',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      addTearDown(tester.view.reset);
      final prefs = await SharedPreferences.getInstance();
      final fixture = ParallelFixture();
      final gateway = ParallelFixtureGateway(fixture);
      final chat = NgChatController(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [fixture.connection],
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
      await tester.pump();
      final selection = NgChatToolbarSelection.forPrefs(prefs);
      expect(
        await selection.setSelected(NgChatToolbarAction.history, true),
        isTrue,
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('session-history')), findsNothing);
      tester.view.physicalSize = const Size(900, 900);
      await tester.pump();
      expect(find.byKey(const ValueKey('session-history')), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-tools-menu')), findsOneWidget);
      expect(
        tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('chat-tools-menu')),
            )
            .enabled,
        isFalse,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
