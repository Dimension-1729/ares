// Issue #529 / PR #532: emoji reactions live in the assistant action row (a
// React icon opens a quick strip above the reply; the choice shows as a
// corner badge), on assistant replies only, and are kept on this device per
// stored chat so they survive a reload and a restart. They are never sent to
// the server. With "Separate bubble for each message" on, each bubble has
// its own reaction.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/presentation/message_reactions.dart';
import 'package:hermes_android/core/presentation/presentation_scope.dart';
import 'package:hermes_android/core/presentation/reading_controls.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _reading({required bool reactions}) => jsonEncode({
  'chatFont': 'platform',
  'terminalFont': 'geistMono',
  'direction': 'automatic',
  'bubbleOpacity': 1,
  'externalEmbeds': false,
  'emojiReactions': reactions,
  'celebrationHearts': false,
});

/// Every gateway call is recorded; reactions must not add any.
class _RecordingGateway extends NextGenGateway {
  _RecordingGateway()
    : super(
        SavedConnection(
          id: 'c1',
          label: 'Home',
          host: '10.0.0.5',
          port: 9119,
          apiKey: 'k',
          desktopGatewayUrl: 'http://10.0.0.5:9119',
          singleLogin: true,
          signInMethod: 'none',
        ),
      );

  final calls = <String>[];

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add(method);
    return const {};
  }
}

Map<String, dynamic> _call(String id) => {
  'id': id,
  'type': 'function',
  'function': {'name': 'tool_$id', 'arguments': '{}'},
};

final _rows = <Map<String, dynamic>>[
  {'role': 'user', 'content': 'First question'},
  {
    'role': 'assistant',
    'content': 'Looking now.',
    'tool_calls': [_call('t1')],
  },
  {'role': 'tool', 'tool_call_id': 't1', 'content': 'ok'},
  {'role': 'assistant', 'content': 'Here is the answer.'},
];

NgChatController _chat(NextGenGateway gateway, [String id = 's1']) =>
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

final _react = find.byKey(const ValueKey('ng-reply-react'));
final _badge = find.byKey(const ValueKey('message-reaction-badge'));
final _picker = find.byKey(const ValueKey('message-reaction-picker'));
Finder _badgeWith(String emoji) =>
    find.descendant(of: _badge, matching: find.text(emoji));

