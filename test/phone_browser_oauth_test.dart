import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/models/provider_browser_oauth.dart';
import 'package:hermes_android/core/models/provider_oauth.dart';
import 'package:hermes_android/core/screens/provider_browser_oauth_screen.dart';
import 'package:hermes_android/core/screens/provider_oauth_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_deeplink.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:url_launcher/url_launcher.dart';

final localConnection = SavedConnection(
  id: ConnectionManager.localDeviceConnectionId,
  label: 'This device',
  host: '127.0.0.1',
  port: 8642,
  apiKey: '',
  singleLogin: true,
  signInMethod: SavedConnection.localDeviceSignInMethod,
  deploymentToken: 'fixture-dashboard-token',
);

class PhoneOAuthDashboard extends DashboardClient {
  PhoneOAuthDashboard(this.rows)
    : super(
        host: '127.0.0.1',
        port: 8642,
        deploymentToken: 'fixture-dashboard-token',
      );

  final List<Map<String, dynamic>> rows;
  int starts = 0;
  int catalogs = 0;
  int polls = 0;
  int models = 0;
  int cancels = 0;
  int closes = 0;
  num expires = 30;
  bool failModels = false;
  int catalogFailures = 0;
  int submitFailures = 0;
  int pollFailures = 0;
  bool loggedIn = false;
  String submitStatus = 'approved';
  String pollStatus = 'pending';
  Completer<Map<String, dynamic>>? holdPoll;
  Completer<Map<String, dynamic>>? holdSubmit;
  final List<bool> mobileReturns = [];
  final List<String> submissions = [];

  void _checkOpen() {
    if (closes != 0) throw StateError('fixture client is closed');
  }

