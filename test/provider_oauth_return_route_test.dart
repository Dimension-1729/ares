import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/screens/provider_oauth_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_deeplink.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/brand_mockup_fixtures.dart';

const _pendingPrefix = 'ares.provider_oauth_pending.';

class _MemoryCredentials implements CredentialStore {
  final values = <String, String>{};

  @override
  String? readCached(String key) => values[key];

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _OAuthDashboard extends DashboardClient {
  _OAuthDashboard()
    : super(host: 'gateway.example.com', useHttps: true, proxied: true);

  String status = 'pending';
  bool loggedIn = false;
  bool failCatalog = false;
  int starts = 0;
  int polls = 0;
  int cancels = 0;

  @override
  Future<Map<String, dynamic>> getProviderOAuthCatalog() async {
    if (failCatalog) throw StateError('transient runtime recovery');
    return {
      'providers': [
        {
          'id': 'nous',
          'name': 'Nous Portal',
          'flow': 'device_code',
          'status': {'logged_in': loggedIn},
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> startProviderOAuth(
    String providerId, {
    bool mobileBrowserReturn = false,
  }) async {
    starts++;
    return {
      'session_id': 'return-route-session',
      'flow': 'device_code',
      'user_code': 'RETURN-42',
      'verification_url': 'https://provider.example.test/device',
      'expires_in': 30,
      'poll_interval': 2,
    };
  }

  @override
  Future<Map<String, dynamic>> pollProviderOAuth(
    String providerId,
    String sessionId,
  ) async {
    polls++;
    return {'session_id': sessionId, 'status': status};
  }

  @override
  Future<void> cancelProviderOAuth(String sessionId) async {
    cancels++;
  }

  @override
  Future<Map<String, dynamic>> getModelOptions({
    bool explicitOnly = false,
  }) async => {};

  @override
  Future<Map<String, dynamic>> getModelsAnalytics({int days = 30}) async => {};
}

class _OAuthGateway extends NextGenGateway {
  _OAuthGateway(super.connection, _OAuthDashboard oauth)
    : super(dashboard: oauth) {
    api = DemoApi(oauth, DateTime.utc(2026));
  }

  final _events = StreamController<StreamEvent>.broadcast();
  final _requests = StreamController<NgServerRequest>.broadcast();

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Stream<StreamEvent> get events => _events.stream;

  @override
  Stream<NgServerRequest> get serverRequests => _requests.stream;

  @override
  void start() {}

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => switch (method) {
    'session.create' => {
      'session_id': 'runtime-new',
      'stored_session_id': 'stored-new',
    },
    'session.resume' => {'session_id': 'runtime-existing', 'running': false},
    'prompt.submit' => {'status': 'started'},
    'commands.catalog' => {
      'pairs': const <Object>[],
      'canon': const <String, Object>{},
    },
    'projects.list' => {'projects': const <Object>[]},
    'projects.tree' => {'projects': const <Object>[]},
    _ => const {},
  };

  @override
  void dispose() {
    unawaited(_events.close());
    unawaited(_requests.close());
    super.dispose();
  }
}

class _Harness {
  _Harness(this.tester, this.prefs, this.manager);

  final WidgetTester tester;
  final SharedPreferences prefs;
  final ConnectionManager manager;
  final clients = <_OAuthDashboard>[];

  Future<void> frames() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpHome() async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        builder: (_, child) => NgLocalizationScope(child: child!),
        home: NextGenHome(
          connManager: manager,
          testGatewayFactory: (connection) {
            final client = _OAuthDashboard();
            clients.add(client);
            return _OAuthGateway(connection, client);
          },
        ),
      ),
    );
    await frames();
  }

  Future<void> startFlow() async {
    expect(
      HermesDeepLinkService.shared.handleRawLink('hermes://open/more'),
      isTrue,
    );
    await frames();
    expect(find.byType(NgMorePage), findsOneWidget);
    final providerRow = find.text('Provider sign-in');
    await tester.scrollUntilVisible(
      providerRow,
      400,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('ng-more-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();
    await tester.tap(providerRow);
    await frames();
    expect(find.byType(ProviderOAuthScreen), findsOneWidget);
    await tester.tap(find.text('Sign in').first);
    await frames();
    expect(find.text('RETURN-42'), findsOneWidget);
  }

  Set<String> pendingKeys() =>
      prefs.getKeys().where((key) => key.startsWith(_pendingPrefix)).toSet();

  Future<void> restart() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await frames();
    await pumpHome();
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'saved_connections': [jsonEncode(demoConnection().toMap())],
    });
    nextGenOpenRequest.value = null;
    nextGenConnectionRequest.value = null;
    nextGenNotificationAnswer.value = null;
    pendingWindowsToastTarget = null;
    HermesDeepLinkService.shared.resetForTesting();
  });

