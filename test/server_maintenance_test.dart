// Typed transport/UI-contract doubles, NOT native Core deployment evidence.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:hermes_android/core/services/server_maintenance_payload.dart';
import 'package:shared_preferences/shared_preferences.dart';

const host = ManagedServerHost(
  'fixture.example',
  2222,
  'fixture',
  'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
);
final bytes = utf8.encode('# synthetic transport test only\n');
final expectedDigest = sha256.convert(bytes).toString();

class ChannelDouble implements MaintenanceChannel {
  final operations = <MaintenanceOperation>[];
  final actions = <String>[];
  String state = 'staged';
  String source = maintenanceSource,
      payload = maintenancePayloadSha256,
      revision = 'new';
  bool disconnected = false, wrongSource = false;
  Completer<void>? hold;
  @override
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    operations.add(operation);
    actions.add(action);
    if (hold case final held?) await held.future;
    if (disconnected) throw StateError('synthetic_disconnect');
    return jsonEncode({
      'schema': 1,
      'action': action,
      'state': state,
      'pid': 12345,
      'source': wrongSource ? '0' * 40 : source,
      'payload': payload,
      'active_source': state == 'rolled_back_running'
          ? maintenanceBase
          : source,
      'revision': revision,
    });
  }

  @override
  void close() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ChannelDouble channel;
  late int epoch;
  late bool verified;
  ServerMaintenanceController make({
    Future<List<int>> Function()? download,
    String? digest,
    MaintenanceConnect? connect,
    Future<bool> Function(int, bool)? verify,
  }) {
    final owner = epoch;
    return ServerMaintenanceController.testing(
      scope: 'synthetic-account:fixture.example:default',
      gatewayHost: 'fixture.example',
      isCurrent: () => epoch == owner,
      verifyRuntime: verify ?? (_, _) async => verified,
      connect:
          connect ??
          (_, _, check) async {
            check();
            return channel;
          },
      bytes: download ?? () async => bytes,
      digest: digest ?? expectedDigest,
    );
  }

  Future<MaintenanceReceipt> run(
    ServerMaintenanceController controller,
    MaintenanceOperation operation, {
    bool consent = true,
    ManagedServerHost? target,
  }) => controller.run(
    operation: operation,
    host: target ?? host,
    password: 'generated-test-only',
    consent: consent,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    channel = ChannelDouble();
    epoch = 1;
    verified = true;
  });

  test(
    'stage, stop/apply and restart are distinct consented operations',
    () async {
      final controller = make();
      expect(
        (await run(controller, MaintenanceOperation.stage)).state,
        MaintenanceState.staged,
      );
      expect(channel.operations, [MaintenanceOperation.stage]);
      await expectLater(
        run(controller, MaintenanceOperation.apply, consent: false),
        throwsStateError,
      );
      expect(channel.operations.length, 1);
      channel.state = 'applied_awaiting_activation';
      expect(
        (await run(controller, MaintenanceOperation.apply)).state,
        MaintenanceState.appliedAwaitingActivation,
      );
      expect(channel.operations, [
        MaintenanceOperation.stage,
        MaintenanceOperation.apply,
      ]);
      await expectLater(
        run(controller, MaintenanceOperation.activate, consent: false),
        throwsStateError,
      );
      channel.state = 'activated_awaiting_feature';
      expect(
        (await run(controller, MaintenanceOperation.activate)).state,
        MaintenanceState.ready,
      );
      expect(channel.operations.last, MaintenanceOperation.activate);
      await expectLater(
        run(controller, MaintenanceOperation.activate),
        throwsStateError,
      );
    },
  );

  test(
    'activation acknowledgement without authenticated feature is not ready',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      verified = false;
      channel.state = 'activated_awaiting_feature';
      expect(
        (await run(controller, MaintenanceOperation.activate)).state,
        MaintenanceState.activatedAwaitingFeature,
      );
      verified = true;
      expect(
        (await run(controller, MaintenanceOperation.receipt)).state,
        MaintenanceState.ready,
      );
      expect(
        channel.operations
            .where((o) => o == MaintenanceOperation.activate)
            .length,
        1,
      );
    },
  );

  test(
    'stage proves matching connected gateway PID before allowing apply',
    () async {
      verified = false;
      final controller = make();
      expect(
        (await run(controller, MaintenanceOperation.stage)).state,
        MaintenanceState.unknown,
      );
      await expectLater(
        run(controller, MaintenanceOperation.apply),
        throwsStateError,
      );
      expect(channel.operations, [MaintenanceOperation.stage]);
    },
  );

  test('wrong digest causes zero SSH and zero mutation admission', () async {
    final controller = make(digest: '0' * 64);
    await expectLater(
      run(controller, MaintenanceOperation.stage),
      throwsFormatException,
    );
    expect(channel.operations, isEmpty);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('host must be the frozen connected gateway host', () async {
    final controller = make();
    await expectLater(
      run(
        controller,
        MaintenanceOperation.stage,
        target: const ManagedServerHost(
          'other.example',
          2222,
          'fixture',
          'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        ),
      ),
      throwsStateError,
    );
    expect(channel.operations, isEmpty);
  });

  test('after disconnect, read receipt only; never replay apply', () async {
    final controller = make();
    await run(controller, MaintenanceOperation.stage);
    channel.disconnected = true;
    expect(
      (await run(controller, MaintenanceOperation.apply)).state,
      MaintenanceState.unknown,
    );
    channel.disconnected = false;
    await expectLater(
      run(controller, MaintenanceOperation.apply),
      throwsStateError,
    );
    // A staged readback does not clear the uncertainty of an admitted APPLY.
    expect(
      (await run(controller, MaintenanceOperation.receipt)).state,
      MaintenanceState.unknown,
    );
    await expectLater(
      run(controller, MaintenanceOperation.apply),
      throwsStateError,
    );
    expect(
      channel.operations.where((o) => o == MaintenanceOperation.apply).length,
      1,
    );
  });

  test(
    'durable receipt survives controller disposal without reissuing stage',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      controller.close();
      final reopened = make();
      await expectLater(
        run(reopened, MaintenanceOperation.stage),
        throwsStateError,
      );
      expect(
        (await run(reopened, MaintenanceOperation.receipt)).state,
        MaintenanceState.staged,
      );
      expect(channel.operations, [
        MaintenanceOperation.stage,
        MaintenanceOperation.receipt,
      ]);
    },
  );

  test(
    'account A-B-A during held bytes causes no physical SSH write',
    () async {
      final held = Completer<List<int>>();
      final controller = make(download: () => held.future);
      final work = run(controller, MaintenanceOperation.stage);
      await Future<void>.delayed(Duration.zero);
      epoch++; // B, then A again has a DIFFERENT authority epoch.
      epoch++;
      held.complete(bytes);
      await expectLater(work, throwsStateError);
      expect(channel.operations, isEmpty);
    },
  );

  test(
    'dispose during held connection cancels future physical writes',
    () async {
      final held = Completer<void>();
      final controller = make(
        connect: (_, _, check) async {
          await held.future;
          check();
          return channel;
        },
      );
      final work = run(controller, MaintenanceOperation.stage);
      await Future<void>.delayed(Duration.zero);
      controller.close();
      held.complete();
      await expectLater(work, throwsStateError);
      expect(channel.operations, isEmpty);
    },
  );

  test(
    'admitted step can finish only its original target; stale result ignored',
    () async {
      final held = Completer<void>();
      channel.hold = held;
      final controller = make();
      final work = run(controller, MaintenanceOperation.stage);
      await Future<void>.delayed(Duration.zero);
      epoch += 2;
      held.complete();
      expect((await work).state, MaintenanceState.unknown);
      expect(channel.operations, [MaintenanceOperation.stage]);
    },
  );

  test('wrong source receipt is unknown and fenced', () async {
    channel.wrongSource = true;
    final controller = make();
    expect(
      (await run(controller, MaintenanceOperation.stage)).state,
      MaintenanceState.unknown,
    );
    await expectLater(
      run(controller, MaintenanceOperation.apply),
      throwsStateError,
    );
  });

  test(
    'frozen SSH fingerprint/account survives reopen and rejects changes',
    () async {
      await run(make(), MaintenanceOperation.stage);
      final reopened = make();
      await expectLater(
        run(
          reopened,
          MaintenanceOperation.receipt,
          target: const ManagedServerHost(
            'fixture.example',
            2222,
            'other',
            'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
          ),
        ),
        throwsStateError,
      );
      expect(channel.operations, [MaintenanceOperation.stage]);
    },
  );

  test(
    'rollback is separately consented and never activates automatically',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      await expectLater(
        run(controller, MaintenanceOperation.rollback, consent: false),
        throwsStateError,
      );
      channel.state = 'rolled_back_stopped';
      expect(
        (await run(controller, MaintenanceOperation.rollback)).state,
        MaintenanceState.rolledBackStopped,
      );
      expect(
        channel.operations.contains(MaintenanceOperation.activate),
        isFalse,
      );
    },
  );

  test(
    'old-code restart needs separate approval and never claims new-feature ready',
    () async {
      final requested = <bool>[];
      final controller = make(
        verify: (_, feature) async {
          requested.add(feature);
          return true;
        },
      );
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      channel.state = 'rolled_back_stopped';
      await run(controller, MaintenanceOperation.rollback);
      await expectLater(
        run(controller, MaintenanceOperation.activateRollback, consent: false),
        throwsStateError,
      );
      channel.state = 'rolled_back_running';
      expect(
        (await run(controller, MaintenanceOperation.activateRollback)).state,
        MaintenanceState.rolledBackRunning,
      );
      expect(requested.every((value) => !value), isTrue);
      expect(
        channel.operations.contains(MaintenanceOperation.activate),
        isFalse,
      );
      channel.state = 'terminal_verified';
      channel.revision = 'old';
      expect(
        (await run(controller, MaintenanceOperation.renew)).state,
        MaintenanceState.newActionReady,
      );
      channel.state = 'staged';
      expect(
        (await run(controller, MaintenanceOperation.stage)).state,
        MaintenanceState.staged,
      );
      expect(channel.actions.first, isNot(channel.actions.last));
    },
  );

  test(
    'completed verified action can be retired without another apply or restart',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      channel.state = 'activated_awaiting_feature';
      await run(controller, MaintenanceOperation.activate);
      channel.state = 'terminal_verified';
      await expectLater(
        run(controller, MaintenanceOperation.renew, consent: false),
        throwsStateError,
      );
      expect(
        (await run(controller, MaintenanceOperation.renew)).state,
        MaintenanceState.newActionReady,
      );
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      expect(
        channel.operations
            .where((op) => op == MaintenanceOperation.apply)
            .length,
        1,
      );
      expect(
        channel.operations
            .where((op) => op == MaintenanceOperation.activate)
            .length,
        1,
      );
    },
  );

  test(
    'unknown mutation fence cannot be retired even with a terminal-looking server',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.disconnected = true;
      await run(controller, MaintenanceOperation.apply);
      channel.disconnected = false;
      channel.state = 'terminal_verified';
      final count = channel.operations.length;
      await expectLater(
        run(controller, MaintenanceOperation.renew),
        throwsStateError,
      );
      expect(channel.operations.length, count);
      expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);
    },
  );

  test(
    'failed terminal hash/runtime proof leaves completed action and does not reapply',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      channel.state = 'activated_awaiting_feature';
      await run(controller, MaintenanceOperation.activate);
      channel.state = 'terminal_verified';
      verified = false;
      await expectLater(
        run(controller, MaintenanceOperation.renew),
        throwsStateError,
      );
      expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);
      verified = true;
      expect(
        (await run(controller, MaintenanceOperation.renew)).state,
        MaintenanceState.newActionReady,
      );
    },
  );

  test(
    'a future App verifies the saved prior release instead of requiring its new manifest',
    () async {
      final controller = make();
      await run(controller, MaintenanceOperation.stage);
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      channel.state = 'activated_awaiting_feature';
      await run(controller, MaintenanceOperation.activate);
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().single;
      final ledger = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      ledger['source'] = 'e' * 40;
      ledger['payload'] = 'f' * 64;
      await prefs.setString(key, jsonEncode(ledger));
      channel.source = ledger['source'] as String;
      channel.payload = ledger['payload'] as String;
      channel.state = 'terminal_verified';
      expect(
        (await run(make(), MaintenanceOperation.renew)).state,
        MaintenanceState.newActionReady,
      );
      expect(prefs.getKeys(), isEmpty);
    },
  );

  test(
    'all source locales contain maintenance strings and private payload is pinned',
    () {
      final locales = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.arb'))
          .toList();
      expect(
        locales.length,
        greaterThanOrEqualTo(14),
      ); // Parent adds Polish as source locale 15.
      for (final file in locales) {
        final values = jsonDecode(file.readAsStringSync()) as Map;
        for (final key in [
          'maintenance_title',
          'maintenance_body',
          'maintenance_stage',
          'maintenance_stop_apply',
          'maintenance_activate',
          'maintenance_rollback',
          'maintenance_staged',
          'maintenance_applied',
          'maintenance_activated',
          'maintenance_unknown',
          'maintenance_apply_consent',
          'maintenance_activate_consent',
          'maintenance_restart_old',
          'maintenance_restart_old_consent',
          'maintenance_rolled_back_running',
          'maintenance_rolled_back_stopped',
          'maintenance_new_action',
          'maintenance_new_action_consent',
        ]) {
          expect(values[key], isA<String>(), reason: '${file.path}:$key');
        }
      }
      final source = File(
        'server/maintenance/embedded-runner.py',
      ).readAsBytesSync();
      final asset = utf8.encode(maintenanceRunnerPython);
      expect(asset, orderedEquals(source));
      expect(File('assets/ares-maintenance.py').existsSync(), isFalse);
      expect(sha256.convert(asset).toString(), maintenanceRunnerSha256);
      final decoded = utf8.decode(asset);
      expect(decoded, contains(maintenancePayloadSha256));
      expect(decoded, contains(maintenanceCheckoutBase));
      expect(decoded, contains(maintenancePriorSource));
      expect(decoded, contains(maintenancePriorPayloadSha256));
      expect(decoded, contains(maintenanceSource));
      expect(maintenanceBase, maintenancePriorSource);
      final receipt =
          jsonDecode(
                File(
                  'server/maintenance/candidate-receipt.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(receipt['checkout_base'], maintenanceCheckoutBase);
      expect(receipt['file_baseline_source'], maintenancePriorSource);
      expect(receipt['prior_payload_sha256'], maintenancePriorPayloadSha256);
      expect(receipt['source'], maintenanceSource);
      expect(receipt['payload_sha256'], maintenancePayloadSha256);
      expect(receipt['runner_sha256'], maintenanceRunnerSha256);
    },
  );
}
