// Signing in again to a saved gateway whose browser sign-in expired, on a
// phone: straight to the sign-in, the page inside the app, and back signed in.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:hermes_android/nextgen/ui/sign_in_web_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryCredentialStore implements CredentialStore {
  final values = <String, String>{};
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// A gateway gated by an OIDC provider: browser sign-in only.
class _Gateway {
  _Gateway(this.server);
  final HttpServer server;
  final requests = <String>[];
  final redeemed = <Map<String, dynamic>>[];
  bool up = true;

  String get baseUrl => 'http://127.0.0.1:${server.port}';

  static Future<_Gateway> start() async {
    final gateway = _Gateway(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    gateway.server.listen(gateway._serve);
    return gateway;
  }

  Future<void> _serve(HttpRequest request) async {
    final path = request.uri.path;
    requests.add('${request.method} $path');
    Object? body;
    var status = 200;
    if (!up) {
      status = 502;
    } else if (path == '/api/status') {
      body = {
        'version': '1.0.0',
        'gateway_running': true,
        'auth_required': true,
        'auth_providers': ['self-hosted'],
        'auth_flows': ['native_pkce'],
        'profiles': <String>[],
      };
    } else if (path == '/auth/native/token') {
      redeemed.add(
        jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>,
      );
      body = {
        'access_token': 'at-new',
        'refresh_token': '',
        'expires_at': 9999999999,
        'provider': 'self-hosted',
        'user_id': 'ahmad',
      };
    } else if (path == '/api/profiles') {
      final authorised =
          request.headers.value('authorization') == 'Bearer at-new';
      status = authorised ? 200 : 401;
      body = authorised ? {'profiles': <Object>[]} : {'detail': 'Unauthorized'};
    } else {
      status = 404;
    }
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(body ?? {'detail': 'no'}));
    await request.response.close();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    NgSignInWebPage.debugSupported = true;
  });
  tearDown(() {
    NgSignInWebPage.debugSupported = null;
    NgSignInWebPage.debugShownView = null;
    HermesSignInVault.resetForTesting();
  });

  Future<(_Gateway, ConnectionManager, SavedConnection, List<SavedConnection>)>
  open(WidgetTester tester, {bool up = true}) async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previous);
    final gateway = (await tester.runAsync(_Gateway.start))!;
    addTearDown(() => gateway.server.close(force: true));
    gateway.up = up;

    final manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: _MemoryCredentialStore(),
    );
    // Saved while signed in; the sign-in has since expired and been dropped.
    final saved = (await tester.runAsync(
      () => manager.saveSingleLoginConnection(
        url: GatewayUrl.parse(gateway.baseUrl),
        signInMethod: 'browser',
      ),
    ))!;
    expect(saved.usesBrowserSignIn, isTrue);
    expect(HermesSignInVault.instance.sessionFor(gateway.baseUrl), isNull);

    final connected = <SavedConnection>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: NgConnectScreen(
          connManager: manager,
          existing: saved,
          onConnected: connected.add,
        ),
      ),
    );
    await tester.pump();
    return (gateway, manager, saved, connected);
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('goes straight to the sign-in and finishes inside the app', (
    tester,
  ) async {
    Uri? authorized;
    NgSignInWebPage.debugShownView = (authorize, events) {
      authorized = authorize;
      return TextButton(
        // The identity provider's last redirect, after the one-time code.
        onPressed: () => events.visit(
          Uri.parse(authorize.queryParameters['redirect_uri']!)
              .replace(
                queryParameters: {
                  'code': 'gw-code',
                  'state': authorize.queryParameters['state']!,
                },
              )
              .toString(),
        ),
        child: const Text('idp: verify one-time code'),
      );
    };
    final (gateway, _, saved, connected) = await open(tester);
    await settleIo(tester);

    // No "Continue to sign in" in between: the saved address answered.
    expect(find.text('Continue to sign in'), findsNothing);
    expect(find.text('Sign in with browser'), findsOneWidget);

    await tester.tap(find.text('Sign in with browser'));
    await settleIo(tester);
    expect(find.byType(NgSignInWebPage), findsOneWidget);
    expect(authorized!.path, '/auth/native/authorize');
    expect(gateway.redeemed, isEmpty);

    await tester.tap(find.text('idp: verify one-time code'));
    await settleIo(tester);

    expect(find.byType(NgSignInWebPage), findsNothing);
    expect(gateway.redeemed.single['code'], 'gw-code');
    expect(
      pkceChallengeFor(gateway.redeemed.single['code_verifier'] as String),
      authorized!.queryParameters['code_challenge'],
    );
    expect(
      HermesSignInVault.instance.sessionFor(gateway.baseUrl)?.accessToken,
      'at-new',
    );
    // The same saved gateway, signed in again: not a second one.
    expect(connected.single.id, saved.id);
    expect(connected.single.signInMethod, 'browser');
  });

  testWidgets('closing the page leaves the sign-in ready, with no error', (
    tester,
  ) async {
    NgSignInWebPage.debugShownView = (_, _) => const Placeholder();
    final (gateway, _, _, connected) = await open(tester);
    await settleIo(tester);
    await tester.tap(find.text('Sign in with browser'));
    await settleIo(tester);

    await tester.tap(find.byKey(const Key('ng-sign-in-web-close')));
    await settleIo(tester);

    expect(find.byType(NgSignInWebPage), findsNothing);
    expect(find.text('Sign in with browser'), findsOneWidget);
    expect(find.text('Waiting for the browser…'), findsNothing);
    expect(gateway.redeemed, isEmpty);
    expect(connected, isEmpty);
  });

  testWidgets('a saved address that no longer answers stays to be corrected', (
    tester,
  ) async {
    await open(tester, up: false);
    await settleIo(tester);
    expect(find.text('Sign in with browser'), findsNothing);
    // Still on the address, with its Test button.
    expect(find.text('Test'), findsOneWidget);
  });
}
