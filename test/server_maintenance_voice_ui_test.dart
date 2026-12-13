// Typed UI + controller contract tests, NOT native OS / live 3-service proof.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/server_maintenance_screen.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:hermes_android/core/workspace/ssh_terminal_dialog.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _runnerBytes = utf8.encode('# synthetic ui transport test only\n');
final _runnerDigest = sha256.convert(_runnerBytes).toString();

const SshLogin _loginA = (
  host: 'fixture.example',
  port: 2222,
  user: 'owner-a',
  pin: 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
  password: 'generated-test-only',
);

const SshLogin _loginB = (
  host: 'fixture.example',
  port: 2222,
  user: 'owner-b',
  pin: 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
  password: 'generated-test-only',
);

class _UiChannelDouble implements MaintenanceChannel {
  final operations = <MaintenanceOperation>[];
  Map<String, dynamic> Function(MaintenanceOperation op, String action)?
  handler;

  @override
  Future<String> execute(
    MaintenanceOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    operations.add(operation);
    final payload = handler!(operation, action);
    return jsonEncode({
      'schema': 1,
      'action': action,
      'source': maintenanceSource,
      'payload': maintenancePayloadSha256,
      ...payload,
    });
  }

  @override
  void close() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _UiChannelDouble channel;
  late bool current;
  late SshLogin nextLogin;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    channel = _UiChannelDouble();
    current = true;
    nextLogin = _loginA;
  });

  Widget buildHarness() {
    final controller = ServerMaintenanceController.testing(
      scope: 'ui-owner:fixture.example:default',
      gatewayHost: 'fixture.example',
      isCurrent: () => current,
      verifyRuntime: (_, _) async => true,
      connect: (_, _, check) async {
        check();
        return channel;
      },
      bytes: () async => _runnerBytes,
      digest: _runnerDigest,
    );
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ServerMaintenanceScreen(
        scope: 'ui-owner:fixture.example:default',
        gatewayHost: 'fixture.example',
        isCurrent: () => current,
        verifyRuntime: (_, _) async => true,
        controller: controller,
        promptLogin: (_) async => nextLogin,
      ),
    );
  }

  Future<void> tapAndConfirm(WidgetTester tester, Key buttonKey) async {
    final finder = find.byKey(buttonKey);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('maintenance-confirm')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'no arbitrary profile/path/PID inputs; checkbox only appears for eligible idle Voice',
    (tester) async {
      await tester.pumpWidget(buildHarness());
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byKey(const Key('maintenance-voice-consent')), findsNothing);

      // Busy inspection must NOT show Voice consent checkbox.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'a' * 64,
        'voice_cooperation': 'busy',
        'voice_eligible': false,
        'voice_running': true,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': ['voice_busy'],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-voice-consent')), findsNothing);

      // Unsupported inspection must NOT show Voice consent checkbox.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'a' * 64,
        'voice_cooperation': 'unsupported',
        'voice_eligible': false,
        'voice_running': true,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': ['other_gateway_running'],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-voice-consent')), findsNothing);

      // Available inspection shows unchecked Voice consent checkbox.
      channel.handler = (_, _) => {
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
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      final checkboxFinder = find.byKey(const Key('maintenance-voice-consent'));
      expect(checkboxFinder, findsOneWidget);
      final checkbox = tester.widget<CheckboxListTile>(checkboxFinder);
      expect(checkbox.value, isFalse);

      // Leaving checkbox unchecked runs normal 'stage', NOT 'stageWithVoice'.
      channel.handler = (_, _) => {'state': 'staged', 'pid': 12345};
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      expect(channel.operations.last, MaintenanceOperation.stage);
    },
  );

  testWidgets(
    'consented Voice UI flow: inspect -> checkbox -> stageWithVoice -> apply -> activate -> restoreVoice -> renew',
    (tester) async {
      await tester.pumpWidget(buildHarness());
      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'b' * 64,
          'voice_cooperation': 'available',
          'voice_eligible': true,
          'voice_running': true,
          'voice_idle': true,
          'root_idle': true,
          'readiness_reasons': <String>[],
        },
        MaintenanceOperation.stageWithVoice => {
          'state': 'staged',
          'pid': 12345,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.apply => {
          'state': 'applied_awaiting_activation',
          'pid': 12345,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.activate => {
          'state': 'activated_awaiting_feature',
          'pid': 12346,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.restoreVoice => {
          'state': 'activated_awaiting_feature',
          'pid': 12346,
          'voice': {
            'profile': 'voice',
            'was_running': true,
            'state': 'restored',
            'restored_pid': 43001,
            'restored_birth': 1700000300,
            'restored_uid': 501,
            'restored_source': maintenanceSource,
          },
        },
        MaintenanceOperation.renew => {
          'state': 'terminal_verified',
          'revision': 'new',
          'pid': 12346,
          'voice': {
            'profile': 'voice',
            'was_running': true,
            'state': 'restored',
            'restored_pid': 43001,
            'restored_birth': 1700000300,
            'restored_uid': 501,
            'restored_source': maintenanceSource,
          },
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      await tapAndConfirm(tester, const Key('maintenance-apply'));

      // Restore Voice button must be disabled while Core is applied/stopped.
      final restoreDuringApply = tester.widget<OutlinedButton>(
        find.byKey(const Key('maintenance-restore-voice')),
      );
      expect(restoreDuringApply.onPressed, isNull);

      await tapAndConfirm(tester, const Key('maintenance-activate'));
      await tester.drag(find.byType(ListView), const Offset(0, 1500));
      await tester.pumpAndSettle();

      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;
      expect(
        find.text(l.maintenance_core_verified_awaiting_voice),
        findsOneWidget,
      );
      expect(find.text(l.ng_core_handoff_supported), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('maintenance-restore-voice')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('maintenance-restore-voice')),
            )
            .onPressed,
        isNotNull,
      );

      // New-action button must remain disabled until Voice is restored!
      await tester.scrollUntilVisible(
        find.byKey(const Key('maintenance-new-action')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final renewBeforeRestore = tester.widget<OutlinedButton>(
        find.byKey(const Key('maintenance-new-action')),
      );
      expect(renewBeforeRestore.onPressed, isNull);

      await tapAndConfirm(tester, const Key('maintenance-restore-voice'));
      await tester.drag(find.byType(ListView), const Offset(0, 1500));
      await tester.pumpAndSettle();
      expect(find.text(l.ng_core_handoff_supported), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('maintenance-new-action')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tapAndConfirm(tester, const Key('maintenance-new-action'));

      expect(channel.operations, [
        MaintenanceOperation.inspect,
        MaintenanceOperation.stageWithVoice,
        MaintenanceOperation.apply,
        MaintenanceOperation.activate,
        MaintenanceOperation.restoreVoice,
        MaintenanceOperation.renew,
      ]);
    },
  );

  for (final restoring in [false, true]) {
    testWidgets(
      'public explicit observation of pending Voice ${restoring ? 'restore' : 'stop'} never retries',
      (tester) async {
        await tester.pumpWidget(buildHarness());
        var observed = false;
        channel.handler = (op, _) {
          if (op == MaintenanceOperation.inspect) {
            return {
              'state': 'inspected',
              'pid': 12345,
              'binding_digest': 'c' * 64,
              'voice_cooperation': 'available',
              'voice_eligible': true,
              'voice_running': true,
              'voice_idle': true,
              'root_idle': true,
              'readiness_reasons': <String>[],
            };
          }
          if (op == MaintenanceOperation.reconcileVoice) observed = true;
          final pending =
              op == MaintenanceOperation.stageWithVoice && !restoring ||
              op == MaintenanceOperation.restoreVoice;
          return {
            'state': pending
                ? (restoring ? 'restoring_voice' : 'pausing_voice')
                : observed
                ? (restoring
                      ? 'cancelled_voice_restored'
                      : 'voice_stopped_staging')
                : 'staged',
            'pid': 12345,
            'active_source': maintenanceBase,
            'voice': {
              'profile': 'voice',
              'was_running': true,
              'state': pending
                  ? (restoring ? 'restoring' : 'stopping')
                  : observed
                  ? (restoring ? 'restored' : 'stopped')
                  : 'paused',
              if (restoring && observed) ...{
                'restored_pid': 43001,
                'restored_birth': 1700000300,
                'restored_uid': 501,
                'restored_source': maintenanceBase,
              },
            },
          };
        };
        await tapAndConfirm(tester, const Key('maintenance-inspect'));
        await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
        await tester.pumpAndSettle();
        await tapAndConfirm(tester, const Key('maintenance-stage'));
        if (restoring) {
          await tapAndConfirm(tester, const Key('maintenance-restore-voice'));
        }
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('maintenance-restore-voice')),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('maintenance-new-action')),
              )
              .onPressed,
          isNull,
        );
        await tapAndConfirm(tester, const Key('maintenance-reconcile-voice'));
        expect(
          channel.operations
              .where((op) => op == MaintenanceOperation.stageWithVoice)
              .length,
          1,
        );
        expect(
          channel.operations
              .where((op) => op == MaintenanceOperation.restoreVoice)
              .length,
          restoring ? 1 : 0,
        );
        expect(channel.operations.last, MaintenanceOperation.reconcileVoice);
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('maintenance-apply')),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('maintenance-restore-voice')),
              )
              .onPressed,
          restoring ? isNull : isNotNull,
        );
        expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);
      },
    );
  }

  testWidgets(
    'staged cancel UI offers restoreVoice without applying Core and owner switch blocks retargeting',
    (tester) async {
      await tester.pumpWidget(buildHarness());
      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'c' * 64,
          'voice_cooperation': 'available',
          'voice_eligible': true,
          'voice_running': true,
          'voice_idle': true,
          'root_idle': true,
          'readiness_reasons': <String>[],
        },
        MaintenanceOperation.stageWithVoice => {
          'state': 'staged',
          'pid': 12345,
          'voice': {'profile': 'voice', 'was_running': true, 'state': 'paused'},
        },
        MaintenanceOperation.restoreVoice => {
          'state': 'cancelled_voice_restored',
          'active_source': maintenanceBase,
          'pid': 12345,
          'voice': {
            'profile': 'voice',
            'was_running': true,
            'state': 'restored',
            'restored_pid': 43009,
            'restored_birth': 1700000309,
            'restored_uid': 501,
            'restored_source': maintenanceBase,
          },
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
      await tester.pumpAndSettle();

      // Owner switches SSH user to owner-b before staging: MUST block and clear toggle!
      nextLogin = _loginB;
      await tester.tap(find.byKey(const Key('maintenance-stage')));
      await tester.pumpAndSettle();
      expect(channel.operations, [MaintenanceOperation.inspect]);
      expect(find.byKey(const Key('maintenance-voice-consent')), findsNothing);

      // Re-inspect as owner-a, consent, stageWithVoice, then cancel via restoreVoice.
      nextLogin = _loginA;
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      await tapAndConfirm(tester, const Key('maintenance-restore-voice'));

      expect(channel.operations, [
        MaintenanceOperation.inspect,
        MaintenanceOperation.inspect,
        MaintenanceOperation.stageWithVoice,
        MaintenanceOperation.restoreVoice,
      ]);
      // Ledger remains non-empty after cancel restoreVoice.
      expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);
    },
  );
}
