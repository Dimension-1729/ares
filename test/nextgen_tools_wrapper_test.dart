// 5.5.6: in an ordinary (non-group) NextGen chat every run of consecutive
// tool calls is one collapsed "Tools" line. A tap opens every call of the run
// and a second tap folds them; later updates never open it on their own; a
// pin lasts for the visit and resets on revisit. Runs never fold across the
// prose between them, and Verbose no longer opens the line by itself.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/presentation/presentation_scope.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/verbose_mode_preference.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/transcript_follow.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

Map<String, dynamic> _call(String id, String name) => {
  'id': id,
  'type': 'function',
  'function': {'name': name, 'arguments': '{}'},
};

final _saved = <Map<String, dynamic>>[
  {'role': 'user', 'content': 'Fix the server'},
  {
    'role': 'assistant',
    'content': 'Checking the logs.',
    'tool_calls': [_call('t1', 'read_logs')],
  },
  {'role': 'tool', 'tool_call_id': 't1', 'content': 'error: disk full'},
  {
    'role': 'assistant',
    'content': 'Found it. Restarting.',
    'tool_calls': [_call('t2', 'clean_disk'), _call('t3', 'restart')],
  },
  {'role': 'tool', 'tool_call_id': 't2', 'content': 'freed 4 GB'},
  {'role': 'tool', 'tool_call_id': 't3', 'content': 'ok'},
  {'role': 'assistant', 'content': 'All done.'},
];

Future<void> _pump(
  WidgetTester tester,
  NextGenGateway gateway,
  NgChatController chat,
) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      builder: (context, child) =>
          PresentationRoot(preferences: prefs, child: child!),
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
            key: ObjectKey(chat),
            chat: chat,
            onOpenSidebar: () {},
            onNewChat: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

/// A live turn with [n] finished calls and one still running.
NgAssistantItem _live(NgChatController chat, int n) {
  final reply = NgAssistantItem('a-live');
  for (var i = 0; i < n; i++) {
    reply.addTool(NgTool(id: 'l$i', name: 'step_$i'));
  }
  reply.addTool(NgTool(id: 'run', name: 'run_tests', running: true));
  chat.items.addAll([NgUserItem('u-live', 'Go'), reply]);
  return reply;
}

