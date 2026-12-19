// `@` in any chat lists the gateway's agents first, with their avatar and
// live status; the gateway's own `@<profile>` rows are not repeated, and the
// reference hints (`@file:`, `@diff`, …) follow the agents.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/agent_activity.dart';
import 'package:hermes_android/core/bots/mention_directory.dart';
import 'package:hermes_android/core/bots/pantheon.dart';
import 'package:hermes_android/core/composer/reference_completion.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/composer_inline_refs.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/core/services/remote_workspace.dart'
    show BotRosterProfile;
import 'package:hermes_android/core/widgets/composer_reference_assist.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _profile(
  String name, {
  String description = '',
  String model = 'claude-sonnet',
  double lastActive = 0,
  String? canonical,
  Map<String, dynamic>? ares,
}) => {
  'name': name,
  'path': '/h/$name',
  'is_default': name == 'default',
  'model': model,
  'provider': 'anthropic',
  'description': description,
  'display_name': '',
  'skill_count': 3,
  'has_avatar': false,
  if (canonical != null)
    'canonical_session': {'id': canonical, 'last_active': lastActive},
  'ui_meta': {'ares': ?ares},
};

class _FakeGateway {
  _FakeGateway({this.working = const {}, this.missingRoster = false});

  final Set<String> working;
  final bool missingRoster;
  final calls = <String>[];

  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params,
  ) async {
    calls.add(method);
    switch (method) {
      case 'profiles.list':
        if (missingRoster) throw StateError('-32601 method not found');
        return {
          'profiles': [
            _profile('default', description: 'Primary', lastActive: 10),
            _profile(
              'ares',
              description: 'The Boss',
              lastActive: 50,
              canonical: 's-ares',
              ares: {'avatar': 'pantheon:zeus', 'tone': 'theme'},
            ),
            _profile(
              'demeter',
              description: 'Scholar and librarian',
              lastActive: 40,
              canonical: 's-demeter',
            ),
            _profile('hera', model: 'gpt-6.1', lastActive: 30),
          ],
          'bot_mode_protocol': true,
        };
      case 'session.active_list':
        return {
          'sessions': [
            for (final id in working) {'id': id, 'status': 'working'},
          ],
        };
    }
    throw StateError('unexpected $method');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AgentActivityBoard.instance.reset();
  });

  group('matchMentionBots', () {
    MentionBot bot(String name, {String title = ''}) => MentionBot(
      profile: BotRosterProfile.fromJson({
        ..._profile(name),
        'display_name': title,
      }),
      pantheon: PantheonLook(god: defaultPantheonGod(name).id),
    );

    test('empty query keeps roster order; prefix beats contains', () {
      final bots = [bot('athena'), bot('hera'), bot('default')];
      expect(matchMentionBots(bots, '').map((b) => b.name), [
        'athena',
        'hera',
        'default',
      ]);
      expect(matchMentionBots(bots, 'he').map((b) => b.name), [
        'hera',
        'default', // handle `hermes` starts with "he"
        'athena', // "athena" contains "he"
      ]);
    });

    test('a reference query is never an agent', () {
      final bots = [bot('file'), bot('git')];
      expect(matchMentionBots(bots, 'file:'), isEmpty);
      expect(matchMentionBots(bots, 'git/x'), isEmpty);
    });
  });

  group('BotMentionDirectory', () {
    test('reads the roster, excludes this chat agent, orders by activity, '
        'and reads live status', () async {
      final gateway = _FakeGateway(working: {'s-demeter'});
      final directory = BotMentionDirectory(
        call: gateway.call,
        connectionId: 'c1',
        exclude: 'hera',
      );
      addTearDown(directory.dispose);
      await directory.refresh();

      final bots = directory.bots;
      expect(bots.map((b) => b.name), ['ares', 'demeter', 'default']);
      expect(bots.last.insert, '@hermes');
      expect(bots.first.pantheon.god, 'zeus');
      expect(bots[1].activity(), AgentActivity.working);
      expect(bots.first.activity(), AgentActivity.idle);
      // The excluded agent still counts as a roster mention for dedupe.
      expect(directory.isRosterMention('@hera'), isTrue);
      expect(directory.isRosterMention('@hermes'), isTrue);
      expect(directory.isRosterMention('@diff'), isFalse);

      // A second refresh inside the intervals asks nothing again.
      final before = gateway.calls.length;
      await directory.refresh();
      expect(gateway.calls.length, before);
    });

    test('bots is built once per change, not on every read', () async {
      final directory = BotMentionDirectory(
        call: _FakeGateway().call,
        connectionId: 'c1',
      );
      addTearDown(directory.dispose);
      final empty = directory.bots;
      expect(identical(directory.bots, empty), isTrue);
      await directory.refresh();
      final loaded = directory.bots;
      expect(identical(loaded, empty), isFalse);
      expect(loaded, isNotEmpty);
      expect(identical(directory.bots, loaded), isTrue);
    });

    test('a gateway without profiles.list leaves only its own rows', () async {
      final directory = BotMentionDirectory(
        call: _FakeGateway(missingRoster: true).call,
        connectionId: 'c1',
      );
      addTearDown(directory.dispose);
      await directory.refresh();
      expect(directory.unsupported, isTrue);
      expect(directory.bots, isEmpty);
    });
  });

  group('the @ picker', () {
    setUp(() async {
      // Real glyphs only for the optional visual check.
      if ((Platform.environment['ARES_SHOT_DIR'] ?? '').isEmpty) return;
      final fonts = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        fonts.addFont(
          Future.value(
            File(
              'assets/fonts/geist/Geist-$weight.ttf',
            ).readAsBytesSync().buffer.asByteData(),
          ),
        );
      }
      await fonts.load();
    });

    Future<(NgComposerController, BotMentionDirectory)> pump(
      WidgetTester tester, {
      Brightness brightness = Brightness.dark,
    }) async {
      tester.view.physicalSize = const Size(420, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = NgComposerController();
      final directory = BotMentionDirectory(
        call: _FakeGateway(working: {'s-demeter'}).call,
        connectionId: 'c1',
      );
      addTearDown(() {
        controller.dispose();
        directory.dispose();
      });
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            theme: nextGenTheme(brightness, NextGenLook.instance),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: SingleChildScrollView(
                      child: ComposerReferenceAssist(
                        controller: controller,
                        mentions: directory,
                        debounce: Duration.zero,
                        // The gateway offers profiles among its own rows.
                        completePath: (query) async => [
                          const ReferenceSuggestion(
                            insert: '@ares',
                            label: '@ares',
                            meta: 'agent profile',
                            kind: 'simple',
                          ),
                          ...starterSuggestions(query),
                        ],
                      ),
                    ),
                  ),
                  TextField(controller: controller),
                ],
              ),
            ),
          ),
        ),
      );
      return (controller, directory);
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('agents come first, with face and status, once each', (
      tester,
    ) async {
      final (controller, _) = await pump(tester);
      controller.value = const TextEditingValue(
        text: '@',
        selection: TextSelection.collapsed(offset: 1),
      );
      await settle(tester);

      final ares = find.byKey(const Key('composer-mention-ares'));
      final demeter = find.byKey(const Key('composer-mention-demeter'));
      expect(ares, findsOneWidget);
      expect(demeter, findsOneWidget);
      expect(find.byKey(const Key('composer-mention-default')), findsOneWidget);
      // Faces: the stored god for ares, a derived one for demeter.
      expect(
        find.descendant(of: ares, matching: find.byType(PantheonMedallion)),
        findsOneWidget,
      );
      // Status: demeter is working, ares idle.
      expect(
        find.descendant(
          of: demeter,
          matching: find.byKey(const ValueKey('agent-status-working')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ares,
          matching: find.byKey(const ValueKey('agent-status-idle')),
        ),
        findsOneWidget,
      );
      // The gateway's own `@ares` row is not repeated.
      expect(find.text('agent profile'), findsNothing);
      // Reference hints follow every agent.
      final fileRow = find.text('@file:');
      expect(fileRow, findsOneWidget);
      final lastAgent = find.byKey(const Key('composer-mention-default'));
      expect(
        tester.getTopLeft(fileRow).dy,
        greaterThan(tester.getTopLeft(lastAgent).dy),
      );
      expect(
        tester.getTopLeft(ares).dy,
        lessThan(tester.getTopLeft(demeter).dy),
      );

      await _maybeShoot(tester, 'mentions_dark');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('typing narrows the agents; tapping one tags it', (
      tester,
    ) async {
      final (controller, _) = await pump(tester);
      controller.value = const TextEditingValue(
        text: 'please @dem',
        selection: TextSelection.collapsed(offset: 11),
        composing: TextRange(start: 8, end: 11),
      );
      await settle(tester);
      expect(find.byKey(const Key('composer-mention-demeter')), findsOneWidget);
      expect(find.byKey(const Key('composer-mention-ares')), findsNothing);

      await tester.tap(find.byKey(const Key('composer-mention-demeter')));
      await settle(tester);
      expect(controller.text, 'please @demeter ');
      final fieldContext = tester.element(find.byType(TextField));
      final span = controller.buildTextSpan(
        context: fieldContext,
        withComposing: true,
      );
      expect(span.toPlainText(), controller.text);
      final mention = span.children!.whereType<TextSpan>().singleWhere(
        (s) => s.text == '@demeter',
      );
      expect(mention.style!.color, Theme.of(fieldContext).colorScheme.primary);
      expect(controller.value.composing, TextRange.empty);
      expect(controller.selection.extentOffset, controller.text.length);
      // The token is complete: the list closes.
      expect(find.byKey(const Key('composer-mention-demeter')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('light theme renders', (tester) async {
      final (controller, _) = await pump(tester, brightness: Brightness.light);
      controller.value = const TextEditingValue(
        text: '@',
        selection: TextSelection.collapsed(offset: 1),
      );
      await settle(tester);
      expect(find.byKey(const Key('composer-mention-ares')), findsOneWidget);
      await _maybeShoot(tester, 'mentions_light');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  });

  testWidgets('in a chat, the @ list shows at least four rows with the '
      'phone keyboard up', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final connection = SavedConnection(
      id: 'c1',
      label: 'Home',
      host: '127.0.0.1',
      port: 9,
      apiKey: 'k',
      desktopGatewayUrl: 'http://127.0.0.1:9',
      singleLogin: true,
      signInMethod: 'none',
    );
    final gateway = NextGenGateway(connection);
    final chat = NgChatController(gateway, sessionId: 'stored', title: 'Chat')
      ..runtimeId = 'stored';
    chat.debugApplyHistory(const []);
    addTearDown(() {
      chat.dispose();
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
          connections: [connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: NgChatView(chat: chat),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // A phone keyboard.
    tester.view.viewInsets = const FakeViewPadding(bottom: 330);
    await tester.pump(const Duration(milliseconds: 300));
    final input = find.byType(TextField).last;
    await tester.enterText(input, '@');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final assist = find.byType(ComposerReferenceAssist);
    expect(assist, findsOneWidget);
    final box = find.ancestor(
      of: assist,
      matching: find.byType(SingleChildScrollView),
    );
    // Its own scroller: the nearest one.
    final viewport = tester.getRect(box.first);
    final rows = find.descendant(of: assist, matching: find.byType(ListTile));
    expect(rows, findsWidgets);
    final rowHeight = tester.getSize(rows.first).height;
    expect(
      viewport.height / rowHeight,
      greaterThanOrEqualTo(4),
      reason: 'viewport ${viewport.height} for rows of $rowHeight',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}

/// Writes a PNG of the picker when ARES_SHOT_DIR is set (for a visual check).
Future<void> _maybeShoot(WidgetTester tester, String name) async {
  final dir = Platform.environment['ARES_SHOT_DIR'];
  if (dir == null || dir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject(find.byKey(const ValueKey('shot')))
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}
