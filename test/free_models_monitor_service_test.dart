import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_assignments.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:hermes_android/core/free_models/free_models_monitor_service.dart';
import 'package:hermes_android/core/free_models/free_models_store.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'support/recording_turn_notification_sink.dart';

final connection = SavedConnection(
  id: 'fixture',
  label: 'Fixture gateway',
  host: 'example.invalid',
  port: 443,
  useHttps: true,
  apiKey: 'test-only',
);
const provider = ConfiguredProviderMapping(
  configuredSlug: 'openrouter',
  displayName: 'OpenRouter',
  canonicalProvider: 'openrouter',
  pricingSupported: true,
);
const inventory = FreeModelsInventorySnapshot(
  configuredProviders: [provider],
  assignments: [],
  coverage: AssignmentCoverage.unknown,
);
FreeModelEntry entry(String id) => FreeModelEntry(
  canonicalProvider: 'openrouter',
  modelId: id,
  displayName: id,
  price: const FreeModelPrice(
    classification: FreeModelPriceClassification.free,
  ),
);
CatalogAdapterFetchResult result(List<String> ids) => CatalogAdapterFetchResult(
  canonicalProvider: 'openrouter',
  sourceUrl: 'https://openrouter.ai/api/v1/models',
  status: CatalogFetchStatus.complete,
  entries: ids.map(entry).toList(),
);

class RejectingStore extends InMemorySharedPreferencesStore {
  RejectingStore() : super.withData({});
  String? rejectSubstring;
  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (rejectSubstring != null && key.contains(rejectSubstring!)) {
      return Future.value(false);
    }
    return super.setValue(valueType, key, value);
  }
}

class HeldInitialisationSink extends RecordingTurnNotificationSink {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> initialize() async {
    if (!entered.isCompleted) entered.complete();
    await release.future;
    await super.initialize();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late RecordingTurnNotificationSink sink;
  late List<String> ids;
  final services = <FreeModelsMonitorService>[];

