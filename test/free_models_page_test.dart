import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_assignments.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:hermes_android/core/free_models/free_models_monitor_service.dart';
import 'package:hermes_android/core/free_models/free_models_page.dart';
import 'package:hermes_android/core/free_models/free_models_store.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/more_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/recording_turn_notification_sink.dart';

class _Gateway extends NextGenGateway {
  _Gateway(super.connection);
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => {};
  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => throw StateError('Fixture disconnected');
}

Future<void> capture(WidgetTester tester, String name) async {
  if (Platform.environment['ARES_FREE_MODELS_SCREENSHOTS'] != '1') return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('capture')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('artifacts/free-models/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late SavedConnection connection;
  late FreeModelsMonitorService monitor;
  late _Gateway gateway;
  late RecordingTurnNotificationSink sink;

  setUpAll(() async {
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

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          FreeModelsBackgroundBridge.channel,
          (call) async => call.method == 'releaseCommit' ? null : true,
        );
    SharedPreferences.setMockInitialValues({
      FreeModelsStore.catalogConsentKey: true,
    });
    prefs = await SharedPreferences.getInstance();
    notificationPrefs.value = NotificationPrefs.defaults;
    connection = SavedConnection(
      id: 'fixture',
      label: 'Demonstration gateway',
      host: 'example.invalid',
      port: 443,
      useHttps: true,
      apiKey: 'fixture-only',
    );
    sink = RecordingTurnNotificationSink()..permissionResult = false;
    monitor = FreeModelsMonitorService(
      prefs: prefs,
      notifications: TurnNotificationService(sink: sink),
      enableLifecycleTimers: false,
      onScheduleNative: (_) async => true,
      onCancelNative: () async => true,
      inventoryCollector: (_, _) async => const FreeModelsInventorySnapshot(
        configuredProviders: [],
        assignments: [],
        coverage: AssignmentCoverage.unknown,
      ),
    );
    final scope = MonitorScopeIdentity.fromConnection(connection);
    final now = DateTime.now().toUtc();
    FreeModelEntry model(String id) => FreeModelEntry(
      canonicalProvider: 'openrouter',
      modelId: id,
      displayName: id == 'example/chat:free'
          ? 'Example Chat — free'
          : 'Retired Example',
      contextLength: 131072,
      supportsTools: true,
      supportsReasoning: true,
      price: const FreeModelPrice(
        classification: FreeModelPriceClassification.free,
      ),
      pricingUrl: 'https://openrouter.ai/models',
    );
    await FreeModelsStore(prefs).writeState(
      FreeModelsMonitorState(
        scopeKey: scope.scopeKey,
        configuredProviders: [
          resolveConfiguredProviderMapping(configuredSlug: 'openrouter'),
        ],
        baselines: {
          'openrouter': ProviderCatalogBaseline(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            hasSeededBaseline: true,
            lastSuccessfulCheckAtUtc: now,
            records: {
              'example/chat:free': TrackedFreeModelRecord(
                entry: model('example/chat:free'),
                status: FreeModelStatus.available,
                generation: 1,
                firstSeenFreeAtUtc: now,
                lastSeenFreeAtUtc: now,
              ),
              'example/retired:free': TrackedFreeModelRecord(
                entry: model('example/retired:free'),
                status: FreeModelStatus.removed,
                generation: 1,
                firstSeenFreeAtUtc: now,
                lastSeenFreeAtUtc: now,
                removedOrPaidAtUtc: now,
              ),
            },
          ),
        },
        assignments: const [
          FreeModelAssignment(
            kind: FreeModelAllocationKind.auxiliary,
            configuredProvider: 'openrouter',
            canonicalProvider: 'openrouter',
            modelId: 'example/retired:free',
            targetLabel: 'Auxiliary: summarisation',
          ),
        ],
        lastSuccessfulCheckAtUtc: now,
      ),
    );
    monitor.bind(connection: connection);
    gateway = _Gateway(connection);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => <Object>[],
        );
  });
  tearDown(() {
    monitor.dispose();
    gateway.dispose();
    debugDefaultTargetPlatformOverride = null;
    notificationPrefs.value = NotificationPrefs.defaults;
  });

  Future<void> mount(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(412, 960),
    double scale = 1,
    bool rtl = false,
    ThemeData? themeOverride,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme:
              themeOverride ??
              nextGenTheme(Brightness.dark, NextGenLook.instance),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: child!,
            ),
          ),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            freeModelsMonitor: monitor,
            child: page,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final nextGen in [false, true]) {
    testWidgets(
      'free status ink follows the active ${nextGen ? 'NextGen' : 'Classic ColorScheme'} tokens',
      (tester) async {
        final theme = nextGen
            ? nextGenTheme(Brightness.dark, NextGenLook.instance)
            : ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xff744588),
                ).copyWith(tertiary: const Color(0xff175438)),
              );
        await mount(
          tester,
          FreeModelsPage(monitor: monitor),
          themeOverride: theme,
        );
        final free = find.text('Free');
        await tester.scrollUntilVisible(
          free,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(free).style!.color,
          nextGen
              ? theme.extension<NgColors>()!.success
              : theme.colorScheme.tertiary,
        );
      },
    );
  }

  testWidgets(
    'More opens the real shared Free models page without enabling alerts',
    (tester) async {
      await mount(tester, NgMorePage(onOpenSession: (_) {}));
      final entry = find.byKey(const ValueKey('ng-more-free-models'));
      await tester.scrollUntilVisible(
        entry,
        400,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('ng-more-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(FreeModelsPage), findsOneWidget);
      expect(
        notificationPrefs.value.kinds[HermesNotificationKind.newFreeModels],
        isFalse,
      );
      await capture(tester, 'more-entry');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'catalogue, assigned removal, details and safe pricing link are rendered',
    (tester) async {
      await mount(tester, FreeModelsPage(monitor: monitor));
      await capture(tester, 'dashboard');
      final card = find.byKey(
        const ValueKey('free-model-card-example/chat:free'),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      await capture(tester, 'catalogue');
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('free-models-detail-open-pricing')),
        findsOneWidget,
      );
      await capture(tester, 'model-detail');
      Navigator.of(
        tester.element(
          find.byKey(const ValueKey('free-models-detail-open-pricing')),
        ),
      ).pop();
      await tester.pumpAndSettle();
      final filter = find.byKey(const ValueKey('free-models-filter-removed'));
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      final removed = find.byKey(
        const ValueKey('free-model-card-example/retired:free'),
      );
      await tester.ensureVisible(removed);
      await tester.pumpAndSettle();
      expect(removed, findsOneWidget);
      expect(find.textContaining('Auxiliary: summarisation'), findsWidgets);
      await capture(tester, 'assigned-removed');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'real Settings and catalogue switches mirror both ways and reload',
    (tester) async {
      await mount(
        tester,
        const NgSettingsPage(initialCategory: SettingsCategory.notifications),
        size: const Size(412, 1800),
      );
      final setting = find.byKey(const ValueKey('ng-notify-free-models-new'));
      await tester.ensureVisible(setting);
      await tester.tap(setting);
      await tester.pumpAndSettle();
      expect(
        notificationPrefs.value.kinds[HermesNotificationKind.newFreeModels],
        isTrue,
      );
      await capture(tester, 'settings-switches');
      await mount(tester, FreeModelsPage(monitor: monitor));
      final pageSwitch = find.byKey(const ValueKey('free-models-notify-new'));
      expect(tester.widget<SwitchListTile>(pageSwitch).value, isTrue);
      await tester.ensureVisible(pageSwitch);
      await tester.tap(pageSwitch);
      await tester.pumpAndSettle();
      await NotificationPrefsStore.load();
      expect(
        notificationPrefs.value.kinds[HermesNotificationKind.newFreeModels],
        isFalse,
      );
      await mount(
        tester,
        const NgSettingsPage(initialCategory: SettingsCategory.notifications),
      );
      expect(tester.widget<SwitchListTile>(setting).value, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '320px, RTL and 2x text stay usable; automotive blocks all controls',
    (tester) async {
      await mount(
        tester,
        FreeModelsPage(monitor: monitor),
        size: const Size(320, 960),
        scale: 2,
        rtl: true,
      );
      await capture(tester, 'rtl-320-text2');
      final search = find.byKey(const ValueKey('free-models-search'));
      await tester.scrollUntilVisible(
        search,
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(search, 'not-present');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('free-model-card-example/chat:free')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await mount(
        tester,
        FreeModelsPage(monitor: monitor, automotiveOverride: true),
      );
      expect(
        find.byKey(const ValueKey('free-models-automotive-blocked')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('free-models-notify-new')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('free-models-refresh')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
