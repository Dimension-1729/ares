// #547: saved gateways can be renamed (Settings > Connections pencil, long
// press in the gateway switcher, and a Name field when adding or signing in
// again). Only the label changes; every surface shows it at once.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:hermes_android/nextgen/ui/gateway_label.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:hermes_android/nextgen/ui/widgets.dart' show NgRow;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

class _MemCredStore implements CredentialStore {
  final Map<String, String> values = {};
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _FakeGateway extends NextGenGateway {
  _FakeGateway(super.connection)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: MockClient(
            (req) async => http.Response(
              jsonEncode(
                req.url.path.endsWith('/api/sessions')
                    ? {'sessions': <Object>[], 'total': 0}
                    : {'ok': true},
              ),
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        ),
      );

  @override
  void start() {}
}

Future<ConnectionManager> _manager() async => ConnectionManager(
  await SharedPreferences.getInstance(),
  credentialStore: _MemCredStore(),
  nativePushSupported: false,
);

Future<void> _frames(WidgetTester tester, {int count = 10}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Map<String, Object?> _identity(SavedConnection c) => {
  'id': c.id,
  'host': c.host,
  'port': c.port,
  'https': c.useHttps,
  'url': c.desktopGatewayUrl,
  'prefix': c.dashboardPrefix,
  'method': c.signInMethod,
  'token': c.deploymentToken,
  'user': c.dashboardUsername,
  'password': c.dashboardPassword,
  'profile': c.gatewayProfile,
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ConnectionManager.renameConnection', () {
    test('changes only the label, persists it and keeps order', () async {
      final manager = await _manager();
      final first = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('https://192.168.1.205'),
        signInMethod: 'token',
        deploymentToken: 'tok-1',
      );
      await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://192.168.1.205:9119'),
        signInMethod: 'password',
        username: 'sam',
        password: 'pw',
      );
      final before = await manager.loadConnectionsWithSecrets();
      final renamed = await manager.renameConnection(first.id, '  TLS front  ');
      expect(renamed?.label, 'TLS front');

      // A fresh manager (restart) reads the new name and nothing else moved.
      final after = await (await _manager()).loadConnectionsWithSecrets();
      final reread = await manager.loadConnectionsWithSecrets();
      expect(reread.map((c) => c.id), before.map((c) => c.id));
      for (final (old, now) in [
        for (var i = 0; i < before.length; i++) (before[i], reread[i]),
      ]) {
        expect(_identity(now), _identity(old));
      }
      expect(reread.firstWhere((c) => c.id == first.id).label, 'TLS front');
      expect(after.firstWhere((c) => c.id == first.id).label, 'TLS front');
      expect(
        reread.firstWhere((c) => c.id != first.id).label,
        before.firstWhere((c) => c.id != first.id).label,
      );
    });