  tearDown(() {
    HermesDeepLinkService.shared.resetForTesting();
  });

  Future<_Harness> harness(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    final manager = ConnectionManager(
      prefs,
      credentialStore: _MemoryCredentials(),
      nativePushSupported: false,
    );
    final h = _Harness(tester, prefs, manager);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 31));
    });
    await h.pumpHome();
    return h;
  }

  testWidgets(
    'warm resume retains the pending provider route and live session',
    (tester) async {
      final h = await harness(tester);
      await h.startFlow();
      expect(h.pendingKeys(), hasLength(1));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await h.frames();

      expect(find.byType(ProviderOAuthScreen), findsOneWidget);
      expect(find.text('RETURN-42'), findsOneWidget);
      expect(h.clients.single.polls, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cold restart restores the same pending provider session', (
    tester,
  ) async {
    final h = await harness(tester);
    await h.startFlow();
    final first = h.clients.single;
    expect(h.pendingKeys(), hasLength(1));

    await h.restart();

    expect(h.clients, hasLength(2));
    expect(find.byType(ProviderOAuthScreen), findsOneWidget);
    expect(find.text('RETURN-42'), findsOneWidget);
    expect(h.clients.last.starts, 0);
    expect(h.clients.last.polls, greaterThan(0));
    expect(first.cancels, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Connected clears the persisted pending route', (tester) async {
    final h = await harness(tester);
    await h.startFlow();
    expect(h.pendingKeys(), hasLength(1));
    h.clients.single
      ..status = 'approved'
      ..loggedIn = true;

    await tester.pump(const Duration(seconds: 2));
    await h.frames();

    expect(find.text('Connected'), findsWidgets);
    expect(find.text('RETURN-42'), findsNothing);
    expect(h.pendingKeys(), isEmpty);
  });

  testWidgets(
    'transient approval readback failure survives restart and reaches Connected',
    (tester) async {
      final h = await harness(tester);
      await h.startFlow();
      final first = h.clients.single
        ..status = 'approved'
        ..loggedIn = true
        ..failCatalog = true;

      await tester.pump(const Duration(seconds: 2));
      await h.frames();

      expect(
        find.textContaining('account verification unavailable'),
        findsOneWidget,
      );
      expect(h.pendingKeys(), hasLength(1));

      await h.restart();
      h.clients.last
        ..status = 'approved'
        ..loggedIn = true;
      await tester.pump(const Duration(seconds: 2));
      await h.frames();

      expect(find.byType(ProviderOAuthScreen), findsOneWidget);
      expect(find.text('Connected'), findsWidgets);
      expect(h.pendingKeys(), isEmpty);
      expect(first.cancels, 0);
    },
  );

  testWidgets('cancellation clears the persisted pending route', (
    tester,
  ) async {
    final h = await harness(tester);
    await h.startFlow();
    expect(h.pendingKeys(), hasLength(1));

    await tester.tap(find.text('Cancel sign-in'));
    await h.frames();

    expect(find.text('Sign-in cancelled.'), findsOneWidget);
    expect(h.pendingKeys(), isEmpty);
    expect(h.clients.single.cancels, 1);
  });

  testWidgets(
    'launcher and navigation deep links cause no Navigator assertion',
    (tester) async {
      final h = await harness(tester);
      await h.startFlow();
      expect(h.pendingKeys(), hasLength(1));

      expect(
        HermesDeepLinkService.shared.handleRawLink('hermes://launch'),
        isTrue,
      );
      await h.restart();
      expect(find.byType(ProviderOAuthScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      expect(
        HermesDeepLinkService.shared.handleRawLink('hermes://open/more'),
        isTrue,
      );
      await h.frames();
      expect(find.byType(NgMorePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