Future<void> _choose(WidgetTester tester, Finder open, String emoji) async {
  await tester.ensureVisible(open);
  await tester.pumpAndSettle();
  await tester.tap(open);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('message-reaction-choice-$emoji')));
  await tester.pumpAndSettle();
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    nextGenSeparateReplyBubbles.value = false;
  });
  tearDown(() => nextGenSeparateReplyBubbles.value = false);

  testWidgets('off (the default): no reaction UI anywhere', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(ReadingControls(prefs).emojiReactions, isFalse);
    final gateway = _RecordingGateway();
    final chat = _chat(gateway);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pump(tester, prefs, gateway, chat);
    expect(find.byIcon(Icons.add_reaction_outlined), findsNothing);
    expect(_badge, findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    await _done(tester);
  });

  testWidgets(
    'on: assistant replies only; add, replace, remove; kept across a reload '
    'and a restart; switching off hides it; nothing goes to the server',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        ReadingControls.preferenceKey: _reading(reactions: true),
      });
      final prefs = await SharedPreferences.getInstance();
      final gateway = _RecordingGateway();
      final chat = _chat(gateway);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await _pump(tester, prefs, gateway, chat);
      final callsBefore = [...gateway.calls];

      // One React action, in the assistant's row; none on the user bubble.
      expect(_react, findsOneWidget);
      expect(find.byIcon(Icons.add_reaction_outlined), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.descendant(of: _react, matching: find.byType(IconButton)),
            )
            .tooltip,
        'React',
        reason: 'the action has a localized label',
      );
      expect(tester.getSize(_react).height, greaterThanOrEqualTo(48));

      await tester.ensureVisible(_react);
      await tester.pumpAndSettle();
      await tester.tap(_react);
      await tester.pumpAndSettle();
      for (final emoji in ['👍', '👎', '✅', '👀', '❓']) {
        final choice = find.byKey(ValueKey('message-reaction-choice-$emoji'));
        expect(choice, findsOneWidget);
        expect(tester.getSize(choice).width, greaterThanOrEqualTo(48));
      }
      expect(
        tester.widget<IconButton>(
          find.byKey(const ValueKey('message-reaction-choice-❓')),
        ),
        isA<IconButton>().having((b) => b.tooltip, 'tooltip', 'Question'),
      );
      // No Remove until there is something to remove.
      expect(
        find.byKey(const ValueKey('message-reaction-remove')),
        findsNothing,
      );
      // The strip sits above the reply.
      expect(
        tester.getBottomLeft(_picker).dy,
        lessThanOrEqualTo(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('message-reaction-content')),
              )
              .dy,
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('message-reaction-choice-👎')),
      );
      await tester.pumpAndSettle();
      expect(_badgeWith('👎'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('Thumbs down')), findsOneWidget);
      semantics.dispose();

      await _choose(tester, _react, '✅');
      expect(_badgeWith('✅'), findsOneWidget);
      expect(_badge, findsOneWidget);

      // Stored on this device, under this chat.
      final stored =
          jsonDecode(prefs.getString(MessageReactionStore.preferenceKey)!)
              as Map;
      expect(stored.keys.single, contains('|s1'));
      expect((stored.values.single as Map).values.single, '✅');

      // Reload: a fresh controller over the same history.
      final reloaded = _chat(gateway);
      addTearDown(reloaded.dispose);
      await _pump(tester, prefs, gateway, reloaded);
      expect(_badgeWith('✅'), findsOneWidget);

      // Restart: the store is read back from what was saved.
      final saved = prefs.getString(MessageReactionStore.preferenceKey)!;
      SharedPreferences.setMockInitialValues({
        ReadingControls.preferenceKey: _reading(reactions: true),
        MessageReactionStore.preferenceKey: saved,
      });
      final restarted = await SharedPreferences.getInstance();
      final again = _chat(gateway);
      addTearDown(again.dispose);
      await _pump(tester, restarted, gateway, again);
      expect(_badgeWith('✅'), findsOneWidget);

      // Another chat does not see it.
      final other = _chat(gateway, 's2');
      addTearDown(other.dispose);
      await _pump(tester, restarted, gateway, other);
      expect(_badge, findsNothing);

      // Switch off: no badge, no action; on again: it is still there.
      await _pump(tester, restarted, gateway, again);
      final controls = ReadingControls.maybeOf(
        tester.element(find.byType(NgChatView)),
      )!;
      await controls.setEmojiReactions(false);
      await tester.pumpAndSettle();
      expect(_badge, findsNothing);
      expect(find.byIcon(Icons.add_reaction_outlined), findsNothing);
      await controls.setEmojiReactions(true);
      await tester.pumpAndSettle();
      expect(_badgeWith('✅'), findsOneWidget);

      // Remove.
      await tester.ensureVisible(_react);
      await tester.pumpAndSettle();
      await tester.tap(_react);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('message-reaction-remove')));
      await tester.pumpAndSettle();
      expect(_badge, findsNothing);

      expect(
        gateway.calls
            .skip(callsBefore.length)
            .where((m) => m.contains('reaction') || m.startsWith('message')),
        isEmpty,
        reason: 'reactions are local only',
      );
      await _done(tester);
    },
  );

  testWidgets('separate bubbles: each bubble has its own reaction', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ReadingControls.preferenceKey: _reading(reactions: true),
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = _RecordingGateway();
    final chat = _chat(gateway);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    nextGenSeparateReplyBubbles.value = true;
    await _pump(tester, prefs, gateway, chat);

    final first = find.byKey(const ValueKey('ng-reply-bubble-react-0'));
    expect(first, findsOneWidget);
    expect(_react, findsOneWidget, reason: 'the last bubble uses the turn row');

    await _choose(tester, first, '👀');
    await _choose(tester, _react, '👍');
    expect(_badge, findsNWidgets(2));
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.byKey(const ValueKey('ng-reply-bubble-0')),
          matching: find.byType(ReactionBubble),
        ),
        matching: find.text('👀'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.byKey(const ValueKey('ng-reply-bubble-1')),
          matching: find.byType(ReactionBubble),
        ),
        matching: find.text('👍'),
      ),
      findsOneWidget,
    );

    // A reload keeps both on the same bubbles.
    final reloaded = _chat(gateway);
    addTearDown(reloaded.dispose);
    await _pump(tester, prefs, gateway, reloaded);
    expect(_badgeWith('👀'), findsOneWidget);
    expect(_badgeWith('👍'), findsOneWidget);

    // Back to one bubble per turn: the per-bubble reactions are not shown on
    // the whole turn.
    nextGenSeparateReplyBubbles.value = false;
    await tester.pumpAndSettle();
    expect(_badge, findsNothing);
    expect(_react, findsOneWidget);
    await _done(tester);
  });

  testWidgets('320 px at 2.0× text: action row and strip do not overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      ReadingControls.preferenceKey: _reading(reactions: true),
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = _RecordingGateway();
    final chat = _chat(gateway);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pump(tester, prefs, gateway, chat, textScale: 2);
    expect(tester.takeException(), isNull);
    await _choose(tester, _react, '👍');
    expect(tester.takeException(), isNull);
    expect(_badgeWith('👍'), findsOneWidget);
    // The badge makes the reply taller than this screen, so its first line is
    // held at the top (#494) and Jump to latest sits over the action row.
    final jump = find.byKey(const ValueKey('ng-jump-to-latest'));
    if (jump.evaluate().isNotEmpty) {
      await tester.tap(jump);
      await tester.pumpAndSettle();
    }
    await tester.tap(_react);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final strip = tester.getRect(_picker);
    expect(strip.left, greaterThanOrEqualTo(0));
    expect(strip.right, lessThanOrEqualTo(320));
    await tester.tapAt(const Offset(160, 880));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(_badgeWith('👍'), findsOneWidget, reason: 'dismissing keeps it');
    await _done(tester);
  });
}
