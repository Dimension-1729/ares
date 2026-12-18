import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_launch_intent_service.dart';
import 'package:hermes_android/core/services/android_share_intent_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/theme_preference.dart';
import 'package:hermes_android/core/theme/hermes_theme.dart';
import 'package:hermes_android/main.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentGateway extends NextGenGateway {
  _SilentGateway(super.connection)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
      );

  @override
  void start() {}
}

String _savedConnJson({
  required String id,
  required String label,
  String host = '192.168.1.20',
  int port = 8642,
  bool singleLogin = false,
  String? desktopGatewayUrl,
  bool? tailnetEnabled,
}) => jsonEncode({
  'id': id,
  'label': label,
  'host': host,
  'port': port,
  'use_https': false,
  if (singleLogin) 'single_login': true,
  'desktop_gateway_url': ?desktopGatewayUrl,
  'tailnet_enabled': ?tailnetEnabled,
});

String _credKey(String id) =>
    'connection_credentials_v1.${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shareChannel = MethodChannel(AndroidShareIntentService.channelName);
  const launchChannel = MethodChannel(AndroidLaunchIntentService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    messenger.setMockMethodCallHandler(shareChannel, (_) async => null);
    messenger.setMockMethodCallHandler(launchChannel, (_) async => null);
    // Reset in-memory NextGenLook to defaults between tests.
    NextGenLook.instance.themeMode = ThemeMode.system;
    NextGenLook.instance.accent = NgAccent.blue;
    NextGenLook.instance.pureBlack = false;
    NextGenLook.instance.glow = true;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(shareChannel, null);
    messenger.setMockMethodCallHandler(launchChannel, null);
  });

  group('NextGen-only startup migration', () {
    testWidgets(
      'saved nextgen_enabled=false launches NextGen with no interface switch',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'nextgen_enabled': false,
          'theme_mode': 'dark',
          'theme_palette': 'purple',
          'ng_first_run_done': true,
        });

        await tester.pumpWidget(const StartupApp());
        await tester.pumpAndSettle();

        expect(find.byType(NextGenHome), findsOneWidget);
        expect(find.byType(NgConnectScreen), findsOneWidget);
        expect(find.byKey(const Key('setup-interface-choice')), findsNothing);
        expect(find.byKey(const Key('setup-interface-classic')), findsNothing);

        // Classic theme preferences migrated when NextGen values were absent,
        // and original keys preserved non-destructively.
        final prefs = await SharedPreferences.getInstance();
        expect(NextGenLook.instance.themeMode, ThemeMode.dark);
        expect(NextGenLook.instance.accent, NgAccent.violet);
        expect(prefs.getString(NextGenPreferences.themeModeKey), 'dark');
        expect(prefs.getString(NextGenPreferences.accentKey), 'violet');
        expect(prefs.getString(ThemePreferenceStore.modeKey), 'dark');
        expect(prefs.getString(ThemePreferenceStore.paletteKey), 'purple');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'missing nextgen_enabled with pre-existing Classic accounts opens NextGen '
      'on remembered Classic connection with accounts and secrets intact',
      (tester) async {
        final connA = _savedConnJson(
          id: 'conn-a',
          label: 'Alpha',
          host: '10.0.0.10',
        );
        final connB = _savedConnJson(
          id: 'conn-b',
          label: 'Beta',
          host: '10.0.0.20',
          singleLogin: true,
          desktopGatewayUrl: 'http://10.0.0.20:9119',
        );
        SharedPreferences.setMockInitialValues({
          'saved_connections': [connA, connB],
          'last_connection_id': 'conn-a',
          'theme_mode': 'light',
          'theme_palette': 'teal',
        });
        FlutterSecureStorage.setMockInitialValues({
          _credKey('conn-a'): jsonEncode({'api_key': 'secret-key-a'}),
          _credKey('conn-b'): jsonEncode({'dashboard_password': 'secret-pw-b'}),
        });

        final openedIds = <String>[];
        await tester.pumpWidget(
          StartupApp(
            testNextGenGatewayFactory: (c) {
              openedIds.add(c.id);
              return _SilentGateway(c);
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NextGenHome), findsOneWidget);
        expect(openedIds, contains('conn-a'));

        final home = tester.widget<NextGenHome>(find.byType(NextGenHome));
        final loaded = await home.connManager.loadConnectionsWithSecrets();
        expect(loaded.map((c) => c.id), ['conn-a', 'conn-b']);
        expect(
          loaded.firstWhere((c) => c.id == 'conn-a').apiKey,
          'secret-key-a',
        );
        expect(
          loaded.firstWhere((c) => c.id == 'conn-b').dashboardPassword,
          'secret-pw-b',
        );

        final prefs = await SharedPreferences.getInstance();
        expect(NextGenPreferences.currentConnectionId(prefs), 'conn-a');
        expect(prefs.getString('last_connection_id'), 'conn-a');
        expect(NextGenLook.instance.themeMode, ThemeMode.light);
        expect(NextGenLook.instance.accent, NgAccent.teal);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'explicit NextGen connection, session, and appearance preferences always win',
      (tester) async {
        final connA = _savedConnJson(id: 'conn-a', label: 'Alpha');
        final connB = _savedConnJson(
          id: 'conn-b',
          label: 'Beta',
          singleLogin: true,
          desktopGatewayUrl: 'http://10.0.0.20:9119',
        );
        SharedPreferences.setMockInitialValues({
          'nextgen_enabled': false,
          'saved_connections': [connA, connB],
          'last_connection_id': 'conn-a',
          'theme_mode': 'light',
          'theme_palette': 'green',
          NextGenPreferences.currentConnectionKey: 'conn-b',
          NextGenPreferences.themeModeKey: 'dark',
          NextGenPreferences.accentKey: 'pink',
          NextGenPreferences.pureBlackKey: true,
          NextGenPreferences.glowKey: false,
          '${NextGenPreferences.lastSessionKeyPrefix}conn-b': 'sess-keep-42',
        });

        final openedIds = <String>[];
        await tester.pumpWidget(
          StartupApp(
            testNextGenGatewayFactory: (c) {
              openedIds.add(c.id);
              return _SilentGateway(c);
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NextGenHome), findsOneWidget);
        expect(openedIds, ['conn-b']);
        expect(NextGenLook.instance.themeMode, ThemeMode.dark);
        expect(NextGenLook.instance.accent, NgAccent.pink);
        expect(NextGenLook.instance.pureBlack, isTrue);
        expect(NextGenLook.instance.glow, isFalse);

        final prefs = await SharedPreferences.getInstance();
        expect(NextGenPreferences.currentConnectionId(prefs), 'conn-b');
        expect(NextGenPreferences.lastSession(prefs, 'conn-b'), 'sess-keep-42');
        // Classic keys preserved untouched.
        expect(prefs.getString('last_connection_id'), 'conn-a');
        expect(prefs.getString(ThemePreferenceStore.modeKey), 'light');
        expect(prefs.getString(ThemePreferenceStore.paletteKey), 'green');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Tailscale-enabled saved gateway reaches recovery without a startup crash',
      (tester) async {
        TailnetRuntime.instance.resetForTesting();
        addTearDown(TailnetRuntime.instance.resetForTesting);
        final connection = _savedConnJson(
          id: 'conn-tailnet',
          label: 'Tailnet',
          host: '10.0.0.30',
          port: 9119,
          singleLogin: true,
          desktopGatewayUrl: 'http://10.0.0.30:9119',
          tailnetEnabled: true,
        );
        SharedPreferences.setMockInitialValues({
          'saved_connections': [connection],
          NextGenPreferences.currentConnectionKey: 'conn-tailnet',
        });
        FlutterSecureStorage.setMockInitialValues({
          _credKey('conn-tailnet'): jsonEncode({
            'dashboard_password': 'secret',
          }),
        });

        await tester.pumpWidget(
          StartupApp(testNextGenGatewayFactory: (c) => _SilentGateway(c)),
        );
        for (var i = 0; i < 24; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(find.byType(NextGenHome), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ng-tailnet-recovery')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Classic preference migration idempotency and palette mapping', () {
    test(
      'maps every Classic HermesPalette to its NextGen accent equivalent',
      () async {
        const expected = <HermesPalette, NgAccent>{
          HermesPalette.blue: NgAccent.blue,
          HermesPalette.purple: NgAccent.violet,
          HermesPalette.indigo: NgAccent.violet,
          HermesPalette.green: NgAccent.green,
          HermesPalette.orange: NgAccent.orange,
          HermesPalette.gold: NgAccent.orange,
          HermesPalette.pink: NgAccent.pink,
          HermesPalette.red: NgAccent.pink,
          HermesPalette.teal: NgAccent.teal,
          HermesPalette.cyan: NgAccent.teal,
        };
        for (final entry in expected.entries) {
          SharedPreferences.setMockInitialValues({
            ThemePreferenceStore.paletteKey: entry.key.name,
          });
          final prefs = await SharedPreferences.getInstance();
          await NextGenPreferences.migrateFromClassic(prefs);
          NextGenPreferences.load(prefs);
          expect(
            NextGenLook.instance.accent,
            entry.value,
            reason: '${entry.key.name} -> ${entry.value.name}',
          );
        }
      },
    );

    test(
      'migration is idempotent and does not overwrite later NextGen choices',
      () async {
        SharedPreferences.setMockInitialValues({
          ThemePreferenceStore.modeKey: 'dark',
          ThemePreferenceStore.paletteKey: 'green',
          'last_connection_id': 'conn-classic',
        });
        final prefs = await SharedPreferences.getInstance();

        await NextGenPreferences.migrateFromClassic(prefs);
        NextGenPreferences.load(prefs);
        expect(NextGenLook.instance.themeMode, ThemeMode.dark);
        expect(NextGenLook.instance.accent, NgAccent.green);
        expect(NextGenPreferences.currentConnectionId(prefs), 'conn-classic');

        // User changes NextGen settings afterwards while Classic keys remain.
        await NextGenPreferences.setThemeMode(prefs, ThemeMode.light);
        await NextGenPreferences.setAccent(prefs, NgAccent.blue);
        await NextGenPreferences.setCurrentConnectionId(prefs, 'conn-new');

        // Running migration again must not revert NextGen choices.
        await NextGenPreferences.migrateFromClassic(prefs);
        NextGenPreferences.load(prefs);
        expect(NextGenLook.instance.themeMode, ThemeMode.light);
        expect(NextGenLook.instance.accent, NgAccent.blue);
        expect(NextGenPreferences.currentConnectionId(prefs), 'conn-new');
        // Original Classic keys still intact.
        expect(prefs.getString(ThemePreferenceStore.modeKey), 'dark');
        expect(prefs.getString(ThemePreferenceStore.paletteKey), 'green');
        expect(prefs.getString('last_connection_id'), 'conn-classic');
      },
    );
  });
}
