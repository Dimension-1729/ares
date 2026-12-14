// WhatsApp QR onboarding wire, fake-server lifecycle, and widget tests.
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/hermes_cli/web_routers/messaging.py:711-835`
// - `hermes-agent/hermes_cli/web_models.py:98-108`
// - `hermes-agent/hermes_cli/web_server_messaging.py:214-250`
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/profile_admin_panel.dart';
import 'package:hermes_android/core/screens/whatsapp_qr_section.dart';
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
        'install_id': 'inst-wa-1',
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

/// Real loopback HTTP server speaking the Hermes v1.0.0 WhatsApp onboarding
/// REST routes (`hermes_cli/web_routers/messaging.py:711-835`).
class _FakeWhatsAppServer {
  _FakeWhatsAppServer._(this._server);

  final HttpServer _server;
  final requests = <_RecordedHttp>[];

  bool unsupported = false;
  bool conflictOnStart = false;
  bool whatsappEnabled = false;
  String activeMode = 'bot';
  String activeAllowedUsers = '';
  int statusCalls = 0;

  /// Scripted responses for `GET /api/messaging/whatsapp/onboarding/{id}`.
  /// Each entry is `(statusCode, jsonMap)`. When exhausted, the last entry
  /// repeats.
  List<(int, Map<String, dynamic>)> statusScript = [];

  Map<String, dynamic>? startOverride;

  int get port => _server.port;

  static Future<_FakeWhatsAppServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeWhatsAppServer._(server);
    unawaited(fake._serve());
    return fake;
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _serve() async {
    await for (final req in _server) {
      final rawBody = await utf8.decoder.bind(req).join();
      final body = rawBody.isEmpty
          ? <String, dynamic>{}
          : (jsonDecode(rawBody) as Map).cast<String, dynamic>();
      requests.add(
        _RecordedHttp(
          method: req.method,
          path: req.uri.path,
          query: Map<String, String>.from(req.uri.queryParameters),
          body: body,
        ),
      );

      final (code, payload) = _dispatch(req.method, req.uri.path, body);
      req.response
        ..statusCode = code
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(payload));
      await req.response.close();
    }
  }

  (int, Map<String, dynamic>) _dispatch(
    String method,
    String path,
    Map<String, dynamic> body,
  ) {
    final expiresAt = DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 10))
        .toIso8601String();

    if (method == 'GET' && path == '/api/messaging/platforms') {
      return (
        200,
        {
          'signature': 'sig-wa-1',
          'platforms': [
            {
              'id': 'whatsapp',
              'name': 'WhatsApp',
              'enabled': whatsappEnabled,
              'state': whatsappEnabled ? 'connected' : 'disabled',
              'env_vars': [
                {
                  'key': 'WHATSAPP_ALLOWED_USERS',
                  'is_set': activeAllowedUsers.isNotEmpty,
                  'is_list': true,
                  'is_password': false,
                  'value': activeAllowedUsers,
                },
              ],
            },
          ],
        },
      );
    }

    if (unsupported && path.startsWith('/api/messaging/whatsapp/onboarding')) {
      return (404, {'detail': 'Not Found'});
    }

    if (method == 'POST' &&
        path == '/api/messaging/whatsapp/onboarding/start') {
      if (conflictOnStart) {
        return (409, {'detail': 'Another WhatsApp QR setup is still active.'});
      }
      activeMode = (body['mode'] as String?) ?? 'bot';
      activeAllowedUsers = (body['allowed_users'] as String?) ?? '';
      return (
        200,
        startOverride ??
            {
              'pairing_id': 'pair-wa-01',
              'status': 'waiting',
              'qr_payload': '2@secret-qr-token-v1',
              'expires_at': expiresAt,
              'mode': activeMode,
              'allowed_users': activeAllowedUsers,
              'account_id': null,
              'account_name': null,
              'account_phone': null,
              'error': null,
            },
      );
    }

    if (method == 'GET' &&
        path == '/api/messaging/whatsapp/onboarding/pair-wa-01') {
      statusCalls++;
      if (statusScript.isNotEmpty) {
        final idx = statusCalls - 1 < statusScript.length
            ? statusCalls - 1
            : statusScript.length - 1;
        return statusScript[idx];
      }
      return (
        200,
        {
          'pairing_id': 'pair-wa-01',
          'status': 'waiting',
          'qr_payload': '2@secret-qr-token-v1',
          'expires_at': expiresAt,
          'mode': activeMode,
          'allowed_users': activeAllowedUsers,
          'account_id': null,
          'account_name': null,
          'account_phone': null,
          'error': null,
        },
      );
    }

    if (method == 'POST' &&
        path == '/api/messaging/whatsapp/onboarding/pair-wa-01/apply') {
      whatsappEnabled = true;
      if (body['mode'] is String) activeMode = body['mode'] as String;
      if (body['allowed_users'] is String) {
        activeAllowedUsers = body['allowed_users'] as String;
      }
      return (
        200,
        {
          'ok': true,
          'platform': 'whatsapp',
          'needs_restart': false,
          'restart_started': true,
        },
      );
    }

    if (method == 'DELETE' &&
        path == '/api/messaging/whatsapp/onboarding/pair-wa-01') {
      return (200, {'ok': true});
    }

    return (404, {'detail': 'Unhandled route: $method $path'});
  }
}

Future<({RemoteProfileAdmin admin, RemoteWorkspaceOwner owner})> _bindAdmin(
  int port, {
  String profile = 'work',
}) async {
  final dashboard = DashboardClient(
    host: '127.0.0.1',
    port: port,
    useHttps: false,
    proxied: true,
    gatewayProfile: profile,
  );
  final ws = _FakeRosterSocket(dashboard.baseUrl, profile);
  final owner = RemoteWorkspaceOwner(
    connectionId: 'conn-wa',
    expectedBaseUrl: dashboard.baseUrl,
    profile: profile,
    dashboard: dashboard,
    connect: () async => ws,
    ownsSocket: (s) => s == ws,
  );
  final target = await owner.pane().bind(owner.route());
  final roster = await ProfileRoster.read(target);
  final admin = await roster.settings(target, profile);
  return (admin: admin, owner: owner);
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  expect(finder, findsWidgets);
}

Widget _app(
  Widget child, {
  Locale? locale,
  double textScale = 1.0,
  double keyboardHeight = 0,
  bool wrapScroll = true,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, body) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      viewInsets: EdgeInsets.only(bottom: keyboardHeight),
    ),
    child: body!,
  ),
  home: Scaffold(
    body: wrapScroll ? SingleChildScrollView(child: child) : child,
  ),
);

void main() {
  final savedHttpOverrides = HttpOverrides.current;
  setUp(() {
    HttpOverrides.global = null;
  });
  tearDown(() {
    HttpOverrides.global = savedHttpOverrides;
  });

  group('WhatsApp QR onboarding (local fake HTTP server)', () {
    test(
      'wire contract: start, QR replacement, connected, apply + read-back, cancel, 410 expiry, 404 unsupported',
      () async {
        final server = await _FakeWhatsAppServer.start();
        addTearDown(server.close);
        final bound = await _bindAdmin(server.port);
        addTearDown(bound.owner.close);

        final expires = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 10))
            .toIso8601String();
        server.statusScript = [
          (
            200,
            {
              'pairing_id': 'pair-wa-01',
              'status': 'waiting',
              'qr_payload': '2@secret-qr-token-v2',
              'expires_at': expires,
              'mode': 'self-chat',
              'allowed_users': '+61400111222',
              'account_id': null,
              'account_name': null,
              'account_phone': null,
              'error': null,
            },
          ),
          (
            200,
            {
              'pairing_id': 'pair-wa-01',
              'status': 'connected',
              'qr_payload': null,
              'expires_at': expires,
              'mode': 'self-chat',
              'allowed_users': '+61400111222',
              'account_id': '61400111222@s.whatsapp.net',
              'account_name': 'Alice',
              'account_phone': '61400111222',
              'error': null,
            },
          ),
        ];

        final started = await bound.admin.startWhatsApp(
          mode: 'self-chat',
          allowedUsers: '+61 400 111 222',
          resetSession: true,
        );
        expect(started.id, 'pair-wa-01');
        expect(started.status, WhatsAppOnboardingState.waiting);
        expect(started.qrPayload, '2@secret-qr-token-v1');
        // Never leak QR payload in toString().
        expect(started.toString(), isNot(contains('secret-qr-token')));

        final startReq = server.requests.last;
        expect(startReq.method, 'POST');
        expect(startReq.path, '/api/messaging/whatsapp/onboarding/start');
        expect(startReq.query['profile'], 'work');
        expect(startReq.body, {
          'mode': 'self-chat',
          'allowed_users': '+61400111222',
          'reset_session': true,
          'profile': 'work',
        });

        final replaced = await bound.admin.whatsappStatus(started);
        expect(replaced.status, WhatsAppOnboardingState.waiting);
        expect(replaced.qrPayload, '2@secret-qr-token-v2');

        final connected = await bound.admin.whatsappStatus(replaced);
        expect(connected.status, WhatsAppOnboardingState.connected);
        expect(connected.accountName, 'Alice');
        expect(connected.accountPhone, '61400111222');

        final applied = await bound.admin.applyWhatsApp(
          connected,
          mode: 'self-chat',
          allowedUsers: '+61400111222',
        );
        expect(applied.needsRestart, false);
        expect(applied.channels.single.id, 'whatsapp');
        expect(applied.channels.single.enabled, true);

        // Verify exact apply wire shape + read-back GET /api/messaging/platforms.
        final applyReq = server.requests[server.requests.length - 2];
        expect(applyReq.method, 'POST');
        expect(
          applyReq.path,
          '/api/messaging/whatsapp/onboarding/pair-wa-01/apply',
        );
        expect(applyReq.body, {
          'mode': 'self-chat',
          'allowed_users': '+61400111222',
          'profile': 'work',
        });
        final readBackReq = server.requests.last;
        expect(readBackReq.method, 'GET');
        expect(readBackReq.path, '/api/messaging/platforms');

        // HTTP 410 expiry on status poll.
        server.statusCalls = 0;
        server.statusScript = [
          (410, {'detail': 'WhatsApp setup expired.'}),
        ];
        final expired = await bound.admin.whatsappStatus(started);
        expect(expired.status, WhatsAppOnboardingState.expired);

        // Explicit cancel sends DELETE.
        await bound.admin.cancelWhatsApp(started);
        expect(server.requests.last.method, 'DELETE');
        expect(
          server.requests.last.path,
          '/api/messaging/whatsapp/onboarding/pair-wa-01',
        );

        // HTTP 409 busy on start.
        server.conflictOnStart = true;
        await expectLater(
          bound.admin.startWhatsApp(),
          throwsA(
            isA<WhatsAppOnboardingException>().having(
              (e) => e.detail,
              'detail',
              WhatsAppOnboardingFailure.busy,
            ),
          ),
        );
        server.conflictOnStart = false;

        // Older gateway (HTTP 404) -> WorkspaceFailure.unsupported.
        server.unsupported = true;
        await expectLater(
          bound.admin.startWhatsApp(),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.unsupported,
            ),
          ),
        );
      },
    );

    testWidgets(
      'never auto-starts on visit; replaces QR, completes apply + read-back, never renders QR credential text',
      (tester) async {
        final server = (await tester.runAsync(_FakeWhatsAppServer.start))!;
        addTearDown(() => server.close());
        final bound = await tester.runAsync(() => _bindAdmin(server.port));
        addTearDown(bound!.owner.close);

        final expires = DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 10))
            .toIso8601String();
        server.statusScript = [
          (
            200,
            {
              'pairing_id': 'pair-wa-01',
              'status': 'waiting',
              'qr_payload': '2@secret-qr-token-v2',
              'expires_at': expires,
              'mode': 'bot',
              'allowed_users': '',
              'account_id': null,
              'account_name': null,
              'account_phone': null,
              'error': null,
            },
          ),
          (
            200,
            {
              'pairing_id': 'pair-wa-01',
              'status': 'connected',
              'qr_payload': null,
              'expires_at': expires,
              'mode': 'bot',
              'allowed_users': '',
              'account_id': '61400111222@s.whatsapp.net',
              'account_name': 'Alice',
              'account_phone': '61400111222',
              'error': null,
            },
          ),
        ];

        List<ProfileChannel>? readBackChannels;
        await tester.pumpWidget(
          _app(
            WhatsAppQrSection(
              admin: bound.admin,
              pollInterval: const Duration(milliseconds: 30),
              onApplied: (channels, _) => readBackChannels = channels,
            ),
          ),
        );
        await tester.pump();
        // Visiting the screen must NEVER start WhatsApp pairing.
        expect(server.requests, isEmpty);

        // Opening the section still must NOT start pairing.
        await tester.tap(find.byKey(const Key('whatsapp-qr-open')));
        await tester.pump();
        expect(server.requests, isEmpty);

        // Explicit Start sends POST /start and renders QR v1.
        await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
        await _waitFor(tester, find.byKey(const ValueKey('whatsapp-qr-v1')));
        // Raw QR credential must never be shown as text.
        expect(find.textContaining('secret-qr-token'), findsNothing);

        // Poll 1 replaces QR -> v2, then poll 2 reaches connected state.
        await _waitFor(tester, find.byKey(const Key('whatsapp-qr-connected')));
        expect(find.textContaining('Alice'), findsOneWidget);

        // Explicit Apply saves and reads back channels.
        await tester.tap(find.byKey(const Key('whatsapp-qr-apply')));
        await _waitFor(
          tester,
          find.byKey(const Key('whatsapp-qr-status-message')),
        );
        expect(readBackChannels?.single.id, 'whatsapp');
        expect(readBackChannels?.single.enabled, true);
      },
    );

    testWidgets(
      'handles expiry (410), explicit cancel (DELETE), and hides silently on older 404 gateway',
      (tester) async {
        final server = (await tester.runAsync(_FakeWhatsAppServer.start))!;
        addTearDown(() => server.close());
        final bound = await tester.runAsync(() => _bindAdmin(server.port));
        addTearDown(bound!.owner.close);

        server.statusScript = [
          (410, {'detail': 'WhatsApp setup expired.'}),
        ];

        await tester.pumpWidget(
          _app(
            WhatsAppQrSection(
              admin: bound.admin,
              pollInterval: const Duration(milliseconds: 30),
              onApplied: (_, _) {},
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('whatsapp-qr-open')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
        await _waitFor(tester, find.byKey(const Key('whatsapp-qr-expired')));
        final callsAtExpiry = server.statusCalls;

        // Polling must stop after expiry.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(server.statusCalls, callsAtExpiry);

        // Start again, then explicitly Cancel -> DELETE sent, polling stops.
        server.statusScript = [];
        await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
        await _waitFor(tester, find.byKey(const Key('whatsapp-qr-code')));
        await tester.tap(find.byKey(const Key('whatsapp-qr-cancel')));
        await _waitFor(
          tester,
          find.byKey(const Key('whatsapp-qr-status-message')),
        );
        expect(
          server.requests.any(
            (r) =>
                r.method == 'DELETE' &&
                r.path == '/api/messaging/whatsapp/onboarding/pair-wa-01',
          ),
          isTrue,
        );

        // Older gateway (404 on start) hides the WhatsApp control with no error noise.
        server.unsupported = true;
        await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
        for (
          var i = 0;
          i < 60 &&
              find.byKey(const Key('whatsapp-qr-panel')).evaluate().isNotEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(find.byKey(const Key('whatsapp-qr-panel')), findsNothing);
        expect(find.byKey(const Key('whatsapp-qr-open')), findsNothing);
        expect(find.byKey(const Key('whatsapp-qr-error')), findsNothing);
      },
    );

    testWidgets(
      'cancels polling when backgrounded, covered by another route, or disposed',
      (tester) async {
        final server = (await tester.runAsync(_FakeWhatsAppServer.start))!;
        addTearDown(() => server.close());
        final bound = await tester.runAsync(() => _bindAdmin(server.port));
        addTearDown(bound!.owner.close);

        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: WhatsAppQrSection(
                  admin: bound.admin,
                  pollInterval: const Duration(milliseconds: 30),
                  onApplied: (_, _) {},
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('whatsapp-qr-open')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
        await _waitFor(tester, find.byKey(const Key('whatsapp-qr-code')));

        // Wait for at least 1 poll while visible.
        for (var i = 0; i < 40 && server.statusCalls < 1; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(server.statusCalls, greaterThanOrEqualTo(1));

        // 1) Background app -> polling stops.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        final callsWhenPaused = server.statusCalls;
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(server.statusCalls, callsWhenPaused);

        // Resume app -> polling resumes.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        for (var i = 0; i < 40 && server.statusCalls == callsWhenPaused; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(server.statusCalls, greaterThan(callsWhenPaused));

        // 2) Cover with another route -> polling stops.
        navKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Covering route')),
          ),
        );
        await tester.pumpAndSettle();
        final callsWhenCovered = server.statusCalls;
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(server.statusCalls, callsWhenCovered);

        // Pop covering route -> polling resumes, then dispose -> polling stops.
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        for (var i = 0; i < 40 && server.statusCalls == callsWhenCovered; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(server.statusCalls, greaterThan(callsWhenCovered));

        await tester.pumpWidget(const SizedBox.shrink());
        // Let any request already in flight before dispose land, then verify no
        // new polls are scheduled afterwards.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        final callsAtDispose = server.statusCalls;
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(server.statusCalls, callsAtDispose);
      },
    );

    testWidgets(
      'fits 320 px width at 2.0x text scale, Arabic RTL, and keyboard up with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prev);

        final server = (await tester.runAsync(_FakeWhatsAppServer.start))!;
        addTearDown(() => server.close());
        final bound = await tester.runAsync(() => _bindAdmin(server.port));
        addTearDown(bound!.owner.close);

        await tester.pumpWidget(
          _app(
            ProfileAdminPanel(
              admin: bound.admin,
              label: 'Gateway',
              connection: SavedConnection(
                id: 'c-wa-320',
                label: 'Gateway',
                host: '127.0.0.1',
                port: server.port,
                apiKey: 'k',
              ),
              nextGen: true,
              onRosterChanged: () {},
            ),
            locale: const Locale('ar'),
            textScale: 2.0,
            keyboardHeight: 240,
            wrapScroll: false,
          ),
        );
        await tester.pump();

        try {
          // Scroll to WhatsApp setup tile, expand, start, and verify QR fits cleanly.
          await tester.scrollUntilVisible(
            find.byKey(const Key('whatsapp-qr-open')),
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.byKey(const Key('whatsapp-qr-open')));
          await tester.pump();
          await tester.tap(find.byKey(const Key('whatsapp-qr-open')));
          await tester.pump();
          await tester.ensureVisible(
            find.byKey(const Key('whatsapp-qr-start')),
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('whatsapp-qr-start')));
          for (
            var i = 0;
            i < 60 &&
                !server.requests.any(
                  (r) => r.path == '/api/messaging/whatsapp/onboarding/start',
                );
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 15)),
            );
            await tester.pump(const Duration(milliseconds: 40));
          }
          expect(
            server.requests.any(
              (r) => r.path == '/api/messaging/whatsapp/onboarding/start',
            ),
            isTrue,
          );
          await _waitFor(
            tester,
            find.byKey(const Key('whatsapp-qr-code'), skipOffstage: false),
          );
          await tester.ensureVisible(
            find.byKey(const Key('whatsapp-qr-code'), skipOffstage: false),
          );
          await tester.pump();
          expect(find.byKey(const Key('whatsapp-qr-code')), findsOneWidget);
          // Cancel polling before tearing down so no fake timer remains active.
          await tester.ensureVisible(
            find.byKey(const Key('whatsapp-qr-cancel'), skipOffstage: false),
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('whatsapp-qr-cancel')));
          for (
            var i = 0;
            i < 60 &&
                find
                    .byKey(const Key('whatsapp-qr-code'), skipOffstage: false)
                    .evaluate()
                    .isNotEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 15)),
            );
            await tester.pump(const Duration(milliseconds: 40));
          }
        } finally {
          FlutterError.onError = prev;
        }
        expect(
          find.byKey(const Key('whatsapp-qr-code'), skipOffstage: false),
          findsNothing,
        );
        expect(errors, isEmpty);
      },
    );
  });
}
