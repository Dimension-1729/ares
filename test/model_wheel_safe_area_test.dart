import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bot_profile_forms.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/widgets/hermes_system_ui.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/model_catalog.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/model_choice_sheet.dart';
import 'package:hermes_android/nextgen/ui/model_sheet.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/model_options_openapi.dart';

/// Measured from Zach's Galaxy S25 Ultra screenshot (462x1000, ratio 2.1645).
const _s25Size = Size(412, 892);
const _s25Dpr = 3.0;

SavedConnection _connection({bool local = false}) => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'test-key',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: local ? SavedConnection.localDeviceSignInMethod : 'none',
  dashboardProxied: true,
);

MockClient _client({bool local = false}) => MockClient((request) async {
  if (request.url.path.endsWith('/model/options')) {
    return http.Response(
      jsonEncode({
        'providers': [
          {
            'slug': 'custom',
            'name': 'Custom endpoint',
            'models': ['qwen4-35b-mtp', 'qwen4-72b'],
            'is_current': true,
            'authenticated': true,
          },
          {
            'slug': 'anthropic',
            'name': 'Anthropic',
            'models': ['claude-sonnet-4-5', 'claude-opus-4-5'],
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
        ],
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  if (request.url.path.endsWith('/openapi.json')) {
    return http.Response(currentDashboardOpenApi, 200);
  }
  if (local && request.url.path.endsWith('/model/capabilities')) {
    return http.Response(
      jsonEncode({
        'models': {
          'custom/qwen4-35b-mtp': {'on_device': false, 'tools': ['terminal']},
        },
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  return http.Response(
    '{}',
    200,
    headers: {'content-type': 'application/json'},
  );
});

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
      find.byKey(const ValueKey('safe-area-preview-root')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final file = File('$root/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes.buffer.asUint8List());
  });
}

void _configureView(
  WidgetTester tester, {
  required Size logicalSize,
  double dpr = _s25Dpr,
  double topPadding = 28,
  double bottomViewPadding = 48,
  double? bottomPadding,
  double keyboard = 0,
  bool gestureNav = false,
  double textScale = 1.0,
}) {
  final effectiveBottomPad =
      bottomPadding ?? (bottomViewPadding - keyboard).clamp(0.0, bottomViewPadding);
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = logicalSize * dpr;
  tester.view.viewPadding = FakeViewPadding(
    top: topPadding * dpr,
    bottom: bottomViewPadding * dpr,
  );
  tester.view.padding = FakeViewPadding(
    top: topPadding * dpr,
    bottom: effectiveBottomPad * dpr,
  );
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * dpr);
  tester.view.systemGestureInsets = FakeViewPadding(
    left: gestureNav ? 24 * dpr : 0,
    top: topPadding * dpr,
    right: gestureNav ? 24 * dpr : 0,
    bottom: bottomViewPadding * dpr,
  );
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
}

Future<
  ({
    NgChatController chat,
    NextGenGateway gateway,
    MockClient client,
    SharedPreferences prefs,
  })
>
_pumpChat(
  WidgetTester tester, {
  Size logicalSize = _s25Size,
  double dpr = _s25Dpr,
  double topPadding = 28,
  double bottomViewPadding = 48,
  double? bottomPadding,
  double keyboard = 0,
  bool gestureNav = false,
  double textScale = 1.0,
  bool wheel = true,
  bool local = false,
  Widget Function(Widget child)? wrapNavigator,
}) async {
  SharedPreferences.setMockInitialValues({
    NextGenPreferences.wheelModelPickerKey: wheel,
  });
  _configureView(
    tester,
    logicalSize: logicalSize,
    dpr: dpr,
    topPadding: topPadding,
    bottomViewPadding: bottomViewPadding,
    bottomPadding: bottomPadding,
    keyboard: keyboard,
    gestureNav: gestureNav,
    textScale: textScale,
  );
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });

  final client = _client(local: local);
  final dashboard = DashboardClient(
    host: '10.0.0.5',
    proxied: true,
    httpClient: client,
  );
  final gateway = NextGenGateway(
    _connection(local: local),
    dashboard: dashboard,
  );
  final prefs = await SharedPreferences.getInstance();
  final chat = NgChatController(gateway)
    ..provider = 'custom'
    ..model = 'qwen4-35b-mtp'
    ..reasoningEffort = 'high';

  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('safe-area-preview-root'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        builder: (context, child) {
          final wrapped = wrapNavigator?.call(child!) ?? child!;
          return HermesSystemUi(child: NgLocalizationScope(child: wrapped));
        },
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
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return (chat: chat, gateway: gateway, client: client, prefs: prefs);
}

Future<void> _disposeChat(
  WidgetTester tester,
  ({
    NgChatController chat,
    NextGenGateway gateway,
    MockClient client,
    SharedPreferences prefs,
  }) opened,
) async {
  await tester.pumpWidget(const SizedBox());
  opened.chat.dispose();
  opened.gateway.dispose();
  opened.client.close();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final fonts = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      fonts.addFont(
        Future.value(
          File(
            'assets/fonts/geist/Geist-$weight.ttf',
          ).readAsBytesSync().buffer.asByteData(),
        ),
      );
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  group('Model wheel safe area across nav bars, screens and flows', () {
    testWidgets(
      'S25 Ultra 412x892 three-button nav keeps footer controls above bar and interactive',
      (tester) async {
        final opened = await _pumpChat(tester);
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);
        expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);

        const maxBottom = 892.0 - 48.0;
        final pill = find.byKey(const ValueKey('ng-wheel-current'));
        final thinking = find.byKey(const ValueKey('ng-wheel-thinking'));
        final hint = find.text(ngL.ng_wheel_providers_hint);

        expect(tester.getRect(pill).bottom, lessThanOrEqualTo(maxBottom));
        expect(tester.getRect(thinking).bottom, lessThanOrEqualTo(maxBottom));
        expect(tester.getRect(hint).bottom, lessThanOrEqualTo(maxBottom));
        expect(tester.takeException(), isNull);

        await _capture(tester, 'fixed-three-button-nav-dark');

        // Tap Thinking slider to change reasoning effort, and verify current pill
        // turns wheel back to the chat's model after browsing another provider.
        await tester.tap(
          find.byKey(const ValueKey('ng-wheel-provider-openai')),
          warnIfMissed: false,
        );
        await _frames(tester, 30);
        await tester.ensureVisible(pill);
        await tester.tap(pill);
        await _frames(tester, 15);
        expect(
          find.byKey(const ValueKey('ng-wheel-model-custom-qwen4-35b-mtp')),
          findsOneWidget,
        );

        await tester.ensureVisible(thinking);
        await tester.drag(thinking, const Offset(1000, 0));
        await tester.pump();
        expect(opened.chat.reasoningEffort, 'ultra');
        expect(tester.takeException(), isNull);

        await _disposeChat(tester, opened);
      },
    );

    testWidgets(
      'nav inset matrix (0 desktop, 24 gesture, 48 & 72 three-button) applies exact single inset',
      (tester) async {
        for (final entry in <(double inset, bool gesture)>[
          (0, false),
          (24, true),
          (48, false),
          (72, false),
        ]) {
          final opened = await _pumpChat(
            tester,
            bottomViewPadding: entry.$1,
            gestureNav: entry.$2,
          );
          await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
          await _frames(tester);

          final maxBottom = _s25Size.height - entry.$1;
          final pillRect = tester.getRect(
            find.byKey(const ValueKey('ng-wheel-current')),
          );
          final thinkingRect = tester.getRect(
            find.byKey(const ValueKey('ng-wheel-thinking')),
          );
          final hintRect = tester.getRect(
            find.text(ngL.ng_wheel_providers_hint),
          );

          expect(
            pillRect.bottom,
            lessThanOrEqualTo(maxBottom),
            reason: 'inset=${entry.$1}',
          );
          expect(
            thinkingRect.bottom,
            lessThanOrEqualTo(maxBottom),
            reason: 'inset=${entry.$1}',
          );
          expect(
            hintRect.bottom,
            lessThanOrEqualTo(maxBottom),
            reason: 'inset=${entry.$1}',
          );

          // Verify NO doubled gap: hint sits immediately above the inset bar
          // (within 4dp of maxBottom, not 2*inset above).
          expect(
            maxBottom - hintRect.bottom,
            lessThanOrEqualTo(4.0),
            reason: 'no double inset for inset=${entry.$1}',
          );
          expect(tester.takeException(), isNull);
          await _disposeChat(tester, opened);
        }
      },
    );

    testWidgets(
      'agent form plain picker clears three-button nav with and without initial selection',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        _configureView(tester, logicalSize: _s25Size, bottomViewPadding: 48);
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.platformDispatcher.clearPlatformBrightnessTestValue();
        });

        final client = _client();
        final gateway = NextGenGateway(
          _connection(),
          dashboard: DashboardClient(
            host: '10.0.0.5',
            proxied: true,
            httpClient: client,
          ),
        );
        final prefs = await SharedPreferences.getInstance();
        final drafts = <BotCreateDraft>[];

        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('safe-area-preview-root'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
              builder: (context, child) =>
                  HermesSystemUi(child: NgLocalizationScope(child: child!)),
              home: NgScope(
                connManager: ConnectionManager(prefs),
                gateway: gateway,
                connections: [gateway.connection],
                switchTo: (_) async {},
                addGateway: () async {},
                signOut: (_) async {},
                reload: () async {},
                signInAgain: () async {},
                child: Builder(
                  builder: (context) {
                    final scope = NgScope.of(context);
                    return Scaffold(
                      body: Center(
                        child: TextButton(
                          key: const Key('open-agent-form'),
                          onPressed: () => showBotForm(
                            context,
                            BotCreateForm(
                              roster: const [],
                              pickModel: (formContext, {provider, model}) async {
                                final choice = await showNgModelWheelPicker(
                                  formContext,
                                  scope: scope,
                                  provider: provider,
                                  model: model,
                                );
                                return choice == null
                                    ? null
                                    : (
                                        provider: choice.provider,
                                        model: choice.model,
                                      );
                              },
                              onSubmit: (draft) async {
                                drafts.add(draft);
                                return const BotFormDone();
                              },
                            ),
                          ),
                          child: const Text('open'),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await _frames(tester, 4);
        await tester.tap(find.byKey(const Key('open-agent-form')));
        await _frames(tester);

        await tester.enterText(find.byKey(const Key('bots-new-name')), 'scout');
        await _frames(tester, 4);
        final adv = find.byKey(const Key('bots-new-advanced'));
        await tester.ensureVisible(adv);
        await tester.tap(adv);
        await _frames(tester, 10);

        final pickBtn = find.byKey(const Key('bots-new-model-pick'));
        await tester.ensureVisible(pickBtn);
        await tester.tap(pickBtn);
        await _frames(tester);

        const maxBottom = 892.0 - 48.0;
        expect(find.byKey(const ValueKey('ng-model-wheel')), findsOneWidget);
        expect(
          tester.getRect(find.text(ngL.ng_wheel_providers_hint)).bottom,
          lessThanOrEqualTo(maxBottom),
        );

        // Pick custom/qwen4-35b-mtp and reopen picker to verify selected pill clears nav bar.
        await tester.tap(
          find.byKey(const ValueKey('ng-wheel-provider-custom')),
          warnIfMissed: false,
        );
        await _frames(tester, 25);
        await tester.tap(
          find.byKey(const ValueKey('ng-wheel-model-custom-qwen4-35b-mtp')),
          warnIfMissed: false,
        );
        await _frames(tester, 25);
        expect(find.byKey(const ValueKey('ng-model-wheel')), findsNothing);

        await tester.ensureVisible(pickBtn);
        await tester.tap(pickBtn);
        await _frames(tester);

        final pill = find.byKey(const ValueKey('ng-wheel-current'));
        expect(pill, findsOneWidget);
        expect(tester.getRect(pill).bottom, lessThanOrEqualTo(maxBottom));
        expect(
          tester.getRect(find.text(ngL.ng_wheel_providers_hint)).bottom,
          lessThanOrEqualTo(maxBottom),
        );
        await _capture(tester, 'fixed-agent-form-picker-dark');

        await tester.pageBack();
        await _frames(tester, 15);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        gateway.dispose();
        client.close();
      },
    );

    testWidgets(
      'short 320px width, landscape, and textScale 2.5 scroll cleanly with zero RenderFlex overflow',
      (tester) async {
        // 1. Landscape 892x412 with three-button nav 48.
        final landscape = await _pumpChat(
          tester,
          logicalSize: const Size(892, 412),
          topPadding: 0,
          bottomViewPadding: 48,
        );
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);
        expect(tester.takeException(), isNull);

        final pill = find.byKey(const ValueKey('ng-wheel-current'));
        final thinking = find.byKey(const ValueKey('ng-wheel-thinking'));
        await tester.ensureVisible(pill);
        await _frames(tester, 5);
        expect(tester.getRect(pill).bottom, lessThanOrEqualTo(412.0 - 48.0));
        expect(
          tester.getRect(thinking).bottom,
          lessThanOrEqualTo(412.0 - 48.0),
        );
        await _capture(tester, 'fixed-landscape-dark');
        await tester.drag(thinking, const Offset(1000, 0));
        await tester.pump();
        expect(landscape.chat.reasoningEffort, 'ultra');
        expect(tester.takeException(), isNull);
        await _disposeChat(tester, landscape);

        // 2. Narrow 320x520 + textScale 2.5 + three-button nav 48 + local device
        //    (capabilities + cloud row), opened via showNgModelSheet.
        SharedPreferences.setMockInitialValues({
          NextGenPreferences.wheelModelPickerKey: true,
        });
        _configureView(
          tester,
          logicalSize: const Size(320, 520),
          topPadding: 24,
          bottomViewPadding: 48,
          textScale: 2.5,
        );
        final narrowClient = _client(local: true);
        final narrowGateway = NextGenGateway(
          _connection(local: true),
          dashboard: DashboardClient(
            host: '10.0.0.5',
            proxied: true,
            httpClient: narrowClient,
          ),
        );
        final narrowPrefs = await SharedPreferences.getInstance();
        final narrowChat = NgChatController(narrowGateway)
          ..provider = 'custom'
          ..model = 'qwen4-35b-mtp'
          ..reasoningEffort = 'high';
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            builder: (context, child) =>
                HermesSystemUi(child: NgLocalizationScope(child: child!)),
            home: NgScope(
              connManager: ConnectionManager(narrowPrefs),
              gateway: narrowGateway,
              connections: [narrowGateway.connection],
              switchTo: (_) async {},
              addGateway: () async {},
              signOut: (_) async {},
              reload: () async {},
              signInAgain: () async {},
              child: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      key: const Key('open-narrow-wheel'),
                      onPressed: () => showNgModelSheet(context, narrowChat),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await _frames(tester, 4);
        await tester.tap(find.byKey(const Key('open-narrow-wheel')));
        await _frames(tester);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(pill);
        await _frames(tester, 5);
        expect(tester.getRect(pill).bottom, lessThanOrEqualTo(520.0 - 48.0));
        await tester.ensureVisible(thinking);
        await _frames(tester, 5);
        expect(
          tester.getRect(thinking).bottom,
          lessThanOrEqualTo(520.0 - 48.0),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        narrowChat.dispose();
        narrowGateway.dispose();
        narrowClient.close();

        // 3. S25 Ultra portrait with textScale 2.0 for visual preview.
        final largePortrait = await _pumpChat(
          tester,
          logicalSize: _s25Size,
          bottomViewPadding: 48,
          textScale: 2.0,
        );
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);
        await tester.ensureVisible(pill);
        await _frames(tester, 5);
        expect(
          tester.getRect(pill).bottom,
          lessThanOrEqualTo(_s25Size.height - 48.0),
        );
        expect(
          tester.getRect(thinking).bottom,
          lessThanOrEqualTo(_s25Size.height - 48.0),
        );
        await _capture(tester, 'fixed-large-text-dark');
        expect(tester.takeException(), isNull);
        await _disposeChat(tester, largePortrait);
      },
    );

    testWidgets(
      'keyboard open during search avoids 300+48 double gap and restores nav clearance on dismiss',
      (tester) async {
        final opened = await _pumpChat(tester, bottomViewPadding: 48);
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);

        await tester.tap(find.byKey(const ValueKey('ng-wheel-search')));
        await _frames(tester, 5);

        // Simulate soft keyboard open (300dp): system zeroes padding.bottom
        // while viewPadding.bottom remains 48dp.
        _configureView(
          tester,
          logicalSize: _s25Size,
          bottomViewPadding: 48,
          bottomPadding: 0,
          keyboard: 300,
        );
        await _frames(tester, 5);

        final searchField = find.byKey(const ValueKey('ng-wheel-search-field'));
        final hint = find.text(ngL.ng_wheel_models_hint);
        const keyboardTop = 892.0 - 300.0;
        expect(tester.getRect(searchField).bottom, lessThanOrEqualTo(keyboardTop));
        expect(tester.getRect(hint).bottom, lessThanOrEqualTo(keyboardTop));
        // Must NOT add 48 on top of 300 (which would push hint above 892-348=544).
        expect(keyboardTop - tester.getRect(hint).bottom, lessThanOrEqualTo(4.0));
        expect(tester.takeException(), isNull);

        // Dismiss keyboard: padding.bottom returns to 48 and footer stays above nav bar.
        _configureView(
          tester,
          logicalSize: _s25Size,
          bottomViewPadding: 48,
          bottomPadding: 48,
          keyboard: 0,
        );
        await _frames(tester, 5);

        const navTop = 892.0 - 48.0;
        final pill = find.byKey(const ValueKey('ng-wheel-current'));
        final thinking = find.byKey(const ValueKey('ng-wheel-thinking'));
        expect(tester.getRect(pill).bottom, lessThanOrEqualTo(navTop));
        expect(tester.getRect(thinking).bottom, lessThanOrEqualTo(navTop));
        expect(tester.takeException(), isNull);

        await _disposeChat(tester, opened);
      },
    );

    testWidgets(
      'nested route MediaQuery.padding 0 while viewPadding 48 preserves inset without double-insetting SafeArea routes',
      (tester) async {
        // Case A: MediaQuery.removePadding(removeBottom: true) without physical padding.
        final removed = await _pumpChat(
          tester,
          bottomViewPadding: 48,
          bottomPadding: 0,
          wrapNavigator: (child) => Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: child,
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);

        const navTop = 892.0 - 48.0;
        final pillA = find.byKey(const ValueKey('ng-wheel-current'));
        final hintA = find.text(ngL.ng_wheel_providers_hint);
        expect(tester.getRect(pillA).bottom, lessThanOrEqualTo(navTop));
        expect(tester.getRect(hintA).bottom, lessThanOrEqualTo(navTop));
        expect(navTop - tester.getRect(hintA).bottom, lessThanOrEqualTo(4.0));
        expect(tester.takeException(), isNull);
        await _disposeChat(tester, removed);

        // Case B: Navigator physically lifted inside SafeArea(bottom: true) — must NOT double inset.
        final alreadySafe = await _pumpChat(
          tester,
          bottomViewPadding: 48,
          bottomPadding: 48,
          wrapNavigator: (child) => SafeArea(top: false, child: child),
        );
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);

        final pillB = find.byKey(const ValueKey('ng-wheel-current'));
        final hintB = find.text(ngL.ng_wheel_providers_hint);
        expect(tester.getRect(pillB).bottom, lessThanOrEqualTo(navTop));
        expect(tester.getRect(hintB).bottom, lessThanOrEqualTo(navTop));
        // If double-insetted, hintB would sit at ~892-96=796; instead it sits right above 844.
        expect(navTop - tester.getRect(hintB).bottom, lessThanOrEqualTo(4.0));
        expect(tester.takeException(), isNull);
        await _disposeChat(tester, alreadySafe);
      },
    );

    testWidgets(
      'classic model sheet and showNgModelChoice list/search pickers clear three-button nav and keyboard',
      (tester) async {
        // 1. Classic list/search model sheet (wheel == false).
        final classic = await _pumpChat(
          tester,
          wheel: false,
          bottomViewPadding: 48,
        );
        await tester.tap(find.byKey(const ValueKey('ng-model-picker')));
        await _frames(tester);
        const navTop = 892.0 - 48.0;
        final classicSheet = find.byType(DraggableScrollableSheet);
        expect(classicSheet, findsOneWidget);
        expect(
          tester.getRect(classicSheet).bottom,
          lessThanOrEqualTo(navTop),
        );

        // Keyboard open while searching in classic sheet.
        _configureView(
          tester,
          logicalSize: _s25Size,
          bottomViewPadding: 48,
          bottomPadding: 0,
          keyboard: 300,
        );
        await _frames(tester, 5);
        expect(
          tester.getRect(classicSheet).bottom,
          lessThanOrEqualTo(892.0 - 300.0),
        );
        expect(tester.takeException(), isNull);
        await _disposeChat(tester, classic);

        // 2. Alternative list/search picker (showNgModelChoice).
        SharedPreferences.setMockInitialValues({});
        _configureView(tester, logicalSize: _s25Size, bottomViewPadding: 48);
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.platformDispatcher.clearPlatformBrightnessTestValue();
        });
        const catalog = NgModelCatalog([
          NgCatalogProvider(
            slug: 'custom',
            name: 'Custom endpoint',
            models: [
              NgCatalogModel(id: 'qwen4-35b-mtp'),
              NgCatalogModel(id: 'qwen4-72b'),
            ],
            totalModels: 2,
            gatewayOnly: false,
          ),
        ]);
        NgModelPick? picked;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            builder: (context, child) =>
                HermesSystemUi(child: NgLocalizationScope(child: child!)),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const Key('open-choice'),
                    onPressed: () async {
                      picked = await showNgModelChoice(
                        context,
                        catalog: catalog,
                        title: 'Choose model',
                        offerEffort: true,
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('open-choice')));
        await _frames(tester);

        final choiceSheet = find.byType(DraggableScrollableSheet);
        expect(choiceSheet, findsOneWidget);
        expect(tester.getRect(choiceSheet).bottom, lessThanOrEqualTo(navTop));

        final targetTile = find.byKey(
          const ValueKey('ng-choice-custom/qwen4-35b-mtp'),
        );
        await tester.ensureVisible(targetTile);
        expect(tester.getRect(targetTile).bottom, lessThanOrEqualTo(navTop));
        await tester.tap(targetTile);
        await _frames(tester);
        expect(picked, isA<NgPickModel>());
        expect((picked! as NgPickModel).model, 'qwen4-35b-mtp');
        expect(tester.takeException(), isNull);
      },
    );
  });
}
