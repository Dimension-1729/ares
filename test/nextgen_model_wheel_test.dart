import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/model_sheet.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/provider_logos.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/model_options_openapi.dart';

SavedConnection _connection() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
);

const _longProviderName = 'Claude Subscription DirectSDK (Experimental)';
const _longModel = 'claude-sonnet-4-5-with-a-very-long-model-name-for-wrapping';

const _extraModels = ['claude-opus-4-1', 'claude-sonnet-4', 'claude-haiku-3-5'];

List<Map<String, Object>> _providerRows(
  int count, {
  bool longNames = false,
  bool manyModels = false,
  bool pathModels = false,
}) => [
  if (pathModels)
    {
      'slug': 'google',
      'name': 'Google',
      'models': [
        'models/gemini-omni-flash-preview',
        'models/gemini-3.5-flash',
        'models/gemini-3.5-flash-lite-preview',
        'models/gemini-1.2-flash',
        'models/gemini-1.1-flash',
      ],
      'is_current': true,
      'authenticated': true,
    },
  {
    'slug': 'anthropic',
    'name': longNames ? _longProviderName : 'Anthropic',
    'models': [
      if (longNames) _longModel,
      'claude-sonnet-4-5',
      'claude-opus-4-5',
      'claude-haiku-4-5',
      if (manyModels) ..._extraModels,
    ],
    'is_current': true,
    'authenticated': true,
  },
  {
    'slug': 'openai',
    'name': 'OpenAI',
    'models': ['gpt-5.2', 'gpt-5.2-codex'],
    'is_current': true,
    'authenticated': true,
  },
  {
    'slug': 'nous',
    'name': 'Nous Portal',
    'models': ['hermes-4-405b'],
    'is_current': true,
    'authenticated': true,
  },
  for (var i = 3; i < count; i++)
    {
      'slug': 'custom-$i',
      'name': 'Custom $i',
      'models': ['model-$i'],
      'is_current': true,
      'authenticated': true,
    },
];

MockClient _client(
  int count, {
  bool longNames = false,
  bool manyModels = false,
  bool pathModels = false,
}) => MockClient((request) async {
  if (request.url.path.endsWith('/model/options')) {
    return http.Response(
      jsonEncode({
        'providers': _providerRows(
          count,
          longNames: longNames,
          manyModels: manyModels,
          pathModels: pathModels,
        ),
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  if (request.url.path.endsWith('/openapi.json')) {
    return http.Response(currentDashboardOpenApi, 200);
  }
  return http.Response(
    '{}',
    200,
    headers: {'content-type': 'application/json'},
  );
});

Widget _app({
  required NgChatController chat,
  required NextGenGateway gateway,
  required ConnectionManager connections,
  Widget? home,
  Brightness brightness = Brightness.dark,
  Locale? locale,
  double? textScale,
}) => RepaintBoundary(
  key: const ValueKey('wheel-preview-root'),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nextGenTheme(brightness, NextGenLook.instance).copyWith(
      chipTheme: nextGenTheme(brightness, NextGenLook.instance).chipTheme
          .copyWith(
            labelStyle: NgType.label.copyWith(
              fontFamilyFallback: const ['AresTestArabic'],
            ),
            secondaryLabelStyle: NgType.label.copyWith(
              fontFamilyFallback: const ['AresTestArabic'],
            ),
          ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: nextGenTheme(brightness, NextGenLook.instance)
            .outlinedButtonTheme
            .style
            ?.copyWith(
              textStyle: WidgetStatePropertyAll(
                NgType.label.copyWith(
                  fontFamilyFallback: const ['AresTestArabic'],
                ),
              ),
            ),
      ),
      textTheme: nextGenTheme(
        brightness,
        NextGenLook.instance,
      ).textTheme.apply(fontFamilyFallback: const ['AresTestArabic']),
    ),
    locale: locale,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: textScale == null
            ? MediaQuery.textScalerOf(context)
            : TextScaler.linear(textScale),
      ),
      child: NgLocalizationScope(child: child!),
    ),
    home: NgScope(
      connManager: connections,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child:
          home ??
          Scaffold(
            body: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
            ),
          ),
    ),
  ),
);

Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final root = Platform.environment['ARES_WHEEL_PREVIEW'];
  if (root == null || root.isEmpty) return;
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('wheel-preview-root')),
    );
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final file = File('$root/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes.buffer.asUint8List());
  });
}

