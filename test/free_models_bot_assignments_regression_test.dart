import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_monitor_service.dart';
import 'package:hermes_android/core/free_models/free_models_store.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'support/recording_turn_notification_sink.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_assignments.dart';
import 'package:hermes_android/core/free_models/free_models_diff.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/fallback_config_contract.dart';

class BotFixture {
  final connection = SavedConnection(
    id: 'c',
    label: 'Fixture',
    host: 'fixture.invalid',
    port: 443,
    apiKey: 'test',
    useHttps: true,
    gatewayProfile: 'research',
    dashboardProxied: true,
  );
  final requests = <http.Request>[];
  List<BotRosterProfile> bots = const [
    BotRosterProfile(
      name: 'helper',
      path: '/fixture',
      isDefault: false,
      provider: 'openrouter',
      model: 'main/paid',
    ),
  ];
  bool failFallback = false, failAuxiliary = false, timeoutFallback = false;
  Completer<http.Response>? heldFallback;
  final fallbackEntered = Completer<void>();
  Duration delay = Duration.zero;
  int active = 0, maxActive = 0;
  late final client = DashboardClient.fromConnection(
    connection,
    httpClient: MockClient((request) async {
      requests.add(request);
      expect(request.method, 'GET');
      final profile = request.url.queryParameters['profile'];
      final botRead =
          profile != null &&
          profile != 'research' &&
          (request.url.path == '/api/config' ||
              request.url.path == '/api/model/auxiliary');
      if (botRead) {
        active++;
        if (active > maxActive) maxActive = active;
      }
      try {
        if (botRead && delay != Duration.zero) {
          await Future<void>.delayed(delay);
        }
        Object body;
        switch (request.url.path) {
          case '/openapi.json':
            body = fallbackConfigSchema();
          case '/api/model/info':
            body = {'provider': 'openrouter', 'model': 'main/paid'};
          case '/api/model/options':
            body = {
              'provider': 'openrouter',
              'model': 'main/paid',
              'providers': [
                {
                  'slug': 'openrouter',
                  'name': 'OpenRouter',
                  'is_current': true,
                  'models': ['main/paid'],
                },
              ],
            };
          case '/api/config':
            if (botRead && heldFallback != null) {
              if (!fallbackEntered.isCompleted) fallbackEntered.complete();
              return await heldFallback!.future;
            }
            if (botRead && timeoutFallback) {
              throw TimeoutException('per-request HTTP timeout');
            }
            if (botRead && failFallback) return http.Response('{}', 503);
            body = {
              'fallback_providers': botRead
                  ? [
                      {'provider': 'openrouter', 'model': 'bot-only/free'},
                    ]
                  : [],
            };
          case '/api/model/auxiliary':
            if (botRead && failAuxiliary) return http.Response('{}', 404);
            body = {
              'tasks': botRead
                  ? [
                      {
                        'task': 'compression',
                        'provider': 'nous',
                        'model': 'bot-aux/free',
                        'label': 'Compression',
                      },
                    ]
                  : [],
            };
          case '/api/providers/custom-endpoints':
          case '/api/model/custom-endpoints':
            body = {'endpoints': []};
          default:
            return http.Response('{}', 404);
        }
        return http.Response(jsonEncode(body), 200);
      } finally {
        if (botRead) active--;
      }
    }),
  );
  Future<FreeModelsInventorySnapshot> collect(
    SharedPreferences prefs, {
    bool Function()? isCurrent,
    Duration budget = FreeModelsAssignmentInventory.defaultBotReadBudget,
    bool rosterAvailable = true,
  }) => FreeModelsAssignmentInventory.collect(
    connection: connection,
    prefs: prefs,
    dashboardClient: client,
    readBots: rosterAvailable ? () async => bots : null,
    isCurrent: isCurrent,
    botReadBudget: budget,
  );
}

