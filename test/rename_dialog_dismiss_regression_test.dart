import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _connection() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
);

class _FakeGateway extends NextGenGateway {
  _FakeGateway(super.connection, {super.dashboard});

  final WsClient _dummySocket = WsClient('http://10.0.0.5:9119');

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _dummySocket;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (method == 'session.resume') {
      return {
        'session_id': 'rt-1',
        'revision': 1,
        'execution_generation': 0,
        'info': {'model': 'gpt-5-mini', 'provider': 'openai'},
      };
    }
    return const {};
  }
}

MockClient _mockHttp({void Function(String title)? onRename}) => MockClient((
  request,
) async {
  if (request.url.path.contains('/messages')) {
    return http.Response(
      jsonEncode({'messages': const <Object>[]}),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  if (request.method == 'PATCH' && request.url.path.contains('/sessions/')) {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final title = body['title']?.toString() ?? '';
    onRename?.call(title);
    return http.Response(
      jsonEncode({'title': title}),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  return http.Response(
    jsonEncode({'model': 'gpt-5-mini', 'provider': 'openai'}),
    200,
    headers: {'content-type': 'application/json'},
  );
});

Widget _app(
  NgChatController chat,
  NextGenGateway gateway,
  ConnectionManager connections,
) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  home: NgScope(
    connManager: connections,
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  testWidgets(
    'dismissing rename chat dialog with Cancel does not trip InheritedElement assertion',
    (tester) async {
      final httpClient = _mockHttp();
      final dashboard = DashboardClient(
        host: '10.0.0.5',
        proxied: true,
        httpClient: httpClient,
      );
      final gateway = _FakeGateway(_connection(), dashboard: dashboard);
      final prefs = await SharedPreferences.getInstance();
      final chat = NgChatController(
        gateway,
        sessionId: 'stored-1',
        title: 'Test Session',
      );
      await chat.open();

      await tester.pumpWidget(_app(chat, gateway, ConnectionManager(prefs)));
      await tester.pumpAndSettle();

      // Open 'Rename chat' dialog from the chat header session title.
      await tester.tap(find.text('Test Session'));
      await tester.pumpAndSettle();
      expect(find.text('Rename chat'), findsOneWidget);

      // Dismiss with Cancel and let the pop transition finish cleanly.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Rename chat'), findsNothing);
      expect(find.text('Test Session'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
      httpClient.close();
    },
  );

  testWidgets(
    'saving a new name in rename chat dialog completes without controller disposal error',
    (tester) async {
      String? renamedTo;
      final httpClient = _mockHttp(onRename: (title) => renamedTo = title);
      final dashboard = DashboardClient(
        host: '10.0.0.5',
        proxied: true,
        httpClient: httpClient,
      );
      final gateway = _FakeGateway(_connection(), dashboard: dashboard);
      final prefs = await SharedPreferences.getInstance();
      final chat = NgChatController(
        gateway,
        sessionId: 'stored-2',
        title: 'Original Title',
      );
      await chat.open();

      await tester.pumpWidget(_app(chat, gateway, ConnectionManager(prefs)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Original Title'));
      await tester.pumpAndSettle();
      expect(find.text('Rename chat'), findsOneWidget);

      final dialogField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(dialogField, 'Renamed Session');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Rename chat'), findsNothing);
      expect(renamedTo, 'Renamed Session');
      expect(find.text('Renamed Session'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
      httpClient.close();
    },
  );
}
