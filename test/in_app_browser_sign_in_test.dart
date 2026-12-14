// The browser sign-in on a phone: the page inside the app hands over the
// callback address, so the app never has to be reached on its loopback
// listener while the system has it suspended.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _tokens = {
  'access_token': 'at-1',
  'refresh_token': 'rt-1',
  'token_type': 'Bearer',
  'expires_at': 9999999999,
  'provider': 'self-hosted',
  'user_id': 'ahmad',
};

void main() {
  final url = GatewayUrl.parse('https://hermes.example.com');

  setUp(() => HermesSignInVault.resetForTesting(MemorySignInSecretStore()));

  /// A gateway that redeems `code-1` once.
  (MockClient, List<http.Request>) gateway() {
    final seen = <http.Request>[];
    return (
      MockClient((request) async {
        seen.add(request);
        if (request.url.path == '/auth/native/token') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return body['code'] == 'code-1'
              ? http.Response(jsonEncode(_tokens), 200)
              : http.Response('{"detail":"Invalid code"}', 400);
        }
        return http.Response('not found', 404);
      }),
      seen,
    );
  }

  Uri callback(Uri authorize, {String? code = 'code-1', String? state}) =>
      Uri.parse(authorize.queryParameters['redirect_uri']!).replace(
        queryParameters: {
          'code': ?code,
          'state': state ?? authorize.queryParameters['state']!,
        },
      );

  group('browserSignIn with the in-app page', () {
    test(
      'takes the code from the page and never opens the system browser',
      () async {
        final (client, seen) = gateway();
        late Uri authorized;
        var browserOpened = false;
        final result = await HermesSignIn(client: client).browserSignIn(
          url,
          customHeaders: const {'X-Proxy-Key': 'k'},
          openBrowser: (_) async => browserOpened = true,
          page: (authorize, isCallback) async {
            authorized = authorize;
            // The identity provider's pages are not the callback.
            expect(
              isCallback(Uri.parse('https://auth.example.com/if/flow/otp/')),
              isFalse,
            );
            // Nor is another listener on the loopback.
            final redirect = Uri.parse(
              authorize.queryParameters['redirect_uri']!,
            );
            expect(
              isCallback(redirect.replace(port: redirect.port + 1)),
              isFalse,
            );
            final arrived = callback(authorize);
            expect(isCallback(arrived), isTrue);
            return SignInPageCallback(arrived);
          },
        );

        expect(result, isA<SignInOk>());
        expect(browserOpened, isFalse);
        expect(authorized.path, '/auth/native/authorize');
        expect(authorized.queryParameters['code_challenge_method'], 'S256');
        expect(
          authorized.queryParameters['redirect_uri'],
          matches(RegExp(r'^http://127\.0\.0\.1:\d+/callback$')),
        );
        final redeem = seen.single;
        expect(redeem.url.path, '/auth/native/token');
        expect(redeem.headers['X-Proxy-Key'], 'k');
        final body = jsonDecode(redeem.body) as Map<String, dynamic>;
        expect(body['code'], 'code-1');
        // The verifier redeemed is the one whose challenge was authorised.
        expect(
          pkceChallengeFor(body['code_verifier'] as String),
          authorized.queryParameters['code_challenge'],
        );
        final session = HermesSignInVault.instance.sessionFor(url.canonical);
        expect(session?.accessToken, 'at-1');
        expect(session?.refreshToken, 'rt-1');
      },
    );

    test('closing the page is a cancellation, not a failure', () async {
      final (client, seen) = gateway();
      final result = await HermesSignIn(client: client).browserSignIn(
        url,
        openBrowser: (_) async => fail('the browser must stay closed'),
        page: (_, _) async => const SignInPageClosed(),
      );
      expect(result, isA<SignInCancelled>());
      expect(seen, isEmpty);
      expect(HermesSignInVault.instance.sessionFor(url.canonical), isNull);
    });

    test('a callback from another sign-in is refused unredeemed', () async {
      final (client, seen) = gateway();
      for (final forged in <Uri Function(Uri)>[
        (a) => callback(a, state: 'someone-elses'),
        (a) => callback(a, code: null),
        (a) => callback(a).replace(host: 'evil.example.com'),
      ]) {
        final result = await HermesSignIn(client: client).browserSignIn(
          url,
          openBrowser: (_) async => fail('the browser must stay closed'),
          page: (authorize, _) async => SignInPageCallback(forged(authorize)),
        );
        expect(result, isA<SignInFailed>());
      }
      expect(seen, isEmpty);
      expect(HermesSignInVault.instance.sessionFor(url.canonical), isNull);
    });

    test(
      'handing over to the system browser finishes on the loopback',
      () async {
        final (client, seen) = gateway();
        final result = await HermesSignIn(client: client).browserSignIn(
          url,
          page: (_, _) async => const SignInPageUseBrowser(),
          openBrowser: (authorize) async {
            // The browser reaching the app's listener, as on a computer.
            unawaited(() async {
              final http = HttpClient();
              final request = await http.getUrl(callback(authorize));
              await (await request.close()).drain<void>();
              http.close();
            }());
            return true;
          },
        );
        expect(result, isA<SignInOk>());
        expect(seen.single.url.path, '/auth/native/token');
        expect(
          HermesSignInVault.instance.sessionFor(url.canonical)?.accessToken,
          'at-1',
        );
      },
    );

    test('a refused code reports the refusal and stores nothing', () async {
      final (client, _) = gateway();
      final result = await HermesSignIn(client: client).browserSignIn(
        url,
        openBrowser: (_) async => fail('the browser must stay closed'),
        page: (authorize, _) async =>
            SignInPageCallback(callback(authorize, code: 'spent')),
      );
      expect(result, isA<SignInFailed>());
      expect(HermesSignInVault.instance.sessionFor(url.canonical), isNull);
    });
  });

  // Issue #497: these two built their headers without the connection's own.
  test(
    'password sign-in and the homepage token carry custom headers',
    () async {
      final seen = <String, String?>{};
      http.Client transport() => MockClient((request) async {
        seen['${request.method} ${request.url.path}'] =
            request.headers['X-Proxy-Key'];
        if (request.url.path == '/auth/password-login') {
          return http.Response(
            '{}',
            200,
            headers: {'set-cookie': 'hermes_session_at=c; HttpOnly; Path=/'},
          );
        }
        if (request.url.path == '/') {
          return http.Response('window.__HERMES_SESSION_TOKEN__="t";', 200);
        }
        return http.Response('{}', 200);
      });
      await DashboardClient(
        host: '10.0.0.5',
        username: 'admin',
        password: 'pw',
        customHeaders: const {'X-Proxy-Key': 'k'},
        httpClient: transport(),
      ).apiRequest('GET', 'status');
      await DashboardClient(
        host: '10.0.0.5',
        customHeaders: const {'X-Proxy-Key': 'k'},
        httpClient: transport(),
      ).apiRequest('GET', 'status');
      expect(seen, {
        'POST /auth/password-login': 'k',
        'GET /': 'k',
        'GET /api/status': 'k',
      });
    },
  );

  group('an expired browser sign-in', () {
    const base = 'https://hermes.example.com:443';
    const session = NativeSession(
      accessToken: 'old',
      refreshToken: 'rt',
      provider: 'self-hosted',
    );

    test('the refresh carries the connection\'s custom headers', () async {
      await HermesSignInVault.instance.setSession(base, session);
      late http.Request refresh;
      final next = await HermesSignInVault.instance.refresh(
        base,
        expiredAccessToken: 'old',
        customHeaders: const {'X-Proxy-Key': 'k'},
        client: MockClient((request) async {
          refresh = request;
          return http.Response(jsonEncode(_tokens), 200);
        }),
      );
      expect(next?.accessToken, 'at-1');
      expect(refresh.url.path, '/auth/native/refresh');
      expect(refresh.headers['X-Proxy-Key'], 'k');
    });

    test('with no sign-in left every request says sign in again', () async {
      final seen = <String>[];
      final dashboard = DashboardClient(
        host: 'hermes.example.com',
        port: 443,
        useHttps: true,
        browserSignIn: true,
        httpClient: MockClient((request) async {
          seen.add('${request.method} ${request.url.path}');
          return http.Response('', 302, headers: {'location': '/login'});
        }),
      );
      // Not "Dashboard not reachable" from the homepage token fallback,
      // which would hide the Sign in prompt behind a Retry.
      for (var i = 0; i < 2; i++) {
        await expectLater(
          dashboard.apiRequest('POST', 'auth/ws-ticket'),
          throwsA(
            isA<DashboardHttpException>().having(
              (e) => e.statusCode,
              'statusCode',
              401,
            ),
          ),
        );
      }
      expect(seen, isEmpty);
    });

    group('a token about to expire', () {
      int inSeconds(int s) => DateTime.now().millisecondsSinceEpoch ~/ 1000 + s;

      (DashboardClient, List<String>) dashboard({int refreshStatus = 200}) {
        final seen = <String>[];
        return (
          DashboardClient(
            host: 'hermes.example.com',
            port: 443,
            useHttps: true,
            browserSignIn: true,
            httpClient: MockClient((request) async {
              seen.add(
                '${request.method} ${request.url.path} '
                '${request.headers['Authorization'] ?? '-'}',
              );
              if (request.url.path == '/auth/native/refresh') {
                return http.Response(
                  refreshStatus == 200
                      ? jsonEncode({..._tokens, 'access_token': 'renewed'})
                      : '{}',
                  refreshStatus,
                );
              }
              return http.Response('{"ticket":"t"}', 200);
            }),
          ),
          seen,
        );
      }

      test('is renewed before the request, once', () async {
        await HermesSignInVault.instance.setSession(
          base,
          NativeSession(
            accessToken: 'old',
            refreshToken: 'rt',
            expiresAt: inSeconds(30),
            provider: 'self-hosted',
          ),
        );
        final (client, seen) = dashboard();
        await client.apiRequest('POST', 'auth/ws-ticket');
        await client.apiRequest('POST', 'auth/ws-ticket');
        expect(seen, [
          'POST /auth/native/refresh -',
          'POST /api/auth/ws-ticket Bearer renewed',
          'POST /api/auth/ws-ticket Bearer renewed',
        ]);
      });

      test('still goes out when the renewal cannot be reached', () async {
        await HermesSignInVault.instance.setSession(
          base,
          NativeSession(
            accessToken: 'old',
            refreshToken: 'rt',
            expiresAt: inSeconds(30),
            provider: 'self-hosted',
          ),
        );
        final (client, seen) = dashboard(refreshStatus: 503);
        final response = await client.apiRequest('POST', 'auth/ws-ticket');
        expect(response.statusCode, 200);
        expect(seen, [
          'POST /auth/native/refresh -',
          'POST /api/auth/ws-ticket Bearer old',
        ]);
        expect(HermesSignInVault.instance.sessionFor(base)?.accessToken, 'old');
      });

      test(
        'is left alone while it has time, or nothing to renew with',
        () async {
          for (final session in [
            NativeSession(
              accessToken: 'old',
              refreshToken: 'rt',
              expiresAt: inSeconds(600),
            ),
            // An identity provider that issues no refresh token.
            NativeSession(
              accessToken: 'old',
              refreshToken: '',
              expiresAt: inSeconds(-5),
            ),
            // A gateway that does not say when the token expires.
            const NativeSession(accessToken: 'old', refreshToken: 'rt'),
          ]) {
            await HermesSignInVault.instance.setSession(base, session);
            final (client, seen) = dashboard();
            await client.apiRequest('POST', 'auth/ws-ticket');
            expect(seen, ['POST /api/auth/ws-ticket Bearer old']);
          }
        },
      );
    });

    test('a refresh the gateway turns down ends in sign in again', () async {
      await HermesSignInVault.instance.setSession(base, session);
      final seen = <String>[];
      final dashboard = DashboardClient(
        host: 'hermes.example.com',
        port: 443,
        useHttps: true,
        browserSignIn: true,
        httpClient: MockClient((request) async {
          seen.add('${request.method} ${request.url.path}');
          return http.Response('{"error":"session_expired"}', 401);
        }),
      );
      Future<int> ticket() async {
        try {
          return (await dashboard.apiRequest(
            'POST',
            'auth/ws-ticket',
          )).statusCode;
        } on DashboardHttpException catch (e) {
          return e.statusCode;
        }
      }

      // The expired token is refused, the refresh is refused, and from then
      // on nothing but 401 comes back: no homepage scrape, no password login.
      expect(await ticket(), 401);
      expect(await ticket(), 401);
      expect(await ticket(), 401);
      expect(HermesSignInVault.instance.sessionFor(base), isNull);
      expect(seen.where((r) => r == 'GET /'), isEmpty);
      expect(seen.where((r) => r.endsWith('/auth/password-login')), isEmpty);
      expect(seen.where((r) => r == 'POST /auth/native/refresh'), hasLength(1));
    });
  });
}
