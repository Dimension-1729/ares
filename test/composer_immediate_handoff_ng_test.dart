// The NextGen composer hands a send off at once: the text and files leave
// the composer and the pending row shows before session binding, uploads
// or the gateway's receipt. A definite refusal gives them back only to the
// same, untouched composer. Real NgChatController and NgChatView; only the
// gateway's wire answers are held.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/os_intake.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fieldKey = ValueKey('ng-composer-field');

SavedConnection _connection() => SavedConnection(
  id: 'ng-handoff',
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

class _Gateway extends NextGenGateway {
  _Gateway(DashboardClient dashboard)
    : super(_connection(), dashboard: dashboard);

  final calls = <(String, Map<String, dynamic>)>[];

  /// Each `prompt.submit` waits on the next of these, when one is set.
  final submits = <Completer<Map<String, dynamic>>>[];

  /// `file.attach` waits on this, when set.
  Completer<void>? attachGate;

  /// `session.create` waits on this, when set.
  Completer<void>? sessionGate;

  WsClient current = WsClient('http://10.0.0.5:9119');

  @override
  WsClient? get socket => current;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => current;

  Completer<Map<String, dynamic>> hold() {
    final next = Completer<Map<String, dynamic>>();
    submits.add(next);
    return next;
  }

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method, Map<String, dynamic>.of(params)));
    switch (method) {
      case 'commands.catalog':
        return const {'pairs': <Object>[]};
      case 'file.attach':
        final gate = attachGate;
        if (gate != null) await gate.future;
        return {'attached': true, 'ref_text': '@file:${params['name']}'};
      case 'session.create':
        final gate = sessionGate;
        if (gate != null) await gate.future;
        return {
          'session_id': 'rt-new',
          'stored_session_id': 'stored-new',
          'info': const <String, dynamic>{},
        };
      case 'prompt.submit':
        if (submits.isNotEmpty) return submits.removeAt(0).future;
        return {'status': 'started'};
    }
    return const {};
  }

  List<Map<String, dynamic>> of(String method) => [
    for (final call in calls)
      if (call.$1 == method) call.$2,
  ];
}

class _Paths extends PathProviderPlatform {
  _Paths(this.dir);
  final Directory dir;
  @override
  Future<String?> getTemporaryPath() async => dir.path;
  @override
  Future<String?> getApplicationSupportPath() async => dir.path;
}

