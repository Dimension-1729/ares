import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_monitor_service.dart';
import 'package:hermes_android/core/free_models/free_models_store.dart';
import 'package:hermes_android/core/parked_automotive.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'parked build ignores stale enrolment, consent and explicit refresh',
    () async {
      SharedPreferences.setMockInitialValues({
        FreeModelsStore.catalogConsentKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      notificationPrefs.value = NotificationPrefs.defaults.copyWith(
        kind: HermesNotificationKind.newFreeModels,
        kindValue: true,
      );
      var calls = 0;
      final monitor = FreeModelsMonitorService(
        prefs: prefs,
        enableLifecycleTimers: false,
        catalogFetcher: (_) async {
          calls++;
          throw StateError('must not fetch');
        },
        inventoryCollector: (_, _) async {
          calls++;
          throw StateError('must not collect');
        },
      );
      monitor.bind(
        connection: SavedConnection(
          id: 'fixture',
          label: 'Fixture',
          host: 'example.invalid',
          port: 443,
          apiKey: 'fixture',
        ),
      );
      await monitor.runCheck();
      await monitor.checkOnResumeIfStale();
      expect(
        await FreeModelsMonitorService.runHeadlessBackgroundCheck(prefs: prefs),
        isFalse,
      );
      expect(
        await monitor.setNotificationKindEnabled(
          HermesNotificationKind.newFreeModels,
          true,
        ),
        isFalse,
      );
      expect(monitor.state, isNull);
      expect(calls, 0);
      monitor.dispose();
      notificationPrefs.value = NotificationPrefs.defaults;
    },
    skip: !isParkedAutomotive
        ? 'Run with --dart-define=ARES_PARKED_AUTOMOTIVE=true'
        : false,
  );
}
