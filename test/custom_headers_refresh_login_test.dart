// Regression (ares #497): a connection's custom headers must be sent on the
// three requests that build headers from Cloudflare-access-only helpers:
//   - POST /auth/native/refresh (HermesSignInVault.refresh)
//   - POST /auth/password-login (DashboardClient._login)
//   - GET / token fallback (DashboardClient._fetchToken)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _headersOf(HttpRequest req) {
  final h = <String, String>{};
  req.headers.forEach((k, v) => h[k.toLowerCase()] = v.join(', '));
  return jsonEncode(h);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });
  tearDown(HermesSignInVault.resetForTesting);

  test('custom headers reach password-login, token fallback and refresh',
      () async {
    final seen = <String, Map<String, String>>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      seen[req.method + req.uri.path] = (jsonDecode(_headersOf(req))
        as Map<String, dynamic>).cast<String, String>();
      if (req.uri.path.endsWith('/auth/password-login')) {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.headers.set(
            'set-cookie', '__Secure-hermes_session_at=synthetic; Path=/');
        req.response.write('{}');
        await req.response.close();
        return;
      }
      if (req.uri.path.endsWith('/auth/native/refresh')) {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'access_token': 'new-access',
          'refresh_token': 'new-refresh',
        }));
        await req.response.close();
        return;
      }
      // GET / token fallback
      req.response.statusCode = 200;
      req.response.headers.contentType = ContentType.html;
      req.response.write(
          '<html><script>window.__HERMES_SESSION_TOKEN__="fallback-token";</script></html>');
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));
    final base = 'http://127.0.0.1:${server.port}';

    // 1) password-login carries custom headers
    final loginClient = DashboardClient(
      host: '127.0.0.1',
      port: server.port,
      username: 'u',
      password: 'p',
      customHeaders: const {'X-Edge-Secret': 'probe-edge-secret'},
    );
    await loginClient.authHeaders();
    expect(seen['POST/auth/password-login']?['x-edge-secret'],
        'probe-edge-secret');

    // 2) GET / fallback carries custom headers
    final tokenClient = DashboardClient(
      host: '127.0.0.1',
      port: server.port,
      customHeaders: const {'X-Edge-Secret': 'probe-edge-secret'},
    );
    await tokenClient.authHeaders();
    expect(seen['GET/']?['x-edge-secret'], 'probe-edge-secret');

    // 3) refresh carries custom headers
    final vault = HermesSignInVault.instance;
    await vault.setSession(base, const NativeSession(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
      expiresAt: 0,
    ));
    await vault.refresh(base, customHeaders: const {
      'X-Edge-Secret': 'probe-edge-secret',
    });
    expect(seen['POST/auth/native/refresh']?['x-edge-secret'],
        'probe-edge-secret');
  });
}
