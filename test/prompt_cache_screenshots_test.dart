import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/prompt_cache_ui_preference.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

class _ConnectedGateway extends NextGenGateway {
  _ConnectedGateway(super.connection, DashboardClient dashboard)
    : super(dashboard: dashboard);

  final WsClient _socket = WsClient('http://demo.invalid:8642');

  @override
  WsClient? get socket => _socket;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _socket;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => const {};
}

const _captureFont = 'Roboto';
const _captureKey = ValueKey('cache-ui-capture');
const _artifactDirEnvKey = 'HERMES_CACHE_UI_ARTIFACT_DIR';

class _ArtifactOutputScope {
  _ArtifactOutputScope({required this.directory, required this.ownedTemp});

  final Directory directory;
  final bool ownedTemp;

  static _ArtifactOutputScope resolve({
    Map<String, String>? environment,
    Directory? systemTemp,
  }) {
    final env = environment ?? Platform.environment;
    final override = env[_artifactDirEnvKey]?.trim();
    if (override != null && override.isNotEmpty) {
      return _ArtifactOutputScope(
        directory: Directory(override),
        ownedTemp: false,
      );
    }
    final root = systemTemp ?? Directory.systemTemp;
    return _ArtifactOutputScope(
      directory: root.createTempSync('hermes_prompt_cache_ui_'),
      ownedTemp: true,
    );
  }

  Future<void> dispose() async {
    if (ownedTemp && await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}

InlineSpan _readableSpan(InlineSpan span) {
  if (span is! TextSpan) return span;
  return TextSpan(
    text: span.text,
    style: (span.style ?? const TextStyle()).copyWith(
      fontFamily: span.style?.fontFamily ?? _captureFont,
    ),
    children: span.children?.map(_readableSpan).toList(),
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

Future<void> _loadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final root =
        Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
    for (final font in {
      'Roboto': '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      'MaterialIcons':
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'Geist': 'assets/fonts/geist/Geist-Regular.ttf',
    }.entries) {
      final file = File(font.value);
      if (await file.exists()) {
        await (FontLoader(font.key)..addFont(
              Future.value(ByteData.sublistView(await file.readAsBytes())),
            ))
            .load();
      }
    }
  });
}

Future<void> _captureBoundary(
  WidgetTester tester,
  Key key,
  Directory outDir,
  String filename,
) async {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    paragraph.text = _readableSpan(paragraph.text);
  }
  await tester.pump();
  expect(tester.takeException(), isNull);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    await outDir.create(recursive: true);
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(bytes, isNotNull);
      final png = bytes!.buffer.asUint8List();
      expect(png.length, greaterThan(8));
      expect(png.sublist(0, 8), const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      final file = File('${outDir.path}${Platform.pathSeparator}$filename');
      await file.writeAsBytes(png);
      expect(await file.exists(), isTrue);
    } finally {
      image.dispose();
    }
  });
}

