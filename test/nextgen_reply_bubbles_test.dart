// Issue #530: per-message assistant bubbles. A turn's text segments between
// tool calls are drawn as separate bubbles (with their own Copy) when
// Settings › Appearance › "Separate bubble for each message" is on; off (the
// default) keeps exactly one bubble per turn. The split is a projection of
// the turn, so live streaming and a history reload give the same bubbles.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/presentation/presentation_scope.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/reply_segments.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/reply_bubbles_setting.dart';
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

/// One turn as the gateway stores it: three messages, with one tool call
/// after the first and two after the second.
const _segments = ['Checking the logs.', 'Found it. Restarting.', 'All done.'];

final _rows = <Map<String, dynamic>>[
  {'role': 'user', 'content': 'Fix the server'},
  {
    'role': 'assistant',
    'content': _segments[0],
    'tool_calls': [_call('t1', 'read_logs')],
  },
  {'role': 'tool', 'tool_call_id': 't1', 'content': 'error: disk full'},
  {
    'role': 'assistant',
    'content': _segments[1],
    'tool_calls': [_call('t2', 'clean_disk'), _call('t3', 'restart')],
  },
  {'role': 'tool', 'tool_call_id': 't2', 'content': 'freed 4 GB'},
  {'role': 'tool', 'tool_call_id': 't3', 'content': 'ok'},
  {'role': 'assistant', 'content': _segments[2]},
];

/// The whole-turn text a reload builds (and the single-bubble Copy copies).
final _wholeTurn = _segments.join('\n\n');

List<Object> _shape(NgAssistantItem item) => [
  for (final part in ngReplyParts(item))
    part.isMessage ? part.text! : part.tools.map((t) => t.id).join(','),
];

NgChatController _history(NextGenGateway gateway, [String id = 's1']) =>
    NgChatController(gateway, sessionId: id)
      ..runtimeId = 'rt-$id'
      ..debugApplyHistory(_rows);

