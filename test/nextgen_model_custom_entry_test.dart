// Custom model entry in both NextGen model picker styles (list and wheel):
// a typed model ID is routed to a provider through the same selection path as
// a listed model, cancel or a blank ID changes nothing, and a chosen model the
// inventory does not list stays shown as the current pick.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/model_sheet.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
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

MockClient _client() => MockClient((request) async {
  if (request.url.path.endsWith('/model/options')) {
    return http.Response(
      jsonEncode({
        'providers': [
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
  return http.Response(
    '{}',
    200,
    headers: {'content-type': 'application/json'},
  );
});

typedef _Harness = ({
  NgChatController chat,
  NextGenGateway gateway,
  MockClient client,
  List<NgModelChoice?> picked,
});

/// Pumps a page with two launchers: the chat's model sheet and the plain
/// selector (as the agent forms use it), in the style [wheel] selects.
Future<_Harness> _pump(
  WidgetTester tester, {
  required bool wheel,
  String? pickedProvider,
  String? pickedModel,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    NextGenPreferences.wheelModelPickerKey: wheel,
  });
  final prefs = await SharedPreferences.getInstance();
  final client = _client();
  final dashboard = DashboardClient(
    host: '10.0.0.5',
    proxied: true,
    httpClient: client,
  );
  final gateway = NextGenGateway(_connection(), dashboard: dashboard);
  final chat = NgChatController(gateway);
  final picked = <NgModelChoice?>[];
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      builder: (context, child) => NgLocalizationScope(child: child!),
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
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  key: const ValueKey('open-chat-sheet'),
                  onPressed: () => showNgModelSheet(context, chat),
                  child: const Text('chat'),
                ),
                TextButton(
                  key: const ValueKey('open-selector'),
                  onPressed: () async => picked.add(
                    await showNgModelWheelPicker(
                      context,
                      provider: pickedProvider,
                      model: pickedModel,
                    ),
                  ),
                  child: const Text('selector'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return (chat: chat, gateway: gateway, client: client, picked: picked);
}

Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(WidgetTester tester, String launcher) async {
  await tester.tap(find.byKey(ValueKey(launcher)));
  await _frames(tester);
}

Finder get _wheelSheet => find.byKey(const ValueKey('ng-model-wheel'));
Finder get _listSheet => find.byKey(const ValueKey('ng-model-search'));
Finder get _useButton => find.byKey(const ValueKey('ng-custom-model-use'));

bool _useEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_useButton).onPressed != null;

Future<void> _chooseProvider(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const ValueKey('ng-custom-model-provider')));
  await _frames(tester, 6);
  await tester.tap(find.text(name).last);
  await _frames(tester, 6);
}

Future<void> _dispose(WidgetTester tester, _Harness h) async {
  await tester.pumpWidget(const SizedBox());
  h.chat.dispose();
  h.gateway.dispose();
  h.client.close();
}

void main() {
  setUp(() {
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  group('list picker', () {
    testWidgets('a typed model ID switches the chat on the chosen provider', (
      tester,
    ) async {
      final h = await _pump(tester, wheel: false);
      await _open(tester, 'open-chat-sheet');
      expect(_listSheet, findsOneWidget);
      expect(find.byTooltip(ngL.ng_custom_model), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-model-custom')));
      await _frames(tester, 6);
      await _chooseProvider(tester, 'OpenAI');
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        '  my-private-model  ',
      );
      await tester.pump();
      await tester.tap(_useButton);
      await _frames(tester);

      expect(h.chat.provider, 'openai');
      expect(h.chat.model, 'my-private-model');
      expect(_listSheet, findsNothing);
      expect(
        NextGenPreferences.recentModels(await SharedPreferences.getInstance()),
        contains('openai/my-private-model'),
      );
      await _dispose(tester, h);
    });

    testWidgets('cancel or a blank ID changes nothing', (tester) async {
      final h = await _pump(tester, wheel: false);
      final provider = h.chat.provider;
      final model = h.chat.model;
      await _open(tester, 'open-chat-sheet');
      await tester.tap(find.byKey(const ValueKey('ng-model-custom')));
      await _frames(tester, 6);

      expect(_useEnabled(tester), isFalse);
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        '   ',
      );
      await tester.pump();
      expect(_useEnabled(tester), isFalse);
      // Submitting from the keyboard with a blank ID does nothing either.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_useButton, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-custom-model-cancel')));
      await _frames(tester, 6);
      expect(_useButton, findsNothing);
      expect(_listSheet, findsOneWidget);
      expect(h.chat.provider, provider);
      expect(h.chat.model, model);
      await _dispose(tester, h);
    });

    testWidgets('the provider filter scopes the entry and the selector '
        'returns the typed choice', (tester) async {
      final h = await _pump(tester, wheel: false);
      await _open(tester, 'open-selector');
      await tester.tap(find.byKey(const ValueKey('ng-model-provider-openai')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ng-model-custom')));
      await _frames(tester, 6);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-custom-model-provider')),
          matching: find.text('OpenAI'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        'gpt-custom',
      );
      await tester.pump();
      await tester.tap(_useButton);
      await _frames(tester);

      expect(h.picked, hasLength(1));
      expect(h.picked.single?.provider, 'openai');
      expect(h.picked.single?.providerName, 'OpenAI');
      expect(h.picked.single?.model, 'gpt-custom');
      // The plain selector switches nothing.
      expect(h.chat.model, isNot('gpt-custom'));
      await _dispose(tester, h);
    });

    testWidgets('a chosen model the list does not show stays the current '
        'pick', (tester) async {
      final h = await _pump(
        tester,
        wheel: false,
        pickedProvider: 'anthropic',
        pickedModel: 'claude-private',
      );
      await _open(tester, 'open-selector');
      final tile = find.byKey(const ValueKey('ng-model-custom-current'));
      expect(tile, findsOneWidget);
      expect(
        find.descendant(of: tile, matching: find.text('claude-private')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.byIcon(Icons.check_circle)),
        findsOneWidget,
      );
      // Narrowing to another provider hides it; a listed pick never shows it.
      await tester.tap(find.byKey(const ValueKey('ng-model-provider-openai')));
      await tester.pump();
      expect(tile, findsNothing);
      await tester.tap(find.byKey(const ValueKey('ng-model-provider-openai')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('ng-model-custom')));
      await _frames(tester, 6);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-custom-model-provider')),
          matching: find.text('Anthropic'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ng-custom-model-cancel')));
      await _frames(tester, 6);
      await tester.tap(find.text('claude-private'));
      await _frames(tester);
      expect(h.picked.single?.key, 'anthropic/claude-private');
      await _dispose(tester, h);
    });

    testWidgets('a listed current model shows no custom section', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        wheel: false,
        pickedProvider: 'openai',
        pickedModel: 'gpt-5.2',
      );
      await _open(tester, 'open-selector');
      expect(
        find.byKey(const ValueKey('ng-model-custom-current')),
        findsNothing,
      );
      await _dispose(tester, h);
    });
  });

  testWidgets('custom entry cancels a pending animated wedge selection', (
    tester,
  ) async {
    final h = await _pump(tester, wheel: true);
    await _open(tester, 'open-selector');
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-provider-openai')),
      warnIfMissed: false,
    );
    await _frames(tester, 30);
    await tester.tap(
      find.byKey(const ValueKey('ng-wheel-model-openai-gpt-5.2-codex')),
      warnIfMissed: false,
    );
    // Open before the off-centre wedge's deferred pick completes.
    await tester.tap(find.byKey(const ValueKey('ng-wheel-custom-model')));
    await _frames(tester, 30);
    expect(_useButton, findsOneWidget);
    expect(h.picked, isEmpty);
    await tester.tap(find.byKey(const ValueKey('ng-custom-model-cancel')));
    await _frames(tester, 6);
    expect(_wheelSheet, findsOneWidget);
    expect(h.picked, isEmpty);
    await _dispose(tester, h);
  });

  group('wheel picker', () {
    testWidgets('a typed model ID switches the chat on the chosen provider', (
      tester,
    ) async {
      final h = await _pump(tester, wheel: true);
      await _open(tester, 'open-chat-sheet');
      expect(_wheelSheet, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-custom-model')));
      await _frames(tester, 6);
      await _chooseProvider(tester, 'OpenAI');
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        'my-private-model',
      );
      await tester.pump();
      await tester.tap(_useButton);
      await _frames(tester, 30);

      expect(h.chat.provider, 'openai');
      expect(h.chat.model, 'my-private-model');
      expect(_wheelSheet, findsNothing);
      expect(
        NextGenPreferences.recentModels(await SharedPreferences.getInstance()),
        contains('openai/my-private-model'),
      );
      await _dispose(tester, h);
    });

    testWidgets('cancel or a blank ID changes nothing', (tester) async {
      final h = await _pump(tester, wheel: true);
      final provider = h.chat.provider;
      final model = h.chat.model;
      await _open(tester, 'open-chat-sheet');
      await tester.tap(find.byKey(const ValueKey('ng-wheel-custom-model')));
      await _frames(tester, 6);
      expect(_useEnabled(tester), isFalse);
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        '  ',
      );
      await tester.pump();
      expect(_useEnabled(tester), isFalse);

      await tester.tap(find.byKey(const ValueKey('ng-custom-model-cancel')));
      await _frames(tester, 6);
      expect(_useButton, findsNothing);
      expect(_wheelSheet, findsOneWidget);
      expect(h.chat.provider, provider);
      expect(h.chat.model, model);
      await _dispose(tester, h);
    });

    testWidgets('the provider in view is offered first and the selector '
        'returns the typed choice', (tester) async {
      final h = await _pump(tester, wheel: true);
      await _open(tester, 'open-selector');
      await tester.tap(
        find.byKey(const ValueKey('ng-wheel-provider-openai')),
        warnIfMissed: false,
      );
      await _frames(tester, 30);
      expect(find.byKey(const ValueKey('ng-wheel-back')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-wheel-custom-model')));
      await _frames(tester, 6);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-custom-model-provider')),
          matching: find.text('OpenAI'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('ng-custom-model-id')),
        'gpt-custom',
      );
      await tester.pump();
      await tester.tap(_useButton);
      await _frames(tester, 30);

      expect(h.picked.single?.provider, 'openai');
      expect(h.picked.single?.model, 'gpt-custom');
      expect(_wheelSheet, findsNothing);
      await _dispose(tester, h);
    });

    testWidgets('a chosen model the wheel does not list stays the current '
        'pick', (tester) async {
      final h = await _pump(
        tester,
        wheel: true,
        pickedProvider: 'openai',
        pickedModel: 'gpt-private',
      );
      await _open(tester, 'open-selector');
      final pill = find.byKey(const ValueKey('ng-wheel-current'));
      expect(pill, findsOneWidget);
      expect(
        find.descendant(of: pill, matching: find.text('gpt-private')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ng-wheel-custom-model')));
      await _frames(tester, 6);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ng-custom-model-provider')),
          matching: find.text('OpenAI'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ng-custom-model-cancel')));
      await _frames(tester, 6);
      expect(h.picked, isEmpty);
      expect(_wheelSheet, findsOneWidget);
      await _dispose(tester, h);
    });
  });
}
