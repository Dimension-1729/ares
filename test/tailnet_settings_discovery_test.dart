import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/tailnet_native.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:hermes_android/core/widgets/tailnet_connection_card.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'more_search_tailnet_test.dart' show scopedHarness;
import 'support/settings_fixture.dart';

class _Store implements CredentialStore {
  final values = <String, String>{};
  int reads = 0;
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async {
    reads++;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _Backend implements TailnetNodeBackend {
  int starts = 0;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  }) async {
    starts++;
    throw StateError('UI search must never start a node');
  }

  @override
  Future<TailnetNodeStatus> status() async =>
      const TailnetNodeStatus(state: 'stopped');
  @override
  Future<void> close() async {}
  @override
  Future<void> logout() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    TailnetRuntime.instance.resetForTesting();
  });
  tearDown(TailnetRuntime.instance.resetForTesting);
  testWidgets(
    'native availability updates search explanation without touching credentials',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      final store = _Store();
      final backend = _Backend();
      final manager = ConnectionManager(
        prefs,
        credentialStore: store,
        nativePushSupported: false,
      );
      await tester.pumpWidget(
        scopedHarness(
          prefs: prefs,
          gateway: fixture.gateway,
          manager: manager,
          page: const NgSettingsPage(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'tailscale',
      );
      await tester.pump();
      final reads = store.reads;
      await TailnetRuntime.instance.configureForTesting(
        TailnetNodeService(
          backend: backend,
          settingsStore: TailnetSettingsStore(store),
          stateDirectory: '/fixture/not-real',
        ),
        available: true,
      );
      await tester.pump();
      expect(
        find.textContaining('Native Tailscale support is not present'),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('settings-result-ng.tailscale')),
        findsOneWidget,
      );
      expect(find.byType(TailnetConnectionCard), findsNothing);
      expect(store.reads, reads);
      expect(backend.starts, 0);
    },
  );
  for (final native in [false, true]) {
    testWidgets(
      'native=$native metadata search is inert and preserves manageable tailnet card',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final store = _Store();
        final backend = _Backend();
        await TailnetRuntime.instance.configureForTesting(
          TailnetNodeService(
            backend: backend,
            settingsStore: TailnetSettingsStore(store),
            stateDirectory: '/fixture/not-real',
          ),
          available: native,
        );
        final manager = ConnectionManager(
          prefs,
          credentialStore: store,
          nativePushSupported: false,
        );
        // Native-absent case represents a restored enabled connection: keep the
        // real disabling control instead of replacing it with information only.
        final connection = SavedConnection(
          id: 'fixture-tailnet',
          label: 'Fixture',
          host: 'gateway.invalid',
          port: 8642,
          apiKey: '',
          singleLogin: true,
          signInMethod: 'none',
          tailnetEnabled: !native,
        );
        final gateway = NextGenGateway(
          connection,
          dashboard: DashboardClient(
            host: 'gateway.invalid',
            httpClient: MockClient((_) async => http.Response('{}', 503)),
          ),
        );
        addTearDown(gateway.dispose);
        await tester.pumpWidget(
          scopedHarness(
            prefs: prefs,
            gateway: gateway,
            manager: manager,
            page: const NgSettingsPage(),
          ),
        );
        await tester.pumpAndSettle();
        final reads = store.reads;
        await tester.enterText(
          find.byKey(const ValueKey('settings-search')),
          'VPN',
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('settings-result-ng.tailscale')),
          findsOneWidget,
        );
        expect(store.reads, reads);
        expect(backend.starts, 0);
        expect(find.byType(TailnetConnectionCard), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey('settings-result-ng.tailscale')),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ng-settings-tailnet-card')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(TailnetConnectionCard), findsOneWidget);
        final toggle = tester.widget<SwitchListTile>(
          find.byKey(const Key('connection_tailnet_toggle')),
        );
        expect(toggle.value, !native);
        expect(
          toggle.onChanged,
          isNotNull,
          reason: native
              ? 'real native controls remain enabled'
              : 'restored opt-in remains disableable',
        );
        expect(backend.starts, 0);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
