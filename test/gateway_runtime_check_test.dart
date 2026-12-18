import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/gateway_runtime_check.dart';

void main() {
  group('gatewayStatusConfirmsRuntime', () {
    test('open dashboard: matching PID and running confirms', () {
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': false,
          'gateway_running': true,
          'gateway_pid': 22038,
        }, 22038),
        isTrue,
      );
    });

    test('open dashboard: a different PID fails', () {
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': false,
          'gateway_running': true,
          'gateway_pid': 1234,
        }, 22038),
        isFalse,
      );
    });

    test('a different PID fails even behind sign-in', () {
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': true,
          'gateway_running': true,
          'gateway_pid': 1234,
        }, 22038),
        isFalse,
      );
    });

    test('sign-in dashboard hides the PID: running confirms the SSH PID', () {
      // Shape of a real signed-in /api/status on a gated bind: no gateway_pid.
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': true,
          'gateway_running': true,
          'gateway_state': 'running',
        }, 22038),
        isTrue,
      );
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': true,
          'gateway_running': true,
          'gateway_pid': null,
        }, 22038),
        isTrue,
      );
    });

    test('sign-in dashboard: a stopped gateway fails', () {
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': true,
          'gateway_running': false,
        }, 22038),
        isFalse,
      );
      expect(
        gatewayStatusConfirmsRuntime({'auth_required': true}, 22038),
        isFalse,
      );
    });

    test('PID missing without the sign-in reason fails', () {
      expect(
        gatewayStatusConfirmsRuntime({'gateway_running': true}, 22038),
        isFalse,
      );
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': false,
          'gateway_running': true,
        }, 22038),
        isFalse,
      );
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': 'true',
          'gateway_running': true,
        }, 22038),
        isFalse,
      );
    });

    test('running must be the boolean true', () {
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': true,
          'gateway_running': 'true',
        }, 22038),
        isFalse,
      );
      expect(
        gatewayStatusConfirmsRuntime({
          'auth_required': false,
          'gateway_running': 1,
          'gateway_pid': 22038,
        }, 22038),
        isFalse,
      );
    });
  });
}