Finder _group(String key) => find.byKey(ValueKey('ng-tools-group-$key'));
Finder _batch(String key, int n) =>
    find.byKey(ValueKey('ng-tools-batch-$key-$n'));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenSeparateReplyBubbles.value = false;
    verboseModeEnabled.value = false;
  });
  tearDown(() {
    nextGenSeparateReplyBubbles.value = false;
    verboseModeEnabled.value = false;
  });

  for (final verbose in [false, true]) {
    for (final separate in [false, true]) {
      testWidgets('live: many calls are one collapsed line (verbose $verbose, '
          'separate $separate); a tap opens all, updates preserve reader choice', (
        tester,
      ) async {
        nextGenSeparateReplyBubbles.value = separate;
        verboseModeEnabled.value = verbose;
        final gateway = NextGenGateway(_conn());
        final chat = NgChatController(gateway, sessionId: 's1');
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });
        final reply = _live(chat, 2);
        await _pump(tester, gateway, chat);

        final group = separate ? _batch(reply.key, 0) : _group(reply.key);
        expect(group, findsOneWidget);
        // The running call names the line; no call row shows yet.
        expect(find.text('run_tests'), findsOneWidget);
        expect(find.text('step_0'), findsNothing);
        expect(find.text('step_1'), findsNothing);

        // A later event neither opens it nor adds a second line.
        reply.addTool(NgTool(id: 'l9', name: 'step_9'));
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        chat.notifyListeners();
        await tester.pump();
        expect(group, findsOneWidget);
        expect(find.text('step_9'), findsNothing);

        await tester.tap(find.text('run_tests'));
        await tester.pump();
        for (final name in ['step_0', 'step_1', 'step_9']) {
          expect(find.text(name), findsOneWidget);
        }

        // Stays open through the next update and the call finishing.
        reply.tools.firstWhere((t) => t.id == 'run').running = false;
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        chat.notifyListeners();
        await tester.pump();
        expect(find.text('step_0'), findsOneWidget);

        await tester.tap(find.text('Used 4 tools'));
        await tester.pump();
        expect(find.text('step_0'), findsNothing);
        await _done(tester);
      });
    }
  }

  testWidgets('saved history (single layout) is one collapsed line', (
    tester,
  ) async {
    verboseModeEnabled.value = true;
    final gateway = NextGenGateway(_conn());
    final chat = NgChatController(gateway, sessionId: 's2')
      ..runtimeId = 'rt-s2'
      ..debugApplyHistory(_saved);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pump(tester, gateway, chat);
    expect(find.text('Used 3 tools'), findsOneWidget);
    expect(find.text('read_logs'), findsNothing);
    await tester.tap(find.text('Used 3 tools'));
    await tester.pump();
    for (final name in ['read_logs', 'clean_disk', 'restart']) {
      expect(find.text(name), findsOneWidget);
    }
    await _done(tester);
  });

  testWidgets('separate bubbles: one collapsed line per run, never across '
      'prose, each opened on its own', (tester) async {
    nextGenSeparateReplyBubbles.value = true;
    verboseModeEnabled.value = true;
    final gateway = NextGenGateway(_conn());
    final chat = NgChatController(gateway, sessionId: 's3')
      ..runtimeId = 'rt-s3'
      ..debugApplyHistory(_saved);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pump(tester, gateway, chat);
    final item = chat.items.whereType<NgAssistantItem>().single;

    expect(_batch(item.key, 0), findsOneWidget);
    expect(_batch(item.key, 1), findsOneWidget);
    expect(_batch(item.key, 2), findsNothing);
    expect(find.text('Used read_logs'), findsOneWidget);
    expect(find.text('Used 2 tools'), findsOneWidget);
    expect(find.text('clean_disk'), findsNothing);
    // The prose between the runs stays between them.
    final y = [
      tester.getTopLeft(_batch(item.key, 0)).dy,
      tester.getTopLeft(find.text('Found it. Restarting.')).dy,
      tester.getTopLeft(_batch(item.key, 1)).dy,
      tester.getTopLeft(find.text('All done.')).dy,
    ];
    expect([...y]..sort(), y);

    await tester.tap(find.text('Used 2 tools'));
    await tester.pump();
    expect(find.text('clean_disk'), findsOneWidget);
    expect(find.text('restart'), findsOneWidget);
    // The other run stays folded.
    expect(find.text('read_logs'), findsNothing);
    await _done(tester);
  });

  testWidgets('a pinned line survives a remount in the visit and resets on '
      'revisit', (tester) async {
    final gateway = NextGenGateway(_conn());
    final chat = NgChatController(gateway, sessionId: 's4')
      ..runtimeId = 'rt-s4'
      ..debugApplyHistory(_saved);
    final other = NgChatController(gateway, sessionId: 's5');
    addTearDown(() {
      chat.dispose();
      other.dispose();
      gateway.dispose();
    });
    await _pump(tester, gateway, chat);
    await tester.tap(find.text('Used 3 tools'));
    await tester.pump();
    expect(find.text('read_logs'), findsOneWidget);

    // A rebuild of the same visit keeps it open.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    chat.notifyListeners();
    await tester.pump();
    expect(find.text('read_logs'), findsOneWidget);

    // Leave and come back: folded again.
    await _pump(tester, gateway, other);
    await _pump(tester, gateway, chat);
    expect(find.text('Used 3 tools'), findsOneWidget);
    expect(find.text('read_logs'), findsNothing);
    await _done(tester);
  });

  for (final separate in [false, true]) {
    testWidgets('tool wrapper pin survives actual lazy eviction: separate '
        '$separate', (tester) async {
      nextGenSeparateReplyBubbles.value = separate;
      final gateway = NextGenGateway(_conn());
      final chat = NgChatController(gateway, sessionId: 'eviction')
        ..runtimeId = 'rt-eviction'
        ..debugApplyHistory(_saved);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      final item = chat.items.whereType<NgAssistantItem>().single;
      for (var i = 0; i < 35; i++) {
        chat.items.insert(
          0,
          NgUserItem('tail-$i', 'Older reading context $i.\n' * 12),
        );
      }
      await _pump(tester, gateway, chat);
      final controller = tester
          .widget<NgTranscriptListView>(find.byType(NgTranscriptListView))
          .controller!;
      controller.jumpTo(controller.position.minScrollExtent);
      await tester.pump(const Duration(milliseconds: 400));
      final header = separate ? 'Used 2 tools' : 'Used 3 tools';
      await tester.tap(find.text(header));
      await tester.pump();
      expect(find.text('clean_disk'), findsOneWidget);
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 400));
      expect(separate ? _batch(item.key, 1) : _group(item.key), findsNothing);
      controller.jumpTo(controller.position.minScrollExtent);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('clean_disk'), findsOneWidget);
      await _done(tester);
    });
  }

  testWidgets('verbose off: the line still collapses; verbose meta stays '
      'hidden', (tester) async {
    final gateway = NextGenGateway(_conn());
    final chat = NgChatController(gateway, sessionId: 's6')
      ..runtimeId = 'rt-s6'
      ..debugApplyHistory(_saved);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pump(tester, gateway, chat);
    expect(find.text('Used 3 tools'), findsOneWidget);
    expect(find.text('read_logs'), findsNothing);
    await _done(tester);
  });
}
