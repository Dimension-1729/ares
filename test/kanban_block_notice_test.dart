// #546: the Kanban-unavailable line can be dismissed per chat until its
// reason changes, and a Settings switch turns it off everywhere.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/chat_kanban_dock.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/kanban_block_notice_setting.dart';
import 'package:hermes_android/nextgen/data/session_control.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/kanban_block_notice_settings.dart';
import 'package:hermes_android/nextgen/ui/session_dock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_kanban_source.dart';

final _en = lookupAppLocalizations(const Locale('en'));

ChatKanbanDockController _dock(
  FakeKanbanSource source, {
  String session = 'chat-a',
}) {
  final dock = ChatKanbanDockController(
    connectionId: 'conn-a',
    profile: 'work',
    openSource: () => source,
  );
  addTearDown(dock.dispose);
  dock
    ..setChat(primaryId: session)
    ..attach();
  return dock;
}

Future<void> _settleDock(ChatKanbanDockController dock) async {
  await pumpEventQueue();
  await dock.refresh();
  await pumpEventQueue();
}

Widget _host(Widget child, {double textScale = 1}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: c!,
  ),
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

NgDock _dockWidget(ChatKanbanDockController dock) => NgDock(
  kanban: dock,
  onOpenControl: () {},
  onStopSubagent: (NgSubagent _) async {},
);