FreeModelEntry model({
  bool paid = false,
  bool unknown = false,
  String provider = 'openrouter',
  String id = 'bot-only/free',
}) => FreeModelEntry(
  canonicalProvider: provider,
  modelId: id,
  price: FreeModelPrice(
    classification: unknown
        ? FreeModelPriceClassification.dynamicOrUnknown
        : paid
        ? FreeModelPriceClassification.paid
        : FreeModelPriceClassification.free,
  ),
);
CatalogAdapterFetchResult fetch(
  List<FreeModelEntry> entries, {
  String provider = 'openrouter',
  bool complete = true,
}) => CatalogAdapterFetchResult(
  canonicalProvider: provider,
  sourceUrl: 'https://example.invalid/public-catalog',
  status: complete
      ? CatalogFetchStatus.complete
      : CatalogFetchStatus.incompleteOrError,
  entries: entries,
  explicitlyConfirmedEmpty: entries.isEmpty && complete,
);
FreeModelsDiffOutcome diff(
  ProviderCatalogBaseline? previous,
  CatalogAdapterFetchResult fetched,
  FreeModelsInventorySnapshot inventory,
) => FreeModelsDiffEngine.applyFetch(
  scopeKey: 'fixture-scope',
  canonicalProvider: fetched.canonicalProvider,
  sourceUrl: fetched.sourceUrl,
  previousBaseline: previous,
  fetchResult: fetched,
  providerAssignments: inventory.assignments,
  coverage: inventory.coverage,
  nowUtc: DateTime.now().toUtc(),
  minRemovalSeparation: Duration.zero,
);
ProviderCatalogBaseline reload(ProviderCatalogBaseline baseline) =>
    ProviderCatalogBaseline.fromJson(
      jsonDecode(jsonEncode(baseline.toJson())) as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late BotFixture fixture;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    fixture = BotFixture();
  });
  tearDown(() => fixture.client.close());

  test(
    'collector covers a known bot own fallback retrievable by the existing client',
    () async {
      // Original independent review contract/assertions retained after initial RED.
      final actualBotFallback = await fixture.client.getFallbackConfig(
        profile: 'helper',
      );
      expect(actualBotFallback.entries.single.model, 'bot-only/free');
      fixture.requests.clear();
      final collected = await fixture.collect(prefs);
      // ignore: avoid_print
      print(
        'assignments=${collected.assignments.map((a) => a.modelId).toList()} profileReads=${fixture.requests.map((r) => "${r.url.path}?profile=${r.url.queryParameters['profile']}").toList()}',
      );
      expect(
        collected.assignments.any((a) => a.modelId == 'bot-only/free'),
        isTrue,
        reason:
            'The known helper bot fallback is allocated in Ares and the existing read contract returns it',
      );
      final fallback = collected.assignments.singleWhere(
        (a) => a.slotId == 'bot:helper:fallback:1',
      );
      expect(fallback.kind, FreeModelAllocationKind.fallback);
      expect(fallback.targetLabel, contains('helper'));
      expect(fallback.configuredProvider, 'openrouter');
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/config' &&
              r.url.queryParameters['profile'] == 'helper' &&
              r.url.queryParameters['include_defaults'] == 'false',
        ),
        isTrue,
      );
    },
  );

  test(
    'bot auxiliary read is profile-scoped, typed, and expands configured providers',
    () async {
      final collected = await fixture.collect(prefs);
      final aux = collected.assignments.singleWhere(
        (a) => a.slotId == 'bot:helper:aux:compression',
      );
      expect(aux.kind, FreeModelAllocationKind.auxiliary);
      expect(aux.modelId, 'bot-aux/free');
      expect(aux.canonicalProvider, 'nous');
      expect(aux.targetLabel, contains('Compression'));
      expect(
        collected.configuredProviders.map((p) => p.canonicalProvider),
        contains('nous'),
      );
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/model/auxiliary' &&
              r.url.queryParameters['profile'] == 'helper',
        ),
        isTrue,
      );
      expect(collected.coverage.botsChecked, isTrue);
      expect(
        collected.coverage.unavailableReasons.any(
          (r) => r.contains('Agent') && r.contains('unavailable'),
        ),
        isFalse,
      );
      expect(
        collected.coverage.status,
        AssignmentCoverageStatus.partial,
        reason: 'Unrelated gateways/profiles are not enumerated',
      );
    },
  );

  test(
    'a bot with no explicit main model still has its own fallback and auxiliary slots read',
    () async {
      fixture.bots = const [
        BotRosterProfile(name: 'helper', path: '/fixture', isDefault: false),
      ];
      final collected = await fixture.collect(prefs);
      expect(
        collected.assignments.map((a) => a.modelId),
        containsAll(['bot-only/free', 'bot-aux/free']),
      );
      expect(collected.coverage.botsChecked, isTrue);
    },
  );

  test(
    'replacement monitor posts the deferred bot-only paid alert once after fresh real inventory',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      await prefs.setBool(FreeModelsStore.catalogConsentKey, true);
      notificationPrefs.value = NotificationPrefs.defaults;
      await NotificationPrefsStore.setKind(
        HermesNotificationKind.assignedFreeModelUnavailable,
        true,
      );
      final sink = RecordingTurnNotificationSink()..permissionResult = true;
      var paid = false;
      var headlessStyle = false;
      FreeModelsMonitorService create() => FreeModelsMonitorService(
        prefs: prefs,
        notifications: TurnNotificationService(sink: sink),
        enableLifecycleTimers: false,
        onScheduleNative: (_) async => true,
        onCancelNative: () async => true,
        inventoryCollector: (_, _) =>
            fixture.collect(prefs, rosterAvailable: !headlessStyle),
        catalogFetcher: (adapter) async => adapter.canonicalProvider == 'nous'
            ? fetch([
                model(provider: 'nous', id: 'bot-aux/free'),
              ], provider: 'nous')
            : fetch([model(paid: paid)]),
      );
      var service = create()..bind(connection: fixture.connection);
      try {
        await service.runCheck();
        paid = true;
        headlessStyle = true;
        await service.runCheck();
        expect(sink.shown, isEmpty);
        final key = service.scope!.scopeKey;
        expect(
          FreeModelsStore(prefs)
              .readState(key)!
              .baselines['openrouter']!
              .records['bot-only/free']!
              .unavailableAlertPending,
          isTrue,
        );
        service.dispose();
        headlessStyle = false;
        service = create()..bind(connection: fixture.connection);
        await service.runCheck();
        expect(sink.shown, hasLength(1));
        expect(
          sink.shown.single.kind,
          HermesNotificationKind.assignedFreeModelUnavailable,
        );
        expect(sink.shown.single.body, contains('Fallback #1'));
        expect(sink.shown.single.body, contains('helper'));
        await service.runCheck();
        expect(sink.shown, hasLength(1));
      } finally {
        service.dispose();
        debugDefaultTargetPlatformOverride = null;
        notificationPrefs.value = NotificationPrefs.defaults;
      }
    },
  );

  for (final paid in [false, true]) {
    test(
      'fresh bot-only fallback ${paid ? 'paid' : 'removed'} transition names the real allocation',
      () async {
        final collected = await fixture.collect(prefs);
        final seeded = diff(null, fetch([model()]), collected).nextBaseline;
        final transition = fetch(paid ? [model(paid: true)] : []);
        final first = diff(seeded, transition, collected);
        final result = paid
            ? first
            : diff(first.nextBaseline, transition, collected);
        expect(result.events, hasLength(1));
        expect(
          result.events.single.type,
          paid
              ? FreeModelAlertType.assignedBecamePaid
              : FreeModelAlertType.assignedRemoved,
        );
        expect(
          result.events.single.assignments.single.slotId,
          'bot:helper:fallback:1',
        );
        expect(
          result.events.single.assignments.single.targetLabel,
          contains('helper'),
        );
      },
    );

    test(
      'headless unknown bot coverage defers ${paid ? 'paid' : 'removed'} alert durably until fresh bot read',
      () async {
        final foreground = await fixture.collect(prefs);
        final seeded = diff(null, fetch([model()]), foreground).nextBaseline;
        final headless = await fixture.collect(prefs, rosterAvailable: false);
        expect(headless.coverage.botsChecked, isFalse);
        expect(
          headless.assignments.any((a) => a.modelId == 'bot-only/free'),
          isFalse,
        );
        final transition = fetch(paid ? [model(paid: true)] : []);
        var deferred = diff(seeded, transition, headless);
        if (!paid) deferred = diff(deferred.nextBaseline, transition, headless);
        expect(deferred.events, isEmpty);
        expect(
          deferred
              .nextBaseline
              .records['bot-only/free']!
              .unavailableAlertPending,
          isTrue,
        );
        expect(
          deferred.nextBaseline.records['bot-only/free']!.status,
          paid ? FreeModelStatus.noLongerFree : FreeModelStatus.removed,
        );
        final persisted = reload(deferred.nextBaseline);
        final fresh = await fixture.collect(prefs);
        final delivered = diff(persisted, transition, fresh);
        expect(delivered.events, hasLength(1));
        expect(
          delivered.events.single.assignments.single.slotId,
          'bot:helper:fallback:1',
        );
        expect(
          delivered
              .nextBaseline
              .records['bot-only/free']!
              .unavailableAlertPending,
          isFalse,
        );
        expect(
          diff(reload(delivered.nextBaseline), transition, fresh).events,
          isEmpty,
        );
      },
    );
  }

  test(
    'fresh bot-only auxiliary paid transition uses its provider and exact slot',
    () async {
      final collected = await fixture.collect(prefs);
      final seeded = diff(
        null,
        fetch([model(provider: 'nous', id: 'bot-aux/free')], provider: 'nous'),
        collected,
      ).nextBaseline;
      final paid = diff(
        seeded,
        fetch([
          model(provider: 'nous', id: 'bot-aux/free', paid: true),
        ], provider: 'nous'),
        collected,
      );
      expect(paid.events.single.type, FreeModelAlertType.assignedBecamePaid);
      expect(
        paid.events.single.assignments.single.slotId,
        'bot:helper:aux:compression',
      );
      expect(paid.events.single.canonicalProvider, 'nous');
    },
  );

  test(
    'deferred paid alert still needs fresh accurate pricing, not a stale terminal proof',
    () async {
      final known = await fixture.collect(prefs);
      final unknown = await fixture.collect(prefs, rosterAvailable: false);
      final seeded = diff(null, fetch([model()]), known).nextBaseline;
      final deferred = diff(seeded, fetch([model(paid: true)]), unknown);
      final fresh = await fixture.collect(prefs);
      final uncertain = diff(
        reload(deferred.nextBaseline),
        fetch([model(unknown: true)]),
        fresh,
      );
      expect(uncertain.events, isEmpty);
      expect(
        uncertain
            .nextBaseline
            .records['bot-only/free']!
            .unavailableAlertPending,
        isTrue,
      );
      expect(
        diff(
          uncertain.nextBaseline,
          fetch([model(paid: true)]),
          fresh,
        ).events.single.type,
        FreeModelAlertType.assignedBecamePaid,
      );
    },
  );

  test(
    'fresh roster removal clears deferred alert without claiming stale bot allocations',
    () async {
      final known = await fixture.collect(prefs);
      final seeded = diff(null, fetch([model()]), known).nextBaseline;
      final unknown = await fixture.collect(prefs, rosterAvailable: false);
      final deferred = diff(seeded, fetch([model(paid: true)]), unknown);
      fixture.bots = [];
      final fresh = await fixture.collect(prefs);
      final resolved = diff(
        reload(deferred.nextBaseline),
        fetch([model(paid: true)]),
        fresh,
      );
      expect(resolved.events, isEmpty);
      expect(
        resolved.nextBaseline.records['bot-only/free']!.unavailableAlertPending,
        isFalse,
      );
    },
  );

  for (final failure in ['fallback', 'auxiliary']) {
    test(
      'concrete bot $failure read failure stays unknown, preserving successful selected reads',
      () async {
        fixture.failFallback = failure == 'fallback';
        fixture.failAuxiliary = failure == 'auxiliary';
        final collected = await fixture.collect(prefs);
        expect(collected.coverage.botsChecked, isFalse);
        expect(collected.coverage.mainChecked, isTrue);
        expect(collected.coverage.fallbackChecked, isTrue);
        expect(collected.coverage.auxiliaryChecked, isTrue);
        expect(
          collected.coverage.unavailableReasons.join(' '),
          contains('Agent helper $failure allocation unavailable'),
        );
      },
    );
  }

  test(
    'known bot enumeration is capped and has at most two profile requests in flight',
    () async {
      fixture.bots = List.generate(
        20,
        (i) => BotRosterProfile(
          name: 'helper$i',
          path: '/fixture',
          isDefault: false,
        ),
      );
      fixture.delay = const Duration(milliseconds: 2);
      final collected = await fixture.collect(prefs);
      final profiles = fixture.requests
          .where((r) => r.url.path == '/api/config')
          .map((r) => r.url.queryParameters['profile'])
          .where((p) => p != 'research')
          .toSet();
      expect(profiles.length, FreeModelsAssignmentInventory.maxBotProfiles);
      expect(
        fixture.maxActive,
        lessThanOrEqualTo(FreeModelsAssignmentInventory.botReadConcurrency),
      );
      expect(collected.coverage.botsChecked, isFalse);
      expect(
        collected.coverage.unavailableReasons.join(' '),
        contains('limit reached'),
      );
    },
  );

  test(
    'owner revocation during real bot config read stops auxiliary and further bot requests',
    () async {
      final gate = Completer<http.Response>();
      fixture.heldFallback = gate;
      var current = true;
      final run = fixture.collect(prefs, isCurrent: () => current);
      await fixture.fallbackEntered.future;
      current = false;
      gate.complete(
        http.Response(
          jsonEncode({
            'fallback_providers': [
              {'provider': 'openrouter', 'model': 'bot-only/free'},
            ],
          }),
          200,
        ),
      );
      final collected = await run;
      expect(
        collected.assignments.any((a) => a.slotId == 'bot:helper:fallback:1'),
        isFalse,
      );
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/model/auxiliary' &&
              r.url.queryParameters['profile'] == 'helper',
        ),
        isFalse,
      );
      expect(collected.coverage.botsChecked, isFalse);
    },
  );

  test(
    'bot deadline returns bounded unknown coverage and late fallback completion cannot issue auxiliary HTTP',
    () async {
      final gate = Completer<http.Response>();
      fixture.heldFallback = gate;
      final stopwatch = Stopwatch()..start();
      final run = fixture.collect(
        prefs,
        budget: const Duration(milliseconds: 30),
      );
      await fixture.fallbackEntered.future;
      final collected = await run;
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
      expect(collected.coverage.botsChecked, isFalse);
      gate.complete(http.Response('{"fallback_providers":[]}', 200));
      await Future<void>.delayed(Duration.zero);
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/model/auxiliary' &&
              r.url.queryParameters['profile'] == 'helper',
        ),
        isFalse,
      );
    },
  );

  test(
    'early bot budget timeout callback before wall-clock deadline still blocks auxiliary HTTP',
    () async {
      final gate = Completer<http.Response>();
      fixture.heldFallback = gate;
      const budget = Duration(milliseconds: 250);
      final stopwatch = Stopwatch()..start();
      Timer? capturedTimer;
      void Function()? capturedCallback;
      Zone? capturedZone;
      final run = runZoned(
        () => fixture.collect(prefs, budget: budget),
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, f) {
            final timer = parent.createTimer(zone, duration, f);
            if (duration > Duration.zero && duration <= budget) {
              capturedTimer = timer;
              capturedCallback = f;
              capturedZone = zone;
            }
            return timer;
          },
        ),
      );
      await fixture.fallbackEntered.future;
      expect(capturedTimer?.isActive, isTrue);
      // Fire the bot budget timeout callback early while wall-clock time is
      // still before deadline (simulating timer/wall-clock drift or precision).
      capturedTimer!.cancel();
      capturedZone!.run(capturedCallback!);

      final collected = await run;
      expect(stopwatch.elapsed, lessThan(budget));
      expect(collected.coverage.botsChecked, isFalse);
      gate.complete(http.Response('{"fallback_providers":[]}', 200));
      await Future<void>.delayed(Duration.zero);
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/model/auxiliary' &&
              r.url.queryParameters['profile'] == 'helper',
        ),
        isFalse,
      );
    },
  );

  test(
    'pre-deadline individual fallback HTTP timeout does not trip global bot budget latch',
    () async {
      fixture.timeoutFallback = true;
      final collected = await fixture.collect(prefs);
      expect(collected.coverage.botsChecked, isFalse);
      expect(
        collected.assignments.any(
          (a) =>
              a.slotId == 'bot:helper:aux:compression' &&
              a.modelId == 'bot-aux/free',
        ),
        isTrue,
      );
      expect(
        fixture.requests.any(
          (r) =>
              r.url.path == '/api/model/auxiliary' &&
              r.url.queryParameters['profile'] == 'helper',
        ),
        isTrue,
      );
    },
  );
}
