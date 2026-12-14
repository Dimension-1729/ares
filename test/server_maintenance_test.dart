// Typed transport/UI-contract doubles, NOT native Core deployment evidence.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_diagnostics.dart';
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
  Map<String, dynamic>? nextResponseOverride;
  Map<String, dynamic>? voicePayload;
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
    final override = nextResponseOverride;
    if (override != null) {
      nextResponseOverride = null;
      return jsonEncode({
        'schema': 1,
        'action': action,
        'source': wrongSource ? '0' * 40 : source,
        'payload': payload,
        ...override,
      });
    }
    return jsonEncode({
      'schema': 1,
      'action': action,
      'state': state,
      'pid': 12345,
      'source': wrongSource ? '0' * 40 : source,
      'payload': payload,
      'active_source':
          (state == 'rolled_back_running' ||
              state == 'cancelled_voice_restored')
          ? maintenanceBase
          : source,
      'revision': revision,
      if (voicePayload != null) 'voice': voicePayload,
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
    bool voiceConsent = false,
    MaintenanceReceipt? verifiedInspection,
    ManagedServerHost? target,
  }) => controller.run(
    operation: operation,
    host: target ?? host,
    password: 'generated-test-only',
    consent: consent,
    voiceConsent: voiceConsent,
    verifiedInspection: verifiedInspection,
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
          'maintenance_inspect',
          'maintenance_inspect_consent',
          'maintenance_voice_not_needed',
          'maintenance_core_verified_awaiting_voice',
          'maintenance_reconcile_voice',
          'maintenance_reconcile_voice_consent',
          'maintenance_voice_available',
          'maintenance_voice_busy',
          'maintenance_voice_unsupported',
          'maintenance_voice_consent_checkbox',
          'maintenance_stage_voice',
          'maintenance_stage_voice_consent',
          'maintenance_voice_paused',
          'maintenance_voice_restored',
          'maintenance_voice_stopped_staging',
          'maintenance_restore_voice',
          'maintenance_restore_voice_consent',
          'maintenance_cancel_restore_voice',
          'maintenance_cancel_restore_voice_consent',
          'maintenance_cancelled_voice_restored',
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

  Map<String, dynamic> availableInspectPayload() => {
    'state': 'inspected',
    'pid': 12345,
    'binding_digest': 'a' * 64,
    'voice_cooperation': 'available',
    'voice_eligible': true,
    'voice_running': true,
    'voice_idle': true,
    'root_idle': true,
    'readiness_reasons': <String>[],
  };

  test(
    'inspect is read-only and fails closed on partial metadata or gateway mismatch',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final ok = await run(controller, MaintenanceOperation.inspect);
      expect(ok.state, MaintenanceState.inspected);
      expect(ok.voiceCooperation, MaintenanceVoiceCooperation.available);
      expect(ok.hostIdentity, host.identity);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

      // Gateway PID mismatch downgrades available -> unsupported.
      verified = false;
      channel.nextResponseOverride = availableInspectPayload();
      final mismatch = await run(controller, MaintenanceOperation.inspect);
      expect(
        mismatch.voiceCooperation,
        MaintenanceVoiceCooperation.unsupported,
      );
      verified = true;

      // Partial/unknown inspect metadata fails closed to unsupported.
      channel.nextResponseOverride = {
        'state': 'inspected',
        'pid': 12345,
        'voice_cooperation': 'available',
        'voice_eligible': true,
        'voice_running': true,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': <String>[],
      };
      final partial = await run(controller, MaintenanceOperation.inspect);
      expect(partial.voiceCooperation, MaintenanceVoiceCooperation.unsupported);
    },
  );

  test(
    'stageWithVoice requires explicit voiceConsent and matching inspection; full activate+restoreVoice+renew works once',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspected = await run(controller, MaintenanceOperation.inspect);

      // Missing voiceConsent refuses before SSH/ledger.
      await expectLater(
        run(
          controller,
          MaintenanceOperation.stageWithVoice,
          voiceConsent: false,
          verifiedInspection: inspected,
        ),
        throwsStateError,
      );
      expect(channel.operations, [MaintenanceOperation.inspect]);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

      // Mismatched host identity refuses before SSH/ledger.
      final wrongHost = const ManagedServerHost(
        'fixture.example',
        2222,
        'other-user',
        'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      );
      await expectLater(
        run(
          controller,
          MaintenanceOperation.stageWithVoice,
          voiceConsent: true,
          verifiedInspection: inspected,
          target: wrongHost,
        ),
        throwsStateError,
      );
      expect(channel.operations, [MaintenanceOperation.inspect]);

      // Consented stageWithVoice succeeds and records paused Voice.
      channel.state = 'staged';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'paused',
      };
      final staged = await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspected,
      );
      expect(staged.state, MaintenanceState.staged);
      expect(staged.voiceWasRunning, isTrue);
      expect(staged.voiceState, MaintenanceVoiceState.paused);

      // Apply keeps Voice paused; restoreVoice refused while Core stopped.
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      await expectLater(
        run(controller, MaintenanceOperation.restoreVoice),
        throwsStateError,
      );

      // Activate with unverified feature refuses restoreVoice until ready.
      verified = false;
      channel.state = 'activated_awaiting_feature';
      final unverifiedAct = await run(
        controller,
        MaintenanceOperation.activate,
      );
      expect(unverifiedAct.state, MaintenanceState.activatedAwaitingFeature);
      await expectLater(
        run(controller, MaintenanceOperation.restoreVoice),
        throwsStateError,
      );

      // Feature evidence alone must never label paused Voice as overall ready.
      verified = true;
      final readyPaused = await run(controller, MaintenanceOperation.receipt);
      expect(readyPaused.state.name, 'coreVerifiedAwaitingVoiceRestore');
      expect(readyPaused.voiceState, MaintenanceVoiceState.paused);

      // Renew refused while Voice not yet restored!
      await expectLater(
        run(controller, MaintenanceOperation.renew),
        throwsStateError,
      );

      // Explicit restoreVoice starts Voice once and verifies fresh PID.
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'restored',
        'restored_pid': 43001,
        'restored_birth': 1700000300,
        'restored_uid': 501,
        'restored_source': maintenanceSource,
      };
      final restored = await run(controller, MaintenanceOperation.restoreVoice);
      expect(restored.state, MaintenanceState.ready);
      expect(restored.voiceState, MaintenanceVoiceState.restored);
      expect(restored.voicePid, 43001);

      // Second restoreVoice refused.
      await expectLater(
        run(controller, MaintenanceOperation.restoreVoice),
        throwsStateError,
      );

      // Renew succeeds now that Voice is restored.
      channel.state = 'terminal_verified';
      channel.revision = 'new';
      final renewed = await run(controller, MaintenanceOperation.renew);
      expect(renewed.state, MaintenanceState.newActionReady);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    },
  );

  test(
    'staged cancel restoreVoice restores old Core Voice without clearing ledger',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspected = await run(controller, MaintenanceOperation.inspect);
      channel.state = 'staged';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'paused',
      };
      await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspected,
      );
      channel.state = 'cancelled_voice_restored';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'restored',
        'restored_pid': 43002,
        'restored_birth': 1700000301,
        'restored_uid': 501,
        'restored_source': maintenanceBase,
      };
      final cancelled = await run(
        controller,
        MaintenanceOperation.restoreVoice,
      );
      expect(cancelled.state, MaintenanceState.cancelledVoiceRestored);
      expect(cancelled.voiceState, MaintenanceVoiceState.restored);
      // Ledger is NOT cleared by cancel restoreVoice!
      expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);

      // Explicit renew verifies old revision and retires cleanly.
      channel.state = 'terminal_verified';
      channel.revision = 'old';
      expect(
        (await run(controller, MaintenanceOperation.renew)).state,
        MaintenanceState.newActionReady,
      );
    },
  );

  test(
    'lost SSH during stageWithVoice or restoreVoice never auto-retries; receipt reconciles cleanly',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspected = await run(controller, MaintenanceOperation.inspect);
      channel.disconnected = true;
      final lost = await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspected,
      );
      expect(lost.state, MaintenanceState.unknown);
      channel.disconnected = false;

      // Cannot retry stageWithVoice!
      await expectLater(
        run(
          controller,
          MaintenanceOperation.stageWithVoice,
          voiceConsent: true,
          verifiedInspection: inspected,
        ),
        throwsStateError,
      );

      // Remote still pausing_voice -> receipt stays unknown, no retry!
      channel.state = 'pausing_voice';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'stopping',
      };
      expect(
        (await run(controller, MaintenanceOperation.receipt)).state,
        MaintenanceState.unknown,
      );
      await expectLater(
        run(controller, MaintenanceOperation.restoreVoice),
        throwsStateError,
      );

      // If remote actually completed stageWithVoice before disconnect, receipt clears uncertainty.
      channel.state = 'staged';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'paused',
      };
      expect(
        (await run(controller, MaintenanceOperation.receipt)).state,
        MaintenanceState.staged,
      );

      // Now simulate disconnect during restoreVoice (cancel).
      channel.disconnected = true;
      expect(
        (await run(controller, MaintenanceOperation.restoreVoice)).state,
        MaintenanceState.unknown,
      );
      channel.disconnected = false;
      await expectLater(
        run(controller, MaintenanceOperation.restoreVoice),
        throwsStateError,
      );
      // Receipt sees completed cancel restore -> reconciles without repeating start!
      channel.state = 'cancelled_voice_restored';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'restored',
        'restored_pid': 43003,
        'restored_birth': 1700000302,
        'restored_uid': 501,
        'restored_source': maintenanceBase,
      };
      final reconciled = await run(controller, MaintenanceOperation.receipt);
      expect(reconciled.state, MaintenanceState.cancelledVoiceRestored);
      expect(
        channel.operations
            .where((o) => o == MaintenanceOperation.restoreVoice)
            .length,
        1,
      );
    },
  );

  test(
    'voiceStoppedStaging refuses apply and offers explicit restoreVoice only',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspected = await run(controller, MaintenanceOperation.inspect);
      channel.state = 'voice_stopped_staging';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'stopped',
      };
      final stopped = await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspected,
      );
      expect(stopped.state, MaintenanceState.voiceStoppedStaging);
      await expectLater(
        run(controller, MaintenanceOperation.apply),
        throwsStateError,
      );
      channel.state = 'cancelled_voice_restored';
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'restored',
        'restored_pid': 43004,
        'restored_birth': 1700000303,
        'restored_uid': 501,
        'restored_source': maintenanceBase,
      };
      final recovered = await run(
        controller,
        MaintenanceOperation.restoreVoice,
      );
      expect(recovered.state, MaintenanceState.cancelledVoiceRestored);
    },
  );

  for (final restoring in [false, true]) {
    test(
      'explicit observational reconcile after lost Voice ${restoring ? 'restore' : 'stop'} response',
      () async {
        final controller = make();
        channel.nextResponseOverride = availableInspectPayload();
        final inspected = await run(controller, MaintenanceOperation.inspect);
        channel.disconnected = !restoring;
        channel.voicePayload = {
          'profile': 'voice',
          'was_running': true,
          'state': 'paused',
        };
        await run(
          controller,
          MaintenanceOperation.stageWithVoice,
          voiceConsent: true,
          verifiedInspection: inspected,
        );
        if (restoring) {
          channel.disconnected = true;
          await run(controller, MaintenanceOperation.restoreVoice);
        }
        channel.disconnected = false;
        channel.state = restoring ? 'restoring_voice' : 'pausing_voice';
        channel.voicePayload = {
          'profile': 'voice',
          'was_running': true,
          'state': restoring ? 'restoring' : 'stopping',
        };
        expect(
          (await run(controller, MaintenanceOperation.receipt)).state,
          MaintenanceState.unknown,
        );
        final prefs = await SharedPreferences.getInstance();
        final key = prefs.getKeys().single;
        final pending =
            jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
        // Resolve by name so this regression also runs against the old enum (RED).
        final reconcile = MaintenanceOperation.values.firstWhere(
          (o) => o.name == 'reconcileVoice',
        );
        await expectLater(
          run(controller, reconcile, consent: false),
          throwsStateError,
        );
        channel.wrongSource = true;
        await expectLater(run(controller, reconcile), throwsFormatException);
        channel.wrongSource = false;
        final badDigest = make(digest: '0' * 64);
        await expectLater(run(badDigest, reconcile), throwsFormatException);
        expect(
          (await run(controller, reconcile)).state,
          MaintenanceState.unknown,
        );
        final stillPending =
            jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
        expect(stillPending['uncertain'], isTrue);
        expect(stillPending['operation'], pending['operation']);
        expect(stillPending['action'], pending['action']);
        await expectLater(
          run(controller, MaintenanceOperation.restoreVoice),
          throwsStateError,
        );
        channel.state = restoring
            ? 'cancelled_voice_restored'
            : 'voice_stopped_staging';
        channel.voicePayload = {
          'profile': 'voice',
          'was_running': true,
          'state': restoring ? 'restored' : 'stopped',
          if (restoring) ...{
            'restored_pid': 43001,
            'restored_birth': 1700000300,
            'restored_uid': 501,
            'restored_source': maintenanceBase,
          },
        };
        final result = await run(controller, reconcile);
        expect(
          result.state,
          restoring
              ? MaintenanceState.cancelledVoiceRestored
              : MaintenanceState.voiceStoppedStaging,
        );
        expect(jsonDecode(prefs.getString(key)!)['uncertain'], isFalse);
        expect(
          channel.operations
              .where((o) => o == MaintenanceOperation.stageWithVoice)
              .length,
          1,
        );
        expect(
          channel.operations
              .where((o) => o == MaintenanceOperation.restoreVoice)
              .length,
          restoring ? 1 : 0,
        );
        expect(
          channel.actions.where((a) => a == pending['action']).length,
          channel.actions.length - 1,
        );
        expect(prefs.getKeys(), isNotEmpty);
      },
    );
  }

  test(
    'reconciled new-Core Voice restore still requires runtime feature evidence',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspection = await run(controller, MaintenanceOperation.inspect);
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'paused',
      };
      await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspection,
      );
      channel.state = 'applied_awaiting_activation';
      await run(controller, MaintenanceOperation.apply);
      channel.state = 'activated_awaiting_feature';
      expect(
        (await run(controller, MaintenanceOperation.activate)).state,
        MaintenanceState.coreVerifiedAwaitingVoiceRestore,
      );
      channel.disconnected = true;
      await run(controller, MaintenanceOperation.restoreVoice);
      channel.disconnected = false;
      channel.voicePayload = {
        'profile': 'voice',
        'was_running': true,
        'state': 'restored',
        'restored_pid': 43001,
        'restored_birth': 1700000300,
        'restored_uid': 501,
        'restored_source': maintenanceSource,
      };
      verified = false;
      expect(
        (await run(controller, MaintenanceOperation.reconcileVoice)).state,
        MaintenanceState.activatedAwaitingFeature,
      );
      await expectLater(
        run(controller, MaintenanceOperation.renew),
        throwsStateError,
      );
      verified = true;
      expect(
        (await run(controller, MaintenanceOperation.receipt)).state,
        MaintenanceState.ready,
      );
      expect(
        channel.operations
            .where((o) => o == MaintenanceOperation.restoreVoice)
            .length,
        1,
      );
    },
  );

  test(
    'A-B-A during explicit Voice reconciliation preserves pending action with zero delivery',
    () async {
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      final inspection = await run(controller, MaintenanceOperation.inspect);
      channel.disconnected = true;
      await run(
        controller,
        MaintenanceOperation.stageWithVoice,
        voiceConsent: true,
        verifiedInspection: inspection,
      );
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().single;
      final pending = prefs.getString(key);
      final held = Completer<List<int>>();
      final observer = make(download: () => held.future);
      final count = channel.operations.length;
      final work = run(observer, MaintenanceOperation.reconcileVoice);
      await Future<void>.delayed(Duration.zero);
      epoch += 2;
      held.complete(bytes);
      await expectLater(work, throwsStateError);
      expect(channel.operations.length, count);
      expect(prefs.getString(key), pending);
    },
  );

  test(
    'account A-B-A revoke across await during inspect stops SSH delivery',
    () async {
      final held = Completer<List<int>>();
      final controller = make(download: () => held.future);
      final work = run(controller, MaintenanceOperation.inspect);
      await Future<void>.delayed(Duration.zero);
      epoch += 2;
      held.complete(bytes);
      await expectLater(work, throwsStateError);
      expect(channel.operations, isEmpty);
    },
  );

  test(
    'readPendingAction is read-only, parses persisted ledger, and fails closed on corruption',
    () async {
      final controller = make();
      expect(await controller.readPendingAction(), isNull);
      expect(channel.operations, isEmpty);

      await run(controller, MaintenanceOperation.stage);
      final pending = await controller.readPendingAction();
      expect(pending, isNotNull);
      expect(pending!.state, MaintenanceState.staged);
      expect(pending.uncertain, isFalse);
      expect(pending.operation, MaintenanceOperation.stage);
      expect(pending.sshHost, host.host);
      expect(pending.sshPort, host.port);
      expect(pending.sshUser, host.user);
      expect(pending.sshFingerprint, host.fingerprint);
      expect(channel.operations, [MaintenanceOperation.stage]);

      // Corrupted ledger fails closed to unknown/uncertain, never idle.
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().single;
      await prefs.setString(key, '{not-valid-json');
      final corrupt = await controller.readPendingAction();
      expect(corrupt, isNotNull);
      expect(corrupt!.state, MaintenanceState.unknown);
      expect(corrupt.uncertain, isTrue);

      // Stale owner cannot read pending action.
      epoch++;
      await expectLater(controller.readPendingAction(), throwsStateError);
    },
  );

  test(
    'controller emits truthful real phases and suppresses late phases after close or A-B-A',
    () async {
      final seen = <MaintenancePhase>[];
      final controller = make();
      channel.nextResponseOverride = availableInspectPayload();
      await controller.run(
        operation: MaintenanceOperation.inspect,
        host: host,
        password: 'generated-test-only',
        consent: true,
        onProgress: (p) => seen.add(p.phase),
      );
      expect(seen, [
        MaintenancePhase.preparing,
        MaintenancePhase.connecting,
        MaintenancePhase.sendingRequest,
        MaintenancePhase.waitingServerResult,
        MaintenancePhase.verifyingRuntime,
      ]);
      expect(controller.progress.value, isNull);

      // Late phases are never emitted after close/owner loss.
      final lateSeen = <MaintenancePhase>[];
      final held = Completer<void>();
      final closing = make(
        connect: (_, _, check) async {
          await held.future;
          check();
          return channel;
        },
      );
      final work = closing.run(
        operation: MaintenanceOperation.inspect,
        host: host,
        password: 'generated-test-only',
        consent: true,
        onProgress: (p) => lateSeen.add(p.phase),
      );
      await Future<void>.delayed(Duration.zero);
      expect(lateSeen, [
        MaintenancePhase.preparing,
        MaintenancePhase.connecting,
      ]);
      closing.close();
      expect(closing.progress.value, isNull);
      held.complete();
      await expectLater(work, throwsStateError);
      expect(lateSeen, [
        MaintenancePhase.preparing,
        MaintenancePhase.connecting,
      ]);
    },
  );

  test(
    'diagnostic classifier and report strictly allowlist codes and never leak passwords or hostile prose',
    () {
      final hostile = classifyMaintenanceError(
        Exception('FAKE_PASSWORD_SECRET stderr dump'),
        operation: MaintenanceOperation.inspect,
        phase: MaintenancePhase.connecting,
        gatewayHost: 'fixture.example',
      );
      expect(hostile.category, MaintenanceErrorCategory.unknownError);
      expect(hostile.code, 'unexpected_error');
      expect(hostile.mayHaveExecutedRemotely, isFalse);

      final hostMismatch = classifyMaintenanceError(
        StateError('gateway_host_mismatch'),
        operation: MaintenanceOperation.inspect,
        phase: MaintenancePhase.preparing,
        gatewayHost: 'ares.example.internal',
      );
      expect(hostMismatch.category, MaintenanceErrorCategory.wrongGatewayHost);
      expect(hostMismatch.requiredHost, 'ares.example.internal');

      final hostKey = classifyMaintenanceError(
        SSHHostkeyError('raw key bytes FAKE_PASSWORD'),
        operation: MaintenanceOperation.inspect,
        phase: MaintenancePhase.connecting,
        gatewayHost: 'fixture.example',
      );
      expect(hostKey.category, MaintenanceErrorCategory.hostKeyMismatch);
      expect(hostKey.code, 'ssh_host_key_mismatch');

      final auth = classifyMaintenanceError(
        SSHAuthFailError('bad auth FAKE_PASSWORD'),
        operation: MaintenanceOperation.inspect,
        phase: MaintenancePhase.connecting,
        gatewayHost: 'fixture.example',
      );
      expect(auth.category, MaintenanceErrorCategory.authFailed);

      final timeoutMutating = classifyMaintenanceError(
        TimeoutException('timed out'),
        operation: MaintenanceOperation.apply,
        phase: MaintenancePhase.waitingServerResult,
        gatewayHost: 'fixture.example',
      );
      expect(timeoutMutating.category, MaintenanceErrorCategory.timeout);
      expect(timeoutMutating.mayHaveExecutedRemotely, isTrue);

      final report = formatMaintenanceDiagnosticReport(
        gatewayHost: 'fixture.example',
        operation: MaintenanceOperation.inspect,
        phase: MaintenancePhase.connecting,
        receipt: null,
        inspection: null,
        pendingAction: null,
        failure: hostile,
        recordedAt: DateTime.utc(2026, 12, 14, 6, 30),
      );
      expect(report, contains('target_host: fixture.example'));
      expect(report, contains('error_code: unexpected_error'));
      expect(report, isNot(contains('FAKE_PASSWORD')));
      expect(report, isNot(contains('stderr')));
    },
  );

  test('all 15 ARBs include every maintenance_ux_ key with matching placeholders', () {
    final en =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final uxKeys = en.keys
        .where((k) => k.startsWith('maintenance_ux_'))
        .toList();
    expect(uxKeys.length, greaterThanOrEqualTo(120));
    final placeholderRe = RegExp(r'\{([a-zA-Z0-9_]+)\}');
    final locales = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'))
        .toList();
    expect(locales.length, 15);
    for (final file in locales) {
      final values =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final key in uxKeys) {
        final enValue = en[key] as String;
        final locValue = values[key];
        expect(locValue, isA<String>(), reason: '${file.path}:$key missing');
        final enPh = placeholderRe
            .allMatches(enValue)
            .map((m) => m.group(1)!)
            .toSet();
        final locPh = placeholderRe
            .allMatches(locValue as String)
            .map((m) => m.group(1)!)
            .toSet();
        expect(
          locPh,
          equals(enPh),
          reason: '${file.path}:$key placeholders mismatch',
        );
      }
    }
  });
}