  FreeModelsMonitorService create({
    FreeModelsCatalogFetcher? fetcher,
    RecordingTurnNotificationSink? customSink,
    SavedConnection? Function()? lookup,
  }) {
    final service = FreeModelsMonitorService(
      prefs: prefs,
      notifications: TurnNotificationService(sink: customSink ?? sink),
      catalogFetcher: fetcher ?? (_) async => result(ids),
      inventoryCollector: (_, _) async => inventory,
      enableLifecycleTimers: false,
      onScheduleNative: (_) async => true,
      onCancelNative: () async => true,
    );
    service.bind(connection: connection, currentConnectionLookup: lookup);
    services.add(service);
    return service;
  }

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    SharedPreferences.setMockInitialValues({
      FreeModelsStore.catalogConsentKey: true,
    });
    prefs = await SharedPreferences.getInstance();
    notificationPrefs.value = NotificationPrefs.defaults;
    await NotificationPrefsStore.setKind(
      HermesNotificationKind.newFreeModels,
      true,
    );
    sink = RecordingTurnNotificationSink()..permissionResult = true;
    ids = ['old/free'];
  });
  tearDown(() async {
    for (final service in services) {
      service.dispose();
    }
    services.clear();
    debugDefaultTargetPlatformOverride = null;
    notificationPrefs.value = NotificationPrefs.defaults;
    await Future<void>.delayed(Duration.zero);
  });

  test(
    'silent seed, one batch, persisted dedup after a replacement service',
    () async {
      final a = create();
      await a.runCheck();
      expect(sink.shown, isEmpty);
      ids = ['old/free', 'new/a', 'new/b'];
      await a.runCheck();
      expect(sink.shown, hasLength(1));
      expect(sink.shown.single.body, contains('new/a'));
      expect(jsonDecode(sink.shown.single.payload)['route'], 'free_models');
      final b = create();
      await b.runCheck();
      expect(sink.shown, hasLength(1));
      expect(b.state!.checkEpoch, 3);
      expect(sink.permissionRequestCount, 0);
    },
  );

  test(
    'two service owners racing commit emit only one durable batch',
    () async {
      final a = create();
      await a.runCheck();
      ids.add('new/a');
      final b = create();
      await Future.wait([a.runCheck(), b.runCheck()]);
      expect(sink.shown, hasLength(1));
      expect(FreeModelsStore(prefs).readDispatchedLedger(), hasLength(1));
    },
  );

  for (final key in ['.state.', '.dispatched_ids', '.posted_ids']) {
    test(
      'persistence failure $key fails closed before physical post',
      () async {
        final original = SharedPreferencesStorePlatform.instance;
        final physical = RejectingStore();
        SharedPreferencesStorePlatform.instance = physical;
        addTearDown(() => SharedPreferencesStorePlatform.instance = original);
        await prefs.setBool(FreeModelsStore.catalogConsentKey, true);
        await NotificationPrefsStore.setKind(
          HermesNotificationKind.newFreeModels,
          true,
        );
        final service = create();
        await service.runCheck();
        physical.rejectSubstring = key;
        ids.add('new/a');
        await service.runCheck();
        expect(sink.shown, isEmpty);
      },
    );
  }

  test(
    'opt-out while response held cancels old check and reseeds on re-enable',
    () async {
      final service = create();
      await service.runCheck();
      final held = Completer<CatalogAdapterFetchResult>();
      final other = create(fetcher: (_) => held.future);
      final run = other.runCheck();
      await Future<void>.delayed(Duration.zero);
      await other.setNotificationKindEnabled(
        HermesNotificationKind.newFreeModels,
        false,
      );
      held.complete(result(['old/free', 'new/a']));
      await run;
      expect(sink.shown, isEmpty);
      ids.add('new/a');
      await other.setNotificationKindEnabled(
        HermesNotificationKind.newFreeModels,
        true,
        requestPermissionOnEnable: false,
      );
      final replacement = create();
      await replacement.runCheck();
      expect(sink.shown, isEmpty);
    },
  );

  test(
    'selected scope change while plugin initialises prevents a late physical alert',
    () async {
      final heldSink = HeldInitialisationSink()..permissionResult = true;
      final service = create(customSink: heldSink);
      await service.runCheck();
      ids.add('new/a');
      final run = service.runCheck();
      await heldSink.entered.future;
      await FreeModelsStore(
        prefs,
      ).saveActiveScopeKey('different-enrolled-scope');
      heldSink.release.complete();
      await run;
      expect(heldSink.shown, isEmpty);
      expect(
        FreeModelsStore(prefs).readActiveScopeKey(),
        'different-enrolled-scope',
      );
    },
  );

  test(
    'opt-out during notification plugin initialisation prevents physical post',
    () async {
      final heldSink = HeldInitialisationSink()..permissionResult = true;
      final service = create(customSink: heldSink);
      await service.runCheck();
      ids.add('new/a');
      final run = service.runCheck();
      await heldSink.entered.future;
      final disable = service.setNotificationKindEnabled(
        HermesNotificationKind.newFreeModels,
        false,
      );
      expect(
        notificationPrefs.value.kindEnabled(
          HermesNotificationKind.newFreeModels,
        ),
        isFalse,
      );
      heldSink.release.complete();
      await disable;
      await run;
      expect(heldSink.shown, isEmpty);
    },
  );

  test(
    'deleted saved account cannot fall back to captured credentials after fetch',
    () async {
      SavedConnection? current = connection;
      final held = Completer<CatalogAdapterFetchResult>();
      final service = create(
        fetcher: (_) => held.future,
        lookup: () => current,
      );
      final run = service.runCheck();
      await Future<void>.delayed(Duration.zero);
      current = null;
      held.complete(result(['new/a']));
      await run;
      expect(service.state, isNull);
      expect(sink.shown, isEmpty);
    },
  );

  test(
    'same-ID account replacement and disposal invalidate delayed fetch',
    () async {
      var current = connection;
      final held = Completer<CatalogAdapterFetchResult>();
      final service = create(
        fetcher: (_) => held.future,
        lookup: () => current,
      );
      final run = service.runCheck();
      current = SavedConnection(
        id: 'fixture',
        label: 'Other',
        host: 'example.invalid',
        port: 443,
        useHttps: true,
        apiKey: 'replacement',
      );
      held.complete(result(['new/a']));
      await run;
      expect(service.state, isNull);
      final held2 = Completer<CatalogAdapterFetchResult>();
      final disposed = create(fetcher: (_) => held2.future);
      final run2 = disposed.runCheck();
      services.remove(disposed);
      disposed.dispose();
      held2.complete(result(['new/a']));
      await run2;
      expect(sink.shown, isEmpty);
    },
  );

  test(
    'denied permission is not success, enabling a kind never enables master',
    () async {
      sink.permissionResult = false;
      await NotificationPrefsStore.setEnabled(false);
      final service = create();
      final enabled = await service.setNotificationKindEnabled(
        HermesNotificationKind.assignedFreeModelUnavailable,
        true,
      );
      expect(enabled, isFalse);
      expect(notificationPrefs.value.enabled, isFalse);
      expect(service.anyAlertKindEnabled, isFalse);
      expect(sink.permissionRequestCount, 1);
      expect(sink.shown, isEmpty);
    },
  );

  test(
    'persisted enrolment revision silently reseeds after another engine off/on cycle',
    () async {
      final service = create();
      await service.runCheck();
      final reenabled = notificationPrefs.value
          .copyWith(enabled: false)
          .copyWith(enabled: true);
      await prefs.setString(
        NotificationPrefsStore.storageKey,
        jsonEncode(reenabled.toJson()),
      );
      ids.add('appeared/while-disabled');
      await service.runCheck();
      expect(sink.shown, isEmpty);
      expect(service.state!.notificationRevision, reenabled.freeModelsRevision);
      await NotificationPrefsStore.load();
      ids.add('appeared/after-reenable');
      await service.runCheck();
      expect(sink.shown, hasLength(1));
      expect(sink.shown.single.body, contains('appeared/after-reenable'));
    },
  );

  test(
    'native commit exclusion fails closed when sibling engine owns lease',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      var acquired = false;
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, (
            call,
          ) async {
            calls.add(call.method);
            if (call.method == 'acquireCommit') return acquired;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, null),
      );
      final service = create();
      await service.runCheck();
      expect(service.state, isNull);
      acquired = true;
      await service.runCheck();
      expect(service.state, isNotNull);
      expect(calls.where((m) => m == 'releaseCommit'), hasLength(1));
    },
  );
}
