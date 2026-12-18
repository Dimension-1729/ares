// Regressions for the appearance review probes A2 (reactions leaked between
// chats) and A3 (NextGen fetched Markdown images with external embeds off).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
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

Map<String, Object> _reading({bool embeds = false, bool reactions = false}) => {
  ReadingControls.preferenceKey: jsonEncode({
    'chatFont': 'platform',
    'terminalFont': 'geistMono',
    'direction': 'automatic',
    'bubbleOpacity': 1,
    'externalEmbeds': embeds,
    'emojiReactions': reactions,
    'celebrationHearts': false,
  }),
};

Finder get _reactionAction => find.byIcon(Icons.add_reaction_outlined);
Finder get _reactionBadge =>
    find.byKey(const ValueKey('message-reaction-badge'));
Finder get _reactionPicker =>
    find.byKey(const ValueKey('message-reaction-picker'));

Future<void> _openReactions(WidgetTester tester) async {
  await tester.tap(_reactionAction.first);
  await tester.pumpAndSettle();
}

Future<void> _chooseReaction(WidgetTester tester, String emoji) async {
  await tester.tap(
    find.descendant(of: _reactionPicker, matching: find.text(emoji)),
  );
  await tester.pumpAndSettle();
}

/// Records every request made through dart:io while installed, and fails
/// it. Creating a client is allowed (a gateway object owns one); opening a
/// connection with it is not.
class _NoNetwork extends HttpOverrides {
  final attempts = <String>[];

  /// Flutter checks that the image client hook is unset before tear-down,
  /// so each test releases the guard at the end of its body.
  void Function() release = () {};

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _RefusingClient(attempts);
}

class _RefusingClient implements HttpClient {
  _RefusingClient(this.attempts);

  final List<String> attempts;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('open') ||
        name.contains('get') ||
        name.contains('post') ||
        name.contains('put') ||
        name.contains('delete') ||
        name.contains('head') ||
        name.contains('patch')) {
      final url = invocation.positionalArguments.whereType<Uri>().firstOrNull;
      attempts.add('$name ${url ?? invocation.positionalArguments}');
      throw const SocketException('Network access is not allowed here.');
    }
    return null;
  }
}

Future<_NoNetwork> _forbidNetwork() async {
  final guard = _NoNetwork();
  final previous = HttpOverrides.current;
  HttpOverrides.global = guard;
  debugNetworkImageHttpClientProvider = () => _RefusingClient(guard.attempts);
  guard.release = () {
    HttpOverrides.global = previous;
    debugNetworkImageHttpClientProvider = null;
  };
  addTearDown(guard.release);
  return guard;
}

Finder get _networkImages => find.byWidgetPredicate(
  (widget) => widget is Image && widget.image is NetworkImage,
);

// ---- NextGen ---------------------------------------------------------------

NextGenGateway _gateway([String id = 'c1']) => NextGenGateway(
  SavedConnection(
    id: id,
    label: 'Home',
    host: '10.0.0.5',
    port: 9119,
    apiKey: 'k',
    desktopGatewayUrl: 'http://10.0.0.5:9119',
    singleLogin: true,
    signInMethod: 'none',
  ),
);

