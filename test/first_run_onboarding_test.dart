// Guided first run: welcome, where Hermes runs, installing on a computer
// (SSH / command / QR + network search), Nous Portal, first agent, done.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/provider_oauth_screen.dart';
import 'package:hermes_android/core/services/android_launch_intent_service.dart';
import 'package:hermes_android/core/services/android_share_intent_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/hermes_ssh_installer.dart';
import 'package:hermes_android/core/services/lan_discovery_service.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/main.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/brand.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:hermes_android/nextgen/ui/first_run.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pin = 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

Widget _app(Widget child) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void _size(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

class _Channel implements HermesInstallChannel {
  _Channel(this.answers);
  final Map<HermesInstallOperation, (String, String, int)> answers;

  @override
  Future<String> run(
    HermesInstallOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    final (state, reason, port) = answers[operation]!;
    return jsonEncode({
      'schema': 1,
      'action': action,
      'operation': operation.name,
      'state': state,
      'reason': reason,
      'port': port,
      'version': 'v1.2.0',
    });
  }

  @override
  Future<int?> setPassword(String password, void Function() check) async => 0;

  @override
  void close() {}
}

/// Hangs on install until released, so a run can be cancelled mid-way.
class _HangingChannel implements HermesInstallChannel {
  final _gate = Completer<void>();
  bool closed = false;
  void release() => _gate.complete();

  @override
  Future<String> run(
    HermesInstallOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    if (operation != HermesInstallOperation.inspect) await _gate.future;
    return jsonEncode({
      'schema': 1,
      'action': action,
      'operation': operation.name,
      'state': 'done',
      'reason': operation == HermesInstallOperation.inspect
          ? 'absent'
          : 'listening',
      'port': 9120,
      'version': '',
    });
  }

  @override
  Future<int?> setPassword(String password, void Function() check) async => 0;

  @override
  void close() => closed = true;
}

/// Stock-Core stand-in for the Nous and first-agent steps.
class _Core {
  _Core({
    this.nousSignedIn = false,
    this.writeStatus = 200,
    this.soulReadStatus = 200,
  });
  bool nousSignedIn;
  final int writeStatus;
  final int soulReadStatus;
  final requests = <http.Request>[];
  String soul = 'You are helpful.';

  Future<http.Response> handle(http.Request r) async {
    requests.add(r);
    final path = r.url.path;
    if (path.endsWith('/api/providers/oauth') && r.method == 'GET') {
      return http.Response(
        jsonEncode({
          'providers': [
            {
              'id': 'nous',
              'name': 'Nous Portal',
              'flow': 'device_code',
              'status': {'logged_in': nousSignedIn},
            },
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/api/portal')) {
      return http.Response(jsonEncode({'logged_in': nousSignedIn}), 200);
    }
    if (path.endsWith('/api/providers/oauth/nous/start')) {
      return http.Response('{"error":"test"}', 500);
    }
    if (path.endsWith('/soul') && r.method == 'GET') {
      if (soulReadStatus != 200) return http.Response('{}', soulReadStatus);
      return http.Response(jsonEncode({'content': soul, 'exists': true}), 200);
    }
    if (path.endsWith('/soul') && r.method == 'PUT') {
      if (writeStatus < 300) {
        soul = (jsonDecode(r.body) as Map)['content'] as String;
      }
      return http.Response('{"ok":true}', writeStatus);
    }
    return http.Response('{"ok":true}', writeStatus);
  }
}

DashboardClient _client(_Core core) => DashboardClient(
  host: '127.0.0.1',
  port: 9,
  proxied: true,
  httpClient: MockClient(core.handle),
);

final _connection = SavedConnection(
  id: 'first-run-fixture',
  label: 'Fixture',
  host: '127.0.0.1',
  port: 9,
  apiKey: '',
  singleLogin: true,
  desktopGatewayUrl: 'http://127.0.0.1:9',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fresh install', () {
    const shareChannel = MethodChannel(AndroidShareIntentService.channelName);
    const launchChannel = MethodChannel(AndroidLaunchIntentService.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      HermesSignInVault.resetForTesting(MemorySignInSecretStore());
      messenger.setMockMethodCallHandler(shareChannel, (_) async => null);
      messenger.setMockMethodCallHandler(launchChannel, (_) async => null);
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(shareChannel, null);
      messenger.setMockMethodCallHandler(launchChannel, null);
    });

    Future<void> launch(
      WidgetTester tester,
      Map<String, Object> prefs, {
      Size size = const Size(393, 852),
      double textScale = 1,
    }) async {
      _size(tester, size, textScale: textScale);
      SharedPreferences.setMockInitialValues(prefs);
      await tester.pumpWidget(const StartupApp());
      await tester.pumpAndSettle();
    }

    testWidgets('opens on the Ares welcome, not the address form', (
      tester,
    ) async {
      await launch(tester, {});
      expect(find.byKey(const ValueKey('ng-first-run-welcome')), findsOne);
      expect(find.byKey(const ValueKey('setup-brand-header')), findsOne);
      expect(find.byType(NgBrandLogo), findsOneWidget);
      expect(find.text('ARES'), findsOneWidget);
      expect(
        find.text('Your Hermes agent, on this device and everywhere you work.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ng-connect-address-field')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('once first run is done, the connect form returns', (
      tester,
    ) async {
      await launch(tester, {ngFirstRunDoneKey: true});
      expect(find.byKey(const ValueKey('ng-first-run-welcome')), findsNothing);
      expect(find.byKey(const Key('ng-connect-address-field')), findsOne);
    });

    for (final size in [const Size(320, 568), const Size(568, 320)]) {
      testWidgets('welcome fits ${size.width.toInt()}x${size.height.toInt()} '
          'at 2x text', (tester) async {
        await launch(tester, {}, size: size, textScale: 2);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ng-first-run-start')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('"I already run Hermes" opens the connect form', (
      tester,
    ) async {
      await launch(tester, {});
      await tester.tap(find.byKey(const ValueKey('ng-first-run-existing')));
      await tester.pumpAndSettle();
      expect(find.byType(NgConnectScreen), findsOneWidget);
      expect(find.byKey(const Key('ng-connect-address-field')), findsOne);
      // Closing it returns to the welcome.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-welcome')), findsOne);
    });

    testWidgets('Get started offers a computer and an existing server', (
      tester,
    ) async {
      await launch(tester, {});
      await tester.tap(find.byKey(const ValueKey('ng-first-run-start')));
      await tester.pumpAndSettle();
      expect(find.text('Where should Hermes run?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-first-run-where-computer')),
        findsOne,
      );
      expect(find.byKey(const ValueKey('ng-first-run-where-server')), findsOne);
      await tester.tap(
        find.byKey(const ValueKey('ng-first-run-where-computer')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-install')), findsOne);
      expect(tester.takeException(), isNull);
    });
  });

  group('install on a computer', () {
    late List<(Uri, String?, String?, bool)> found;
    setUp(() => found = []);

    Widget page({
      HermesInstallChannel? channel,
      Future<List<DiscoveredHermesServer>> Function()? discover,
    }) => _app(
      NgInstallHermesPage(
        onFound: (address, {username, password, fresh = true}) =>
            found.add((address, username, password, fresh)),
        installer: HermesSshInstaller(
          isCurrent: () => true,
          connect: (host, password, check) async => channel!,
          newPassword: () => 'generated-password-123',
        ),
        promptLogin: (_) async => (
          host: '192.168.1.20',
          port: 22,
          user: 'sam',
          pin: _pin,
          password: 'ssh-secret',
        ),
        discover: discover ?? () async => const [],
      ),
    );

    testWidgets('SSH install shows progress, then connects with the new '
        'sign-in', (tester) async {
      _size(tester, const Size(400, 900));
      await tester.pumpWidget(
        page(
          channel: _Channel({
            HermesInstallOperation.inspect: ('done', 'absent', 0),
            HermesInstallOperation.install: ('done', 'installed', 0),
            HermesInstallOperation.expose: ('done', 'listening', 9120),
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Install Hermes on your computer'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-ssh-done')), findsOne);
      expect(
        find.text('Hermes is installed and running on 192.168.1.20.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-connect')));
      expect(found, hasLength(1));
      expect(found.single.$1, Uri.parse('http://192.168.1.20:9120'));
      expect(found.single.$2, hermesSshInstallUsername);
      expect(found.single.$3, 'generated-password-123');
    });

    testWidgets('an existing Hermes is left as it is and connects with its '
        'own sign-in', (tester) async {
      _size(tester, const Size(400, 1400));
      await tester.pumpWidget(
        page(
          channel: _Channel({
            HermesInstallOperation.inspect: ('done', 'present', 9119),
          }),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ares left it as it is'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-connect')));
      expect(found.single.$1, Uri.parse('http://192.168.1.20:9119'));
      expect(found.single.$2, isNull);
      expect(found.single.$3, isNull);
      expect(found.single.$4, isFalse, reason: 'no setup steps');
    });

    testWidgets('an unreachable existing Hermes is explained, not changed', (
      tester,
    ) async {
      _size(tester, const Size(400, 1400));
      await tester.pumpWidget(
        page(
          channel: _Channel({
            HermesInstallOperation.inspect: ('done', 'present', 0),
          }),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pumpAndSettle();
      expect(find.textContaining("won't change an existing"), findsOneWidget);
      expect(found, isEmpty);
    });

    testWidgets('Cancel stops a running install and allows a new one', (
      tester,
    ) async {
      _size(tester, const Size(400, 1400));
      final hang = _HangingChannel();
      await tester.pumpWidget(page(channel: hang));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('ng-first-run-ssh-progress')), findsOne);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-cancel')));
      await tester.pump();
      expect(hang.closed, isTrue);
      expect(
        find.byKey(const ValueKey('ng-first-run-ssh-progress')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('ng-first-run-ssh-install')), findsOne);
      hang.release();
      await tester.pumpAndSettle();
      // The cancelled run's late answer changes nothing.
      expect(find.byKey(const ValueKey('ng-first-run-ssh-done')), findsNothing);
    });

    testWidgets('invalid SSH details never reach the network', (tester) async {
      _size(tester, const Size(400, 1400));
      var connected = false;
      await tester.pumpWidget(
        _app(
          NgInstallHermesPage(
            onFound: (_, {username, password, fresh = true}) {},
            installer: HermesSshInstaller(
              isCurrent: () => true,
              connect: (_, _, _) async {
                connected = true;
                throw StateError('unexpected');
              },
            ),
            promptLogin: (_) async => (
              host: 'bad host!',
              port: 22,
              user: 'sam',
              pin: '',
              password: 'x',
            ),
            discover: () async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-ssh-error')), findsOne);
      expect(connected, isFalse);
    });

    testWidgets('a failed install explains the fix and where the log is', (
      tester,
    ) async {
      _size(tester, const Size(400, 1400));
      await tester.pumpWidget(
        page(
          channel: _Channel({
            HermesInstallOperation.inspect: ('done', 'absent', 0),
            HermesInstallOperation.install: ('failed', 'no_git', 0),
          }),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-ssh-install')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-ssh-error')), findsOne);
      expect(find.textContaining('needs Git first'), findsOneWidget);
      expect(find.textContaining('ares-install.log'), findsOneWidget);
      expect(found, isEmpty);
      // Retry stays available.
      expect(find.byKey(const ValueKey('ng-first-run-ssh-install')), findsOne);
    });

    testWidgets('Command tab shows both platforms and finds Hermes on Wi-Fi', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(
        page(
          discover: () async => const [
            DiscoveredHermesServer(
              host: '192.168.1.30',
              port: 9120,
              useHttps: false,
              label: 'Hermes',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Command'));
      await tester.pumpAndSettle();
      expect(find.text(hermesInstallCommandPosix), findsOneWidget);
      expect(find.text(hermesExposeCommand), findsOneWidget);
      await tester.tap(find.text('Windows'));
      await tester.pumpAndSettle();
      expect(find.text(hermesInstallCommandWindows), findsOneWidget);
      expect(find.text('Found Hermes'), findsOneWidget);
      await tester.tap(find.text('192.168.1.30:9120'));
      expect(found.single.$1, Uri.parse('http://192.168.1.30:9120'));
      expect(found.single.$2, isNull);
    });

    testWidgets('desktop Command tab copies instead of opening a share sheet', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Command'));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('ng-first-run-share'));
      expect(
        find.descendant(of: button, matching: find.text('Copy')),
        findsOne,
      );
      await tester.tap(button);
      await tester.pump();
      expect(copied, contains(hermesInstallCommandPosix));
      expect(copied, contains(hermesExposeCommand));
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('QR tab shows the install guide code', (tester) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.tap(find.text('QR code'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-qr')), findsOne);
      expect(find.byKey(const ValueKey('ng-first-run-search')), findsOne);
      expect(tester.takeException(), isNull);
    });
  });

  group('after connecting', () {
    Widget steps(_Core core, {VoidCallback? onFinished, List<Uri>? opened}) =>
        _app(
          NgFirstRunAfterConnect(
            connection: _connection,
            client: _client(core),
            onFinished: onFinished ?? () {},
            openUrl: (u) async {
              opened?.add(u);
              return true;
            },
          ),
        );

    testWidgets('Nous, first agent and done, writing the agent to Hermes', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      final core = _Core();
      final opened = <Uri>[];
      var finished = false;
      await tester.pumpWidget(
        steps(core, onFinished: () => finished = true, opened: opened),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign in to Nous Portal'), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-first-run-nous-sign-in')), findsOne);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-plans')));
      await tester.pumpAndSettle();
      expect(opened.single.toString(), nousPortalUrl);

      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-skip')));
      await tester.pumpAndSettle();
      expect(find.text('Set up your first agent'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ng-first-run-agent-name')),
          matching: find.byType(TextField),
        ),
        'Athena',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ng-first-run-agent-purpose')),
          matching: find.byType(TextField),
        ),
        'Research',
      );
      await tester.tap(find.text('Coding'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-agent-save')));
      await tester.pumpAndSettle();

      final writes = core.requests.where((r) => r.method != 'GET').toList();
      expect(writes.map((r) => '${r.method} ${r.url.path}'), [
        'PATCH /api/profiles/default',
        'PUT /api/profiles/default/description',
        'PUT /api/profiles/default/soul',
      ]);
      expect(jsonDecode(writes[0].body), {'new_name': 'Athena'});
      expect(jsonDecode(writes[1].body), {'description': 'Research, Coding'});
      // The SOUL keeps what was there and adds who the agent is.
      expect(core.soul, startsWith('You are helpful.\n\n## Who you are'));
      expect(core.soul, contains('Your name is Athena.'));
      expect(core.soul, contains('Research, Coding'));

      expect(find.text("You're all set"), findsOneWidget);
      expect(find.textContaining('Say hello to Athena.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-finish')));
      expect(finished, isTrue);
    });

    testWidgets('signed in to Nous already: shows it and continues', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(steps(_Core(nousSignedIn: true)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-nous-done')), findsOne);
      expect(
        find.byKey(const ValueKey('ng-first-run-nous-sign-in')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('ng-first-run-nous-continue')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Set up your first agent'), findsOneWidget);
    });

    testWidgets('Sign in with Nous starts the Nous sign-in straight away', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      final core = _Core();
      await tester.pumpWidget(steps(core));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-sign-in')));
      await tester.pumpAndSettle();
      expect(find.byType(ProviderOAuthScreen), findsOneWidget);
      expect(
        core.requests.where(
          (r) =>
              r.method == 'POST' &&
              r.url.path.endsWith('/api/providers/oauth/nous/start'),
        ),
        hasLength(1),
      );
    });

    testWidgets('plain HTTP on the home network: sign in on the computer', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      final core = _Core();
      await tester.pumpWidget(
        _app(
          NgFirstRunAfterConnect(
            connection: _connection,
            client: DashboardClient(
              host: '192.168.1.20',
              port: 9120,
              proxied: true,
              httpClient: MockClient(core.handle),
            ),
            onFinished: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ng-first-run-nous-on-computer')),
        findsOne,
      );
      expect(find.text(hermesNousSignInCommand), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-first-run-nous-sign-in')),
        findsNothing,
      );
      // Signed in on the computer: Check again picks it up.
      core.nousSignedIn = true;
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-nous-done')), findsOne);
    });

    testWidgets('a failed save says so and can be skipped', (tester) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(steps(_Core(writeStatus: 500)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-skip')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ng-first-run-agent-purpose')),
          matching: find.byType(TextField),
        ),
        'Coding',
      );
      await tester.tap(find.byKey(const ValueKey('ng-first-run-agent-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-first-run-agent-error')), findsOne);
      await tester.tap(find.byKey(const ValueKey('ng-first-run-agent-skip')));
      await tester.pumpAndSettle();
      expect(find.text("You're all set"), findsOneWidget);
    });

    testWidgets('a SOUL that cannot be read is never overwritten', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      final core = _Core(soulReadStatus: 502);
      await tester.pumpWidget(steps(core));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-skip')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ng-first-run-agent-purpose')),
          matching: find.byType(TextField),
        ),
        'Coding',
      );
      await tester.tap(find.byKey(const ValueKey('ng-first-run-agent-save')));
      await tester.pumpAndSettle();
      expect(
        core.requests.where(
          (r) => r.method == 'PUT' && r.url.path.endsWith('/soul'),
        ),
        isEmpty,
      );
      expect(core.soul, 'You are helpful.');
      expect(find.byKey(const ValueKey('ng-first-run-agent-error')), findsOne);
    });

    testWidgets('Back on the first setup page stays put (already saved)', (
      tester,
    ) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(steps(_Core()));
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Sign in to Nous Portal'), findsOneWidget);
    });

    testWidgets('Back steps through the setup pages', (tester) async {
      _size(tester, const Size(400, 1000));
      await tester.pumpWidget(steps(_Core()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ng-first-run-nous-skip')));
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Sign in to Nous Portal'), findsOneWidget);
    });
  });

  group('mergeFirstRunSoul', () {
    test('adds a section after the existing SOUL', () {
      expect(
        mergeFirstRunSoul('Be kind.\n', 'Athena', 'Coding'),
        'Be kind.\n\n## Who you are\n\nYour name is Athena. '
        'You mainly help with: Coding\n',
      );
    });

    test('an empty SOUL gets just the section', () {
      expect(
        mergeFirstRunSoul('', 'Hermes', ''),
        '## Who you are\n\nYour name is Hermes.\n',
      );
    });

    test('saving again replaces the section and keeps what follows', () {
      final first = mergeFirstRunSoul('Intro.\n', 'Athena', 'Coding');
      final withMore = '$first\n## Rules\n\nNo spoilers.\n';
      final second = mergeFirstRunSoul(withMore, 'Iris', 'Writing');
      expect(second, contains('Your name is Iris.'));
      expect(second, isNot(contains('Athena')));
      expect(second, startsWith('Intro.\n\n## Who you are'));
      expect(second, contains('## Rules\n\nNo spoilers.'));
      expect('## Who you are'.allMatches(second), hasLength(1));
    });
  });
}
