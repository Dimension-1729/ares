import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
import 'support/recording_turn_notification_sink.dart';

const kinds = [
  HermesNotificationKind.newFreeModels,
  HermesNotificationKind.assignedFreeModelUnavailable,
];
const inventory = FreeModelsInventorySnapshot(
  configuredProviders: [
    ConfiguredProviderMapping(
      configuredSlug: 'openrouter',
      displayName: 'OpenRouter',
      canonicalProvider: 'openrouter',
      pricingSupported: true,
    ),
  ],
  assignments: [],
  coverage: AssignmentCoverage.unknown,
);
CatalogAdapterFetchResult catalog(List<String> ids) =>
    CatalogAdapterFetchResult(
      canonicalProvider: 'openrouter',
      sourceUrl: 'https://openrouter.ai/api/v1/models',
      status: CatalogFetchStatus.complete,
      entries: [
        for (final id in ids)
          FreeModelEntry(
            canonicalProvider: 'openrouter',
            modelId: id,
            price: const FreeModelPrice(
              classification: FreeModelPriceClassification.free,
            ),
          ),
      ],
    );
SavedConnection connection() => SavedConnection(
  id: 'fixture',
  label: 'Fixture',
  host: 'example.invalid',
  port: 443,
  apiKey: 'fixture',
);
Future<SharedPreferences> enabledPrefs() async {
  SharedPreferences.setMockInitialValues({
    FreeModelsStore.catalogConsentKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  notificationPrefs.value = NotificationPrefs.defaults;
  for (final kind in kinds) {
    await NotificationPrefsStore.setKind(kind, true);
  }
  return prefs;
}

class SchedulerDouble {
  bool scheduled = true;
  Completer<void>? cancelGate;
  Completer<void>? scheduleGate;
  final entered = Completer<void>();
  final calls = <String>[];
  Future<Object?> call(MethodCall call) async {
    calls.add(call.method);
    if (call.method == 'isScheduled') return scheduled;
    if (call.method == 'cancelPeriodic') {
      scheduled = false;
      final gate = cancelGate;
      cancelGate = null;
      if (gate != null) {
        entered.complete();
        await gate.future;
      }
      return true;
    }
    if (call.method == 'schedulePeriodic') {
      final gate = scheduleGate;
      scheduleGate = null;
      if (gate != null) {
        entered.complete();
        await gate.future;
      }
      scheduled = true;
      return true;
    }
    return true;
  }

  void install() => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, call);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Original independent review assertion retained; RED receipt predates fixes.
  test(
    'turning off one free-model kind preserves the other native schedule',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final prefs = await enabledPrefs();
      var scheduled = true;
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, (
            call,
          ) async {
            calls.add(call.method);
            if (call.method == 'isScheduled') return scheduled;
            if (call.method == 'schedulePeriodic') {
              scheduled = true;
              return true;
            }
            if (call.method == 'cancelPeriodic') {
              scheduled = false;
              return true;
            }
            return true;
          });
      final service = FreeModelsMonitorService(
        prefs: prefs,
        enableLifecycleTimers: false,
      );
      addTearDown(() {
        service.dispose();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, null);
        debugDefaultTargetPlatformOverride = null;
        notificationPrefs.value = NotificationPrefs.defaults;
      });
      await service.setNotificationKindEnabled(
        HermesNotificationKind.newFreeModels,
        false,
      );
      await Future<void>.delayed(Duration.zero);
      expect(service.anyAlertKindEnabled, isTrue);
      // ignore: avoid_print
      print(
        'remainingKind=${notificationPrefs.value.kindEnabled(HermesNotificationKind.assignedFreeModelUnavailable)} scheduled=$scheduled nativeCalls=$calls',
      );
      expect(
        scheduled,
        isTrue,
        reason:
            'The still-enabled assigned-unavailable kind needs its periodic native job',
      );
    },
  );

  for (final first in kinds) {
    final other = kinds.firstWhere((k) => k != first);
    test(
      'native disabling $first preserves $other then all-off cancels',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final prefs = await enabledPrefs();
        final native = SchedulerDouble()..install();
        final service = FreeModelsMonitorService(
          prefs: prefs,
          enableLifecycleTimers: false,
        );
        addTearDown(() {
          service.dispose();
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                FreeModelsBackgroundBridge.channel,
                null,
              );
          debugDefaultTargetPlatformOverride = null;
          notificationPrefs.value = NotificationPrefs.defaults;
        });
        await service.setNotificationKindEnabled(first, false);
        expect(notificationPrefs.value.kindEnabled(first), isFalse);
        expect(notificationPrefs.value.kindEnabled(other), isTrue);
        expect(native.scheduled, isTrue);
        await service.setNotificationKindEnabled(other, false);
        await Future<void>.delayed(Duration.zero);
        expect(native.scheduled, isFalse);
      },
    );

    for (final reenable in [false, true]) {
      test(
        'held native cancel $first, overlapping toggles converge to on=$reenable',
        () async {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          final prefs = await enabledPrefs();
          final gate = Completer<void>();
          final native = SchedulerDouble()..cancelGate = gate;
          native.install();
          final service = FreeModelsMonitorService(
            prefs: prefs,
            enableLifecycleTimers: false,
          );
          addTearDown(() {
            service.dispose();
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(
                  FreeModelsBackgroundBridge.channel,
                  null,
                );
            debugDefaultTargetPlatformOverride = null;
            notificationPrefs.value = NotificationPrefs.defaults;
          });
          final disableFirst = service.setNotificationKindEnabled(first, false);
          await native.entered.future;
          final toggles = <Future<bool>>[disableFirst];
          if (reenable) {
            toggles.add(
              service.setNotificationKindEnabled(
                first,
                true,
                requestPermissionOnEnable: false,
              ),
            );
          }
          toggles.add(service.setNotificationKindEnabled(other, false));
          await Future<void>.delayed(Duration.zero);
          gate.complete();
          await Future.wait(toggles);
          await Future<void>.delayed(Duration.zero);
          expect(service.anyAlertKindEnabled, reenable);
          expect(notificationPrefs.value.kindEnabled(other), isFalse);
          expect(native.scheduled, reenable);
        },
      );
    }

    testWidgets(
      'desktop $first off retains timer for $other; master off stops it',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        final prefs = await enabledPrefs();
        var polls = 0;
        final service = FreeModelsMonitorService(
          prefs: prefs,
          periodicInterval: const Duration(milliseconds: 50),
          onScheduleNative: (_) async => true,
          onCancelNative: () async => true,
          inventoryCollector: (_, _) async {
            polls++;
            return inventory;
          },
          catalogFetcher: (_) async => catalog(['old/free']),
        );
        try {
          service.bind(connection: connection());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(polls, greaterThan(0));
          await service.setNotificationKindEnabled(first, false);
          final before = polls;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(polls, greaterThan(before));
          await NotificationPrefsStore.setEnabled(false);
          await tester.pumpAndSettle();
          final stopped = polls;
          await tester.pump(const Duration(milliseconds: 200));
          expect(polls, stopped);
        } finally {
          service.dispose();
          debugDefaultTargetPlatformOverride = null;
          notificationPrefs.value = NotificationPrefs.defaults;
        }
      },
    );

    test(
      'held response cannot post disabled $first while $other remains on',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        final prefs = await enabledPrefs();
        final sink = RecordingTurnNotificationSink()..permissionResult = true;
        final entered = Completer<void>();
        final response = Completer<CatalogAdapterFetchResult>();
        var hold = false;
        final service = FreeModelsMonitorService(
          prefs: prefs,
          notifications: TurnNotificationService(sink: sink),
          enableLifecycleTimers: false,
          onScheduleNative: (_) async => true,
          onCancelNative: () async => true,
          inventoryCollector: (_, _) async => inventory,
          catalogFetcher: (_) async {
            if (hold) {
              entered.complete();
              return response.future;
            }
            return catalog(['old/free']);
          },
        );
        addTearDown(() {
          service.dispose();
          debugDefaultTargetPlatformOverride = null;
          notificationPrefs.value = NotificationPrefs.defaults;
        });
        service.bind(connection: connection());
        await service.runCheck();
        hold = true;
        final run = service.runCheck();
        await entered.future;
        await service.setNotificationKindEnabled(first, false);
        response.complete(catalog(['old/free', 'new/free']));
        await run;
        expect(notificationPrefs.value.kindEnabled(other), isTrue);
        expect(sink.shown.where((n) => n.kind == first), isEmpty);
      },
    );
  }

  test(
    'late native schedule acknowledgement cannot revive an all-off job',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final prefs = await enabledPrefs();
      final gate = Completer<void>();
      final native = SchedulerDouble()..scheduled = false;
      native.scheduleGate = gate;
      native.install();
      final service = FreeModelsMonitorService(
        prefs: prefs,
        enableLifecycleTimers: false,
      );
      addTearDown(() {
        service.dispose();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(FreeModelsBackgroundBridge.channel, null);
        debugDefaultTargetPlatformOverride = null;
        notificationPrefs.value = NotificationPrefs.defaults;
      });
      final first = service.setNotificationKindEnabled(kinds.first, false);
      await native.entered.future;
      final last = service.setNotificationKindEnabled(kinds.last, false);
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([first, last]);
      await Future<void>.delayed(Duration.zero);
      expect(native.scheduled, isFalse);
    },
  );
}
