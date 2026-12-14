import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tls_client_factory.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/core/widgets/tailnet_connection_card.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The embedded Tailscale node controls used to be mounted only inside the
/// Classic connection editor. With Classic gone they must be reachable from
/// NextGen Settings → Connection for every remote gateway.
class _Gateway extends NextGenGateway {
  _Gateway(super.connection)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          tlsClientFactory: const TlsClientFactory(),
        ),
      );

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => {};

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => throw StateError('not connected');
}

SavedConnection _remoteConnection() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

Future<void> _frames(WidgetTester tester, int n) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => <Object>[],
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  testWidgets(
    'Settings → Connection shows the Tailscale card only in Tailscale builds',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final gateway = _Gateway(_remoteConnection());
      addTearDown(gateway.dispose);
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [gateway.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: const NgSettingsPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Bounded pumps: the connection page keeps a live status indicator
      // animating, so pumpAndSettle never returns.
      final row = find.byKey(const ValueKey('settings-category-connections'));
      await tester.ensureVisible(row);
      await _frames(tester, 10);
      await tester.tap(row);
      await _frames(tester, 20);

      final card = find.byKey(const ValueKey('ng-settings-tailnet-card'));
      if (!TailnetRuntime.instance.nativeSupportPresent) {
        // Compiled-in support alone is not proof of a loaded native bridge.
        expect(card, findsNothing);
        expect(find.byType(TailnetConnectionCard), findsNothing);
        expect(
          find.byKey(const ValueKey('ng-settings-tailnet-unavailable')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        return;
      }
      await tester.ensureVisible(card);
      await _frames(tester, 10);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(TailnetConnectionCard)),
        findsOneWidget,
      );
      // The card is live: it is either still probing the native node or has
      // resolved to its real toggle. Either way it is no longer unreachable.
      await _frames(tester, 20);
      final toggle = find.descendant(
        of: card,
        matching: find.byKey(const Key('connection_tailnet_toggle')),
      );
      final probing = find.descendant(
        of: card,
        matching: find.byType(LinearProgressIndicator),
      );
      expect(
        toggle.evaluate().isNotEmpty || probing.evaluate().isNotEmpty,
        isTrue,
        reason: 'Tailnet card mounted but rendered neither toggle nor probe',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Tailscale opt-in changes reload the root transport owner', (
    tester,
  ) async {
    TailnetRuntime.instance.resetForTesting();
    addTearDown(TailnetRuntime.instance.resetForTesting);
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saved_connections': <String>[
        jsonEncode(<String, Object>{
          'id': 'c1',
          'label': 'Home',
          'host': '10.0.0.5',
          'port': 9119,
          'use_https': false,
          'single_login': true,
          'desktop_gateway_url': 'http://10.0.0.5:9119',
          'sign_in_method': 'none',
          'tailnet_enabled': true,
        }),
      ],
    });
    final prefs = await SharedPreferences.getInstance();
    final manager = ConnectionManager(prefs);
    await manager.initialize();
    final gateway = _Gateway(manager.getConnections().single);
    addTearDown(gateway.dispose);
    var reloads = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        home: NgScope(
          connManager: manager,
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async => reloads++,
          signInAgain: () async {},
          child: const NgSettingsPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final category = find.byKey(
      const ValueKey('settings-category-connections'),
    );
    await tester.ensureVisible(category);
    await _frames(tester, 10);
    await tester.tap(category);
    await _frames(tester, 20);
    final toggle = find.byKey(const Key('connection_tailnet_toggle'));
    await tester.ensureVisible(toggle);
    await _frames(tester, 10);
    await tester.tap(toggle);
    await _frames(tester, 20);

    expect(manager.getConnections().single.tailnetEnabled, isFalse);
    expect(reloads, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'NextGen Settings → Notifications shows the Mobile connector card',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final gateway = _Gateway(_remoteConnection());
      addTearDown(gateway.dispose);
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [gateway.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: const NgSettingsPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final row = find.byKey(const ValueKey('settings-category-notifications'));
      await tester.ensureVisible(row);
      await _frames(tester, 10);
      await tester.tap(row);
      await _frames(tester, 20);

      final card = find.byKey(const ValueKey('ng-mobile-connector-card'));
      await tester.ensureVisible(card);
      await _frames(tester, 10);
      expect(card, findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-mobile-connector-plugin-link')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