const _line = ValueKey('ng-dock-kanban-unavailable');
const _close = ValueKey('kanban-dock-reason-dismiss');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenKanbanBlockNotice.value = true;
  });

  group('dismissal', () {
    test('hides the notice for this chat and reason only', () async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      final dock = _dock(source);
      await _settleDock(dock);
      expect(dock.block, ChatKanbanBlock.insecure);
      expect(dock.blockNotice, ChatKanbanBlock.insecure);

      dock.dismissBlockNotice();
      await pumpEventQueue();
      expect(dock.blockNotice, isNull);
      // The block itself still governs taps on the board.
      expect(dock.block, ChatKanbanBlock.insecure);

      final other = _dock(source, session: 'chat-b');
      await _settleDock(other);
      expect(other.blockNotice, ChatKanbanBlock.insecure);
    });

    test('survives a restart for the same chat and reason', () async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      final first = _dock(source);
      await _settleDock(first);
      first.dismissBlockNotice();
      await pumpEventQueue();
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(ChatKanbanDockController.blockNoticeDismissedKey),
        contains('insecure'),
      );
      final again = _dock(
        FakeKanbanSource()..failure = WorkspaceFailure.insecure,
      );
      await _settleDock(again);
      expect(again.block, ChatKanbanBlock.insecure);
      expect(again.blockNotice, isNull);
    });

    test('a different reason resurfaces the notice and forgets the '
        'dismissal', () async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      final dock = _dock(source);
      await _settleDock(dock);
      dock.dismissBlockNotice();
      await pumpEventQueue();
      expect(dock.blockNotice, isNull);

      source.failure = WorkspaceFailure.denied;
      await _settleDock(dock);
      expect(dock.blockNotice, ChatKanbanBlock.denied);

      // Back to the first reason: the old dismissal no longer applies.
      source.failure = WorkspaceFailure.insecure;
      await _settleDock(dock);
      expect(dock.blockNotice, ChatKanbanBlock.insecure);

      // And it is not restored after a restart either.
      final again = _dock(
        FakeKanbanSource()..failure = WorkspaceFailure.insecure,
      );
      await _settleDock(again);
      expect(again.blockNotice, ChatKanbanBlock.insecure);
    });

    test('a stored dismissal for an older reason does not hide a new '
        'one', () async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      final first = _dock(source);
      await _settleDock(first);
      first.dismissBlockNotice();
      await pumpEventQueue();
      final again = _dock(
        FakeKanbanSource()..failure = WorkspaceFailure.unsupported,
      );
      await _settleDock(again);
      expect(again.blockNotice, ChatKanbanBlock.unsupported);
    });
  });

  group('setting', () {
    test('defaults on and persists both ways', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(ngKanbanBlockNoticeEnabled(prefs), isTrue);
      NextGenPreferences.load(prefs);
      expect(nextGenKanbanBlockNotice.value, isTrue);

      await ngSetKanbanBlockNotice(prefs, false);
      expect(prefs.getBool(ngKanbanBlockNoticeKey), isFalse);
      nextGenKanbanBlockNotice.value = true;
      NextGenPreferences.load(prefs);
      expect(nextGenKanbanBlockNotice.value, isFalse);

      await ngSetKanbanBlockNotice(prefs, true);
      NextGenPreferences.load(prefs);
      expect(nextGenKanbanBlockNotice.value, isTrue);
    });

    testWidgets('switch row toggles the preference and settings search '
        'finds it', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final item = ngKanbanBlockNoticeSettingsItem(prefs);
      expect(item.category, SettingsCategory.chat);
      expect(item.title(_en), _en.ng_cards_kanban_notice_setting_title);
      await tester.pumpWidget(_host(SettingsBrowser(items: [item])));
      for (final query in ['warn when kanban', 'https']) {
        await tester.enterText(
          find.byKey(const ValueKey('settings-search')),
          query,
        );
        await tester.pump();
        expect(
          find.byKey(
            const ValueKey('settings-result-ng.chat.kanbanBlockNotice'),
          ),
          findsOneWidget,
          reason: query,
        );
      }

      await tester.pumpWidget(
        _host(Builder(builder: (context) => item.builder(context))),
      );
      final tile = find.byKey(const ValueKey('ng-kanban-block-notice-setting'));
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pump();
      expect(nextGenKanbanBlockNotice.value, isFalse);
      expect(prefs.getBool(ngKanbanBlockNoticeKey), isFalse);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.tap(tile);
      await tester.pump();
      expect(nextGenKanbanBlockNotice.value, isTrue);
    });
  });

  group('dock', () {
    Future<ChatKanbanDockController> blocked(WidgetTester tester) async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      late ChatKanbanDockController dock;
      await tester.runAsync(() async {
        dock = _dock(source);
        await _settleDock(dock);
      });
      return dock;
    }

    testWidgets('x hides the line; the switch removes and restores it', (
      tester,
    ) async {
      final dock = await blocked(tester);
      await tester.pumpWidget(_host(_dockWidget(dock)));
      await tester.pump();
      expect(find.byKey(_line), findsOneWidget);
      expect(find.text(_en.ng_kanban_block_insecure), findsOneWidget);
      expect(tester.getSize(find.byKey(_close)), const Size(48, 48));
      expect(
        find.byTooltip(_en.ng_cards_kanban_notice_dismiss),
        findsOneWidget,
      );

      // Off: gone without touching the per-chat dismissal; on: back.
      nextGenKanbanBlockNotice.value = false;
      await tester.pump();
      expect(find.byKey(_line), findsNothing);
      nextGenKanbanBlockNotice.value = true;
      await tester.pump();
      expect(find.byKey(_line), findsOneWidget);

      await tester.tap(find.byKey(_close));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(_line), findsNothing);
      expect(dock.blockNotice, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('rows with a block: switch off removes the reason line', (
      tester,
    ) async {
      final source = FakeKanbanSource()..failure = WorkspaceFailure.insecure;
      late ChatKanbanDockController dock;
      await tester.runAsync(() async {
        dock = _dock(source);
        dock.observeHistoryRows(kanbanCreateRows(toolId: 'c1', taskId: 't_1'));
        await _settleDock(dock);
      });
      await tester.pumpWidget(_host(_dockWidget(dock)));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ng-dock-kanban')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('kanban-dock-reason')), findsOneWidget);
      nextGenKanbanBlockNotice.value = false;
      await tester.pump();
      expect(find.byKey(const ValueKey('kanban-dock-reason')), findsNothing);
      nextGenKanbanBlockNotice.value = true;
      await tester.pump();
      await tester.tap(find.byKey(_close));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('kanban-dock-reason')), findsNothing);
      // The card row itself stays.
      expect(find.byKey(const ValueKey('kanban-dock-card-t_1')), findsOne);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('no overflow at 320 px and 2x text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dock = await blocked(tester);
      await tester.pumpWidget(_host(_dockWidget(dock), textScale: 2));
      await tester.pump();
      expect(find.byKey(_line), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  });
}
