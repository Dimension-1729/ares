import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestGateway extends NextGenGateway {
  _TestGateway(super.connection, http.Client httpClient)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: httpClient,
        ),
      );

  @override
  void start() {}
}

SavedConnection _conn() => SavedConnection(
  id: 'ng-tool-privacy-1',
  label: 'Test Gateway',
  host: '127.0.0.1',
  port: 9119,
  apiKey: '',
  singleLogin: true,
  dashboardProxied: true,
  signInMethod: 'none',
  desktopGatewayUrl: 'http://127.0.0.1:9119',
);

Widget _wrapNg({
  required ConnectionManager manager,
  required NextGenGateway gateway,
  required Widget child,
}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: preferredSupportedLocales(),
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (_, inner) => NgLocalizationScope(child: inner!),
    home: NgScope(
      connManager: manager,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'collapsed finished tool row hides private raw detail until expanded while keeping summary and running detail visible',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final gateway = _TestGateway(
        _conn(),
        MockClient((_) async => http.Response('{}', 200)),
      );
      final chat = NgChatController(gateway);
      final assistant = NgAssistantItem('a1', open: false)
        ..text = 'Done.'
        ..tools.addAll([
          NgTool(
            id: 't-secret',
            name: 'terminal',
            detail: 'curl -H "Authorization: Bearer secret-token" https://api.internal',
            input: '{"command":"curl ..."}',
            output: '200 OK',
          ),
          NgTool(
            id: 't-summary',
            name: 'read_file',
            detail: '/home/user/.ssh/id_ed25519',
            summary: 'Read 1 file',
            output: 'contents',
          ),
          NgTool(
            id: 't-running',
            name: 'search_files',
            detail: 'Scanning workspace',
            running: true,
          ),
        ]);
      chat.items.add(assistant);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      });

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: NgChatView(chat: chat),
        ),
      );
      await tester.pump();

      // Tool group starts collapsed; expand the group first.
      await tester.tap(find.textContaining('Scanning workspace'));
      await tester.pump();

      // Finished row without summary hides raw detail when collapsed.
      expect(find.text('terminal'), findsOneWidget);
      expect(
        find.textContaining('Bearer secret-token'),
        findsNothing,
      );
      expect(find.text('200 OK'), findsNothing);

      // Finished row with summary still shows its safe summary when collapsed.
      expect(find.text('Read 1 file'), findsOneWidget);
      expect(find.text('/home/user/.ssh/id_ed25519'), findsNothing);

      // Running row still shows its live detail.
      expect(find.text('Scanning workspace'), findsWidgets);

      // Tap finished row to expand -> raw detail and body become visible.
      await tester.tap(find.text('terminal'));
      await tester.pump();
      expect(
        find.textContaining('Bearer secret-token'),
        findsOneWidget,
      );
      expect(find.text('200 OK'), findsOneWidget);

      // Tap again to collapse -> raw detail and body hide again.
      await tester.tap(find.text('terminal'));
      await tester.pump();
      expect(
        find.textContaining('Bearer secret-token'),
        findsNothing,
      );
      expect(find.text('200 OK'), findsNothing);
    },
  );

  testWidgets(
    'collapsed finished tool row with only detail hides it until tapped',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final manager = ConnectionManager(prefs);
      final gateway = _TestGateway(
        _conn(),
        MockClient((_) async => http.Response('{}', 200)),
      );
      final chat = NgChatController(gateway);
      final assistant = NgAssistantItem('a1', open: false)
        ..text = 'Done.'
        ..tools.add(
          NgTool(
            id: 't-only-detail',
            name: 'web_fetch',
            detail: 'https://private.example.com?token=abc',
          ),
        );
      chat.items.add(assistant);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      });

      await tester.pumpWidget(
        _wrapNg(
          manager: manager,
          gateway: gateway,
          child: NgChatView(chat: chat),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Used web_fetch'));
      await tester.pump();
      expect(find.text('web_fetch'), findsOneWidget);
      expect(find.textContaining('token=abc'), findsNothing);

      await tester.tap(find.text('web_fetch'));
      await tester.pump();
      expect(find.textContaining('token=abc'), findsOneWidget);

      await tester.tap(find.text('web_fetch'));
      await tester.pump();
      expect(find.textContaining('token=abc'), findsNothing);
    },
  );
}