    test('rejects empty and over-long names; unknown ids are null', () async {
      final manager = await _manager();
      final saved = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('https://hermes.test'),
        signInMethod: 'token',
        deploymentToken: 't',
      );
      expect(
        () => manager.renameConnection(saved.id, '   '),
        throwsArgumentError,
      );
      expect(
        () => manager.renameConnection(saved.id, 'x' * 41),
        throwsArgumentError,
      );
      expect(await manager.renameConnection(saved.id, 'x' * 40), isNotNull);
      expect(await manager.renameConnection('nope', 'Name'), isNull);
    });
  });

  group('suggested names', () {
    SavedConnection saved(String id, String url, {String? label}) {
      final u = GatewayUrl.parse(url);
      return SavedConnection(
        id: id,
        label: label ?? u.host,
        host: u.host,
        port: u.port,
        apiKey: '',
        useHttps: u.isHttps,
        desktopGatewayUrl: u.value,
        dashboardPrefix: u.pathPrefix.isEmpty ? null : u.pathPrefix,
        singleLogin: true,
        signInMethod: 'token',
      );
    }

    test('a new host is named after the host', () {
      expect(
        ngSuggestGatewayLabel(GatewayUrl.parse('https://a.test'), [
          saved('1', 'https://b.test'),
        ]),
        'a.test',
      );
    });

    test('a host already saved gets its port or path added', () {
      final existing = [saved('1', 'https://192.168.1.205')];
      expect(
        ngSuggestGatewayLabel(
          GatewayUrl.parse('http://192.168.1.205:9119'),
          existing,
        ),
        '192.168.1.205:9119',
      );
      expect(
        ngSuggestGatewayLabel(
          GatewayUrl.parse('https://192.168.1.205/hermes'),
          existing,
        ),
        '192.168.1.205/hermes',
      );
    });

    test('a name already used by another host is distinguished too', () {
      expect(
        ngSuggestGatewayLabel(GatewayUrl.parse('https://a.test:8443'), [
          saved('1', 'https://b.test', label: 'a.test'),
        ]),
        'a.test:8443',
      );
    });

    test('the same address keeps its saved name', () {
      expect(
        ngSuggestGatewayLabel(GatewayUrl.parse('https://192.168.1.205'), [
          saved('1', 'https://192.168.1.205', label: 'Home'),
        ]),
        'Home',
      );
    });

    test('duplicate check ignores case and the gateway itself', () {
      final list = [saved('1', 'https://a.test', label: 'Home')];
      expect(ngGatewayLabelTaken(' home ', list), isTrue);
      expect(ngGatewayLabelTaken('Home', list, exceptId: '1'), isFalse);
      expect(ngGatewayLabelTaken('', list), isFalse);
    });
  });

  testWidgets(
    'switcher long-press renames: switcher, sidebar footer and storage update '
    'at once, without reconnecting or touching credentials',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final manager = await _manager();
      final tls = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('https://192.168.1.205'),
        signInMethod: 'token',
        deploymentToken: 'tok-1',
      );
      await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://192.168.1.205:9119'),
        signInMethod: 'token',
        deploymentToken: 'tok-2',
      );
      await NextGenPreferences.setCurrentConnectionId(manager.prefs, tls.id);
      final before = await manager.loadConnectionsWithSecrets();
      var gateways = 0;
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          builder: (context, child) => NgLocalizationScope(child: child!),
          home: NextGenHome(
            connManager: manager,
            testGatewayFactory: (conn) {
              gateways++;
              return _FakeGateway(conn);
            },
          ),
        ),
      );
      await _frames(tester);
      final opened = gateways;
      // Both entries read the same before the rename.
      await tester.tap(
        find.byKey(const ValueKey('ng-gateway-switcher-button')),
      );
      await _frames(tester);
      expect(find.text('192.168.1.205'), findsWidgets);

      await tester.longPress(
        find.byKey(ValueKey('ng-gateway-switch-${tls.id}')),
      );
      await _frames(tester);
      final field = find.byKey(const ValueKey('ng-gateway-rename-field'));
      expect(field, findsOneWidget);
      await tester.enterText(field, '  TLS front ');
      await tester.tap(find.byKey(const ValueKey('ng-gateway-rename-save')));
      await _frames(tester);

      // The still-open switcher shows it.
      expect(
        find.descendant(
          of: find.byKey(ValueKey('ng-gateway-switch-${tls.id}')),
          matching: find.text('TLS front'),
        ),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.text('TLS front').first)).pop();
      await _frames(tester);
      // The sidebar footer names the gateway in use.
      expect(find.text('TLS front'), findsWidgets);
      expect(gateways, opened, reason: 'renaming must not reconnect');

      final after = await manager.loadConnectionsWithSecrets();
      expect(after.firstWhere((c) => c.id == tls.id).label, 'TLS front');
      for (var i = 0; i < before.length; i++) {
        expect(_identity(after[i]), _identity(before[i]));
      }

      // Restart: the name is still there.
      await tester.pumpWidget(const SizedBox.shrink());
      await _frames(tester);
      expect(
        (await (await _manager()).loadConnectionsWithSecrets())
            .firstWhere((c) => c.id == tls.id)
            .label,
        'TLS front',
      );
    },
  );

  group('Settings > Connections saved gateways', () {
    Future<(ConnectionManager, SavedConnection, SavedConnection)> pump(
      WidgetTester tester, {
      Size size = const Size(1100, 1400),
      double scale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SettingsFixture.platforms();
      final manager = await _manager();
      final a = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('https://192.168.1.205'),
        signInMethod: 'token',
        deploymentToken: 'tok-1',
      );
      final b = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://192.168.1.205:9119'),
        signInMethod: 'token',
        deploymentToken: 'tok-2',
        label: 'Plain',
      );
      final gateway = _FakeGateway(a);
      addTearDown(gateway.dispose);
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          builder: (context, child) => NgLocalizationScope(
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
          home: _RenameHost(manager: manager, gateway: gateway),
        ),
      );
      await _frames(tester);
      return (manager, a, b);
    }

    testWidgets('320 px at 2.0x text: rows with Rename fit', (tester) async {
      final (_, a, _) = await pump(
        tester,
        size: const Size(320, 1600),
        scale: 2.0,
      );
      final pencil = find.byKey(ValueKey('ng-gateway-rename-${a.id}'));
      await tester.scrollUntilVisible(
        pencil,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(pencil);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-gateway-rename-field')), findsOne);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pencil validates, warns on duplicates and renames live', (
      tester,
    ) async {
      final (manager, a, b) = await pump(tester);
      final pencil = find.byKey(ValueKey('ng-gateway-rename-${a.id}'));
      await tester.scrollUntilVisible(
        pencil,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(pencil).height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Rename gateway'), findsNWidgets(2));
      await tester.tap(pencil);
      await tester.pumpAndSettle();

      final field = find.byKey(const ValueKey('ng-gateway-rename-field'));
      final save = find.byKey(const ValueKey('ng-gateway-rename-save'));
      await tester.enterText(field, '   ');
      await tester.pump();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(field, 'plain');
      await tester.pump();
      expect(
        find.textContaining('Another gateway already has this name'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);

      // Typing is capped at 40 characters.
      await tester.enterText(field, 'y' * 60);
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, 'y' * 40);

      await tester.enterText(field, 'TLS front');
      await tester.tap(save);
      await tester.pumpAndSettle();
      // The saved-gateways row and the in-use header card both show it,
      // though the open gateway still holds its original snapshot.
      expect(find.text('TLS front'), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(NgRow),
          matching: find.text('192.168.1.205'),
        ),
        findsNothing,
      );
      expect(
        (await manager.loadConnectionsWithSecrets())
            .firstWhere((c) => c.id == a.id)
            .label,
        'TLS front',
      );

      // Cancel changes nothing.
      await tester.tap(find.byKey(ValueKey('ng-gateway-rename-${b.id}')));
      await tester.pumpAndSettle();
      await tester.enterText(field, 'Ignored');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Plain'), findsOneWidget);
      expect(find.text('Ignored'), findsNothing);
    });
  });

  test(
    'NgScope.connection carries a rename but keeps the gateway snapshot',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final live = SavedConnection(
        id: 'c',
        label: 'old',
        host: 'h',
        port: 1,
        apiKey: 'secret',
        deploymentToken: 'tok',
      );
      final gateway = NextGenGateway(live);
      addTearDown(gateway.dispose);
      NgScope scope(List<SavedConnection> list) => NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: list,
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: const SizedBox(),
      );
      expect(identical(scope([live]).connection, live), isTrue);
      final renamed = scope([live.copyWith(label: 'new')]);
      expect(renamed.connection.label, 'new');
      expect(renamed.connection.apiKey, 'secret');
      expect(renamed.connection.deploymentToken, 'tok');
      expect(identical(renamed.connection, renamed.connection), isTrue);
      expect(gateway.connection.label, 'old');
    },
  );

  group('connect screen Name field', () {
    late HttpServer server;
    Future<String> start(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final previous = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previous);
      server = (await tester.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      ))!;
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final status = request.uri.path == '/api/status';
        request.response.statusCode = status ? 200 : 404;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode(
            status
                ? {
                    'version': '1.0.0',
                    'gateway_running': true,
                    'auth_required': false,
                    'profiles': <String>[],
                  }
                : {'detail': 'no'},
          ),
        );
        await request.response.close();
      });
      return 'http://127.0.0.1:${server.port}';
    }

    Future<void> io(WidgetTester tester) async {
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Widget app(
      ConnectionManager manager,
      List<SavedConnection> connected, {
      SavedConnection? existing,
    }) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      home: NgConnectScreen(
        connManager: manager,
        existing: existing,
        firstRun: false,
        onCancel: () {},
        onConnected: connected.add,
      ),
    );

    testWidgets('a host already saved is prefilled with host:port', (
      tester,
    ) async {
      final base = await start(tester);
      final manager = await _manager();
      // Another gateway on the same machine, saved under the bare host.
      await tester.runAsync(
        () => manager.saveSingleLoginConnection(
          url: GatewayUrl.parse('https://127.0.0.1'),
          signInMethod: 'token',
          deploymentToken: 't',
        ),
      );
      final connected = <SavedConnection>[];
      await tester.pumpWidget(app(manager, connected));
      await tester.enterText(
        find.byKey(const Key('ng-connect-address-field')),
        base,
      );
      await tester.tap(find.text('Test'));
      await io(tester);
      await tester.tap(find.text('Continue to sign in'));
      await tester.pumpAndSettle();
      final label = find.byKey(const Key('ng-connect-label-field'));
      expect(label, findsOneWidget);
      expect(find.text('127.0.0.1:${server.port}'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await io(tester);
      expect(connected.single.label, '127.0.0.1:${server.port}');
    });

    testWidgets('a typed name is saved; signing in again can rename', (
      tester,
    ) async {
      final base = await start(tester);
      final manager = await _manager();
      final connected = <SavedConnection>[];
      await tester.pumpWidget(app(manager, connected));
      await tester.enterText(
        find.byKey(const Key('ng-connect-address-field')),
        base,
      );
      await tester.tap(find.text('Test'));
      await io(tester);
      await tester.tap(find.text('Continue to sign in'));
      await tester.pumpAndSettle();
      // A lone gateway starts with its host.
      expect(find.text('127.0.0.1'), findsWidgets);
      await tester.enterText(
        find.byKey(const Key('ng-connect-label-field')),
        '  Studio Mac  ',
      );
      await tester.tap(find.text('Continue'));
      await io(tester);
      final first = connected.single;
      expect(first.label, 'Studio Mac');

      // Sign in again: the field shows the saved name and edits it in place.
      await tester.pumpWidget(const SizedBox());
      connected.clear();
      await tester.pumpWidget(app(manager, connected, existing: first));
      await io(tester);
      final field = find.byKey(const Key('ng-connect-label-field'));
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: field, matching: find.byType(TextField)),
            )
            .controller!
            .text,
        'Studio Mac',
      );
      await tester.enterText(field, 'Studio');
      await tester.tap(find.text('Continue'));
      await io(tester);
      expect(connected.single.id, first.id);
      expect(connected.single.label, 'Studio');
      expect(
        (await tester.runAsync(manager.loadConnectionsWithSecrets))!,
        hasLength(1),
      );
    });
  });
}

/// A minimal stand-in for NextGenHome's list state and rename handler, to
/// mount the real Settings page.
class _RenameHost extends StatefulWidget {
  const _RenameHost({required this.manager, required this.gateway});

  final ConnectionManager manager;
  final NextGenGateway gateway;

  @override
  State<_RenameHost> createState() => _RenameHostState();
}

class _RenameHostState extends State<_RenameHost> {
  late List<SavedConnection> _list = widget.manager.getConnections();

  @override
  Widget build(BuildContext context) => NgScope(
    connManager: widget.manager,
    gateway: widget.gateway,
    connections: _list,
    switchTo: (_) async {},
    addGateway: () async {},
    signOut: (_) async {},
    reload: () async {},
    signInAgain: () async {},
    renameConnection: (conn, label) async {
      final renamed = await widget.manager.renameConnection(conn.id, label);
      if (renamed == null) return false;
      setState(() {
        _list = [
          for (final c in _list)
            c.id == renamed.id ? c.copyWith(label: renamed.label) : c,
        ];
      });
      return true;
    },
    child: const NgSettingsPage(initialCategory: SettingsCategory.connections),
  );
}