Widget _app(_Gateway gateway, NgChatController chat, ConnectionManager m) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      home: NgScope(
        connManager: m,
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: Scaffold(
          body: NgChatView(chat: chat, onOpenSidebar: () {}, onNewChat: () {}),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Lets real file I/O finish without moving the clock far.
Future<void> _drain(WidgetTester tester, {bool Function()? done}) async {
  var quiet = 0;
  for (var i = 0; i < 400 && quiet < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (done == null ? i >= 12 : done()) quiet++;
  }
}

String _composer(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_fieldKey)).controller!.text;

List<String> _chips() => [
  for (final chip in find.byType(InputChip).evaluate())
    ((((chip.widget as InputChip).label as ConstrainedBox).child!) as Text)
        .data!,
];

NgUserItem? _lastUser(NgChatController chat) {
  for (final item in chat.items.reversed) {
    if (item is NgUserItem) return item;
  }
  return null;
}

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

  Future<(_Gateway, NgChatController, ConnectionManager)> pump(
    WidgetTester tester, {
    bool bound = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final httpClient = MockClient(
      (request) async => http.Response(
        jsonEncode({'messages': const <Object>[]}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    final gateway = _Gateway(
      DashboardClient(host: '10.0.0.5', proxied: true, httpClient: httpClient),
    );
    final chat = NgChatController(gateway, sessionId: bound ? 'stored-1' : null)
      ..runtimeId = bound ? 'rt-1' : null;
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    final manager = ConnectionManager(prefs);
    await tester.pumpWidget(_app(gateway, chat, manager));
    await tester.pump(const Duration(milliseconds: 300));
    return (gateway, chat, manager);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(_fieldKey), text);
    await _settle(tester);
  }

  Future<void> tapSend(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
  }

  testWidgets('send clears the composer and shows the pending row before '
      'the receipt; success never restores', (tester) async {
    final (gateway, chat, _) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'hello there');
    await tapSend(tester);
    await _settle(tester);
    expect(_composer(tester), isEmpty);
    expect(gateway.of('prompt.submit'), hasLength(1));
    expect(_lastUser(chat)?.text, 'hello there');
    expect(_lastUser(chat)?.pending, isTrue);
    expect(find.text('hello there'), findsWidgets);
    receipt.complete({'status': 'started'});
    await _settle(tester);
    expect(_lastUser(chat)?.pending, isFalse);
    expect(_composer(tester), isEmpty);
  });

  testWidgets('a new chat clears and shows pending before session.create '
      'answers', (tester) async {
    final (gateway, chat, _) = await pump(tester, bound: false);
    final binding = Completer<void>();
    gateway.sessionGate = binding;
    await type(tester, 'first new-chat message');
    await tapSend(tester);
    await _settle(tester);
    expect(_composer(tester), isEmpty);
    expect(gateway.of('session.create'), hasLength(1));
    expect(gateway.of('prompt.submit'), isEmpty);
    expect(_lastUser(chat)?.text, 'first new-chat message');
    expect(_lastUser(chat)?.pending, isTrue);
    expect(find.text('first new-chat message'), findsWidgets);
    binding.complete();
    await _settle(tester);
    expect(gateway.of('prompt.submit'), hasLength(1));
    expect(_lastUser(chat)?.pending, isFalse);
    expect(_composer(tester), isEmpty);
  });

  testWidgets('a definite refusal restores the words, and the retry keeps '
      'the same submission id', (tester) async {
    final (gateway, _, _) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'please run this');
    await tapSend(tester);
    expect(_composer(tester), isEmpty);
    receipt.completeError(StateError('refused'));
    await _settle(tester);
    expect(_composer(tester), 'please run this');
    await tapSend(tester);
    await _settle(tester);
    final submits = gateway.of('prompt.submit');
    expect(submits, hasLength(2));
    expect(submits.first['submission_id'], isNotNull);
    expect(submits.last['submission_id'], submits.first['submission_id']);
  });

  testWidgets('newer typing wins over a refusal', (tester) async {
    final (gateway, _, _) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'first words');
    await tapSend(tester);
    await type(tester, 'newer words');
    receipt.completeError(StateError('refused'));
    await _settle(tester);
    expect(_composer(tester), 'newer words');
  });

  testWidgets('a deliberate clear (type then delete) wins over a refusal', (
    tester,
  ) async {
    final (gateway, _, _) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'first words');
    await tapSend(tester);
    await type(tester, 'x');
    await type(tester, '');
    receipt.completeError(StateError('refused'));
    await _settle(tester);
    expect(_composer(tester), isEmpty);
  });

  testWidgets('a refusal after switching chats restores nothing', (
    tester,
  ) async {
    final (gateway, _, manager) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'for the old chat');
    await tapSend(tester);
    final other = NgChatController(gateway, sessionId: 'stored-2')
      ..runtimeId = 'rt-2';
    addTearDown(other.dispose);
    await tester.pumpWidget(_app(gateway, other, manager));
    await _settle(tester);
    receipt.completeError(StateError('refused'));
    await _settle(tester);
    expect(_composer(tester), isEmpty);
  });

  testWidgets('immediate hand-off leaves no second Send action while waiting', (
    tester,
  ) async {
    final (gateway, _, _) = await pump(tester);
    final receipt = gateway.hold();
    await type(tester, 'only once');
    await tapSend(tester);
    expect(find.byTooltip('Send'), findsNothing);
    await _settle(tester);
    expect(gateway.of('prompt.submit'), hasLength(1));
    receipt.complete({'status': 'started'});
    await _settle(tester);
    expect(gateway.of('prompt.submit'), hasLength(1));
  });

  group('ordinary attachments', () {
    late Directory root;
    late File notes;
    late PathProviderPlatform previousPaths;

    setUp(() {
      root = Directory.systemTemp.createTempSync('ng-handoff');
      notes = File('${root.path}/notes.txt')..writeAsStringSync('hello notes');
      previousPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(root);
    });

    tearDown(() {
      PathProviderPlatform.instance = previousPaths;
      root.deleteSync(recursive: true);
    });

    Future<void> attach(WidgetTester tester) async {
      tester.widget<OsFileDropTarget>(find.byType(OsFileDropTarget)).onFiles([
        OsIntakeFile(notes.path),
      ]);
      await _drain(tester, done: () => _chips().isNotEmpty);
      expect(_chips(), ['notes.txt']);
    }

    for (final accepted in [true, false]) {
      testWidgets('files leave the composer at once and come back only on '
          'a refusal (accepted=$accepted)', (tester) async {
        final (gateway, chat, _) = await pump(tester);
        await type(tester, 'see attached');
        await attach(tester);
        final gate = gateway.attachGate = Completer<void>();
        final receipt = gateway.hold();
        await tapSend(tester);
        await _settle(tester);
        // While the upload still waits, the composer is empty and the
        // pending row carries the file.
        expect(_composer(tester), isEmpty);
        expect(_chips(), isEmpty);
        expect(_lastUser(chat)?.pending, isTrue);
        expect(_lastUser(chat)?.attachments.map((d) => d.name).toList(), [
          'notes.txt',
        ]);
        gate.complete();
        await _drain(
          tester,
          done: () => gateway.of('prompt.submit').isNotEmpty,
        );
        if (accepted) {
          receipt.complete({'status': 'started'});
        } else {
          receipt.completeError(StateError('refused'));
        }
        await _drain(tester);
        expect(_composer(tester), accepted ? isEmpty : 'see attached');
        expect(_chips(), accepted ? isEmpty : ['notes.txt']);
      });
    }
  });
}
