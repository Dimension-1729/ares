// Controller ordering only; synthetic channel, not native maintenance proof.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _host = ManagedServerHost(
  'fixture.example',
  2222,
  'fixture',
  'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
);
final _bytes = utf8.encode('# fixture only');

class _Channel implements MaintenanceChannel {
  int calls = 0;
  bool closed = false;
  Future<void> Function()? beforeExecute;
  @override
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    await beforeExecute?.call();
    calls++;
    return jsonEncode({
      'schema': 1,
      'action': action,
      'state': 'staged',
      'pid': 12345,
      'source': maintenanceSource,
      'payload': maintenancePayloadSha256,
    });
  }

  @override
  void close() => closed = true;
}

ServerMaintenanceController _controller(
  String scope,
  MaintenanceConnect connect,
) => ServerMaintenanceController.testing(
  scope: scope,
  gatewayHost: _host.host,
  isCurrent: () => true,
  verifyRuntime: (_, _) async => true,
  connect: connect,
  bytes: () async => _bytes,
  digest: sha256.convert(_bytes).toString(),
);

Future<MaintenanceReceipt> _stage(ServerMaintenanceController controller) =>
    controller.run(
      operation: MaintenanceOperation.stage,
      host: _host,
      password: 'fixture-only',
      consent: true,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final error in <Object>[
    const SocketException('fixture-only'),
    TimeoutException('fixture-only'),
    const FormatException('missing_ssh_credential'),
  ]) {
    test(
      'failed connection ${error.runtimeType} never creates undispatched mutation ledger',
      () async {
        final controller = _controller('connect-failure-${error.runtimeType}', (
          _,
          _,
          check,
        ) async {
          check();
          throw error;
        });
        await expectLater(_stage(controller), throwsA(same(error)));
        expect(await controller.readPendingAction(), isNull);
        controller.close();
      },
    );
  }

  test(
    'held connection has no mutation intent; durable verified intent exists before execute',
    () async {
      final entered = Completer<void>();
      final connected = Completer<MaintenanceChannel>();
      final channel = _Channel();
      final controller = _controller('held-connect', (_, _, check) {
        check();
        entered.complete();
        return connected.future;
      });
      final running = _stage(controller);
      await entered.future;
      final beforeConnection = await controller.readPendingAction();
      var durableBeforeExecute = false;
      channel.beforeExecute = () async {
        final pending = await controller.readPendingAction();
        durableBeforeExecute =
            pending != null &&
            pending.uncertain &&
            pending.operation == MaintenanceOperation.stage;
      };
      connected.complete(channel);
      expect((await running).state, MaintenanceState.staged);
      expect(beforeConnection, isNull);
      expect(durableBeforeExecute, isTrue);
      expect(channel.calls, 1);
      expect(channel.closed, isTrue);
      controller.close();
    },
  );

  test(
    'ledger appearing during connection is preserved and prevents dispatch',
    () async {
      const scope = 'ledger-changed-during-connect';
      final key = 'ares_maintenance_v1:${sha256.convert(utf8.encode(scope))}';
      final foreign = jsonEncode({
        'identity': _host.identity,
        'action': 'e74c5ef2-714e-4a87-b221-9fdbcbf478e0',
        'state': 'unknown',
        'uncertain': true,
        'operation': 'stage',
        'source': maintenanceSource,
        'payload': maintenancePayloadSha256,
        'base': maintenanceBase,
      });
      final channel = _Channel();
      final controller = _controller(scope, (_, _, check) async {
        check();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(key, foreign);
        return channel;
      });
      Object? failure;
      try {
        await _stage(controller);
      } catch (error) {
        failure = error;
      }
      final prefs = await SharedPreferences.getInstance();
      expect(failure, isA<StateError>());
      expect(prefs.getString(key), foreign);
      expect(channel.calls, 0);
      expect(channel.closed, isTrue);
      controller.close();
    },
  );
}