Future<({NgChatController chat, NextGenGateway gateway, MockClient client})>
_openWheel(
  WidgetTester tester, {
  int providers = 3,
  bool longNames = false,
  bool manyModels = false,
  bool pathModels = false,
  Brightness brightness = Brightness.dark,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);
  addTearDown(tester.view.reset);
  final client = _client(
    providers,
    longNames: longNames,
    manyModels: manyModels,
    pathModels: pathModels,
  );
  final dashboard = DashboardClient(
    host: '10.0.0.5',
    proxied: true,
    httpClient: client,
  );
  final gateway = NextGenGateway(_connection(), dashboard: dashboard);
  final prefs = await SharedPreferences.getInstance();
  final chat = NgChatController(gateway);
  await tester.pumpWidget(
    _app(
      chat: chat,
      gateway: gateway,
      connections: ConnectionManager(prefs),
      brightness: brightness,
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
  await _frames(tester);
  expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
  return (chat: chat, gateway: gateway, client: client);
}

Future<void> _dispose(
  WidgetTester tester,
  ({NgChatController chat, NextGenGateway gateway, MockClient client}) opened,
) async {
  await tester.pumpWidget(const SizedBox());
  opened.chat.dispose();
  opened.gateway.dispose();
  opened.client.close();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final fonts = FontLoader('Geist')
      ..addFont(
        Future.value(
          File(
            'assets/fonts/geist/Geist-Regular.ttf',
          ).readAsBytesSync().buffer.asByteData(),
        ),
      )
      ..addFont(
        Future.value(
          File(
            'assets/fonts/geist/Geist-Medium.ttf',
          ).readAsBytesSync().buffer.asByteData(),
        ),
      )
      ..addFont(
        Future.value(
          File(
            'assets/fonts/geist/Geist-SemiBold.ttf',
          ).readAsBytesSync().buffer.asByteData(),
        ),
      );
    await fonts.load();
    // Widget-test engines do not inherit the OS font fallback list. Load a
    // real Arabic face for the RTL proof instead of accepting tofu glyphs.
    final arabicFontPath = Platform.environment['ARES_ARABIC_FONT'];
    if (arabicFontPath != null) {
      final arabicFont = File(arabicFontPath);
      final bytes = arabicFont.readAsBytesSync().buffer.asByteData();
      await (FontLoader('AresTestArabic')..addFont(Future.value(bytes))).load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  test(
    'provider logos resolve catalog and model aliases to bundled assets',
    () {
      final aliases = {
        'anthropic': 'claude-sonnet-4-5',
        'openai': 'gpt-5.2-codex',
        'xai': 'grok-4',
        'google': 'gemini-3-pro',
        'moonshot': 'kimi-k2',
        'deepseek': 'deepseek-v3',
        'qwen': 'qwen3-max',
        'openrouter': 'auto',
        'nous': 'hermes-4',
        'copilot': 'gpt-5',
        'groq': 'llama-4',
        'mistral': 'mistral-large',
        'ollama': 'local',
        'meta': 'llama-4',
        'together': 'llama-4',
        'zhipu': 'glm-4.7',
        'minimax': 'minimax-m2',
        'perplexity': 'sonar',
        'cohere': 'command-a',
        'fireworks': 'firefunction-v2',
      };
      for (final entry in aliases.entries) {
        expect(providerLogoKey(entry.key, entry.value), entry.key);
        expect(
          File('assets/providers/${entry.key}.png').existsSync(),
          isTrue,
          reason: entry.key,
        );
      }
      expect(providerLogoKey('openai-codex'), 'openai');
      expect(providerLogoKey('cursor'), 'xai');
      expect(providerLogoKey('custom', 'claude-opus-4'), 'anthropic');
      expect(providerLogoKey('custom', 'gpt-5-mini'), 'openai');
      expect(providerLogoKey('custom', 'hermes-4'), 'nous');
    },
  );

  testWidgets('provider tap opens models, Back returns, model tap selects', (
    tester,
  ) async {
    final opened = await _openWheel(tester);
    await _capture(tester, 'providers');
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);
    await _capture(tester, 'models');
    expect(
      find.byKey(const ValueKey('ng-wheel-model-openai-gpt-5.2-codex')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ng-wheel-back')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-model-openai-gpt-5.2-codex')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(opened.chat.provider, 'openai');
    expect(opened.chat.model, 'gpt-5.2-codex');
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);
    expect(
      NextGenPreferences.recentModels(await SharedPreferences.getInstance()),
      contains('openai/gpt-5.2-codex'),
    );
    await _dispose(tester, opened);
  });

  testWidgets('a provider with five or more models shows five wedges', (
    tester,
  ) async {
    final opened = await _openWheel(tester, manyModels: true);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-anthropic')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    await _capture(tester, 'models-five');
    // Six models: the focused one, two either side, and one under the slot.
    for (final model in [
      'claude-sonnet-4-5',
      'claude-opus-4-5',
      'claude-haiku-4-5',
      'claude-sonnet-4',
      'claude-haiku-3-5',
    ]) {
      expect(
        find.byKey(ValueKey('ng-wheel-model-anthropic-$model')),
        findsOneWidget,
        reason: model,
      );
    }
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-opus-4-1')),
      findsNothing,
    );

    // The outermost wedge is a real target: tapping it selects that model.
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-haiku-4-5')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(opened.chat.model, 'claude-haiku-4-5');
    await _dispose(tester, opened);
  });

  testWidgets('a provider with fewer than five models keeps three wedges', (
    tester,
  ) async {
    final opened = await _openWheel(tester, longNames: true);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-anthropic')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    // Four models: three on show, the fourth waiting in the slot.
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-opus-4-5')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-sonnet-4-5')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-haiku-4-5')),
      findsOneWidget,
    );
    await _dispose(tester, opened);
  });

  testWidgets('wedges slide into the slot instead of vanishing mid-air', (
    tester,
  ) async {
    final opened = await _openWheel(tester, providers: 12);
    final stage = find.byKey(const ValueKey('ng-wheel-stage'));
    final gesture = await tester.startGesture(tester.getCenter(stage));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-25, 0));
    await tester.pump();
    await _capture(tester, 'providers-sliding');
    expect(tester.takeException(), isNull);
    await gesture.up();
    await _frames(tester, 30);
    await _dispose(tester, opened);
  });

  testWidgets('keys and slots paint cleanly in the light theme', (
    tester,
  ) async {
    NextGenLook.instance.themeMode = ThemeMode.light;
    final opened = await _openWheel(
      tester,
      providers: 12,
      manyModels: true,
      brightness: Brightness.light,
    );
    await _capture(tester, 'providers-light');
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-anthropic')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    await _capture(tester, 'models-five-light');
    expect(tester.takeException(), isNull);
    await _dispose(tester, opened);
  });

  testWidgets('current-model key turns the wheel back to the chat model', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    final client = _client(3, manyModels: true);
    final gateway = NextGenGateway(
      _connection(),
      dashboard: DashboardClient(
        host: '10.0.0.5',
        proxied: true,
        httpClient: client,
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    final chat = NgChatController(gateway)
      ..provider = 'anthropic'
      ..model = 'claude-opus-4-1';
    await tester.pumpWidget(
      _app(chat: chat, gateway: gateway, connections: ConnectionManager(prefs)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, 'composer');
    await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
    await _frames(tester);

    // Wander off to another provider's models, then tap the key.
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-opus-4-1')),
      findsNothing,
    );
    final current = find.byKey(const ValueKey('ng-wheel-current'));
    expect(
      find.descendant(of: current, matching: find.text('claude-opus-4-1')),
      findsOneWidget,
    );
    await tester.tap(current);
    await _frames(tester, 10);
    await _capture(tester, 'current-key');
    final semantics = tester.getSemantics(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-claude-opus-4-1')),
    );
    expect(semantics.flagsCollection.isSelected, ui.Tristate.isTrue);
    expect(chat.model, 'claude-opus-4-1');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    gateway.dispose();
    client.close();
  });

  testWidgets('search shows matching models as wedges with provider logos', (
    tester,
  ) async {
    final opened = await _openWheel(tester, manyModels: true);
    await tester.tap(find.byKey(const ValueKey('ng-wheel-search')));
    await _frames(tester, 5);
    final field = find.byKey(const ValueKey('ng-wheel-search-field'));
    expect(field, findsOneWidget);

    // No query yet: every model of every provider is on the wheel.
    expect(find.text('9 MODELS'), findsOneWidget);

    await tester.enterText(field, 'opus');
    await _frames(tester, 5);
    await _capture(tester, 'search');
    expect(find.text('2 MODELS'), findsOneWidget);
    final result = find.byKey(
      const ValueKey('ng-wheel-result-anthropic-claude-opus-4-5'),
    );
    expect(result, findsOneWidget);
    expect(
      find.byKey(const ValueKey('ng-wheel-result-anthropic-claude-opus-4-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('ng-wheel-result-openai-gpt-5.2')),
      findsNothing,
    );
    // Two results sit side by side: neither is repeated round the wheel.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('ng-wheel-stage')),
        matching: find.byType(NgProviderLogo),
      ),
      findsNWidgets(3),
      reason: 'one logo per result plus the hub',
    );
    // The wedge shows the provider's logo; its name is for screen readers.
    expect(
      find.descendant(of: result, matching: find.byType(NgProviderLogo)),
      findsOneWidget,
    );
    expect(tester.getSemantics(result).label, 'claude-opus-4-5, Anthropic');

    // Words match across model and provider, in any order.
    await tester.enterText(field, 'codex openai');
    await _frames(tester, 5);
    expect(find.text('1 MODELS'), findsOneWidget);
    await _capture(tester, 'search-one');

    await tester.enterText(field, 'no-such-model');
    await _frames(tester, 5);
    expect(find.byKey(const ValueKey('ng-wheel-no-results')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(field, 'gpt');
    await _frames(tester, 5);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-result-openai-gpt-5.2-codex')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(opened.chat.provider, 'openai');
    expect(opened.chat.model, 'gpt-5.2-codex');
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);
    await _dispose(tester, opened);
  });

  testWidgets('Back leaves search for providers before closing the picker', (
    tester,
  ) async {
    final opened = await _openWheel(tester, providers: 12, manyModels: true);
    await tester.tap(find.byKey(const ValueKey('ng-wheel-search')));
    await _frames(tester, 5);
    await _capture(tester, 'search-all');
    expect(find.byKey(const ValueKey('ng-wheel-search-field')), findsOneWidget);

    await tester.pageBack();
    await _frames(tester, 10);
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ng-wheel-search-field')), findsNothing);
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      findsOneWidget,
    );

    await tester.pageBack();
    await _frames(tester, 10);
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);
    await _dispose(tester, opened);
  });

  testWidgets('catalogue-path model IDs are labelled by their last segment', (
    tester,
  ) async {
    final opened = await _openWheel(tester, pathModels: true);
    await tester.tap(find.byKey(const ValueKey('ng-wheel-search')));
    await _frames(tester, 5);
    await tester.enterText(
      find.byKey(const ValueKey('ng-wheel-search-field')),
      'gemini',
    );
    await _frames(tester, 5);
    await _capture(tester, 'search-paths');
    // The hub names the focused model without its "models/" path, and the
    // full ID stays on the wedge for screen readers and selection.
    final hub = find.byKey(const ValueKey('ng-wheel-hub'));
    expect(
      find.descendant(of: hub, matching: find.textContaining('models/')),
      findsNothing,
    );
    expect(
      find.descendant(of: hub, matching: find.textContaining('omni Flash')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(
        const ValueKey('ng-wheel-result-google-models/gemini-3.5-flash'),
      ),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(opened.chat.model, 'models/gemini-3.5-flash');
    await _dispose(tester, opened);
  });

  testWidgets('rainbow flings through more than seven providers', (
    tester,
  ) async {
    final opened = await _openWheel(tester, providers: 12);
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-custom-11')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-custom-3')),
      findsNothing,
    );
    await tester.drag(
      find.byKey(const ValueKey('ng-wheel-stage')),
      const Offset(-900, 0),
    );
    await _frames(tester, 35);
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-custom-3')),
      findsOneWidget,
    );
    await _dispose(tester, opened);
  });

  testWidgets(
    'a fast right fling spins the wheel and never leaves the picker',
    (tester) async {
      final opened = await _openWheel(tester);
      await tester.tap(
        find.byKey(const ValueKey('ng-wheel-provider-openai')),
        warnIfMissed: false,
      );
      await _frames(tester, 30);
      expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);

      // Swipe-right-to-close was removed: the system Back gesture / chevron
      // is the only way out, so a hard fling must stay on the models level.
      final stage = find.byKey(const ValueKey('ng-wheel-stage'));
      await tester.fling(stage, const Offset(400, 0), 1200);
      await _frames(tester, 40);
      expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);

      await tester.fling(stage, const Offset(400, 0), 1200);
      await _frames(tester, 40);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
      await _dispose(tester, opened);
    },
  );

  testWidgets('system Back steps models to providers before closing', (
    tester,
  ) async {
    final opened = await _openWheel(tester);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);

    await tester.pageBack();
    await _frames(tester, 10);
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      findsOneWidget,
    );

    await tester.pageBack();
    await _frames(tester, 10);
    expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);
    await _dispose(tester, opened);
  });

  testWidgets('composer model button uses a very small provider logo', (
    tester,
  ) async {
    final opened = await _openWheel(tester);
    final logo = tester.widget<NgProviderLogo>(
      find.descendant(
        of: find.byKey(const ValueKey('ng-model-picker')),
        matching: find.byType(NgProviderLogo),
      ),
    );
    expect(logo.size, 12);
    await _dispose(tester, opened);
  });

  testWidgets('composer model button grows with a long current model name', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    final client = _client(3);
    final gateway = NextGenGateway(
      _connection(),
      dashboard: DashboardClient(
        host: '10.0.0.5',
        proxied: true,
        httpClient: client,
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    final chat = NgChatController(gateway)
      ..provider = 'anthropic'
      ..model = 'short';
    await tester.pumpWidget(
      _app(chat: chat, gateway: gateway, connections: ConnectionManager(prefs)),
    );
    await _frames(tester, 5);
    final picker = find.byKey(const ValueKey('ng-model-picker'));
    final shortWidth = tester.getSize(picker).width;
    chat.model = _longModel;
    chat.notifyListeners();
    await _frames(tester, 5);
    final pill = tester.getRect(picker);
    final setup = find.byKey(const ValueKey('shared-bot-setup'));
    expect(setup, findsOneWidget);
    final preceding = tester.getRect(setup);
    final mic = find.ancestor(
      of: find.byIcon(Icons.mic_none),
      matching: find.byType(IconButton),
    );
    expect(mic, findsOneWidget);
    final trailing = tester.getRect(mic);
    final remaining = trailing.left - preceding.right;
    expect(pill.width, greaterThan(shortWidth));
    // Measure the entire mic touch target, not its inset Tooltip child:
    // the long pill must use exactly the bounded remaining control-row width.
    expect(
      tester.renderObject<RenderBox>(picker).constraints.maxWidth,
      closeTo(remaining, 0.5),
    );
    expect(pill.width, closeTo(remaining, 0.5));
    expect(pill.left, closeTo(preceding.right, 0.5));
    expect(pill.right, closeTo(trailing.left, 0.5));
    expect(picker.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    gateway.dispose();
    client.close();
  });

  testWidgets('long provider and model names wrap without ellipsis', (
    tester,
  ) async {
    final opened = await _openWheel(tester, longNames: true);
    final provider = tester.widget<Text>(find.text(_longProviderName).first);
    expect(provider.maxLines, isNull);
    expect(provider.softWrap, isTrue);
    expect(provider.overflow, TextOverflow.visible);

    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-anthropic')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    expect(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-$_longModel')),
      findsOneWidget,
    );
    // Model names are painted onto the wedge tiles; the semantics label
    // carries the full name and the hub pill keeps it readable.
    final semantics = tester.getSemantics(
      find.byKey(const ValueKey('ng-wheel-model-anthropic-$_longModel')),
    );
    expect(semantics.label, _longModel);
    expect(tester.takeException(), isNull);
    await _dispose(tester, opened);
  });

  testWidgets('space slider reaches Off and Ultra through the effort API', (
    tester,
  ) async {
    final opened = await _openWheel(tester);
    final slider = find.byKey(const ValueKey('ng-wheel-thinking'));
    await tester.drag(slider, const Offset(-1000, 0));
    await tester.pump();
    expect(opened.chat.reasoningEffort, 'none');
    await tester.drag(slider, const Offset(1000, 0));
    await tester.pump();
    expect(opened.chat.reasoningEffort, 'ultra');
    await _dispose(tester, opened);
  });

  testWidgets('space slider builds at every drag position, ends included', (
    tester,
  ) async {
    // Regression: mid-drag frames just short of either end rounded to the
    // first/last level and then read the level beyond it, so the slider was
    // replaced by an error box that swallowed the rest of the drag.
    final opened = await _openWheel(tester);
    final slider = find.byKey(const ValueKey('ng-wheel-thinking'));
    final box = tester.getRect(slider);
    final gesture = await tester.startGesture(box.center);
    await tester.pump();
    for (final target in [box.right + 40, box.left - 40, box.right + 40]) {
      final from = tester.getRect(slider).center.dx;
      const steps = 120;
      var x = from;
      for (var i = 0; i < steps; i++) {
        final next = from + (target - from) * (i + 1) / steps;
        await gesture.moveBy(Offset(next - x, 0));
        x = next;
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'frame at x=$x');
        expect(slider, findsOneWidget);
      }
    }
    await gesture.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(opened.chat.reasoningEffort, 'ultra');
    await _dispose(tester, opened);
  });

  testWidgets(
    'Appearance switch persists off and restores the classic picker',
    (tester) async {
      final client = _client(3);
      final gateway = NextGenGateway(
        _connection(),
        dashboard: DashboardClient(
          host: '10.0.0.5',
          proxied: true,
          httpClient: client,
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      final chat = NgChatController(gateway);
      await tester.pumpWidget(
        _app(
          chat: chat,
          gateway: gateway,
          connections: ConnectionManager(prefs),
          home: const NgSettingsPage(initialTarget: 'ng.wheelModelPicker'),
        ),
      );
      await _frames(tester);
      final toggle = find.byKey(
        const ValueKey('ng-wheel-model-picker-setting'),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pump();
      expect(prefs.getBool(NextGenPreferences.wheelModelPickerKey), isFalse);

      await tester.pumpWidget(
        _app(
          chat: chat,
          gateway: gateway,
          connections: ConnectionManager(prefs),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-model-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);

      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
      client.close();
    },
  );

  testWidgets('provider logos distinguish aliases and fallback providers', (
    tester,
  ) async {
    expect(providerLogoBadge('openai'), isNull);
    expect(providerLogoBadge('openai-codex'), 'CX');
    expect(providerLogoBadge('azure-openai'), 'AZ');
    expect(providerLogoBadge('cursor'), 'CR');
    expect(providerLogoBadge('opencode-go'), 'OG');
    expect(providerLogoBadge('opencode-zen'), 'OZ');
    expect(providerLogoBadge('local'), 'LO');
    expect(providerLogoBadge('opencode'), 'OP');

    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: const Scaffold(
          body: Row(
            children: [
              NgProviderLogo(provider: 'openai', size: 24),
              NgProviderLogo(provider: 'openai-codex', size: 24),
              NgProviderLogo(provider: 'opencode-go', size: 24),
              NgProviderLogo(provider: 'opencode-zen', size: 24),
              NgProviderLogo(provider: 'local', size: 24),
            ],
          ),
        ),
      ),
    );

    expect(find.text('CX'), findsOneWidget);
    expect(find.text('OG'), findsOneWidget);
    expect(find.text('OZ'), findsOneWidget);
    expect(find.text('LO'), findsOneWidget);

    Color boxColor(String badge) =>
        ((tester
                    .widget<Container>(
                      find
                          .ancestor(
                            of: find.text(badge),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color)!;

    expect(boxColor('OG'), isNot(equals(boxColor('OZ'))));
  });

  testWidgets(
    'wheel step controls move one item at a time and keep header in sync',
    (tester) async {
      final opened = await _openWheel(tester);

      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Anthropic'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-next')));
      await _frames(tester, 25);

      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.text('OpenAI'), findsWidgets);
      expect(find.text('2 MODELS'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-prev')));
      await _frames(tester, 25);

      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Anthropic'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey('ng-wheel-provider-anthropic')),
      );
      await _frames(tester, 30);
      expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-next')));
      await _frames(tester, 25);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-wheel-hub')),
          matching: find.textContaining('Opus'),
        ),
        findsOneWidget,
      );

      await _dispose(tester, opened);
    },
  );

  testWidgets(
    'picker switches in-place between wheel and classic list and persists choice',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final opened = await _openWheel(tester);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-wheel-list-mode')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-list-mode')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);
      expect(find.byKey(const ValueKey('ng-model-search')), findsOneWidget);
      expect(prefs.getBool(NextGenPreferences.wheelModelPickerKey), isFalse);

      await tester.tap(find.byKey(const ValueKey('ng-model-wheel-mode')));
      await _frames(tester, 15);

      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
      expect(find.byKey(const ValueKey('ng-model-search')), findsNothing);
      expect(prefs.getBool(NextGenPreferences.wheelModelPickerKey), isTrue);

      await _dispose(tester, opened);
    },
  );

  testWidgets(
    'plain picker respects list preference and returns selected choice',
    (tester) async {
      final client = _client(3);
      final gateway = NextGenGateway(
        _connection(),
        dashboard: DashboardClient(
          host: '10.0.0.5',
          proxied: true,
          httpClient: client,
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      final connections = ConnectionManager(prefs);
      final chat = NgChatController(gateway);
      NgModelChoice? picked;
      late NgScope scope;

      await tester.pumpWidget(
        _app(
          chat: chat,
          gateway: gateway,
          connections: connections,
          home: Builder(
            builder: (context) {
              scope = NgScope.of(context);
              return Scaffold(
                body: TextButton(
                  key: const ValueKey('open-plain-picker'),
                  onPressed: () async {
                    picked = await showNgModelWheelPicker(
                      context,
                      scope: scope,
                    );
                  },
                  child: const Text('Pick'),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-plain-picker')));
      await _frames(tester, 15);
      await tester.tap(find.byKey(const ValueKey('ng-wheel-list-mode')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-model-search')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('ng-model-search')),
        'codex',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('gpt-5.2-codex'));
      await tester.pumpAndSettle();
      expect(picked?.provider, 'openai');
      expect(picked?.model, 'gpt-5.2-codex');

      // Re-opening remembers the classic list preference.
      await tester.tap(find.byKey(const ValueKey('open-plain-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ng-model-search')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-model-wheel-mode')));
      await _frames(tester, 15);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
      expect(prefs.getBool(NextGenPreferences.wheelModelPickerKey), isTrue);

      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
      client.close();
    },
  );

  testWidgets(
    'wheel and list pickers lay out without overflow at 320dp and 2x text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final client = _client(3);
      final gateway = NextGenGateway(
        _connection(),
        dashboard: DashboardClient(
          host: '10.0.0.5',
          proxied: true,
          httpClient: client,
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      final chat = NgChatController(gateway);

      await tester.pumpWidget(
        _app(
          chat: chat,
          gateway: gateway,
          connections: ConnectionManager(prefs),
          locale: const Locale('ar'),
          textScale: 2,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey('open-accessible-model-picker'),
                  onPressed: () => showNgModelSheet(context, chat),
                  child: const Text('Open picker'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find.byKey(const ValueKey('open-accessible-model-picker')),
      );
      await _frames(tester, 20);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
      final wheelContext = tester.element(
        find.byKey(const ValueKey('ng-model-wheel')),
      );
      expect(Directionality.of(wheelContext), TextDirection.rtl);
      expect(MediaQuery.textScalerOf(wheelContext).scale(12), 24);
      await _capture(tester, 'phone-rtl-2x-wheel');

      await tester.tap(find.byKey(const ValueKey('ng-wheel-list-mode')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('ng-model-search')), findsOneWidget);
      final title = tester.renderObject<RenderParagraph>(
        find.text(ngL.ng_model),
      );
      final titleLines = title.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: ngL.ng_model.length),
      );
      expect(titleLines.map((box) => box.top).toSet(), hasLength(1));
      await _capture(tester, 'phone-rtl-2x-list');

      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      gateway.dispose();
      client.close();
    },
  );
}