Future<void> _pump(
  WidgetTester tester,
  SharedPreferences prefs,
  NextGenGateway gateway,
  NgChatController chat, {
  double? textScale,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: textScale == null
              ? MediaQuery.textScalerOf(context)
              : TextScaler.linear(textScale),
        ),
        child: PresentationRoot(preferences: prefs, child: child!),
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

List<String> _captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

Finder _bubble(int i) => find.byKey(ValueKey('ng-reply-bubble-$i'));
final _anyBubble = find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      ((w.key! as ValueKey<String>).value.startsWith('ng-reply-bubble-')) &&
      !(w.key! as ValueKey<String>).value.contains('copy'),
);
final _turnCopy = find.byWidgetPredicate(
  (w) => w is IconButton && w.tooltip == 'Copy' && w.key == null,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    nextGenSeparateReplyBubbles.value = false;
  });
  tearDown(() => nextGenSeparateReplyBubbles.value = false);

  group('the split', () {
    test('reload: one message per text segment, tools between them', () {
      final gateway = NextGenGateway(_conn());
      final chat = _history(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      final item = chat.items.whereType<NgAssistantItem>().single;
      expect(item.text, _wholeTurn, reason: 'the turn itself is unchanged');
      expect(_shape(item), [
        _segments[0],
        't1',
        _segments[1],
        't2,t3',
        _segments[2],
      ]);
      expect(ngReplyMessageCount(item), 3);
    });

    test(
      'live events and the reload of the same turn split identically',
      () async {
        final gateway = NextGenGateway(_conn());
        final chat = NgChatController(gateway, sessionId: 'live')
          ..runtimeId = 'rt';
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });
        var seq = 0;
        void emit(String type, [Map<String, dynamic>? payload]) =>
            gateway.debugEmit(
              WsClient.parseGatewayEvent({
                'type': type,
                'session_id': 'rt',
                'payload': payload ?? {},
                'seq': ++seq,
              })!,
            );
        void tool(String id, String name) {
          emit('tool.start', {'tool_id': id, 'name': name});
          emit('tool.complete', {'tool_id': id, 'name': name, 'result': 'ok'});
        }

        emit('message.start');
        // Streamed in pieces, as a model does.
        emit('message.delta', {'text': 'Checking '});
        emit('message.delta', {'text': 'the logs.'});
        tool('t1', 'read_logs');
        emit('message.delta', {'text': 'Found it. '});
        emit('message.delta', {'text': 'Restarting.'});
        tool('t2', 'clean_disk');
        tool('t3', 'restart');
        emit('message.delta', {'text': 'All done.'});
        await pumpEventQueue();
        final live = chat.items.whereType<NgAssistantItem>().single;
        // The whole turn is what it always was (no separators added live).
        expect(live.text, _segments.join());

        final reloadGateway = NextGenGateway(_conn());
        final reloaded = _history(reloadGateway, 'live');
        addTearDown(() {
          reloaded.dispose();
          reloadGateway.dispose();
        });
        final stored = reloaded.items.whereType<NgAssistantItem>().single;
        expect(_shape(live), _shape(stored));
      },
    );

    test('a turn without tool calls is one message', () {
      final item = NgAssistantItem('a', open: false)..text = 'Just text.\n';
      expect(_shape(item), ['Just text.']);
    });

    test('rewriting the text keeps each call at its own message', () {
      final item = NgAssistantItem('a', open: false)..text = 'One.';
      item.addTool(NgTool(id: 't1', name: 'x'));
      item.text += 'Two…';
      item.addTool(NgTool(id: 't2', name: 'y'));
      item.text += 'Three.';
      // A truncated first message is fetched in full.
      item.text = item.text.replaceFirst('One.', 'One, in full.');
      expect(_shape(item), ['One, in full.', 't1', 'Two…', 't2', 'Three.']);
      // A rewrite of the middle moves only what follows it.
      item.text = item.text.replaceFirst('Two…', 'Two!');
      expect(_shape(item), ['One, in full.', 't1', 'Two!', 't2', 'Three.']);
    });
  });

  group('preference', () {
    test('defaults off, persists and reloads', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(NextGenPreferences.separateReplyBubbles(prefs), isFalse);
      NextGenPreferences.load(prefs);
      expect(nextGenSeparateReplyBubbles.value, isFalse);

      await NextGenPreferences.setSeparateReplyBubbles(prefs, true);
      expect(nextGenSeparateReplyBubbles.value, isTrue);
      expect(prefs.getBool(NextGenPreferences.separateReplyBubblesKey), isTrue);

      // A restart reads it back.
      nextGenSeparateReplyBubbles.value = false;
      SharedPreferences.setMockInitialValues({
        NextGenPreferences.separateReplyBubblesKey: true,
      });
      NextGenPreferences.load(await SharedPreferences.getInstance());
      expect(nextGenSeparateReplyBubbles.value, isTrue);

      await NextGenPreferences.setSeparateReplyBubbles(prefs, false);
      expect(nextGenSeparateReplyBubbles.value, isFalse);
    });

    testWidgets('Settings › Appearance has the switch, and search finds it', (
      tester,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: SettingsBrowser(
            items: [ngSeparateReplyBubblesSettingsItem(prefs)],
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'separate bubble',
      );
      await tester.pump();
      final result = find.byKey(
        const ValueKey('settings-result-ng.appearance.separateReplyBubbles'),
      );
      expect(result, findsOneWidget);
      expect(
        find.descendant(
          of: result,
          matching: find.textContaining('Appearance'),
        ),
        findsOneWidget,
      );
      await tester.tap(result);
      await tester.pumpAndSettle();

      final toggle = find.byKey(
        const ValueKey('ng-separate-reply-bubbles-setting'),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tap(toggle);
      await tester.pump();
      expect(nextGenSeparateReplyBubbles.value, isTrue);
      expect(prefs.getBool(NextGenPreferences.separateReplyBubblesKey), isTrue);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pump();
      expect(nextGenSeparateReplyBubbles.value, isFalse);
      expect(
        prefs.getBool(NextGenPreferences.separateReplyBubblesKey),
        isFalse,
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    });
  });

  group('transcript', () {
    testWidgets('off (default): one bubble, Copy copies the whole turn', (
      tester,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      final gateway = NextGenGateway(_conn());
      final chat = _history(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      final copied = _captureClipboard(tester);
      await _pump(tester, prefs, gateway, chat);

      expect(_anyBubble, findsNothing);
      expect(find.byKey(const ValueKey('ng-reply-overflow')), findsNothing);
      // Tools stay in the one collapsed group above the text.
      expect(find.text('Used 3 tools'), findsOneWidget);
      expect(find.text('read_logs'), findsNothing);
      expect(_turnCopy, findsOneWidget);
      await tester.tap(_turnCopy);
      await tester.pump();
      expect(copied, [_wholeTurn]);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
      'on: N bubbles, per-bubble Copy, Copy all equals the old Copy',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final gateway = NextGenGateway(_conn());
        final chat = _history(gateway);
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });
        final copied = _captureClipboard(tester);
        nextGenSeparateReplyBubbles.value = true;
        await _pump(tester, prefs, gateway, chat);

        for (var i = 0; i < 3; i++) {
          expect(
            find.descendant(of: _bubble(i), matching: find.text(_segments[i])),
            findsOneWidget,
          );
        }
        expect(_bubble(3), findsNothing);
        // Each run of calls between two messages is one collapsed line,
        // in order, never one line for the whole turn.
        expect(find.text('Used 3 tools'), findsNothing);
        expect(find.text('read_logs'), findsNothing);
        final item = chat.items.whereType<NgAssistantItem>().single;
        final batch0 = find.byKey(ValueKey('ng-tools-batch-${item.key}-0'));
        final batch1 = find.byKey(ValueKey('ng-tools-batch-${item.key}-1'));
        final y = [
          tester.getTopLeft(_bubble(0)).dy,
          tester.getTopLeft(batch0).dy,
          tester.getTopLeft(_bubble(1)).dy,
          tester.getTopLeft(batch1).dy,
          tester.getTopLeft(_bubble(2)).dy,
        ];
        expect([...y]..sort(), y);

        // One Copy per bubble; the last bubble's is the turn's own row.
        expect(_turnCopy, findsNWidgets(3));
        for (final copy in [
          find.byKey(const ValueKey('ng-reply-bubble-copy-0')),
          find.byKey(const ValueKey('ng-reply-bubble-copy-1')),
          _turnCopy.last,
        ]) {
          await tester.ensureVisible(copy);
          await tester.pumpAndSettle();
          await tester.tap(copy);
          await tester.pump();
        }
        expect(copied, _segments);

        final overflow = find.byKey(const ValueKey('ng-reply-overflow'));
        await tester.ensureVisible(overflow);
        await tester.pumpAndSettle();
        await tester.tap(overflow);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('ng-reply-copy-all')));
        await tester.pumpAndSettle();
        expect(copied.last, _wholeTurn);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets('flipping the switch re-draws without a reload, both ways', (
      tester,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      final gateway = NextGenGateway(_conn());
      final chat = _history(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await _pump(tester, prefs, gateway, chat);
      final item = chat.items.whereType<NgAssistantItem>().single;
      expect(_anyBubble, findsNothing);

      await NextGenPreferences.setSeparateReplyBubbles(prefs, true);
      await tester.pump();
      expect(_anyBubble, findsNWidgets(3));
      expect(chat.items.whereType<NgAssistantItem>().single, same(item));

      await NextGenPreferences.setSeparateReplyBubbles(prefs, false);
      await tester.pump();
      expect(_anyBubble, findsNothing);
      expect(find.text(_wholeTurn), findsNothing);
      expect(find.text('Used 3 tools'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    for (final on in [false, true]) {
      testWidgets(
        '320 px at 2.0× text does not overflow (switch ${on ? 'on' : 'off'})',
        (tester) async {
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final prefs = await SharedPreferences.getInstance();
          final gateway = NextGenGateway(_conn());
          final chat = _history(gateway);
          addTearDown(() {
            chat.dispose();
            gateway.dispose();
          });
          nextGenSeparateReplyBubbles.value = on;
          await _pump(tester, prefs, gateway, chat, textScale: 2);
          expect(tester.takeException(), isNull);
          if (on) {
            expect(_anyBubble, findsWidgets);
            final overflow = find.byKey(const ValueKey('ng-reply-overflow'));
            await tester.ensureVisible(overflow);
            await tester.pump();
            final size = tester.getSize(overflow);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        },
      );
    }
  });
}
