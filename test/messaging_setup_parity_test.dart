// Messaging setup parity wire, fake-server lifecycle, and widget tests.
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/hermes_cli/web_routers/messaging.py:999-1047,1348-1389`
// - `hermes-agent/hermes_cli/catalog_platform_listing.py:36-204`
// - `hermes-agent/hermes_cli/web_models.py:88-90`
// - `hermes-agent/hermes_cli/web_routers/messaging_relay.py:44-63`
// - `hermes-agent/gateway/relay/link.py:182-223`
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/messaging_setup_sections.dart';
import 'package:hermes_android/core/screens/profile_admin_panel.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

class _FakeRosterSocket extends Fake implements WsClient {
  _FakeRosterSocket(this.baseUrl, this.profileName);

  @override
  final String baseUrl;
  final String profileName;

  @override
  int get socketEpoch => 1;

  @override
  Future<Map<String, dynamic>> waitForGatewayReady({
    Duration timeout = const Duration(seconds: 15),
  }) async => {};

  @override
  void Function() watchEvents(StreamCallback onEvent) => () {};

  @override
  Future<Map<String, dynamic>> send(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    void Function()? onSent,
    bool includeProfile = true,
  }) async {
    expect(method, 'profiles.list');
    return {
      'result': {
        'install_id': 'inst-msg-1',
        'profiles': [
          {
            'name': profileName,
            'display_name': 'Work',
            'path': '/fixture/$profileName',
          },
        ],
      },
    };
  }
}

class _RecordedHttp {
  _RecordedHttp({
    required this.method,
    required this.path,
    required this.query,
    required this.body,
  });

  final String method;
  final String path;
  final Map<String, String> query;
  final Map<String, dynamic> body;
}

/// Real loopback HTTP server speaking the Hermes v1.0.0 messaging setup REST
/// routes (`messaging.py` + `messaging_relay.py`).
class _FakeMessagingServer {
  _FakeMessagingServer._(this._server);

  final HttpServer _server;
  final requests = <_RecordedHttp>[];

  bool omitCatalog = false;
  bool testUnsupported = false;
  bool catalogInstallUnsupported = false;
  bool relayUnsupported = false;
  bool relayNotReady = false;
  bool relayRefused = false;
  String relayManagedBy = 'connector';
  String relayPortalUrl = 'https://portal.nousresearch.com/agents';
  bool refuseCatalogInstall = false;
  String testAuthPosture = 'allowlist';
  bool testOk = true;
  String testMessage =
      'Connected. 2 users allowlisted via TELEGRAM_ALLOWED_USERS.';

  final List<Map<String, dynamic>> platforms = [
    {
      'id': 'telegram',
      'name': 'Telegram',
      'enabled': true,
      'state': 'connected',
      'disabled_by_relay': true,
      'env_vars': [
        {
          'key': 'TELEGRAM_ALLOWED_USERS',
          'is_set': true,
          'is_list': true,
          'is_password': false,
          'value': '1001,1002',
        },
      ],
    },
  ];

  final List<Map<String, dynamic>> availableCatalog = [
    {
      'name': 'qqbot',
      'title': 'QQ Bot',
      'badge': 'official',
      'summary': 'Connect Hermes to QQ group and direct chats.',
      'disclosure': 'Requires a QQ Open Platform bot token.',
      'blocked': '',
      'blocked_reason': '',
      'install_command': 'hermes plugins install qqbot',
    },
    {
      'name': 'dingtalk',
      'title': 'DingTalk',
      'badge': 'verified',
      'summary': 'Connect Hermes to DingTalk workspaces.',
      'disclosure': '',
      'blocked': 'lazy_installs_off',
      'blocked_reason':
          'security.allow_lazy_installs is off, so Hermes does not install plugins from setup.',
      'install_command': 'hermes plugins install dingtalk',
    },
  ];

  final List<Map<String, dynamic>> relayAccounts = [
    {
      'platformUserId': 'tg-existing',
      'displayName': 'Existing Alice',
      'handle': 'alice',
    },
  ];

  String activeLinkCode = 'SECRET-LINK-CODE-99';
  String activeLinkState = 'pending';
  String? activeLinkReason;
  String activeBotUrl = 'https://t.me/HermesSharedBot';
  String? activeLinkExpiresAt = DateTime.now()
      .toUtc()
      .add(const Duration(minutes: 10))
      .toIso8601String();
  bool addNewAccountOnInactive = true;

  int get port => _server.port;
  String get baseUrl => 'http://127.0.0.1:$port';

  static Future<_FakeMessagingServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeMessagingServer._(server);
    server.listen(fake._handle);
    return fake;
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final rawBody = await utf8.decoder.bind(req).join();
    Map<String, dynamic> body = const {};
    if (rawBody.trim().isNotEmpty) {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) body = Map<String, dynamic>.from(decoded);
    }
    final path = req.uri.path;
    final method = req.method;
    requests.add(
      _RecordedHttp(
        method: method,
        path: path,
        query: Map<String, String>.from(req.uri.queryParameters),
        body: body,
      ),
    );

    void respond(int status, Object payload) {
      req.response.statusCode = status;
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(payload));
      unawaited(req.response.close());
    }

    if (method == 'GET' && path == '/api/messaging/platforms') {
      respond(200, {
        'signature': 'sig-0123456789ab',
        'platforms': platforms,
        if (!omitCatalog) 'available': availableCatalog,
      });
      return;
    }

    if (method == 'POST' && path == '/api/messaging/platforms/telegram/test') {
      if (testUnsupported) {
        respond(404, {'detail': 'Not Found'});
        return;
      }
      respond(200, {
        'ok': testOk,
        'state': testOk ? 'connected' : 'disabled',
        'message': testMessage,
        if (testOk) 'auth_posture': testAuthPosture,
      });
      return;
    }

    if (method == 'POST' && path.startsWith('/api/messaging/catalog/')) {
      if (catalogInstallUnsupported) {
        respond(404, {'detail': 'Not Found'});
        return;
      }
      final name = path.split('/')[4];
      if (refuseCatalogInstall) {
        respond(200, {
          'ok': false,
          'error': 'Plugin scan blocked install.',
          'install_command': 'hermes plugins install $name',
        });
        return;
      }
      availableCatalog.removeWhere((row) => row['name'] == name);
      platforms.add({
        'id': name,
        'name': 'QQ Bot',
        'enabled': true,
        'state': 'not_configured',
        'env_vars': [],
      });
      respond(200, {
        'ok': true,
        'plugin_name': name,
        'platforms': [name],
        'warnings': ['Restart gateway to activate plugin.'],
      });
      return;
    }

    if (path.startsWith('/api/messaging/relay')) {
      if (relayUnsupported) {
        respond(404, {'detail': 'Not Found'});
        return;
      }
      if (relayNotReady) {
        respond(503, {
          'detail': {
            'code': 'gateway_not_answering',
            'message': 'The gateway did not answer.',
          },
        });
        return;
      }
      if (relayRefused) {
        respond(409, {
          'detail': {
            'code': 'managed_by_portal',
            'message': 'Accounts are managed in Nous Portal.',
          },
        });
        return;
      }
    }

    if (method == 'GET' && path == '/api/messaging/relay') {
      respond(200, {
        'managed_by': relayManagedBy,
        'portal_url': relayPortalUrl,
        'platforms': [
          {
            'platform': 'telegram',
            'bot_url': activeBotUrl,
            'accounts': relayAccounts,
          },
        ],
      });
      return;
    }

    if (method == 'POST' && path == '/api/messaging/relay/telegram/link') {
      respond(200, {
        'platform': 'telegram',
        'code': activeLinkCode,
        'command': '/link $activeLinkCode',
        'expires_at': activeLinkExpiresAt,
        'bot_url': activeBotUrl,
      });
      return;
    }

    if (method == 'GET' && path.startsWith('/api/messaging/relay/link/')) {
      if (activeLinkState == 'inactive' && addNewAccountOnInactive) {
        if (!relayAccounts.any((a) => a['platformUserId'] == 'tg-new-42')) {
          relayAccounts.add({
            'platformUserId': 'tg-new-42',
            'displayName': 'Bob Linked',
            'handle': 'bob',
          });
        }
      }
      respond(200, {'state': activeLinkState, 'reason': activeLinkReason});
      return;
    }

    if (method == 'DELETE' &&
        path.startsWith('/api/messaging/relay/telegram/accounts/')) {
      final uid = Uri.decodeComponent(path.split('/').last);
      relayAccounts.removeWhere((a) => a['platformUserId'] == uid);
      respond(200, {'unlinked': true});
      return;
    }

    respond(404, {'detail': 'Not Found'});
  }
}

Future<({RemoteWorkspaceOwner owner, RemoteProfileAdmin admin})> _bindAdmin(
  _FakeMessagingServer server, {
  String profile = 'work',
}) async {
  final dashboard = DashboardClient(
    host: '127.0.0.1',
    port: server.port,
    useHttps: false,
    proxied: true,
    gatewayProfile: profile,
  );
  final socket = _FakeRosterSocket(dashboard.baseUrl, profile);
  final owner = RemoteWorkspaceOwner(
    connectionId: 'c-msg-$profile-${server.port}',
    expectedBaseUrl: dashboard.baseUrl,
    profile: profile,
    dashboard: dashboard,
    connect: () async => socket,
    ownsSocket: (s) => s == socket,
  );
  final target = await owner.pane().bind(owner.route());
  final roster = await ProfileRoster.read(target);
  final admin = await roster.settings(target, profile);
  return (owner: owner, admin: admin);
}

SavedConnection _connection(_FakeMessagingServer server) => SavedConnection(
  id: 'c-msg-${server.port}',
  label: 'Fixture Gateway',
  host: '127.0.0.1',
  port: server.port,
  apiKey: 'fixture-key',
  desktopGatewayUrl: server.baseUrl,
  gatewayProfile: 'work',
);

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(finder, findsWidgets);
}

Future<void> _pumpUntilGone(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(finder, findsNothing);
}

Future<
  ({
    _FakeMessagingServer server,
    RemoteWorkspaceOwner owner,
    RemoteProfileAdmin admin,
  })
>
_startWidgetFixture(
  WidgetTester tester, {
  void Function(_FakeMessagingServer server)? configure,
}) async {
  late _FakeMessagingServer server;
  late RemoteWorkspaceOwner owner;
  late RemoteProfileAdmin admin;
  await tester.runAsync(() async {
    server = await _FakeMessagingServer.start();
    configure?.call(server);
    final bound = await _bindAdmin(server);
    owner = bound.owner;
    admin = bound.admin;
  });
  addTearDown(() async {
    owner.close();
    await tester.runAsync(server.close);
  });
  return (server: server, owner: owner, admin: admin);
}

Widget _panelApp({
  required RemoteProfileAdmin admin,
  required SavedConnection connection,
  MessagingExternalUrlLauncher? launchExternalUrl,
  Duration relayPollInterval = const Duration(milliseconds: 80),
  Locale? locale,
  double textScale = 1.0,
  double keyboardHeight = 0,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      viewInsets: EdgeInsets.only(bottom: keyboardHeight),
    ),
    child: child!,
  ),
  home: Scaffold(
    body: ProfileAdminPanel(
      admin: admin,
      label: 'Fixture Gateway',
      connection: connection,
      nextGen: true,
      onRosterChanged: () {},
      launchExternalUrl: launchExternalUrl,
      relayPollInterval: relayPollInterval,
    ),
  ),
);

void main() {
  late HttpOverrides? prevOverrides;

  setUp(() {
    prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });

  tearDown(() {
    HttpOverrides.global = prevOverrides;
  });

  group('Messaging setup wire contracts (Hermes v1.0.0)', () {
    test(
      'platforms snapshot, platform test, catalog install, and relay endpoints match exact wire shapes and redact link codes',
      () async {
        final server = await _FakeMessagingServer.start();
        addTearDown(server.close);
        final bound = await _bindAdmin(server);
        addTearDown(bound.owner.close);

        // 1) GET /api/messaging/platforms?profile=work
        final snap = await bound.admin.channelsSnapshot();
        expect(snap.signature, 'sig-0123456789ab');
        expect(snap.platforms.single.id, 'telegram');
        expect(snap.platforms.single.disabledByRelay, isTrue);
        expect(snap.available.map((e) => e.name), ['qqbot', 'dingtalk']);
        expect(snap.available.first.badge, 'official');
        expect(snap.available.last.isBlocked, isTrue);

        // 2) POST /api/messaging/platforms/telegram/test?profile=work
        final testRes = await bound.admin.testChannel('telegram');
        expect(testRes.ok, isTrue);
        expect(testRes.state, 'connected');
        expect(testRes.authPosture, 'allowlist');
        expect(server.requests.last.method, 'POST');
        expect(
          server.requests.last.path,
          '/api/messaging/platforms/telegram/test',
        );
        expect(server.requests.last.query['profile'], 'work');

        // 3) POST /api/messaging/catalog/qqbot/install?profile=work (with profile in body)
        final installRes = await bound.admin.installCatalogPlatform('qqbot');
        expect(installRes.ok, isTrue);
        expect(installRes.pluginName, 'qqbot');
        expect(installRes.platforms, ['qqbot']);
        expect(installRes.warnings, hasLength(1));
        expect(server.requests.last.method, 'POST');
        expect(
          server.requests.last.path,
          '/api/messaging/catalog/qqbot/install',
        );
        expect(server.requests.last.query['profile'], 'work');
        expect(server.requests.last.body['profile'], 'work');

        // 4) GET /api/messaging/relay
        final relay = await bound.admin.relayLinks();
        expect(relay.managedBy, 'connector');
        expect(relay.isPortalManaged, isFalse);
        expect(
          relay.portalUrl,
          Uri.parse('https://portal.nousresearch.com/agents'),
        );
        expect(relay.platforms.single.platform, 'telegram');
        expect(
          relay.platforms.single.accounts.single.platformUserId,
          'tg-existing',
        );

        // 5) POST /api/messaging/relay/telegram/link — code/command redacted in toString()!
        final link = await bound.admin.requestRelayLink('telegram');
        expect(link.platform, 'telegram');
        expect(link.code, 'SECRET-LINK-CODE-99');
        expect(link.command, '/link SECRET-LINK-CODE-99');
        expect(link.toString(), isNot(contains('SECRET-LINK-CODE-99')));
        expect(link.toString(), isNot(contains('/link')));

        // 6) GET /api/messaging/relay/link/{code}
        final pending = await bound.admin.relayLinkState(link);
        expect(pending.isPending, isTrue);

        server.activeLinkState = 'inactive';
        final inactive = await bound.admin.relayLinkState(link);
        expect(inactive.isInactive, isTrue);

        // 7) DELETE /api/messaging/relay/telegram/accounts/{platform_user_id}
        await bound.admin.unlinkRelayAccount('telegram', 'tg-existing');
        expect(server.requests.last.method, 'DELETE');
        expect(
          server.requests.last.path,
          '/api/messaging/relay/telegram/accounts/tg-existing',
        );
        expect(
          server.relayAccounts.any((a) => a['platformUserId'] == 'tg-existing'),
          isFalse,
        );

        // Non-HTTPS URLs are rejected by parseSafeHttpsUri.
        expect(parseSafeHttpsUri('javascript:alert(1)'), isNull);
        expect(parseSafeHttpsUri('http://t.me/bot'), isNull);
        expect(parseSafeHttpsUri('https://user:pass@t.me/bot'), isNull);
        expect(
          parseSafeHttpsUri('https://t.me/HermesSharedBot'),
          Uri.parse('https://t.me/HermesSharedBot'),
        );
      },
    );

    test(
      'older gateway (404) maps to unsupported; relay 503/409 map to typed relay exceptions',
      () async {
        final server = await _FakeMessagingServer.start();
        addTearDown(server.close);
        final bound = await _bindAdmin(server);
        addTearDown(bound.owner.close);

        server
          ..testUnsupported = true
          ..catalogInstallUnsupported = true
          ..relayUnsupported = true;

        await expectLater(
          bound.admin.testChannel('telegram'),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.unsupported,
            ),
          ),
        );
        await expectLater(
          bound.admin.installCatalogPlatform('qqbot'),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.unsupported,
            ),
          ),
        );
        await expectLater(
          bound.admin.relayLinks(),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.unsupported,
            ),
          ),
        );

        server
          ..relayUnsupported = false
          ..relayNotReady = true;
        await expectLater(
          bound.admin.relayLinks(),
          throwsA(
            isA<MessagingRelayException>().having(
              (e) => e.detail,
              'detail',
              MessagingRelayFailure.notReady,
            ),
          ),
        );

        server
          ..relayNotReady = false
          ..relayRefused = true;
        await expectLater(
          bound.admin.requestRelayLink('telegram'),
          throwsA(
            isA<MessagingRelayException>().having(
              (e) => e.detail,
              'detail',
              MessagingRelayFailure.refused,
            ),
          ),
        );
      },
    );
  });

  group('Messaging setup UI parity', () {
    testWidgets(
      'platform test and catalog install require explicit actions, confirm install, handle blocked/refusal, and hide on older gateways',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fx = await _startWidgetFixture(tester);
        final server = fx.server;
        final admin = fx.admin;

        await tester.pumpWidget(
          _panelApp(admin: admin, connection: _connection(server)),
        );
        await tester.pump();

        // Visiting the screen fires ZERO messaging test/install/relay requests.
        expect(
          server.requests.where((r) => r.path.startsWith('/api/messaging/')),
          isEmpty,
        );

        // Tap Messaging channels to load installed + available catalog.
        final channelsTile = find.text('Messaging channels');
        await tester.ensureVisible(channelsTile);
        await tester.tap(channelsTile);
        await _pumpUntil(
          tester,
          find.byKey(const Key('channel-test-telegram')),
        );

        // Relay-managed badge shown on telegram.
        expect(
          find.byKey(const Key('channel-relay-badge-telegram')),
          findsOneWidget,
        );

        // Explicit platform test tap.
        await tester.tap(find.byKey(const Key('channel-test-telegram')));
        await _pumpUntil(
          tester,
          find.byKey(const Key('channel-test-result-telegram')),
        );
        expect(find.textContaining('2 users allowlisted'), findsOneWidget);

        // Catalog section shows installable qqbot and blocked dingtalk (no Install button on blocked).
        expect(
          find.byKey(const Key('messaging-catalog-section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('catalog-blocked-dingtalk')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('catalog-install-dingtalk')), findsNothing);

        // Cancel catalog install confirmation -> zero install POSTs.
        final installQq = find.byKey(const Key('catalog-install-qqbot'));
        await tester.ensureVisible(installQq);
        await tester.tap(installQq);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('catalog-install-dialog-qqbot')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('catalog-install-cancel-qqbot')));
        await tester.pumpAndSettle();
        expect(
          server.requests.where(
            (r) => r.path == '/api/messaging/catalog/qqbot/install',
          ),
          isEmpty,
        );

        // Confirm install -> refusal surfaces error + command cleanly.
        server.refuseCatalogInstall = true;
        await tester.tap(installQq);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('catalog-install-confirm-qqbot')),
        );
        await _pumpUntil(tester, find.byKey(const Key('catalog-error-qqbot')));
        expect(
          find.textContaining('Plugin scan blocked install.'),
          findsOneWidget,
        );

        // Confirm install -> success reloads installed platforms and drops qqbot from available!
        server.refuseCatalogInstall = false;
        await tester.tap(installQq);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('catalog-install-confirm-qqbot')),
        );
        await _pumpUntil(tester, find.byKey(const Key('channel-test-qqbot')));
        expect(find.byKey(const Key('catalog-platform-qqbot')), findsNothing);
      },
    );

    testWidgets(
      'older gateway hides catalog section, platform test button, and relay section with zero error noise',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fx = await _startWidgetFixture(
          tester,
          configure: (server) {
            server
              ..omitCatalog = true
              ..testUnsupported = true
              ..relayUnsupported = true;
          },
        );
        final server = fx.server;
        final admin = fx.admin;

        await tester.pumpWidget(
          _panelApp(admin: admin, connection: _connection(server)),
        );
        await tester.pump();

        // Load channels -> catalog section absent.
        await tester.tap(find.text('Messaging channels'));
        await _pumpUntil(
          tester,
          find.byKey(const Key('channel-test-telegram')),
        );
        expect(
          find.byKey(const Key('messaging-catalog-section')),
          findsNothing,
        );

        // Tap Test -> 404 hides test button cleanly.
        await tester.tap(find.byKey(const Key('channel-test-telegram')));
        await _pumpUntilGone(
          tester,
          find.byKey(const Key('channel-test-telegram')),
        );

        // Tap Messaging Relay -> 404 hides entire relay section cleanly.
        final relayToggle = find.byKey(const Key('relay-section-toggle'));
        await tester.ensureVisible(relayToggle);
        await tester.tap(relayToggle);
        await _pumpUntilGone(
          tester,
          find.byKey(const Key('relay-section-toggle')),
        );
        expect(find.byKey(const Key('relay-error-banner')), findsNothing);
      },
    );

    testWidgets(
      'relay linking mints code on tap, opens bot URL via browser launcher, polls to linked, confirms unlink, and stops polling on background/dispose',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fx = await _startWidgetFixture(tester);
        final server = fx.server;
        final admin = fx.admin;

        final launchedUris = <Uri>[];
        await tester.pumpWidget(
          _panelApp(
            admin: admin,
            connection: _connection(server),
            launchExternalUrl: (uri) async {
              launchedUris.add(uri);
              return true;
            },
          ),
        );
        await tester.pump();

        // Expand Messaging Relay -> loads accounts without minting a code.
        final relayToggle = find.byKey(const Key('relay-section-toggle'));
        await tester.ensureVisible(relayToggle);
        await tester.tap(relayToggle);
        await _pumpUntil(
          tester,
          find.byKey(const Key('relay-platform-telegram')),
        );
        expect(
          server.requests.where(
            (r) => r.path == '/api/messaging/relay/telegram/link',
          ),
          isEmpty,
        );

        // Tap Link another telegram -> mints code, displays command + QR + Open bot.
        await tester.tap(find.byKey(const Key('relay-link-telegram')));
        await _pumpUntil(
          tester,
          find.byKey(const Key('relay-active-link-card')),
        );
        expect(find.byKey(const Key('relay-link-command')), findsOneWidget);
        expect(find.byKey(const Key('relay-link-qr')), findsOneWidget);

        // Tap Open shared bot -> invokes injected external URL launcher.
        final openBot = find.byKey(const Key('relay-open-bot'));
        await tester.ensureVisible(openBot);
        await tester.tap(openBot);
        await tester.pump();
        expect(launchedUris, [Uri.parse('https://t.me/HermesSharedBot')]);

        // Backgrounding cancels polling immediately.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        final pollsAtPause = server.requests
            .where((r) => r.path.startsWith('/api/messaging/relay/link/'))
            .length;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        expect(
          server.requests
              .where((r) => r.path.startsWith('/api/messaging/relay/link/'))
              .length,
          pollsAtPause,
        );

        // Resume -> polling resumes and detects inactive + new account!
        server.activeLinkState = 'inactive';
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump(const Duration(milliseconds: 120));
        await _pumpUntil(
          tester,
          find.byKey(const Key('relay-account-telegram-tg-new-42')),
        );
        expect(find.byKey(const Key('relay-active-link-card')), findsNothing);
        expect(find.byKey(const Key('relay-notice-banner')), findsOneWidget);

        // Unlink requires confirmation: Cancel does nothing, Confirm sends DELETE.
        final unlinkBtn = find.byKey(
          const Key('relay-unlink-telegram-tg-new-42'),
        );
        await tester.ensureVisible(unlinkBtn);
        await tester.tap(unlinkBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('relay-unlink-dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('relay-unlink-cancel')));
        await tester.pumpAndSettle();
        expect(server.requests.where((r) => r.method == 'DELETE'), isEmpty);

        await tester.tap(unlinkBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('relay-unlink-confirm')));
        await _pumpUntilGone(
          tester,
          find.byKey(const Key('relay-account-telegram-tg-new-42')),
        );
        expect(
          server.requests.where((r) => r.method == 'DELETE'),
          hasLength(1),
        );

        // Starting another link and disposing the widget cancels polling cleanly.
        server.activeLinkState = 'pending';
        await tester.tap(find.byKey(const Key('relay-link-telegram')));
        await _pumpUntil(
          tester,
          find.byKey(const Key('relay-active-link-card')),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        final pollsAtDispose = server.requests
            .where((r) => r.path.startsWith('/api/messaging/relay/link/'))
            .length;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        expect(
          server.requests
              .where((r) => r.path.startsWith('/api/messaging/relay/link/'))
              .length,
          pollsAtDispose,
        );
      },
    );

    testWidgets(
      'portal-managed relay hides link/unlink controls and opens Portal URL via launcher',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fx = await _startWidgetFixture(
          tester,
          configure: (server) => server.relayManagedBy = 'portal',
        );
        final server = fx.server;
        final admin = fx.admin;

        final launchedUris = <Uri>[];
        await tester.pumpWidget(
          _panelApp(
            admin: admin,
            connection: _connection(server),
            launchExternalUrl: (uri) async {
              launchedUris.add(uri);
              return true;
            },
          ),
        );
        await tester.pump();

        final relayToggle = find.byKey(const Key('relay-section-toggle'));
        await tester.ensureVisible(relayToggle);
        await tester.tap(relayToggle);
        await _pumpUntil(tester, find.byKey(const Key('relay-portal-banner')));

        expect(find.byKey(const Key('relay-link-telegram')), findsNothing);
        expect(
          find.byKey(const Key('relay-unlink-telegram-tg-existing')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('relay-open-portal')));
        await tester.pump();
        expect(launchedUris, [
          Uri.parse('https://portal.nousresearch.com/agents'),
        ]);
      },
    );

    testWidgets(
      'ProfileAdminPanel messaging parity sections render at 320 px, 2.0x text, Arabic RTL, keyboard up with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prev);

        final fx = await _startWidgetFixture(tester);
        final server = fx.server;
        final admin = fx.admin;

        try {
          await tester.pumpWidget(
            _panelApp(
              admin: admin,
              connection: _connection(server),
              locale: const Locale('ar'),
              textScale: 2.0,
              keyboardHeight: 220,
            ),
          );
          await tester.pump();

          final channelsTile = find.text('قنوات المراسلة');
          await tester.scrollUntilVisible(
            channelsTile,
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(channelsTile);
          await tester.pump();
          await tester.tap(channelsTile);
          await _pumpUntil(
            tester,
            find.byKey(const Key('channel-test-telegram')),
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('messaging-catalog-section')),
            80,
            scrollable: find.byType(Scrollable).first,
          );
          final relayToggle = find.byKey(const Key('relay-section-toggle'));
          await tester.scrollUntilVisible(
            relayToggle,
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(relayToggle);
          await tester.pump();
          await tester.tap(relayToggle);
          await _pumpUntil(
            tester,
            find.byKey(const Key('relay-link-telegram')),
          );
          final linkBtn = find.byKey(const Key('relay-link-telegram'));
          await tester.scrollUntilVisible(
            linkBtn,
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(linkBtn);
          await tester.pump();
          await tester.tap(linkBtn);
          await _pumpUntil(
            tester,
            find.byKey(const Key('relay-active-link-card')),
          );
          final cancelBtn = find.byKey(const Key('relay-cancel-link'));
          await tester.scrollUntilVisible(
            cancelBtn,
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(cancelBtn);
          await tester.pump();
          await tester.tap(cancelBtn);
          await tester.pump();
        } finally {
          FlutterError.onError = prev;
        }
        expect(errors, isEmpty);
      },
    );
  });
}