Future<void> _pumpNg(
  WidgetTester tester,
  SharedPreferences prefs,
  NextGenGateway gateway,
  NgChatController chat,
) async {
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

NgChatController _ngChat(
  NextGenGateway gateway,
  String id,
  List<Map<String, dynamic>> rows,
) => NgChatController(gateway, sessionId: id)
  ..runtimeId = 'runtime-$id'
  ..debugApplyHistory(rows);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HermesSignInVault.resetForTesting(MemorySignInSecretStore()));

  group('A2 reactions stay with their own chat', () {
    testWidgets('NextGen: a reaction on chat A is not shown on chat B', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(_reading(reactions: true));
      final prefs = await SharedPreferences.getInstance();
      final gateway = _gateway();
      final chatA = _ngChat(gateway, 'a', [
        {'role': 'user', 'content': 'Question in chat A'},
        {'role': 'assistant', 'content': 'Answer A'},
      ]);
      final chatB = _ngChat(gateway, 'b', [
        {'role': 'user', 'content': 'Different question in chat B'},
        {'role': 'assistant', 'content': 'Answer B'},
      ]);
      addTearDown(() {
        chatA.dispose();
        chatB.dispose();
        gateway.dispose();
      });
      // Both chats number their rows from the same sequence.
      expect(
        chatA.items.map((item) => item.key),
        chatB.items.map((item) => item.key),
      );

      await _pumpNg(tester, prefs, gateway, chatA);
      await _openReactions(tester);
      await _chooseReaction(tester, '👍');
      expect(
        find.descendant(of: _reactionBadge, matching: find.text('👍')),
        findsOneWidget,
      );

      await _pumpNg(tester, prefs, gateway, chatB);
      expect(find.text('Different question in chat B'), findsOneWidget);
      expect(
        _reactionBadge,
        findsNothing,
        reason: 'chat A reaction appeared on chat B',
      );

      await _pumpNg(tester, prefs, gateway, chatA);
      expect(find.text('Question in chat A'), findsOneWidget);
      expect(
        find.descendant(of: _reactionBadge, matching: find.text('👍')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('assistant picker selects, replaces and removes a reaction', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(_reading(reactions: true));
      final prefs = await SharedPreferences.getInstance();
      final gateway = _gateway();
      final chat = _ngChat(gateway, 'picker', [
        {'role': 'user', 'content': 'Question'},
        {'role': 'assistant', 'content': 'Answer'},
      ]);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      await _pumpNg(tester, prefs, gateway, chat);
      expect(_reactionAction, findsOneWidget);
      expect(_reactionBadge, findsNothing);
      expect(_reactionPicker, findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);

      await _openReactions(tester);
      for (final emoji in ['👍', '👎', '✅', '👀', '❓']) {
        expect(
          find.descendant(of: _reactionPicker, matching: find.text(emoji)),
          findsOneWidget,
        );
      }
      expect(
        tester.getBottomLeft(_reactionPicker).dy,
        lessThanOrEqualTo(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('message-reaction-content')),
              )
              .dy,
        ),
      );
      await _chooseReaction(tester, '👎');
      expect(
        find.descendant(of: _reactionBadge, matching: find.text('👎')),
        findsOneWidget,
      );

      await _openReactions(tester);
      await _chooseReaction(tester, '❓');
      expect(
        find.descendant(of: _reactionBadge, matching: find.text('❓')),
        findsOneWidget,
      );
      await _openReactions(tester);
      await tester.tap(
        find.descendant(of: _reactionPicker, matching: find.text('Remove')),
      );
      await tester.pumpAndSettle();
      expect(_reactionBadge, findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reactions are absent when disabled', (tester) async {
      SharedPreferences.setMockInitialValues(_reading());
      final prefs = await SharedPreferences.getInstance();
      final gateway = _gateway();
      final chat = _ngChat(gateway, 'disabled', [
        {'role': 'user', 'content': 'Question'},
        {'role': 'assistant', 'content': 'Answer'},
      ]);
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });

      await _pumpNg(tester, prefs, gateway, chat);
      expect(_reactionAction, findsNothing);
      expect(_reactionBadge, findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  // The old External embeds switch is migrated to Inline Embeds: off becomes
  // Ask (nothing is fetched until the reader chooses), on becomes Always
  // (the https image, and nothing else, is requested).
  group('A3 Markdown images follow the migrated embed choice', () {
    const reply = 'Here:\n\n![pixel](https://tracker.invalid/p.png?u=me)\n';

    // Each case must make (or refuse) its own request, not reuse an image
    // an earlier case left in the process-wide cache.
    setUp(
      () => PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages(),
    );

    void expectMigrated(_NoNetwork network, bool embeds) {
      if (embeds) {
        expect(network.attempts, isNotEmpty);
        expect(
          network.attempts.where(
            (a) => !a.contains('https://tracker.invalid/'),
          ),
          isEmpty,
        );
      } else {
        expect(network.attempts, isEmpty);
        expect(find.text('tracker.invalid'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('embed-load-image:tracker.invalid')),
          findsOneWidget,
        );
      }
    }

    for (final embeds in [false, true]) {
      testWidgets('NextGen with external embeds ${embeds ? 'on' : 'off'}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues(_reading(embeds: embeds));
        final prefs = await SharedPreferences.getInstance();
        expect(
          ReadingControls(prefs).embedMode,
          embeds ? InlineEmbedMode.always : InlineEmbedMode.ask,
        );
        final network = await _forbidNetwork();
        final gateway = _gateway();
        final chat = _ngChat(gateway, 's', [
          {'role': 'user', 'content': 'Show it'},
          {'role': 'assistant', 'content': reply},
        ]);
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });
        await _pumpNg(tester, prefs, gateway, chat);
        await tester.pump(const Duration(milliseconds: 300));

        // Never Flutter's NetworkImage: its shared client has no byte cap.
        expect(_networkImages, findsNothing);
        expectMigrated(network, embeds);
        await tester.pumpWidget(const SizedBox());
        network.release();
      });
    }
  });
}