Future<void> _captureChatFooter({
  required WidgetTester tester,
  required Size size,
  required Brightness brightness,
  required bool warm,
  required Directory outDir,
  required String filename,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final prefs = await SharedPreferences.getInstance();
  final connection = SavedConnection(
    id: 'screenshot-chat',
    label: 'Workspace',
    host: 'demo.invalid',
    port: 8642,
    apiKey: '',
    dashboardProxied: true,
    singleLogin: true,
    signInMethod: 'none',
  );
  final gateway = _ConnectedGateway(
    connection,
    DashboardClient(
      host: 'demo.invalid',
      port: 8642,
      httpClient: MockClient((_) async => http.Response('{}', 503)),
    ),
  );
  final chat = NgChatController(gateway, sessionId: 'demo-chat-$filename')
    ..runtimeId = 'rt-demo-$filename'
    ..model = 'claude-sonnet-4-6'
    ..reasoningEffort = 'medium'
    ..items.addAll([
      NgUserItem('u1', 'Summarize the prompt cache UI changes.'),
      NgAssistantItem('a1')
        ..text =
            'Moved the cache status row above the context meter with animated flame and snowflake icons and added live Settings toggles.',
    ]);

  addTearDown(() {
    chat.dispose();
    gateway.dispose();
  });

  await _loadFonts(tester);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(brightness, NextGenLook.instance),
      builder: (context, child) => NgLocalizationScope(child: child!),
      home: NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: [connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: RepaintBoundary(
          key: _captureKey,
          child: Scaffold(
            body: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump();
  final nowSec = DateTime.now().millisecondsSinceEpoch / 1000.0;
  gateway.debugEmit(
    StreamEvent(
      type: 'session.usage',
      sessionId: 'rt-demo-$filename',
      data: {
        'usage': {
          'calls': 3,
          'context_used': 48000,
          'context_max': 100000,
          'context_percent': 48,
          'avg_tps': 42.6,
          'cache_warm_until': warm ? nowSec + 272 : nowSec - 30,
        },
      },
    ),
  );
  await tester.pump(const Duration(milliseconds: 350));
  expect(
    find.byKey(const ValueKey('composer-prompt-cache-status')),
    findsOneWidget,
  );
  await _captureBoundary(tester, _captureKey, outDir, filename);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ArtifactOutputScope outputScope;

  setUpAll(() {
    outputScope = _ArtifactOutputScope.resolve();
  });

  tearDownAll(() async {
    await outputScope.dispose();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsFixture.platforms();
    promptCacheStatusEnabled.value = true;
    promptCacheAnimationEnabled.value = true;
  });

  tearDown(() {
    promptCacheStatusEnabled.value = true;
    promptCacheAnimationEnabled.value = true;
  });

  test(
    'artifact output defaults to owned temp dir and preserves explicit override',
    () async {
      final tempRoot = Directory.systemTemp.createTempSync(
        'hermes_prompt_cache_scope_test_',
      );
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final defaultScope = _ArtifactOutputScope.resolve(
        environment: const {},
        systemTemp: tempRoot,
      );
      expect(defaultScope.ownedTemp, isTrue);
      expect(defaultScope.directory.existsSync(), isTrue);
      expect(defaultScope.directory.parent.path, tempRoot.path);
      await defaultScope.dispose();
      expect(defaultScope.directory.existsSync(), isFalse);

      final blankOverrideScope = _ArtifactOutputScope.resolve(
        environment: const {_artifactDirEnvKey: '   '},
        systemTemp: tempRoot,
      );
      expect(blankOverrideScope.ownedTemp, isTrue);
      expect(blankOverrideScope.directory.parent.path, tempRoot.path);
      await blankOverrideScope.dispose();
      expect(blankOverrideScope.directory.existsSync(), isFalse);

      final explicitDir = Directory(
        '${tempRoot.path}${Platform.pathSeparator}manual-capture',
      )..createSync();
      final sentinel = File(
        '${explicitDir.path}${Platform.pathSeparator}keep.txt',
      )..writeAsStringSync('keep');
      final overrideScope = _ArtifactOutputScope.resolve(
        environment: {_artifactDirEnvKey: ' ${explicitDir.path} '},
        systemTemp: tempRoot,
      );
      expect(overrideScope.ownedTemp, isFalse);
      expect(overrideScope.directory.path, explicitDir.path);
      await overrideScope.dispose();
      expect(explicitDir.existsSync(), isTrue);
      expect(sentinel.existsSync(), isTrue);
    },
  );

  testWidgets('captures mobile dark warm and cold chat footers', (
    tester,
  ) async {
    await _captureChatFooter(
      tester: tester,
      size: const Size(390, 844),
      brightness: Brightness.dark,
      warm: true,
      outDir: outputScope.directory,
      filename: 'mobile-dark-warm.png',
    );
    await _captureChatFooter(
      tester: tester,
      size: const Size(390, 844),
      brightness: Brightness.dark,
      warm: false,
      outDir: outputScope.directory,
      filename: 'mobile-dark-cold.png',
    );
  });

  testWidgets('captures desktop light warm and cold chat footers', (
    tester,
  ) async {
    await _captureChatFooter(
      tester: tester,
      size: const Size(1280, 800),
      brightness: Brightness.light,
      warm: true,
      outDir: outputScope.directory,
      filename: 'desktop-light-warm.png',
    );
    await _captureChatFooter(
      tester: tester,
      size: const Size(1280, 800),
      brightness: Brightness.light,
      warm: false,
      outDir: outputScope.directory,
      filename: 'desktop-light-cold.png',
    );
  });

  testWidgets('captures settings screen showing both cache controls', (
    tester,
  ) async {
    for (final spec in [
      (Brightness.dark, const Size(390, 844), 'settings-mobile-dark.png'),
      (Brightness.light, const Size(1280, 800), 'settings-desktop-light.png'),
    ]) {
      tester.view.physicalSize = spec.$2;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        NextGenPreferences.themeModeKey: spec.$1.name,
      });
      final prefs = await SharedPreferences.getInstance();
      NextGenPreferences.load(prefs);
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);

      await _loadFonts(tester);
      await tester.pumpWidget(
        fixture.app(brightness: spec.$1, category: SettingsCategory.chat),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-prompt-cache-status-switch')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-prompt-cache-animation-switch')),
        findsOneWidget,
      );
      await _captureBoundary(
        tester,
        settingsCaptureKey,
        outputScope.directory,
        spec.$3,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
