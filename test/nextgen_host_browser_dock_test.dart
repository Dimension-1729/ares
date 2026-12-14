// The Host browser bar above the composer: shown while Hermes uses the browser
// on its own computer, when the setting is on and the server can show it.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/host_browser_page.dart';
import 'package:hermes_android/nextgen/ui/session_dock.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway extends NextGenGateway {
  _Gateway()
    : super(
        SavedConnection(
          id: 'host-browser-dock',
          label: 'Test',
          host: 'fixture.invalid',
          port: 9119,
          apiKey: '',
          desktopGatewayUrl: 'http://fixture.invalid:9119',
          singleLogin: true,
          signInMethod: 'none',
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

class _Host implements HostBrowserSource {
  int statusCalls = 0;

  @override
  Future<HostBrowserStatus> status() async {
    statusCalls++;
    return const HostBrowserStatus(
      installed: true,
      configured: true,
      reachable: true,
    );
  }

  @override
  Future<List<HostBrowserTab>> tabs() async => const [
    HostBrowserTab(
      id: 'tab-a',
      owner: 'o',
      url: 'https://example.com/',
      title: 'Example Domain',
    ),
  ];

  @override
  Future<HostBrowserFrame?> frame(
    HostBrowserTab tab, {
    String? etag,
    required int width,
  }) async => etag == '"v1"'
      ? null
      : HostBrowserFrame(
          bytes: Uint8List.fromList(
            img.encodePng(img.Image(width: 8, height: 4)),
          ),
          etag: '"v1"',
          width: 1280,
          height: 640,
        );

  @override
  Future<void> input(HostBrowserTab tab, HostBrowserInput input) async {}
}

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  builder: (_, child) => NgLocalizationScope(child: child!),
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

StreamEvent _tool(String name, {String id = 't1', String context = ''}) =>
    StreamEvent(
      type: 'tool.start',
      sessionId: 'rt',
      data: {'tool_id': id, 'name': name, 'context': context},
    );

void main() {
  late _Gateway gateway;
  late NgChatController chat;
  late int probes;

  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    nextGenHostBrowserInChat.value = true;
    probes = 0;
    gateway = _Gateway()
      ..debugHostBrowserProbe = () async {
        probes++;
        return true;
      };
    chat = NgChatController(gateway, sessionId: 'stored')..runtimeId = 'rt';
  });

  tearDown(() {
    chat.dispose();
    gateway.dispose();
    nextGenHostBrowserInChat.value = true;
  });

  test(
    'a host browser tool shows the bar once the server can show it',
    () async {
      expect(chat.showsHostBrowserBar, isFalse);
      gateway.debugEmit(_tool('browser_navigate', context: 'example.com'));
      // Asked, not yet answered: no bar on a guess.
      expect(chat.showsHostBrowserBar, isFalse);
      await settle();
      expect(probes, 1);
      expect(chat.hostBrowserUse, 'example.com');
      expect(chat.showsHostBrowserBar, isTrue);

      // A later tool updates the line and does not ask the server again.
      gateway.debugEmit(_tool('browser_click', id: 't2', context: 'Sign in'));
      await settle();
      expect(probes, 1);
      expect(chat.hostBrowserUse, 'Sign in');
    },
  );

  test('other tools, and the other browsers, never show it', () async {
    for (final name in ['terminal', 'browser_exec', 'browser_vault']) {
      gateway.debugEmit(_tool(name, id: name));
    }
    await settle();
    expect(probes, 0);
    expect(chat.hostBrowserUse, isNull);
    expect(chat.showsHostBrowserBar, isFalse);
  });

  test('the setting off hides it and asks the server nothing', () async {
    nextGenHostBrowserInChat.value = false;
    gateway.debugEmit(_tool('browser_snapshot'));
    await settle();
    expect(probes, 0);
    expect(chat.showsHostBrowserBar, isFalse);

    // Switched on mid-turn: the next browser step brings the bar.
    nextGenHostBrowserInChat.value = true;
    gateway.debugEmit(_tool('browser_click', id: 't2'));
    await settle();
    expect(probes, 1);
    expect(chat.showsHostBrowserBar, isTrue);
  });

  test(
    'a server that cannot show its browser is asked once a minute',
    () async {
      gateway.debugHostBrowserProbe = () async {
        probes++;
        return false;
      };
      gateway.debugEmit(_tool('browser_navigate'));
      await settle();
      gateway.debugEmit(_tool('browser_click', id: 't2'));
      await settle();
      expect(probes, 1);
      expect(chat.showsHostBrowserBar, isFalse);
    },
  );

  test('a failing check is a no, never an error', () async {
    gateway.debugHostBrowserProbe = () async => throw StateError('offline');
    gateway.debugEmit(_tool('browser_navigate'));
    await settle();
    expect(gateway.hostBrowserAvailable, isFalse);
    expect(chat.showsHostBrowserBar, isFalse);
  });

  test('the next turn starts without the bar', () async {
    gateway.debugEmit(_tool('browser_navigate'));
    await settle();
    expect(chat.showsHostBrowserBar, isTrue);
    gateway.debugEmit(
      StreamEvent(type: 'message.complete', sessionId: 'rt', data: const {}),
    );
    await settle();
    // Still there after the turn, so the result can be looked at.
    expect(chat.showsHostBrowserBar, isTrue);
    gateway.debugEmit(
      StreamEvent(type: 'message.start', sessionId: 'rt', data: const {}),
    );
    await settle();
    expect(chat.showsHostBrowserBar, isFalse);
  });

  testWidgets('the dock row shows the last step and opens on tap', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _app(
        NgDock(
          hostBrowser: 'example.com',
          onOpenHostBrowser: () => opened++,
          onOpenControl: () {},
          onStopSubagent: (_) async {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('ng-dock')), findsOneWidget);
    expect(find.text('Host browser'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ng-dock-host-browser')));
    expect(opened, 1);

    // No step text: a plain line instead of an empty one.
    await tester.pumpWidget(
      _app(
        NgDock(
          hostBrowser: '',
          onOpenControl: () {},
          onStopSubagent: (_) async {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Hermes is using its browser'), findsOneWidget);

    // Nothing to show: no dock at all.
    await tester.pumpWidget(
      _app(NgDock(onOpenControl: () {}, onStopSubagent: (_) async {})),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('ng-dock')), findsNothing);
  });

  for (final locale in const [Locale('en'), Locale('de'), Locale('ar')]) {
    testWidgets('the row fits a 320 px phone at 2x text in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: NgLocalizationScope(child: child!),
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: NgDock(
                hostBrowser: 'Opening a very long page title that cannot fit',
                onOpenControl: () {},
                onStopSubagent: (_) async {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('ng-dock-host-browser')),
        findsOneWidget,
      );
    });
  }

  testWidgets('the sheet slides the live view up and stops reading on close', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final host = _Host();
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showNgHostBrowserSheet(context, source: host),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(const ValueKey('host-browser-sheet')), findsOneWidget);
    expect(find.text('Example Domain'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-browser-frame')), findsOneWidget);
    expect(tester.takeException(), isNull);

    Navigator.of(
      tester.element(find.byKey(const ValueKey('host-browser-sheet'))),
    ).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final calls = host.statusCalls;
    await tester.pump(const Duration(seconds: 10));
    expect(find.byKey(const ValueKey('host-browser-sheet')), findsNothing);
    expect(host.statusCalls, calls);
  });

  test('every new string exists in every language', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final text in [
        l.ng_host_browser_chat_setting_title,
        l.ng_host_browser_chat_setting_subtitle,
        l.ng_host_browser_dock_open,
        l.ng_host_browser_dock_using,
      ]) {
        expect(text.trim(), isNotEmpty, reason: '$locale');
      }
    }
  });
}
