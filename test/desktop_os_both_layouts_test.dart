import 'support/settings_navigation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/desktop/desktop_integration.dart';
import 'package:hermes_android/core/desktop/desktop_os.dart';
import 'package:hermes_android/core/desktop/quick_entry.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/screens/settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_deeplink.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/keep_awake.dart';
import 'package:hermes_android/core/services/shortcuts_store.dart';
import 'package:hermes_android/core/widgets/command_palette.dart';
import 'package:hermes_android/core/widgets/project_detail_screen.dart';
import 'package:hermes_android/core/widgets/desktop_shortcuts.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/main.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/capabilities_page.dart';
import 'package:hermes_android/nextgen/ui/main_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_child_process.dart';

class _ShellGatewayFixture {
  _ShellGatewayFixture._(this.server);

  final HttpServer server;
  final List<String> mutationPaths = [];
  int promptSubmissions = 0;
  final projectRows = <Map<String, Object>>[];
  final resumedIds = <String>[];

  int get port => server.port;
  String get baseUrl => 'http://127.0.0.1:$port';

  static Future<_ShellGatewayFixture> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fixture = _ShellGatewayFixture._(server);
    server.listen((req) async {
      final path = req.uri.path;
      if (req.method != 'GET' && path != '/api/auth/ws-ticket') {
        fixture.mutationPaths.add('${req.method} $path');
      }

      if (path == '/api/ws' && WebSocketTransformer.isUpgradeRequest(req)) {
        final ws = await WebSocketTransformer.upgrade(
          req,
          protocolSelector: (protocols) =>
              protocols.contains('hermes-gateway-v1')
              ? 'hermes-gateway-v1'
              : null,
        );
        ws.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'method': 'event',
            'params': {
              'type': 'gateway.ready',
              'payload': {
                'protocol': {'name': 'hermes-jsonrpc', 'major': 2},
              },
            },
          }),
        );
        ws.listen((raw) {
          final msg = jsonDecode(raw as String) as Map<String, dynamic>;
          final method = msg['method'] as String?;
          if (method == 'session.resume') {
            if (msg['params']?['session_id'] case final String id) {
              fixture.resumedIds.add(id);
            }
          }
          if (method != null && method.contains('prompt')) {
            fixture.promptSubmissions++;
          }
          if (msg.containsKey('id')) {
            ws.add(
              jsonEncode({
                'jsonrpc': '2.0',
                'id': msg['id'],
                'result': switch (method) {
                  'session.resume' || 'session.create' => {
                    'session_id': 'rt-alpha',
                    'stored_session_id': 's-alpha',
                  },
                  'projects.list' => {'projects': fixture.projectRows},
                  _ => <String, Object>{'accepted': true},
                },
              }),
            );
          }
        });
        return;
      }

      req.response.headers.contentType = ContentType.json;
      if (path == '/api/status') {
        req.response.statusCode = 200;
        req.response.write(
          jsonEncode({
            'version': '0.23.4-fixture',
            'gateway_running': true,
            'auth_required': false,
          }),
        );
      } else if (path == '/api/auth/ws-ticket') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({'ticket': 'fixture-ws-ticket'}));
      } else if (path == '/api/sessions') {
        req.response.statusCode = 200;
        req.response.write(
          jsonEncode({
            'sessions': [
              {
                'id': 's-alpha',
                'title': 'Alpha Investigation',
                'source': 'desktop',
                'model': 'gpt-test',
                'message_count': 2,
                'started_at': 1700000000,
                'last_active': 1700000100,
              },
              {
                'id': 's-beta',
                'title': 'Beta Notes',
                'source': 'desktop',
                'model': 'gpt-test',
                'message_count': 1,
                'started_at': 1700000050,
                'last_active': 1700000060,
              },
            ],
            'total': 2,
          }),
        );
      } else if (path.startsWith('/api/sessions/')) {
        req.response.statusCode = 200;
        req.response.write(
          jsonEncode({
            'id': 's-alpha',
            'title': 'Alpha Investigation',
            'source': 'desktop',
            'model': 'gpt-test',
            'messages': <Object>[],
          }),
        );
      } else {
        req.response.statusCode = 200;
        req.response.write(jsonEncode(<String, Object>{'items': <Object>[]}));
      }
      await req.response.close();
    });
    return fixture;
  }

  Future<void> close() => server.close(force: true);
}

