import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_share_intent_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/slash_catalog.dart';
import 'package:hermes_android/nextgen/data/slash_exec.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/released_temp_dir.dart';

const _fieldKey = ValueKey('ng-composer-field');

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Paths extends PathProviderPlatform {
  _Paths(this.dir);
  final Directory dir;

  @override
  Future<String?> getApplicationSupportPath() async => dir.path;

  @override
  Future<String?> getTemporaryPath() async => dir.path;
}

SavedConnection _connection() => SavedConnection(
  id: 'composer-bugs',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
  gatewayProfile: 'work',
);

class _Call {
  const _Call(this.method, this.params);
  final String method;
  final Map<String, dynamic> params;
}

typedef _Handler =
    FutureOr<Map<String, dynamic>> Function(Map<String, dynamic> params);

class _Gateway extends NextGenGateway {
  _Gateway(DashboardClient dashboard, {this.authority = true})
    : super(_connection(), dashboard: dashboard);

  final bool authority;
  final calls = <_Call>[];
  final handlers = <String, _Handler>{};
  WsClient current = WsClient('http://10.0.0.5:9119');

  @override
  bool get sessionAuthority => authority;

  @override
  WsClient? get socket => current;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => current;

  @override
  Future<Map<String, dynamic>> callGuarded(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    bool Function()? maySend,
  }) {
    if (maySend != null && !maySend()) {
      return Future.error(StateError('aborted by maySend'));
    }
    return call(method, params, timeout: timeout);
  }

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add(_Call(method, Map<String, dynamic>.of(params)));
    final handler = handlers[method];
    if (handler != null) return await handler(params);
    switch (method) {
      case 'commands.catalog':
        return {
          'pairs': [
            ['/help', 'Show help'],
            ['/steer', 'Guide the running turn'],
            ['/stop', 'Stop the running turn'],
            ['/queue', 'Queue a message'],
          ],
          'canon': const <String, Object>{},
        };
      case 'session.steer':
        return {'status': 'queued', 'text': params['text']};
      case 'session.interrupt':
        return {'status': 'interrupted'};
      case 'image.attach_bytes':
        return {
          'attached': true,
          'path': '/srv/cache/${params['filename']}',
          'mime': 'image/png',
        };
      case 'prompt.submit':
        return {
          'submission_id': params['submission_id'],
          'status': 'started',
          'execution_generation': 4,
        };
    }
    return const {};
  }

  List<_Call> of(String method) =>
      calls.where((c) => c.method == method).toList();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() predicate, {
  int maxTries = 60,
}) async {
  await tester.pump();
  for (var i = 0; i < maxTries && !predicate(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump();
  }
  await tester.pump();
}

String _composerText(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_fieldKey)).controller!.text;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late PathProviderPlatform oldPaths;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.wheelModelPickerKey: false,
    });
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
    root = await Directory.systemTemp.createTemp('composer-bugs-');
    oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(root);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/image_picker'),
          (_) async => null,
        );
  });

  tearDown(() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    PathProviderPlatform.instance = oldPaths;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/image_picker'),
          null,
        );
    await deleteTempDirWhenReleased(root);
  });

  Future<({_Gateway gateway, NgChatController chat})> pumpChat(
    WidgetTester tester, {
    bool authority = true,
    bool running = true,
    int executionGeneration = 3,
    AndroidSharePayload? initialSharedPayload,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final httpClient = MockClient(
      (_) async => http.Response(
        jsonEncode({'messages': const <Object>[]}),
        200,
        headers: const {'content-type': 'application/json'},
      ),
    );
    final gateway = _Gateway(
      DashboardClient(host: '10.0.0.5', proxied: true, httpClient: httpClient),
      authority: authority,
    );
    final chat = NgChatController(gateway, sessionId: 'stored-1')
      ..runtimeId = 'rt-1'
      ..running = running;
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: Scaffold(
            body: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
              initialSharedPayload: initialSharedPayload,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    if (running) {
      gateway.debugEmit(
        StreamEvent(
          type: 'message.start',
          data: {'execution_generation': executionGeneration},
          sessionId: 'rt-1',
        ),
      );
      await tester.pump();
    }
    return (gateway: gateway, chat: chat);
  }

  group('Bug 1: /steer slash command while session is busy', () {
    test('steer is a local slash command and resolves before catalog loads', () {
      expect(kNgLocalSlashCommands, contains('steer'));
      final catalog = NgSlashCatalog();
      addTearDown(catalog.dispose);
      expect(catalog.resolve('steer'), isNotNull);
    });

    testWidgets(
      '/steer <message> while busy calls session.steer instead of slash.exec',
      (tester) async {
        final h = await pumpChat(tester, authority: true, running: true);
        h.gateway.handlers['slash.exec'] = (_) => throw JsonRpcError(
          'slash.exec',
          'session_busy',
          code: 4009,
          reason: 'session_busy',
        );
        h.gateway.handlers['command.dispatch'] = (_) => throw JsonRpcError(
          'command.dispatch',
          'not a quick/plugin/bundle/skill command: steer',
          code: 4018,
        );

        await tester.enterText(
          find.byKey(_fieldKey),
          '/steer seeing if I can steer with slash command',
        );
        await _settle(tester);
        await tester.tap(find.byTooltip('Send'));
        await _settle(tester);

        expect(h.gateway.of('slash.exec'), isEmpty);
        expect(h.gateway.of('command.dispatch'), isEmpty);
        expect(h.gateway.of('prompt.submit'), isEmpty);
        expect(h.gateway.of('session.steer'), hasLength(1));
        expect(h.gateway.of('session.steer').single.params, {
          'session_id': 'rt-1',
          'execution_generation': 3,
          'text': 'seeing if I can steer with slash command',
        });
        expect(_composerText(tester), isEmpty);
        expect(find.textContaining('session_busy'), findsNothing);
        expect(
          find.text("Hermes can't run this command here."),
          findsNothing,
        );
      },
    );

    testWidgets('/steer while idle reports nothing running and keeps draft', (
      tester,
    ) async {
      final h = await pumpChat(tester, authority: true, running: false);
      h.gateway.handlers['slash.exec'] = (_) => throw JsonRpcError(
        'slash.exec',
        'unsupported_command',
        code: 4001,
        reason: 'unsupported_command',
      );
      h.gateway.handlers['command.dispatch'] = (_) => throw JsonRpcError(
        'command.dispatch',
        'not a quick/plugin/bundle/skill command: steer',
        code: 4018,
      );

      await tester.enterText(find.byKey(_fieldKey), '/steer focus on tests');
      await _settle(tester);
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);

      expect(h.gateway.of('slash.exec'), isEmpty);
      expect(h.gateway.of('command.dispatch'), isEmpty);
      expect(h.gateway.of('session.steer'), isEmpty);
      expect(h.gateway.of('prompt.submit'), isEmpty);
      expect(find.text('Nothing is running.'), findsOneWidget);
      expect(_composerText(tester), '/steer focus on tests');
    });

    testWidgets('bare /steer while busy does not hit slash.exec and keeps draft', (
      tester,
    ) async {
      final h = await pumpChat(tester, authority: true, running: true);

      await tester.enterText(find.byKey(_fieldKey), '/steer');
      await _settle(tester);
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);

      expect(h.gateway.of('slash.exec'), isEmpty);
      expect(h.gateway.of('session.steer'), isEmpty);
      expect(
        find.textContaining('/steer <message>'),
        findsOneWidget,
      );
      expect(_composerText(tester), '/steer');
    });
  });

  group('Bug 2: attaching a screenshot to a queued message while busy', () {
    Future<File> writeScreenshot(WidgetTester tester, String name) async {
      final file = await tester.runAsync(() async {
        final f = File('${root.path}${Platform.pathSeparator}$name');
        await f.writeAsBytes(_pngBytes, flush: true);
        return f;
      });
      return file!;
    }

    testWidgets(
      'canonical busy session queues message + screenshot and uploads it on drain',
      (tester) async {
        final png = await writeScreenshot(tester, 'screenshot.png');
        final h = await pumpChat(
          tester,
          authority: true,
          running: true,
          initialSharedPayload: AndroidSharePayload(
            files: [
              AndroidSharedFile(
                path: png.path,
                name: 'screenshot.png',
                mediaType: 'image/png',
                byteLength: _pngBytes.length,
              ),
            ],
          ),
        );

        await _pumpUntil(
          tester,
          () => find.text('screenshot.png').evaluate().isNotEmpty,
        );

        await tester.enterText(find.byKey(_fieldKey), 'Check this screen');
        await _settle(tester);
        await tester.tap(find.byTooltip('Send'));
        await _settle(tester);

        // Steer cannot carry attachments, so only Queue and Stop and send show.
        expect(find.text('Hermes is still working'), findsOneWidget);
        expect(find.text('Steer'), findsNothing);
        expect(find.text('Queue'), findsOneWidget);

        await tester.tap(find.text('Queue'));
        await _settle(tester);

        // Never rejected with the text-only gateway queue toast.
        expect(
          find.text(
            'The gateway queue needs an attached chat and a text-only prompt.',
          ),
          findsNothing,
        );
        expect(_composerText(tester), isEmpty);
        expect(h.chat.queued, hasLength(1));
        expect(h.chat.queued.single.text, 'Check this screen');
        expect(
          find.textContaining('Check this screen · screenshot.png'),
          findsOneWidget,
        );
        expect(h.gateway.of('prompt.submit'), isEmpty);

        // Turn completes: queued message uploads screenshot and submits prompt.
        h.gateway.debugEmit(
          StreamEvent(
            type: 'message.complete',
            data: const {},
            sessionId: 'rt-1',
          ),
        );
        await _pumpUntil(
          tester,
          () => h.gateway.of('prompt.submit').isNotEmpty,
        );

        expect(h.gateway.of('image.attach_bytes'), hasLength(1));
        expect(
          h.gateway.of('image.attach_bytes').single.params['filename'],
          'screenshot.png',
        );
        final submit = h.gateway.of('prompt.submit').single.params;
        expect(submit['text'], 'Check this screen');
        expect(submit['attachments'], [
          {'path': '/srv/cache/screenshot.png', 'mime': 'image/png'},
        ]);
        expect(h.chat.queued, isEmpty);
      },
    );

    testWidgets(
      'screenshot-only message while busy shows Send (not Stop) and queues cleanly',
      (tester) async {
        final png = await writeScreenshot(tester, 'only-shot.png');
        final h = await pumpChat(
          tester,
          authority: true,
          running: true,
          initialSharedPayload: AndroidSharePayload(
            files: [
              AndroidSharedFile(
                path: png.path,
                name: 'only-shot.png',
                mediaType: 'image/png',
                byteLength: _pngBytes.length,
              ),
            ],
          ),
        );

        await _pumpUntil(
          tester,
          () => find.text('only-shot.png').evaluate().isNotEmpty,
        );

        expect(find.byTooltip('Send'), findsOneWidget);
        expect(find.byTooltip('Stop'), findsNothing);

        await tester.tap(find.byTooltip('Send'));
        await _settle(tester);

        expect(find.text('Queue'), findsOneWidget);
        await tester.tap(find.text('Queue'));
        await _settle(tester);

        expect(h.chat.queued, hasLength(1));
        expect(h.chat.queued.single.text, isEmpty);
        expect(find.text('only-shot.png'), findsOneWidget);

        h.gateway.debugEmit(
          StreamEvent(
            type: 'message.complete',
            data: const {},
            sessionId: 'rt-1',
          ),
        );
        await _pumpUntil(
          tester,
          () => h.gateway.of('prompt.submit').isNotEmpty,
        );

        expect(h.gateway.of('image.attach_bytes'), hasLength(1));
        final submit = h.gateway.of('prompt.submit').single.params;
        expect(submit['text'], '');
        expect(submit['attachments'], [
          {'path': '/srv/cache/only-shot.png', 'mime': 'image/png'},
        ]);
      },
    );

    testWidgets(
      'editing a queued message preserves its screenshot and unqueueing cleans its cache',
      (tester) async {
        final png = await writeScreenshot(tester, 'edit-shot.png');
        final h = await pumpChat(
          tester,
          authority: true,
          running: true,
          initialSharedPayload: AndroidSharePayload(
            files: [
              AndroidSharedFile(
                path: png.path,
                name: 'edit-shot.png',
                mediaType: 'image/png',
                byteLength: _pngBytes.length,
              ),
            ],
          ),
        );

        await _pumpUntil(
          tester,
          () => find.text('edit-shot.png').evaluate().isNotEmpty,
        );

        await tester.enterText(find.byKey(_fieldKey), 'Original caption');
        await _settle(tester);
        await tester.tap(find.byTooltip('Send'));
        await _settle(tester);
        await tester.tap(find.text('Queue'));
        await _settle(tester);

        final queuedRow = h.chat.queued.single;
        h.chat.editLocalQueue(queuedRow, 'Updated caption');
        await _settle(tester);
        expect(h.chat.queued.single.text, 'Updated caption');
        expect(
          find.textContaining('Updated caption · edit-shot.png'),
          findsOneWidget,
        );

        // Drain after edit must still upload and submit the screenshot.
        h.gateway.debugEmit(
          StreamEvent(
            type: 'message.complete',
            data: const {},
            sessionId: 'rt-1',
          ),
        );
        await _pumpUntil(
          tester,
          () => h.gateway.of('prompt.submit').isNotEmpty,
        );
        expect(h.gateway.of('image.attach_bytes'), hasLength(1));
        final submit = h.gateway.of('prompt.submit').single.params;
        expect(submit['text'], 'Updated caption');
        expect(submit['attachments'], [
          {'path': '/srv/cache/edit-shot.png', 'mime': 'image/png'},
        ]);
      },
    );

    testWidgets('unqueueing a queued screenshot cleans up its cached file', (
      tester,
    ) async {
      final png = await writeScreenshot(tester, 'drop-shot.png');
      final h = await pumpChat(
        tester,
        authority: true,
        running: true,
        initialSharedPayload: AndroidSharePayload(
          files: [
            AndroidSharedFile(
              path: png.path,
              name: 'drop-shot.png',
              mediaType: 'image/png',
              byteLength: _pngBytes.length,
            ),
          ],
        ),
      );

      await _pumpUntil(
        tester,
        () => find.text('drop-shot.png').evaluate().isNotEmpty,
      );
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);
      await tester.tap(find.text('Queue'));
      await _settle(tester);

      final cachedFile = File(h.chat.queued.single.attachments.single.cachedPath);
      expect(cachedFile.existsSync(), isTrue);

      h.chat.unqueue(h.chat.queued.single);
      await _pumpUntil(tester, () => !cachedFile.existsSync());
      expect(h.chat.queued, isEmpty);
      expect(cachedFile.existsSync(), isFalse);
    });

    testWidgets(
      'Stop and send with a screenshot interrupts and sends the screenshot next',
      (tester) async {
        final png = await writeScreenshot(tester, 'stop-shot.png');
        final h = await pumpChat(
          tester,
          authority: true,
          running: true,
          initialSharedPayload: AndroidSharePayload(
            files: [
              AndroidSharedFile(
                path: png.path,
                name: 'stop-shot.png',
                mediaType: 'image/png',
                byteLength: _pngBytes.length,
              ),
            ],
          ),
        );

        await _pumpUntil(
          tester,
          () => find.text('stop-shot.png').evaluate().isNotEmpty,
        );
        await tester.enterText(find.byKey(_fieldKey), 'Switch to this');
        await _settle(tester);
        await tester.tap(find.byTooltip('Send'));
        await tester.pump(const Duration(milliseconds: 300));
        await _settle(tester);
        await tester.tap(find.text('Stop and send'));
        await _settle(tester);

        expect(h.gateway.of('session.interrupt'), hasLength(1));
        expect(h.chat.queued, hasLength(1));

        h.gateway.debugEmit(
          StreamEvent(
            type: 'message.complete',
            data: const {},
            sessionId: 'rt-1',
          ),
        );
        await _pumpUntil(
          tester,
          () => h.gateway.of('prompt.submit').isNotEmpty,
        );

        expect(h.gateway.of('image.attach_bytes'), hasLength(1));
        final submit = h.gateway.of('prompt.submit').single.params;
        expect(submit['text'], 'Switch to this');
        expect(submit['attachments'], [
          {'path': '/srv/cache/stop-shot.png', 'mime': 'image/png'},
        ]);
      },
    );
  });
}
