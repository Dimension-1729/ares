// Actual ConnectScreen + production native-service/HTTP/SOCKS contracts.
// Native/control-plane and gateway replies are fixtures, not live enrollment.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/tailnet_node.dart';
import 'package:hermes_android/core/services/tailnet_runtime.dart';
import 'package:hermes_android/core/services/tailnet_settings.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:hermes_android/nextgen/ui/tailnet_setup_form.dart';
import 'package:hermes_android/nextgen/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/tailnet_setup_fixture.dart';

void main() {
  late SetupCredentials credentials;
  late SetupBackend backend;
  late ConnectionManager manager;
  late TailnetNodeService service;
  late Directory directory;
  final connected = <SavedConnection>[];
  const fixtureKey = 'tskey-widget-fixture-secret';

  Future<void> open(
    WidgetTester tester, {
    bool available = true,
    Brightness brightness = Brightness.light,
    bool rtl = false,
    double scale = 1,
  }) async {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting();
    credentials = SetupCredentials();
    manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: credentials,
    );
    backend = SetupBackend();
    directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('tailnet-widget-'),
    ))!;
    service = TailnetNodeService(
      backend: backend,
      settingsStore: TailnetSettingsStore(credentials),
      stateDirectory: directory.path,
    );
    await TailnetRuntime.instance.configureForTesting(
      service,
      available: available,
    );
    connected.clear();
    final ownedService = service;
    final ownedDirectory = directory;
    addTearDown(() async {
      await ownedService.close();
      TailnetRuntime.instance.resetForTesting();
      if (await ownedDirectory.exists()) {
        await ownedDirectory.delete(recursive: true);
      }
    });
    final baseTheme = nextGenTheme(brightness, NextGenLook.instance);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: rtl ? const Locale('ar') : const Locale('en'),
          theme: baseTheme.copyWith(
            textTheme: baseTheme.textTheme.apply(
              fontFamilyFallback: const ['Arial'],
            ),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: NgLocalizationScope(child: child!),
          ),
          home: NgConnectScreen(
            connManager: manager,
            onConnected: connected.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  AppLocalizations strings(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(NgConnectScreen)))!;
  Future<void> visible(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide();
    await tester.pump();
    if (finder.evaluate().isEmpty) {
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
    }
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 60,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> choose(WidgetTester tester) async {
    final choice = find.widgetWithText(NgPill, strings(tester).tailnet_title);
    await visible(tester, choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    final address = find.byKey(const Key('ng-connect-address-field'));
    await visible(tester, address);
    await tester.enterText(
      find.descendant(of: address, matching: find.byType(TextField)),
      'http://first-gateway.invalid:9119',
    );
    final field = find.byKey(const Key('tailnet-setup-auth-key'));
    await tester.ensureVisible(field);
    await tester.enterText(
      find.descendant(of: field, matching: find.byType(TextField)),
      fixtureKey,
    );
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await visible(tester, finder);
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> drain(WidgetTester tester, [int times = 15]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('TAILNET_SETUP_CAPTURES')) return;
    if (const bool.fromEnvironment('TAILNET_SETUP_CAPTURES')) {
      InlineSpan readable(InlineSpan span) {
        if (span is! TextSpan) return span;
        return TextSpan(
          text: span.text,
          style: (span.style ?? const TextStyle()).copyWith(
            fontFamily: span.style?.fontFamily ?? 'Roboto',
            fontFamilyFallback: const ['SFArabic', 'Roboto'],
          ),
          children: span.children?.map(readable).toList(),
          recognizer: span.recognizer,
          semanticsLabel: span.semanticsLabel,
          locale: span.locale,
          spellOut: span.spellOut,
        );
      }

      for (final element in find.byType(RichText).evaluate()) {
        final render = element.renderObject;
        if (render is RenderParagraph) render.text = readable(render.text);
      }
    }
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('capture')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('artifacts/tailscale-onboarding/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('unavailable choice is visible, truthful and cannot enroll', (
    tester,
  ) async {
    await open(tester, available: false);
    await choose(tester);
    expect(find.text(strings(tester).tailnet_unavailable), findsOneWidget);
    expect(find.byKey(const Key('tailnet-setup-auth-key')), findsNothing);
    expect(find.byKey(const Key('tailnet-setup-connect')), findsNothing);
    expect(backend.starts, 0);
    expect(credentials.values, isEmpty);
    await press(tester, find.byKey(const Key('tailnet-setup-cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(NgTailnetSetupForm), findsNothing);
    expect(
      find.text(strings(tester).ng_behind_cloudflare_access),
      findsOneWidget,
    );
  });

  testWidgets(
    'native probe failure remains unavailable without first-paint enrollment',
    (tester) async {
      await open(tester);
      TailnetRuntime.instance.resetForTesting();
      backend.available = false;
      await TailnetRuntime.instance.initialize(
        [],
        backend: backend,
        stateDirectory: directory.path,
        platformSupported: true,
      );
      await tester.pump();
      await choose(tester);
      expect(find.text(strings(tester).tailnet_unavailable), findsOneWidget);
      expect(backend.starts, 0);
      expect(manager.getConnections(), isEmpty);
    },
  );

  testWidgets(
    'supported form obscures auth key and does no work before Connect',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      await choose(tester);
      await fill(tester);
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const Key('tailnet-setup-auth-key')),
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.obscureText, isTrue);
      expect(editable.autocorrect, isFalse);
      expect(editable.enableSuggestions, isFalse);
      final keySemantics = tester.getSemantics(
        find.descendant(
          of: find.byKey(const Key('tailnet-setup-auth-key')),
          matching: find.byType(EditableText),
        ),
      );
      expect(
        keySemantics.getSemanticsData().value,
        isNot(contains(fixtureKey)),
      );
      expect(keySemantics.toStringDeep(), isNot(contains(fixtureKey)));
      expect(editable.controller.text, fixtureKey);
      expect(backend.starts, 0);
      expect(credentials.values, isEmpty);
      expect(manager.getConnections(), isEmpty);
      semantics.dispose();
    },
  );

  testWidgets(
    'held enrollment keeps input/back responsive and cancel suppresses late activation',
    (tester) async {
      await open(tester);
      await choose(tester);
      await fill(tester);
      backend.held = Completer<void>();
      await press(tester, find.byKey(const Key('tailnet-setup-connect')));
      await drain(tester, 3);
      expect(backend.starts, 1);
      expect(manager.getConnections(), isEmpty);
      expect(find.text(strings(tester).ng_connecting), findsOneWidget);
      await press(tester, find.byKey(const Key('tailnet-setup-cancel')));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.byType(NgTailnetSetupForm), findsNothing);
      backend.held!.complete();
      await drain(tester);
      expect(connected, isEmpty);
      expect(manager.getConnections(), isEmpty);
      expect(credentials.values, isEmpty);
      expect(backend.closes, 1);
      expect(backend.logouts, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final method in ['none', 'password', 'token']) {
    testWidgets(
      'fresh $method gateway works only after native SOCKS enrollment',
      (tester) async {
        await HttpOverrides.runWithHttpOverrides(() async {
          await open(tester);
          final gateway = SetupSocksGateway()..authRequired = method != 'none';
          await tester.runAsync(gateway.start);
          addTearDown(gateway.close);
          backend.port = gateway.server.port;
          gateway.onRequest = (path) => backend.events.add(path);
          await choose(tester);
          await fill(tester);
          await press(tester, find.byKey(const Key('tailnet-setup-connect')));
          await drain(tester);
          expect(backend.events.take(3), [
            'enroll',
            'native-ready',
            '/api/status',
          ]);
          expect(manager.getConnections(), isEmpty);
          await press(
            tester,
            find.text(strings(tester).ng_continue_to_sign_in),
          );
          await tester.pumpAndSettle();
          if (method == 'none') {
            await press(
              tester,
              find.widgetWithText(NgPrimaryButton, strings(tester).ng_continue),
            );
          } else if (method == 'password') {
            final fields = find.byType(NgField);
            await tester.enterText(
              find.descendant(
                of: fields.at(0),
                matching: find.byType(TextField),
              ),
              'fixture',
            );
            await tester.enterText(
              find.descendant(
                of: fields.at(1),
                matching: find.byType(TextField),
              ),
              'fixture-password',
            );
            await press(
              tester,
              find.widgetWithText(
                NgPrimaryButton,
                strings(tester).ng_sign_in_2,
              ),
            );
          } else {
            await press(
              tester,
              find.text(strings(tester).ng_use_a_deployment_token),
            );
            await tester.pumpAndSettle();
            final field = find.byKey(
              const Key('ng-connect-deployment-token-field'),
            );
            await tester.ensureVisible(field);
            await tester.enterText(
              find.descendant(of: field, matching: find.byType(TextField)),
              'fixture-token',
            );
            await press(
              tester,
              find.byKey(const Key('ng-connect-deployment-token-submit')),
            );
          }
          await drain(tester, 25);
          expect(connected, hasLength(1));
          final saved = manager.getConnections().single;
          expect(saved.tailnetEnabled, isTrue);
          expect(service.isRunningFor(saved), isTrue);
          expect(saved.signInMethod, method);
          expect(backend.starts, 1);
          expect(credentials.values.values.join(), isNot(contains(fixtureKey)));
          expect(
            credentials.values.values.join(),
            isNot(contains('fixture-proxy-secret')),
          );
          await tester.pumpWidget(const SizedBox());
          await drain(tester, 2);
          expect(service.isRunningFor(saved), isTrue);
        }, SetupRealHttp());
      },
    );
  }

  testWidgets('native failure has no success state and retry can be selected', (
    tester,
  ) async {
    await open(tester);
    await choose(tester);
    await fill(tester);
    backend.fail = true;
    await press(tester, find.byKey(const Key('tailnet-setup-connect')));
    await drain(tester);
    // 5.5.1: a refused registration says the auth key was not accepted.
    expect(
      find.text(strings(tester).tailnet_registration_failed),
      findsOneWidget,
    );
    expect(find.text(strings(tester).tailnet_operation_failed), findsNothing);
    expect(connected, isEmpty);
    expect(manager.getConnections(), isEmpty);
    expect(credentials.values, isEmpty);
    backend.fail = false;
    await fill(tester);
    backend.held = Completer<void>();
    await press(tester, find.byKey(const Key('tailnet-setup-connect')));
    await drain(tester, 2);
    expect(backend.starts, 2);
    await press(tester, find.byKey(const Key('tailnet-setup-cancel')));
    backend.held!.complete();
    await drain(tester);
  });

  for (final action in ['back', 'cloudflare', 'address', 'dispose']) {
    testWidgets('$action revokes held enrollment before its late response', (
      tester,
    ) async {
      await open(tester);
      await choose(tester);
      await fill(tester);
      backend.held = Completer<void>();
      await press(tester, find.byKey(const Key('tailnet-setup-connect')));
      await drain(tester, 2);
      expect(backend.starts, 1);
      switch (action) {
        case 'back':
          await tester.binding.handlePopRoute();
        case 'cloudflare':
          await press(
            tester,
            find.text(strings(tester).ng_behind_cloudflare_access),
          );
        case 'address':
          final address = find.byKey(const Key('ng-connect-address-field'));
          await visible(tester, address);
          await tester.enterText(
            find.descendant(of: address, matching: find.byType(TextField)),
            'http://different.invalid:9119',
          );
        case 'dispose':
          await tester.pumpWidget(const SizedBox());
      }
      await tester.pump();
      backend.held!.complete();
      await drain(tester);
      expect(connected, isEmpty);
      expect(manager.getConnections(), isEmpty);
      expect(credentials.values, isEmpty);
      expect(backend.closes, 1);
      expect(backend.logouts, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'back during held gateway password auth cannot save late credentials',
    (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        await open(tester);
        final gateway = SetupSocksGateway()..authRequired = true;
        final authEntered = Completer<void>();
        final authReply = Completer<SetupReply>();
        gateway.respond = (path, body) async {
          if (path == '/auth/password-login') {
            authEntered.complete();
            return authReply.future;
          }
          if (path == '/api/status') {
            return const SetupReply(200, {
              'version': 'fixture',
              'auth_required': true,
              'auth_providers': ['basic'],
              'profiles': [],
            });
          }
          return const SetupReply(200, {'profiles': []});
        };
        await tester.runAsync(gateway.start);
        addTearDown(gateway.close);
        backend.port = gateway.server.port;
        await choose(tester);
        await fill(tester);
        await press(tester, find.byKey(const Key('tailnet-setup-connect')));
        await drain(tester);
        await press(tester, find.text(strings(tester).ng_continue_to_sign_in));
        await tester.pumpAndSettle();
        final fields = find.byType(NgField);
        await tester.enterText(
          find.descendant(of: fields.at(0), matching: find.byType(TextField)),
          'fixture',
        );
        await tester.enterText(
          find.descendant(of: fields.at(1), matching: find.byType(TextField)),
          'fixture-password',
        );
        await press(
          tester,
          find.widgetWithText(NgPrimaryButton, strings(tester).ng_sign_in_2),
        );
        await drain(tester, 25);
        expect(
          authEntered.isCompleted,
          isTrue,
          reason: gateway.requests.join(', '),
        );
        expect(manager.getConnections(), isEmpty);
        await tester.tap(find.byIcon(Icons.arrow_back).first);
        await tester.pump();
        authReply.complete(const SetupReply(200, {'ok': true}));
        await drain(tester);
        expect(manager.getConnections(), isEmpty);
        expect(connected, isEmpty);
        expect(credentials.values, isEmpty);
        expect(backend.logouts, 0);
        expect(tester.takeException(), isNull);
      }, SetupRealHttp());
    },
  );

  testWidgets(
    'browser-only Tailnet gateway gives guidance and token alternative, not a WebView bypass',
    (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        await open(tester);
        final gateway = SetupSocksGateway()
          ..authRequired = true
          ..browserOnly = true;
        await tester.runAsync(gateway.start);
        addTearDown(gateway.close);
        backend.port = gateway.server.port;
        await choose(tester);
        await fill(tester);
        await press(tester, find.byKey(const Key('tailnet-setup-connect')));
        await drain(tester);
        await press(tester, find.text(strings(tester).ng_continue_to_sign_in));
        await tester.pumpAndSettle();
        expect(find.text(strings(tester).tailnet_acl_guidance), findsOneWidget);
        expect(
          find.text(strings(tester).ng_sign_in_with_browser),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ng-connect-deployment-token-field')),
          findsOneWidget,
        );
        await tester.tap(find.byIcon(Icons.arrow_back).first);
        await drain(tester);
        expect(credentials.values, isEmpty);
        expect(manager.getConnections(), isEmpty);
      }, SetupRealHttp());
    },
  );

  testWidgets(
    'a different saved native owner yields recoverable busy without disconnecting it',
    (tester) async {
      await open(tester);
      final existing = await manager.saveSingleLoginConnection(
        url: GatewayUrl.parse('http://existing.invalid:9119'),
        signInMethod: 'none',
      );
      await manager.updateTailnetConfiguration(
        existing.id,
        const TailnetConnectionSettings(enabled: true),
        authKey: fixtureKey,
      );
      await tester.runAsync(() => service.start(existing));
      await choose(tester);
      await fill(tester);
      await press(tester, find.byKey(const Key('tailnet-setup-connect')));
      await drain(tester);
      expect(find.text(strings(tester).ng_h1cp_cloud_err_busy), findsOneWidget);
      expect(service.isRunningFor(existing), isTrue);
      expect(backend.starts, 1);
      expect(backend.closes, 0);
      expect(manager.getConnections().single.id, existing.id);
      expect(connected, isEmpty);
    },
  );

  for (final failure in ['proxy-auth', 'gateway-timeout']) {
    testWidgets(
      '$failure never completes setup and cleans its provisional owner',
      (tester) async {
        await HttpOverrides.runWithHttpOverrides(() async {
          await open(tester);
          final gateway = SetupSocksGateway()
            ..rejectProxyAuth = failure == 'proxy-auth';
          final held = Completer<SetupReply>();
          if (failure == 'gateway-timeout') {
            gateway.respond = (_, _) => held.future;
          }
          await tester.runAsync(gateway.start);
          addTearDown(gateway.close);
          backend.port = gateway.server.port;
          await choose(tester);
          await fill(tester);
          await press(tester, find.byKey(const Key('tailnet-setup-connect')));
          await drain(tester, 10);
          if (failure == 'gateway-timeout') {
            expect(gateway.requests, ['/api/status']);
            await tester.pump(const Duration(seconds: 16));
            await drain(tester, 10);
            held.complete(const SetupReply(200, {'version': 'late-fixture'}));
          }
          await drain(tester);
          expect(manager.getConnections(), isEmpty);
          expect(connected, isEmpty);
          expect(service.activeConnectionId, isNull);
          expect(credentials.values, isEmpty);
          expect(backend.closes, 1);
          expect(
            tester
                .widget<NgTailnetSetupForm>(find.byType(NgTailnetSetupForm))
                .busy,
            isFalse,
          );
        }, SetupRealHttp());
      },
    );
  }

  testWidgets(
    'capture light fresh options, form and dark pending/error; RTL narrow 2x fits',
    (tester) async {
      await tester.runAsync(() async {
        final flutterRoot =
            Platform.environment['FLUTTER_ROOT'] ??
            '/opt/homebrew/share/flutter';
        for (final entry in {
          'Geist': 'assets/fonts/geist/Geist-Regular.ttf',
          'Cinzel': 'assets/fonts/Cinzel-Variable.ttf',
          'Roboto':
              '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
          'MaterialIcons':
              '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          'SFArabic': '/System/Library/Fonts/SFArabic.ttf',
          'Arial': '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
        }.entries) {
          final file = File(entry.value);
          if (await file.exists()) {
            await (FontLoader(entry.key)..addFont(
                  Future.value(ByteData.sublistView(await file.readAsBytes())),
                ))
                .load();
          }
        }
      });
      tester.view.resetPhysicalSize();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1100);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester);
      await capture(tester, 'fixture-light-fresh-options');
      await choose(tester);
      await fill(tester);
      await tester.ensureVisible(find.byType(NgTailnetSetupForm));
      await tester.pumpAndSettle();
      await capture(tester, 'fixture-light-form');
      backend.fail = true;
      await press(tester, find.byKey(const Key('tailnet-setup-connect')));
      await drain(tester);
      await capture(tester, 'fixture-light-error');
      await tester.pumpWidget(const SizedBox());
      await open(tester, brightness: Brightness.dark);
      await choose(tester);
      await fill(tester);
      backend.held = Completer<void>();
      await press(tester, find.byKey(const Key('tailnet-setup-connect')));
      await drain(tester, 2);
      expect(backend.starts, 1);
      expect(find.text(strings(tester).ng_connecting), findsOneWidget);
      await capture(tester, 'fixture-dark-pending');
      await press(tester, find.byKey(const Key('tailnet-setup-cancel')));
      backend.held!.complete();
      await drain(tester);
      await tester.pumpWidget(const SizedBox());
      tester.view.physicalSize = const Size(320, 932);
      await open(tester, brightness: Brightness.dark, rtl: true, scale: 2);
      await choose(tester);
      await tester.ensureVisible(find.byType(NgTailnetSetupForm));
      await tester.pumpAndSettle();
      await capture(tester, 'fixture-dark-rtl-narrow-2x-form-top');
      await tester.ensureVisible(find.byKey(const Key('tailnet-setup-cancel')));
      await tester.pumpAndSettle();
      await capture(tester, 'fixture-dark-rtl-narrow-2x');
      await press(tester, find.byKey(const Key('tailnet-setup-cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(NgTailnetSetupForm), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