/// A running desktop integration whose quick-entry window is a fake child.
Future<DesktopIntegration> _quickEntryIntegration(
  List<FakeChildProcess> spawned,
) async {
  const shell = MethodChannel('test/both_layouts_shell');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(shell, (_) async => null);
  final integration = DesktopIntegration(
    preferences: await SharedPreferences.getInstance(),
    shell: const DesktopShell(shell),
    notifications: ValueNotifier(NotificationPrefs.defaults),
    quickEntrySpawn: () async {
      final process = FakeChildProcess();
      spawned.add(process);
      return process;
    },
    strings: () => lookupAppLocalizations(const Locale('en')),
  )..start();
  return integration;
}

Future<void> _openQuickEntryFromPalette(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
  // Search by keyword so the query field itself does not match the label.
  await tester.enterText(
    find.byKey(const Key('app-command-palette-query')),
    'hud',
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(CommandPalette),
      matching: find.text('Quick entry'),
    ),
  );
  // Not pumpAndSettle: the launcher's ready wait is a pending timer.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(CommandPalette), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HermesDeepLinkService.shared.resetForTesting();
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    PackageInfo.setMockInitialValues(
      appName: 'Ares',
      packageName: 'com.hermesagent.hermes_android',
      version: '5.0.0-test',
      buildNumber: '5000',
      buildSignature: '',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => <Object>[],
        );
  });

  tearDown(() {
    HermesDeepLinkService.shared.resetForTesting();
    HermesSignInVault.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  group(
    'NextGen layout: command palette, shortcuts, narrow More chat tools, and deep links',
    () {
      Future<NextGenGateway> pumpNextGenShell(
        WidgetTester tester,
        _ShellGatewayFixture fixture,
        Size size, {
        ShortcutsStore? store,
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        final conn = SavedConnection(
          id: 'ng-shell',
          label: 'NextGen Host',
          host: '127.0.0.1',
          port: fixture.port,
          dashboardPortOverride: fixture.port,
          dashboardProxied: true,
          apiKey: '',
          desktopGatewayUrl: fixture.baseUrl,
          singleLogin: true,
          signInMethod: 'none',
        );
        final gateway = NextGenGateway(conn);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            builder: (_, child) => DesktopShortcuts(
              forceEnabled: true,
              store: store ?? ShortcutsStore(prefs),
              child: NgScope(
                connManager: ConnectionManager(prefs),
                gateway: gateway,
                connections: [conn],
                switchTo: (_) async {},
                addGateway: () async {},
                signOut: (_) async {},
                reload: () async {},
                signInAgain: () async {},
                child: child!,
              ),
            ),
            home: const NgMainPage(),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        return gateway;
      }

      Future<void> unmountNextGen(
        WidgetTester tester,
        NextGenGateway gateway,
      ) async {
        await tester.pumpWidget(const SizedBox());
        gateway.dispose();
        await tester.pump(const Duration(seconds: 30));
      }

      testWidgets(
        'palette opens a catalogue target, changes theme, opens a project and resumes an unlisted chat',
        (tester) async {
          final previousOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          addTearDown(() => HttpOverrides.global = previousOverrides);
          final fixture = (await tester.runAsync(_ShellGatewayFixture.start))!;
          addTearDown(fixture.close);
          fixture.projectRows.add({
            'id': 'blue',
            'name': 'Blue gum',
            'slug': 'blue-gum',
            'created_at': 1,
            'folders': <Object>[],
          });
          final gateway = await pumpNextGenShell(
            tester,
            fixture,
            const Size(1200, 800),
          );
          final prefs = await SharedPreferences.getInstance();
          final originalMode = NextGenLook.instance.themeMode;
          addTearDown(
            () => NextGenPreferences.setThemeMode(prefs, originalMode),
          );
          Future<void> advance() async {
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump(const Duration(milliseconds: 60));
            }
          }

          await tester.tap(find.byKey(const Key('ng-brand-new-chat')));
          await advance();
          Future<void> pick(String query, String title) async {
            // The optional palette icon may be folded into the overflow menu.
            if (find
                .byKey(const ValueKey('app-command-palette-button'))
                .evaluate()
                .isNotEmpty) {
              await tester.tap(
                find.byKey(const ValueKey('app-command-palette-button')),
              );
            } else {
              await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
              await tester.pumpAndSettle();
              await tester.tap(find.text('App command palette'));
            }
            await advance();
            await tester.enterText(
              find.byKey(const Key('app-command-palette-query')),
              query,
            );
            await advance();
            await tester.tap(
              find
                  .descendant(
                    of: find.byType(CommandPalette),
                    matching: find.widgetWithText(ListTile, title),
                  )
                  .first,
            );
            await tester.pump(const Duration(milliseconds: 350));
            await tester.pump();
          }

          final l = lookupAppLocalizations(const Locale('en'));
          await pick(l.appearance_chat_font, l.appearance_chat_font);
          await advance();
          expect(
            tester
                .widget<NgSettingsPage>(find.byType(NgSettingsPage))
                .initialTarget,
            'presentation.font.chat',
          );
          expect(
            find.byKey(const ValueKey('presentation-chat-font')).hitTestable(),
            findsOneWidget,
          );
          Navigator.of(tester.element(find.byType(NgSettingsPage))).pop();
          await advance();
          await pick('dark theme', l.ng_dark);
          expect(prefs.getString(NextGenPreferences.themeModeKey), 'dark');
          await advance();
          await pick('blue gum', 'Blue gum');
          await advance();
          expect(
            tester
                .widget<ProjectDetailScreen>(find.byType(ProjectDetailScreen))
                .projectId,
            'blue',
          );
          Navigator.of(
            tester.element(find.byType(ProjectDetailScreen)),
            rootNavigator: true,
          ).pop();
          await advance();
          const id = '20261210_123456_ab12cd';
          await pick(id, l.ng_brand_open_chat);
          await advance();
          expect(fixture.resumedIds, contains(id));
          expect(fixture.promptSubmissions, 0);
          await unmountNextGen(tester, gateway);
        },
      );

      testWidgets(
        'NextGen settings deep link opens exact category and backs to settings home',
        (tester) async {
          final previous = HttpOverrides.current;
          HttpOverrides.global = null;
          addTearDown(() => HttpOverrides.global = previous);
          final fixture = (await tester.runAsync(_ShellGatewayFixture.start))!;
          addTearDown(fixture.close);
          final prefs = await SharedPreferences.getInstance();
          final gateway = await pumpNextGenShell(
            tester,
            fixture,
            const Size(390, 844),
          );
          expect(
            HermesDeepLinkService.shared.handleRawLink(
              'hermes://settings/appearance',
            ),
            isTrue,
          );
          await tester.pumpAndSettle();
          expect(find.byType(NgSettingsPage), findsOneWidget);
          expect(
            find.byKey(const ValueKey('settings-control-ng.theme')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('settings-control-classic.theme')),
            findsNothing,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('settings-category-appearance')),
            findsOneWidget,
          );
          expect(prefs.getBool(NextGenPreferences.enabledKey), isNull);
          expect(tester.takeException(), isNull);
          await unmountNextGen(tester, gateway);
        },
      );

      testWidgets(
        'NextGen palette opens desktop quick entry; its hand-back prefills the chosen chat and never sends',
        (tester) async {
          final previousOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          addTearDown(() => HttpOverrides.global = previousOverrides);

          final fixture = (await tester.runAsync(_ShellGatewayFixture.start))!;
          addTearDown(fixture.close);
          final spawned = <FakeChildProcess>[];
          final integration = (await tester.runAsync(
            () => _quickEntryIntegration(spawned),
          ))!;
          addTearDown(integration.quickEntry.dispose);

          final gateway = await pumpNextGenShell(
            tester,
            fixture,
            const Size(1200, 800),
          );

          await _openQuickEntryFromPalette(tester);
          expect(spawned, hasLength(1));
          final frame = QuickEntryLaunch.decode(
            jsonDecode(spawned.single.stdinLines.single)
                as Map<String, dynamic>,
          );
          expect(frame.chats.map((c) => c.id), contains('s-alpha'));

          spawned.single.emit(quickEntryReady);
          spawned.single.emit(
            jsonEncode({'prefill': 'From the HUD', 'session': 's-alpha'}),
          );
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          final composer = tester.widget<TextField>(
            find.byKey(const Key('ng-composer-field')),
          );
          expect(composer.controller?.text, 'From the HUD');
          expect(fixture.promptSubmissions, 0);

          // PROBE-4: a hand-back owned by another connection waits for that
          // connection; this one never applies it.
          HermesDeepLinkService.shared.handleRawLink(
            'hermes://session/s-alpha?prefill=Not+for+this+connection',
            owner: HermesLinkOwner(connectionId: 'another-connection'),
          );
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(
            tester
                .widget<TextField>(find.byKey(const Key('ng-composer-field')))
                .controller
                ?.text,
            'From the HUD',
          );
          expect(
            HermesDeepLinkService.shared.pendingLink.value?.owner?.connectionId,
            'another-connection',
          );
          HermesDeepLinkService.shared.takePendingLink();
          await tester.runAsync(integration.dispose);

          await unmountNextGen(tester, gateway);
        },
      );

      testWidgets(
        'wide NextGen opens command palette via button and shortcut, switches sessions by ID, and rebinds in NgSettingsPage',
        (tester) async {
          final previousOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          addTearDown(() => HttpOverrides.global = previousOverrides);
          // A runner that keeps the device awake (the card is hidden
          // otherwise).
          final messenger =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(
            MethodChannelKeepAwakeAdapter.channel,
            (call) async => call.method == 'isSupported' ? true : null,
          );
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              MethodChannelKeepAwakeAdapter.channel,
              null,
            ),
          );

          final fixture = (await tester.runAsync(_ShellGatewayFixture.start))!;
          addTearDown(fixture.close);

          final prefs = await SharedPreferences.getInstance();
          final store = ShortcutsStore(prefs);
          final gateway = await pumpNextGenShell(
            tester,
            fixture,
            const Size(1200, 800),
            store: store,
          );

          // The cold launch is the landing; start a chat before testing its
          // wide header's palette button. All routing/rebinding checks remain.
          expect(find.byKey(const Key('ng-brand-new-chat')), findsOneWidget);
          await tester.tap(find.byKey(const Key('ng-brand-new-chat')));
          await tester.pumpAndSettle();
          // Either icon or the same overflow command routes to the palette.
          if (find
              .byKey(const ValueKey('app-command-palette-button'))
              .evaluate()
              .isNotEmpty) {
            await tester.tap(
              find.byKey(const ValueKey('app-command-palette-button')),
            );
          } else {
            await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
            await tester.pumpAndSettle();
            await tester.tap(find.text('App command palette'));
          }
          await tester.pumpAndSettle();
          expect(find.byType(CommandPalette), findsOneWidget);
          expect(find.byType(Dialog), findsOneWidget);

          // Filter by session ID s-alpha and open it.
          await tester.enterText(
            find.byKey(const Key('app-command-palette-query')),
            's-alpha',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Alpha Investigation').last);
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(find.text('Alpha Investigation'), findsWidgets);

          // Open palette via Ctrl+K and navigate to Settings, where both Desktop OS cards render.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('app-command-palette-query')),
            'Settings',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Settings').last);
          await tester.pumpAndSettle();

          expect(find.byType(NgSettingsPage), findsOneWidget);
          await openSettingsCategory(tester, 'device');
          expect(
            find.byKey(const Key('keep-awake-settings-card')),
            findsOneWidget,
          );
          // On desktop the Desktop integration card sits above it, so the
          // lazily built list may need a scroll.
          await tester.scrollUntilVisible(
            find.byKey(const Key('keyboard-shortcuts-settings-card')),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(NgSettingsPage),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  ),
                )
                .first,
          );
          expect(
            find.byKey(const Key('keyboard-shortcuts-settings-card')),
            findsOneWidget,
          );

          // Toggle keep-awake and rebind commandPalette directly inside NgSettingsPage.
          final ngAlways = find.byKey(
            const Key('keep-awake-mode-whileWorking'),
          );
          await tester.ensureVisible(ngAlways);
          await tester.tap(ngAlways);
          await tester.pumpAndSettle();
          expect(
            KeepAwakePolicyStore(prefs).read(),
            KeepAwakeMode.whileWorking,
          );

          final rebindBtn = find.byKey(
            const Key('shortcut-rebind-commandPalette'),
          );
          await tester.ensureVisible(rebindBtn);
          await tester.tap(rebindBtn);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('chord-key-keyJ')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('chord-save-button')));
          await tester.pumpAndSettle();
          expect(store.chordFor(ShortcutAction.commandPalette).keyName, 'keyJ');

          await unmountNextGen(tester, gateway);
        },
        // The shortcuts card only exists where the bindings fire.
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'narrow NextGen (<480 px) places App command palette in More chat tools and routes cold-start/install deep links safely without sending',
        (tester) async {
          final previousOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          addTearDown(() => HttpOverrides.global = previousOverrides);

          final fixture = (await tester.runAsync(_ShellGatewayFixture.start))!;
          addTearDown(fixture.close);

          // Queue cold-start session deep link BEFORE mounting NgMainPage.
          HermesDeepLinkService.shared.handleRawLink(
            'hermes://session/s-alpha?prefill=Prefill+NextGen',
          );

          final gateway = await pumpNextGenShell(
            tester,
            fixture,
            const Size(390, 844),
          );

          // Session opened, composer prefilled, ZERO prompt submissions sent.
          expect(find.text('Alpha Investigation'), findsOneWidget);
          final composer = tester.widget<TextField>(
            find.byKey(const Key('ng-composer-field')),
          );
          expect(composer.controller?.text, 'Prefill NextGen');
          expect(fixture.promptSubmissions, 0);
          expect(tester.takeException(), isNull);

          // A second link for the open chat appends after the unsent draft
          // the user typed; it never replaces it or sends.
          await tester.enterText(
            find.byKey(const Key('ng-composer-field')),
            'My unsent draft',
          );
          await tester.pump();
          HermesDeepLinkService.shared.handleRawLink(
            'hermes://session/s-alpha?prefill=From+the+link',
          );
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(
            tester
                .widget<TextField>(find.byKey(const Key('ng-composer-field')))
                .controller
                ?.text,
            'My unsent draft\n\nFrom the link',
          );
          expect(fixture.promptSubmissions, 0);

          // On <480 px, App command palette is inside 'More chat tools', never overflowing.
          if (find
              .byKey(const ValueKey('app-command-palette-button'))
              .evaluate()
              .isNotEmpty) {
            await tester.tap(
              find.byKey(const ValueKey('app-command-palette-button')),
            );
          } else {
            await tester.tap(find.byTooltip('More chat tools'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('App command palette'), findsOneWidget);
            await tester.tap(find.text('App command palette'));
          }
          await tester.pumpAndSettle();

          expect(find.byType(CommandPalette), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();

          // Unknown session id in NextGen shows toast and does not create a blank chat.
          HermesDeepLinkService.shared.handleRawLink(
            'hermes://session/missing-ng-99?prefill=no',
          );
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(
            find.textContaining('Chat not found in the list'),
            findsOneWidget,
          );
          expect(fixture.promptSubmissions, 0);

          // Install deep link opens NgCapabilitiesPage for review without any mutation request.
          fixture.mutationPaths.clear();
          HermesDeepLinkService.shared.handleRawLink(
            'hermes://plugin/install?catalog=kanban',
          );
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(find.byType(NgCapabilitiesPage), findsOneWidget);
          expect(fixture.mutationPaths, isEmpty);

          await unmountNextGen(tester, gateway);
        },
      );
    },
  );

  group(
    'Keep-awake: opt-in policy + active-turn power channel in both Classic and NextGen',
    () {
      testWidgets(
        'HermesApp keeps power channel off by default, toggles on active turns in whileWorking, and releases on dispose',
        (tester) async {
          final powerCalls = <Map<String, Object?>>[];
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(MethodChannelKeepAwakeAdapter.channel, (
                call,
              ) async {
                if (call.method == 'isSupported') return true;
                if (call.method == 'setAwake') {
                  final args = Map<String, Object?>.from(call.arguments as Map);
                  powerCalls.add(args);
                }
                return null;
              });
          addTearDown(
            () => TestDefaultBinaryMessengerBinding
                .instance
                .defaultBinaryMessenger
                .setMockMethodCallHandler(
                  MethodChannelKeepAwakeAdapter.channel,
                  null,
                ),
          );

          final prefs = await SharedPreferences.getInstance();
          final manager = ConnectionManager(prefs);

          await tester.pumpWidget(HermesApp(connManager: manager));
          await tester.pumpAndSettle();

          // Default is off: turning nextGenTurnActive on/off emits zero setAwake calls.
          nextGenTurnActive.value = true;
          await tester.pump();
          nextGenTurnActive.value = false;
          await tester.pump();
          expect(powerCalls, isEmpty);

          // Open SettingsScreen and select 'While working'.
          unawaited(
            Navigator.of(tester.element(find.byType(NextGenHome))).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(
                  connection: SavedConnection(
                    id: 'ka-classic',
                    label: 'Offline',
                    host: 'offline.test',
                    port: 8642,
                    apiKey: 'fixture',
                  ),
                  dashboardClient: DashboardClient(
                    host: 'offline.test',
                    port: 9119,
                    httpClient: MockClient(
                      (_) async => http.Response('offline', 503),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final scroll = find
              .descendant(
                of: find.byType(SettingsScreen),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          final whileWorkingChip = find.byKey(
            const Key('keep-awake-mode-whileWorking'),
          );
          await openSettingsCategory(tester, 'device');
          await tester.scrollUntilVisible(
            whileWorkingChip,
            100,
            scrollable: scroll,
            maxScrolls: 150,
          );
          await tester.ensureVisible(whileWorkingChip);
          await tester.pumpAndSettle();
          // Supported runner hides the unsupported-runner capability note.
          expect(
            find.byKey(const Key('keep-awake-capability-note')),
            findsNothing,
          );
          await tester.tap(whileWorkingChip);
          await tester.pumpAndSettle();
          expect(powerCalls, isEmpty, reason: 'idle whileWorking stays off');

          // Active turn engages keep-awake; finishing releases it.
          nextGenTurnActive.value = true;
          await tester.pump();
          expect(powerCalls.last['enabled'], isTrue);

          nextGenTurnActive.value = false;
          await tester.pump();
          expect(powerCalls.last['enabled'], isFalse);

          // Switch to 'Always' -> immediately awake; disposing HermesApp releases OS flag
          // while keeping 'always' persisted in SharedPreferences.
          final alwaysChip = find.byKey(const Key('keep-awake-mode-always'));
          await tester.ensureVisible(alwaysChip);
          await tester.tap(alwaysChip);
          await tester.pumpAndSettle();
          expect(powerCalls.last['enabled'], isTrue);

          await tester.pumpWidget(const SizedBox());
          await tester.pump();
          expect(powerCalls.last['enabled'], isFalse);
          expect(KeepAwakePolicyStore(prefs).read(), KeepAwakeMode.always);
        },
      );
    },
  );
}