  @override
  Future<Map<String, dynamic>> getProviderOAuthCatalog() async {
    _checkOpen();
    catalogs++;
    if (catalogFailures > 0) {
      catalogFailures--;
      throw StateError('fixture catalog failure');
    }
    return {
      'providers': [
        for (final row in rows)
          if (row['flow'] == 'pkce')
            {
              ...row,
              'status': {'logged_in': loggedIn},
            }
          else
            row,
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> startProviderOAuth(
    String providerId, {
    bool mobileBrowserReturn = false,
  }) async {
    _checkOpen();
    starts++;
    mobileReturns.add(mobileBrowserReturn);
    return {
      'session_id': 'pkce-session',
      'flow': 'pkce',
      'auth_url': 'https://provider.example/authorize?state=fixture',
      'expires_in': expires,
      'poll_interval': 1,
    };
  }

  @override
  Future<Map<String, dynamic>> submitProviderOAuth(
    String providerId,
    String sessionId,
    String codeOrCallback,
  ) async {
    _checkOpen();
    submissions.add(codeOrCallback);
    if (holdSubmit case final held?) return held.future;
    if (submitFailures > 0) {
      submitFailures--;
      loggedIn = true;
      pollStatus = 'approved';
      throw StateError('fixture resume socket failure');
    }
    loggedIn = submitStatus == 'approved';
    if (loggedIn) pollStatus = 'approved';
    return {'ok': loggedIn, 'status': submitStatus};
  }

  @override
  Future<Map<String, dynamic>> pollProviderOAuth(
    String providerId,
    String sessionId,
  ) async {
    _checkOpen();
    polls++;
    if (holdPoll case final held?) return held.future;
    if (pollFailures > 0) {
      pollFailures--;
      throw StateError('fixture poll socket failure');
    }
    return {'session_id': sessionId, 'status': pollStatus};
  }

  @override
  Future<Map<String, dynamic>> getModelOptions({
    bool explicitOnly = false,
  }) async {
    _checkOpen();
    models++;
    if (failModels) throw StateError('fixture model failure');
    return {'providers': []};
  }

  @override
  Future<void> cancelProviderOAuth(String sessionId) async {
    _checkOpen();
    cancels++;
  }

  @override
  void close() {
    closes++;
    super.close();
  }
}

Widget app(
  DashboardClient client, {
  Future<bool> Function(Uri)? browser,
  SavedConnection? connection,
  DashboardClient Function(SavedConnection)? browserClientFactory,
}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: ProviderOAuthScreen(
    connection: connection ?? localConnection,
    dashboardClient: client,
    openBrowser: browser,
    browserClientFactory: browserClientFactory ?? (_) => client,
  ),
);

PhoneOAuthDashboard pkceClient() => PhoneOAuthDashboard([
  {
    'id': 'example-pkce',
    'name': 'Example PKCE',
    'flow': 'pkce',
    'status': {'logged_in': false},
  },
]);

Future<void> startPkce(
  WidgetTester tester,
  PhoneOAuthDashboard client, {
  Future<bool> Function(Uri)? browser,
}) async {
  await tester.pumpWidget(app(client, browser: browser));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign in'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(client.starts, 1);
  expect(find.text('Open provider in browser'), findsOneWidget);
}

void main() {
  setUp(HermesDeepLinkService.shared.resetForTesting);

  group('session and return validation', () {
    test(
      'HTTPS and explicit loopback IdPs are accepted without weakening others',
      () {
        expect(
          OAuthBrowserSession.fromJson({
            'session_id': 's',
            'flow': 'pkce',
            'auth_url': 'http://127.0.0.1:18181/authorize',
            'expires_in': 30,
            'poll_interval': 1,
          }).authorizationUrl.host,
          '127.0.0.1',
        );
        expect(
          safeProviderAuthorizationUrl('https://127.0.0.1:18443/authorize'),
          isNotNull,
        );
        for (final url in [
          'http://provider.example/authorize',
          'https://provider.example:444/authorize',
          'https://user:pass@provider.example/authorize',
          'javascript:alert(1)',
          'https://provider.example/#fragment',
        ]) {
          expect(safeProviderAuthorizationUrl(url), isNull, reason: url);
        }
      },
    );

    test('only exact callback route with one valid session is recognized', () {
      final parsed = parseProviderOAuthReturn(
        'hermes://oauth/callback?session=session-1&code=code-1&state=state-1',
      );
      expect(parsed?.sessionId, 'session-1');
      for (final raw in [
        'https://oauth/callback?session=session-1&code=x',
        'hermes://oauth/other?session=session-1&code=x',
        'hermes://oauth/callback?session=other/session&code=x',
        'hermes://oauth/callback?session=session-1',
        'hermes://oauth/callback?session=session-1&code=a&code=b',
        'hermes://oauth/callback?session=session-1&code=x&unexpected=y',
      ]) {
        expect(parseProviderOAuthReturn(raw), isNull, reason: raw);
      }
    });
    test('desktop uses the system browser, mobile keeps a Custom Tab', () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final platform in [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          providerOAuthBrowserLaunchMode(),
          LaunchMode.externalApplication,
          reason: platform.name,
        );
      }
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          providerOAuthBrowserLaunchMode(),
          LaunchMode.inAppBrowserView,
          reason: platform.name,
        );
      }
    });
  });

  testWidgets('embedded phone starts a catalog-provided PKCE flow', (
    tester,
  ) async {
    final client = pkceClient();
    await startPkce(tester, client);
    expect(client.mobileReturns, [true]);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets(
    'browser route uses a client independent of the disposed parent page',
    (tester) async {
      final parent = pkceClient();
      final route = pkceClient();
      var factories = 0;
      await tester.pumpWidget(
        app(
          parent,
          browserClientFactory: (connection) {
            factories++;
            expect(connection, localConnection);
            return route;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(factories, 1);
      expect(route.starts, 1);
      expect(parent.starts, 0);

      // NgCloudProvidersPage owns and closes this client when its route below
      // the browser flow rebuilds. That must not close the pushed route's client.
      parent.close();
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=pkce-session&code=owned-client&state=fixture',
      );
      await tester.pump();
      await tester.pump();

      expect(route.submissions, hasLength(1));
      expect(route.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      expect(route.closes, 0);
      await tester.pumpWidget(const SizedBox());
      expect(route.closes, 1);
      expect(parent.closes, 1);
    },
  );

  testWidgets(
    'embedded endpoint rotation preserves the session and resumes on the new client',
    (tester) async {
      final oldClient = pkceClient()..submitFailures = 1;
      final newClient = pkceClient()
        ..loggedIn = true
        ..pollStatus = 'approved';
      const provider = OAuthProvider(
        id: 'example-pkce',
        name: 'Example PKCE',
        flow: 'pkce',
      );
      Widget screen(SavedConnection connection, DashboardClient client) =>
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProviderBrowserOAuthScreen(
              connection: connection,
              dashboardClient: client,
              provider: provider,
            ),
          );

      await tester.pumpWidget(screen(localConnection, oldClient));
      await tester.pump();
      expect(oldClient.starts, 1);
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=pkce-session&code=before-rotation&state=fixture',
      );
      await tester.pump();
      expect(oldClient.submissions, hasLength(1));

      await tester.pumpWidget(
        screen(localConnection.copyWith(port: 8643), newClient),
      );
      await tester.pump();
      await tester.pump();

      expect(oldClient.cancels, 0);
      expect(newClient.starts, 0);
      expect(newClient.polls, 1);
      expect(newClient.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      oldClient.close();
      newClient.close();
    },
  );

  testWidgets(
    'connection swap during an in-flight poll lets the new session poll',
    (tester) async {
      final oldClient = pkceClient();
      final newClient = pkceClient()
        ..loggedIn = true
        ..pollStatus = 'approved';
      const provider = OAuthProvider(
        id: 'example-pkce',
        name: 'Example PKCE',
        flow: 'pkce',
      );
      final remote = SavedConnection(
        id: 'remote',
        label: 'Remote',
        host: 'example.test',
        port: 443,
        apiKey: '',
        useHttps: true,
        dashboardProxied: true,
      );
      final swapped = SavedConnection(
        id: 'remote-2',
        label: 'Remote 2',
        host: 'example2.test',
        port: 443,
        apiKey: '',
        useHttps: true,
        dashboardProxied: true,
      );
      Widget screen(SavedConnection connection, DashboardClient client) =>
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProviderBrowserOAuthScreen(
              connection: connection,
              dashboardClient: client,
              provider: provider,
            ),
          );

      await tester.pumpWidget(screen(remote, oldClient));
      await tester.pump();
      expect(oldClient.starts, 1);

      // The first status poll goes in-flight and stays open.
      final held = Completer<Map<String, dynamic>>();
      oldClient.holdPoll = held;
      await tester.pump(const Duration(seconds: 1));
      expect(oldClient.polls, 1);

      // The host swaps the connection mid-poll: the screen retires the old
      // session (cancelling it) and starts a fresh sign-in on the new client.
      await tester.pumpWidget(screen(swapped, newClient));
      await tester.pump();
      expect(newClient.starts, 1);
      expect(oldClient.cancels, 1);

      // The stale poll lands after the swap and must not hold the flag.
      held.complete({'session_id': 'pkce-session', 'status': 'pending'});
      await tester.pump();

      // The new session must keep polling and reach approval on its own.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(newClient.polls, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      oldClient.close();
      newClient.close();
    },
  );

  testWidgets(
    'connection swap during an in-flight submit lets the new session poll',
    (tester) async {
      final oldClient = pkceClient()..submitStatus = 'pending';
      final newClient = pkceClient()
        ..loggedIn = true
        ..pollStatus = 'approved';
      const provider = OAuthProvider(
        id: 'example-pkce',
        name: 'Example PKCE',
        flow: 'pkce',
      );
      final remote = SavedConnection(
        id: 'remote',
        label: 'Remote',
        host: 'example.test',
        port: 443,
        apiKey: '',
        useHttps: true,
        dashboardProxied: true,
      );
      final swapped = SavedConnection(
        id: 'remote-2',
        label: 'Remote 2',
        host: 'example2.test',
        port: 443,
        apiKey: '',
        useHttps: true,
        dashboardProxied: true,
      );
      Widget screen(SavedConnection connection, DashboardClient client) =>
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProviderBrowserOAuthScreen(
              connection: connection,
              dashboardClient: client,
              provider: provider,
            ),
          );

      await tester.pumpWidget(screen(remote, oldClient));
      await tester.pump();
      expect(oldClient.starts, 1);
      await tester.enterText(
        find.byKey(const ValueKey('provider-oauth-code')),
        'held-code#fixture',
      );

      // The paste-code submit goes in-flight and stays open.
      final held = Completer<Map<String, dynamic>>();
      oldClient.holdSubmit = held;
      await tester.tap(find.text('Complete sign-in'));
      await tester.pump();
      expect(oldClient.submissions, hasLength(1));

      // The host swaps the connection mid-submit: the screen retires the
      // old session (cancelling it) and starts a fresh sign-in on newClient.
      await tester.pumpWidget(screen(swapped, newClient));
      await tester.pump();
      expect(newClient.starts, 1);
      expect(oldClient.cancels, 1);

      // The stale submit lands after the swap; its finally is fenced off,
      // so a stranded _submitting flag would block the new session forever.
      held.complete({'ok': false, 'status': 'pending'});
      await tester.pump();

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(newClient.polls, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      oldClient.close();
      newClient.close();
    },
  );

  testWidgets('poll-observed denial leaves no stuck flag; Retry polls again', (
    tester,
  ) async {
    final client = pkceClient()..pollStatus = 'denied';
    await startPkce(tester, client);
    await tester.pump(const Duration(seconds: 1));
    expect(client.polls, 1);
    expect(find.text('Sign-in was denied. Start again.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(client.starts, 2);
    client.pollStatus = 'pending';
    await tester.pump(const Duration(seconds: 1));
    // The retried session must poll on its own; a stranded _polling flag
    // makes this stay 1 forever.
    expect(client.polls, 2);
    expect(find.text('Open provider in browser'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets(
    'submit-observed denial leaves no stuck flag; Retry polls again',
    (tester) async {
      final client = pkceClient()..submitStatus = 'denied';
      await startPkce(tester, client);
      await tester.enterText(
        find.byKey(const ValueKey('provider-oauth-code')),
        'denied-code#fixture',
      );
      await tester.tap(find.text('Complete sign-in'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Sign-in was denied. Start again.'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(client.starts, 2);
      await tester.pump(const Duration(seconds: 1));
      // A stranded _submitting flag blocks both the scheduler and any later
      // paste-code submit on the retried session.
      expect(client.polls, 1);
      await tester.enterText(
        find.byKey(const ValueKey('provider-oauth-code')),
        'second-code#fixture',
      );
      await tester.tap(find.text('Complete sign-in'));
      await tester.pump();
      expect(client.submissions, hasLength(2));
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets(
    'browser resume re-resolves the live embedded endpoint before polling',
    (tester) async {
      final oldClient = pkceClient();
      final newClient = pkceClient()
        ..loggedIn = true
        ..pollStatus = 'approved';
      const provider = OAuthProvider(
        id: 'example-pkce',
        name: 'Example PKCE',
        flow: 'pkce',
      );
      final rotated = localConnection.copyWith(port: 8643);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ProviderBrowserOAuthScreen(
            connection: localConnection,
            clientFactory: (connection) =>
                connection.port == localConnection.port ? oldClient : newClient,
            refreshConnection: (connection) async => rotated,
            provider: provider,
          ),
        ),
      );
      await tester.pump();
      expect(oldClient.starts, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();

      expect(oldClient.cancels, 0);
      expect(oldClient.closes, 1);
      expect(newClient.starts, 0);
      expect(newClient.polls, 1);
      expect(newClient.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(newClient.closes, 1);
    },
  );

  testWidgets(
    'a transient browser poll failure keeps the same session for the next poll',
    (tester) async {
      final client = pkceClient();
      await startPkce(tester, client);
      client.pollFailures = 1;
      await tester.pump(const Duration(seconds: 1));

      expect(client.polls, 1);
      expect(client.cancels, 0);
      expect(client.starts, 1);
      expect(find.text('Open provider in browser'), findsOneWidget);
      expect(
        find.text('Could not check sign-in status. Start again.'),
        findsNothing,
      );

      client
        ..loggedIn = true
        ..pollStatus = 'approved';
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(client.starts, 1);
      expect(client.cancels, 0);
      expect(client.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets('remote server PKCE keeps the existing host-CLI gate', (
    tester,
  ) async {
    final client = pkceClient();
    await tester.pumpWidget(
      app(
        client,
        connection: SavedConnection(
          id: 'remote',
          label: 'Remote',
          host: 'example.test',
          port: 443,
          apiKey: '',
          useHttps: true,
          dashboardProxied: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Sign in'),
    );
    expect(button.onPressed, isNull);
    expect(client.starts, 0);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets(
    'browser redirect returns, submits once, connects and refreshes models',
    (tester) async {
      final client = pkceClient();
      final opened = <Uri>[];
      await startPkce(
        tester,
        client,
        browser: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      await tester.tap(find.text('Open provider in browser'));
      await tester.pump();
      expect(opened.single.host, 'provider.example');

      // A different session cannot consume or submit this route's callback.
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=other-session&code=wrong&state=fixture',
      );
      await tester.pump();
      expect(client.submissions, isEmpty);
      expect(HermesDeepLinkService.shared.pendingOAuthReturn.value, isNotNull);
      HermesDeepLinkService.shared.resetForTesting();
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=pkce-session&code=redirect-code&state=fixture',
      );
      await tester.pump();
      await tester.pump();

      expect(client.submissions, hasLength(1));
      expect(client.submissions.single, contains('code=redirect-code'));
      expect(client.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      expect(HermesDeepLinkService.shared.pendingOAuthReturn.value, isNull);
      await tester.tap(find.text('Done'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(client.catalogs, greaterThan(1));
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets('transient approval readback failure retries and shows Connected', (
    tester,
  ) async {
    final client = pkceClient();
    await startPkce(tester, client);
    client.catalogFailures = 1;
    HermesDeepLinkService.shared.handleRawLink(
      'hermes://oauth/callback?session=pkce-session&code=redirect-code&state=fixture',
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(client.loggedIn, isTrue);
    expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets(
    'leaving an unverified browser result still refreshes provider status',
    (tester) async {
      final client = pkceClient();
      await startPkce(tester, client);
      client.catalogFailures = 1;
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=pkce-session&code=redirect-code&state=fixture',
      );
      await tester.pump();
      await tester.pump();
      expect(client.loggedIn, isTrue);

      await tester.pageBack();
      await tester.pump();
      await tester.pump();
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Sign in again'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets('paste-code fallback connects and refreshes models', (
    tester,
  ) async {
    final client = pkceClient();
    await startPkce(tester, client);
    await tester.enterText(
      find.byKey(const ValueKey('provider-oauth-code')),
      'code-paste#fixture',
    );
    await tester.tap(find.text('Complete sign-in'));
    await tester.pump();
    await tester.pump();
    expect(client.submissions, ['code-paste#fixture']);
    expect(client.models, 1);
    expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets('denial and expiry expose working Retry', (tester) async {
    final client = pkceClient()..submitStatus = 'denied';
    await startPkce(tester, client);
    await tester.enterText(
      find.byKey(const ValueKey('provider-oauth-code')),
      'denied-code#fixture',
    );
    await tester.tap(find.text('Complete sign-in'));
    await tester.pump();
    expect(find.text('Sign-in was denied. Start again.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(client.starts, 2);

    client.expires = 0.05;
    await tester.tap(find.text('Cancel sign-in'));
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Sign-in expired. Start again.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  testWidgets(
    'background pauses polling and foreground resumes the same session',
    (tester) async {
      final client = pkceClient();
      await startPkce(tester, client);
      await tester.pump(const Duration(seconds: 1));
      expect(client.polls, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 3));
      expect(client.polls, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(client.polls, 2);
      expect(client.starts, 1);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets(
    'transient return-submit socket failure resumes polling without cancelling',
    (tester) async {
      final client = pkceClient()..submitFailures = 1;
      await startPkce(tester, client);
      HermesDeepLinkService.shared.handleRawLink(
        'hermes://oauth/callback?session=pkce-session&code=redirect-code&state=fixture',
      );
      await tester.pump();
      expect(client.cancels, 0);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(client.submissions, hasLength(1));
      expect(client.models, 1);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      expect(client.cancels, 0);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets(
    'model refresh failure retains Connected state and Retry succeeds',
    (tester) async {
      final client = pkceClient()..failModels = true;
      await startPkce(tester, client);
      await tester.enterText(
        find.byKey(const ValueKey('provider-oauth-code')),
        'code-paste#fixture',
      );
      await tester.tap(find.text('Complete sign-in'));
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('model list could not be refreshed'),
        findsOneWidget,
      );
      client.failModels = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(client.models, 2);
      expect(find.text('Connected. Model list refreshed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );

  testWidgets('discontinued Qwen and borrowed Claude Code explain the remedy', (
    tester,
  ) async {
    final client = PhoneOAuthDashboard([
      {
        'id': 'qwen-oauth',
        'name': 'Qwen legacy',
        'flow': 'external',
        'cli_command': 'hermes model',
      },
      {
        'id': 'claude-code',
        'name': 'Claude Code credentials',
        'flow': 'external',
        'cli_command': 'claude setup-token',
      },
    ]);
    await tester.pumpWidget(app(client));
    await tester.pumpAndSettle();

    expect(find.textContaining('discontinued'), findsOneWidget);
    expect(find.textContaining('API key'), findsOneWidget);
    expect(find.textContaining('requires the Claude Code CLI'), findsOneWidget);
    expect(find.textContaining('claude setup-token'), findsOneWidget);
    final buttons = tester.widgetList<FilledButton>(
      find.widgetWithText(FilledButton, 'Sign in'),
    );
    expect(buttons, hasLength(2));
    expect(buttons.every((button) => button.onPressed == null), isTrue);
    await tester.pumpWidget(const SizedBox());
    client.close();
  });

  test(
    'dashboard mobile start and paste submit preserve profile and never follow redirects',
    () async {
      final requests = <http.Request>[];
      final client = DashboardClient(
        host: 'gateway.test',
        useHttps: true,
        proxied: true,
        gatewayProfile: 'work',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response('{"ok":true,"status":"approved"}', 200);
        }),
      );
      await client.startProviderOAuth(
        'example-pkce',
        mobileBrowserReturn: true,
      );
      await client.submitProviderOAuth(
        'example-pkce',
        'session-1',
        'hermes://oauth/callback?session=session-1&code=fixture&state=fixture',
      );
      expect(requests[0].url.queryParameters, {
        'profile': 'work',
        'mobile_return': 'true',
      });
      expect(requests[1].url.path, '/api/providers/oauth/example-pkce/submit');
      expect(requests[1].url.queryParameters, {'profile': 'work'});
      expect(jsonDecode(requests[1].body), {
        'session_id': 'session-1',
        'code':
            'hermes://oauth/callback?session=session-1&code=fixture&state=fixture',
      });
      for (final request in requests) {
        expect(request.followRedirects, isFalse);
        expect(request.headers['authorization'], isNull);
        expect(request.headers['cookie'], isNull);
      }
      client.close();
    },
  );
}
