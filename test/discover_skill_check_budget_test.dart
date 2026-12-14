import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';

void main() {
  test(
    'read-only skill update check has bounded mobile latency headroom',
    () async {
      final calls = <String>[];
      Duration? budget;
      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async {
          calls.add('$method $path');
          budget = timeout;
          expect(body, isNull);
          return const CapabilityResponse(200, '{"updates":[]}');
        },
      );
      expect(await admin.skillHubUpdates(), isEmpty);
      expect(calls, ['GET skills/hub/updates']);
      expect(budget, const Duration(minutes: 5));
    },
  );

  test(
    'guarded transport receives the same finite update-check budget',
    () async {
      Duration? budget;
      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            throw StateError('Guarded transport must be used'),
        guardedRest: (method, path, {query, body, timeout, maySend}) async {
          expect(method, 'GET');
          expect(path, 'skills/hub/updates');
          expect(maySend?.call(), isTrue);
          budget = timeout;
          return const CapabilityResponse(200, '{"updates":[]}');
        },
      );
      await admin.skillHubUpdates(maySend: () => true);
      expect(budget, const Duration(minutes: 5));
    },
  );
}
