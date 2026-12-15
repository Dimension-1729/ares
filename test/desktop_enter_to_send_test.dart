// Desktop composer: Enter sends (also for text typed without a rebuild),
// Shift+Enter adds a line, the optional "Enter adds a new line" setting moves
// send to Ctrl/Cmd+Enter, and the send button stays clear of the editor outline.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/widgets/desktop_shortcuts.dart';
import 'package:hermes_android/core/widgets/keyboard_shortcuts_settings_card.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

const _fieldKey = ValueKey('ng-composer-field');
SavedConnection _connection() => SavedConnection(
  id: 'ng-suggest-send',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
  gatewayProfile: 'work',
);

class _Call {
  const _Call(this.method, this.params);
  final String method;
  final Map<String, dynamic> params;
}

class _Gateway extends NextGenGateway {
  _Gateway() : super(_connection());

  final calls = <_Call>[];
  final WsClient _socket = WsClient('http://10.0.0.5:9119');

  @override
  WsClient? get socket => _socket;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _socket;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add(_Call(method, Map<String, dynamic>.of(params)));
    switch (method) {
      case 'commands.catalog':
        return {
          'pairs': [
            ['/help', 'Show help'],
            ['/title', 'Set the chat title (usage: /title <name>)'],
            ['/tools', 'Manage tools'],
          ],
        };
      case 'complete.slash':
        throw JsonRpcError(
          method,
          'Method not found: complete.slash',
          code: -32601,
        );
      case 'session.create':
        return {
          'session_id': 'rt-new',
          'stored_session_id': 'stored-new',
          'info': const <String, dynamic>{},
        };
      case 'prompt.submit':
        return {'status': 'started'};
      case 'slash.exec':
        return {'output': 'ok'};
    }
    return const {};
  }

  List<_Call> of(String method) =>
      calls.where((c) => c.method == method).toList();

  /// What reached the gateway as a send: commands run and prompts.
  List<String> get sent => [
    for (final c in calls)
      if (c.method == 'slash.exec')
        'exec ${c.params['command']}'
      else if (c.method == 'prompt.submit')
        'prompt ${c.params['text']}',
  ];
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(_fieldKey), text);
  await _settle(tester);
}

String _composer(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_fieldKey)).controller!.text;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, null);
  });

  Future<_Gateway> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final g = _Gateway();
    final chat = NgChatController(g)..runtimeId = 'rt-1';
    addTearDown(() {
      chat.dispose();
      g.dispose();
    });
    final m = ConnectionManager(prefs);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: NgScope(
          connManager: m,
          gateway: g,
          connections: [g.connection],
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
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // The port's wrapper is really there, around the composer field.
    expect(
      find.ancestor(
        of: find.byKey(_fieldKey),
        matching: find.byType(SendOnEnter),
      ),
      findsOneWidget,
    );
    return g;
  }

  testWidgets('Windows: plain text typed into an empty composer sends on '
      'Enter; Shift+Enter does not send', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      final gateway = await pump(tester);
      await _type(tester, 'hello there');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await _settle(tester);
      expect(gateway.sent, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
      expect(gateway.sent, ['prompt hello there']);
      expect(_composer(tester), '');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Windows: the send button keeps a gap below the focused '
      'editor outline', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await pump(tester);
      await tester.tap(find.byKey(_fieldKey));
      await _type(tester, 'hello there');
      final field = tester.getRect(find.byKey(_fieldKey));
      final send = tester.getRect(find.byIcon(Icons.arrow_upward_rounded));
      final button = tester.getRect(
        find.ancestor(
          of: find.byIcon(Icons.arrow_upward_rounded),
          matching: find.byType(IconButton),
        ),
      );
      // 40 px circle inside a 48 px box: 4 px clear of the editor outline
      // above and of the surface edge beside it.
      expect(button.size, const Size(48, 48));
      expect(send.top - field.bottom, greaterThanOrEqualTo(12));
      expect(button.top, greaterThanOrEqualTo(field.bottom));
      expect(field.right - send.right, greaterThanOrEqualTo(12));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Windows: with "Enter adds a new line" on, Enter does not send '
      'and Ctrl+Enter does', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final prefs = await SharedPreferences.getInstance();
    await setEnterInsertsNewline(prefs, true);
    try {
      expect(prefs.getBool(enterInsertsNewlinePrefKey), isTrue);
      final gateway = await pump(tester);
      await _type(tester, 'hello there');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
      expect(gateway.sent, isEmpty);
      expect(_composer(tester), startsWith('hello there'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await _settle(tester);
      expect(gateway.sent, isEmpty);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await _settle(tester);
      expect(gateway.sent, hasLength(1));
      expect(gateway.sent.single, startsWith('prompt hello there'));
      expect(_composer(tester), '');
    } finally {
      await setEnterInsertsNewline(prefs, false);
      debugDefaultTargetPlatformOverride = null;
    }
    expect(prefs.containsKey(enterInsertsNewlinePrefKey), isFalse);
  });

  testWidgets('Windows: the Keyboard shortcuts card switches the Enter key '
      'preference and it is read back at startup', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final prefs = await SharedPreferences.getInstance();
    try {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: KeyboardShortcutsSettingsCard(preferences: prefs),
            ),
          ),
        ),
      );
      await tester.pump();
      const key = Key('composer-enter-newline-switch');
      expect(find.text('Enter adds a new line'), findsOneWidget);
      expect(find.textContaining('Ctrl + Enter'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byKey(key)).value, isFalse);
      await tester.ensureVisible(find.byKey(key));
      await tester.tap(find.byKey(key));
      await tester.pump();
      expect(tester.widget<SwitchListTile>(find.byKey(key)).value, isTrue);
      expect(prefs.getBool(enterInsertsNewlinePrefKey), isTrue);
      enterInsertsNewline.value = false;
      loadEnterKeyPreference(prefs);
      expect(enterInsertsNewline.value, isTrue);
    } finally {
      await setEnterInsertsNewline(prefs, false);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Windows: Enter sends a group chat message; Shift+Enter does '
      'not', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final gateway = BotsReviewGateway();
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BotRoomScreen(
            owner: owner,
            route: owner.route(),
            connection: botsReviewConnection,
            room: RoomSummary.fromJson(gateway.rooms['room-ops']!),
          ),
        ),
      );
      final input = find.byKey(const Key('room-message-input'));
      await botsShown(tester, input);
      await botsStep(tester, 8);
      int sends() =>
          gateway.calls.where((c) => c.method == 'groups.send').length;
      await tester.tap(input);
      await tester.enterText(input, 'hello room');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await botsStep(tester, 4);
      expect(sends(), 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await botsStep(tester, 8);
      expect(sends(), 1);
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
