// Typed controller + UI regression suite for "Run when idle" maintenance queue.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/server_maintenance_screen.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_diagnostics.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:hermes_android/core/workspace/ssh_terminal_dialog.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _runnerBytes = utf8.encode('# synthetic queue ui test double\n');
final _runnerDigest = sha256.convert(_runnerBytes).toString();

const _targetHost = '192.168.68.188';
const _scope = 'queue-owner:192.168.68.188:default';
const _validPin = 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

const SshLogin _goodLogin = (
  host: _targetHost,
  port: 22,
  user: 'sam',
  pin: _validPin,
  password: 'synthetic-test-password',
);

String _ledgerKey(String scope) =>
    'ares_maintenance_v1:${sha256.convert(utf8.encode(scope))}';

class _QueueChannel implements MaintenanceChannel {
  final operations = <MaintenanceOperation>[];
  final actions = <String>[];
  String? ledgerBeforeExecute;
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
    final prefs = await SharedPreferences.getInstance();
    ledgerBeforeExecute = prefs.getString(_ledgerKey(_scope));
    operations.add(operation);
    actions.add(action);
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

Map<String, dynamic> _queuePayload({
  required String action,
  required String state,
  bool voice = false,
  String? lastWaitingReason,
  String? outcome,
  String? linkedState,
  int? linkedPid,
}) => {
  'action': action,
  'linked_action': action,
  'state': state,
  'voice': voice,
  'auto_rollback': true,
  'created_at': '2026-12-15T10:00:00Z',
  'expires_at': '2026-12-22T10:00:00Z',
  'last_check_at': '2026-12-15T10:05:00Z',
  'last_waiting_reason': ?lastWaitingReason,
  'outcome': ?outcome,
  'linked_state': ?linkedState,
  'linked_pid': ?linkedPid,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _QueueChannel channel;
  late bool current;
  late bool runtimeVerified;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    channel = _QueueChannel();
    current = true;
    runtimeVerified = true;
  });

  ServerMaintenanceController makeController() =>
      ServerMaintenanceController.testing(
        scope: _scope,
        gatewayHost: _targetHost,
        isCurrent: () => current,
        verifyRuntime: (_, _) async => runtimeVerified,
        connect: (_, _, check) async {
          check();
          return channel;
        },
        bytes: () async => _runnerBytes,
        digest: _runnerDigest,
      );

  Widget buildApp({
    Locale locale = const Locale('en'),
    ServerMaintenanceController? controller,
  }) {
    final ctrl = controller ?? makeController();
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ServerMaintenanceScreen(
        scope: _scope,
        gatewayHost: _targetHost,
        isCurrent: () => current,
        verifyRuntime: (_, _) async => runtimeVerified,
        controller: ctrl,
        promptLogin: (_) async => _goodLogin,
      ),
    );
  }

  Future<void> tapButton(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapAndConfirm(WidgetTester tester, Key key) async {
    await tapButton(tester, key);
    final confirm = find.byKey(const Key('maintenance-confirm'));
    expect(confirm, findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Run when idle button appears ONLY for busy-but-eligible inspections',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('maintenance-queue')), findsNothing);

      // 1. Idle (not_needed) -> Prepare update, NOT Run when idle.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'a' * 64,
        'voice_cooperation': 'not_needed',
        'voice_eligible': false,
        'queue_eligible': false,
        'voice_queue_eligible': false,
        'voice_running': false,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': <String>[],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-stage')), findsOneWidget);
      expect(find.byKey(const Key('maintenance-queue')), findsNothing);

      // 2. Unsupported (other_gateway_running) -> Check again, NOT Run when idle.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'a' * 64,
        'voice_cooperation': 'unsupported',
        'voice_eligible': false,
        'queue_eligible': false,
        'voice_queue_eligible': false,
        'voice_running': false,
        'voice_idle': false,
        'root_idle': false,
        'readiness_reasons': ['root_busy', 'other_gateway_running'],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-queue')), findsNothing);

      // 3. Voice itself busy (not proven idle) -> NOT Run when idle.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'a' * 64,
        'voice_cooperation': 'busy',
        'voice_eligible': false,
        'queue_eligible': false,
        'voice_queue_eligible': false,
        'voice_running': true,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': ['voice_busy'],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-queue')), findsNothing);

      // 4. Root busy + active_work_unknown (eligible!) -> primary Run when idle + secondary Check again.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'b' * 64,
        'voice_cooperation': 'busy',
        'voice_eligible': false,
        'queue_eligible': true,
        'voice_queue_eligible': false,
        'voice_running': false,
        'voice_idle': false,
        'root_idle': false,
        'readiness_reasons': ['root_active_work_unknown', 'root_busy'],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-queue')), findsOneWidget);
      expect(find.byKey(const Key('maintenance-inspect')), findsOneWidget);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byType(FilledButton).evaluate().length, 1);
    },
  );

  testWidgets(
    'queue confirmation persists durable intent before dispatch, renders queued state, and confirms before cancel',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      channel.handler = (op, action) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'c' * 64,
          'voice_cooperation': 'busy',
          'voice_eligible': false,
          'queue_eligible': true,
          'voice_queue_eligible': false,
          'voice_running': false,
          'voice_idle': false,
          'root_idle': false,
          'readiness_reasons': ['root_busy'],
        },
        MaintenanceOperation.queueWhenIdle => {
          'state': 'queued',
          'pid': 12345,
          'queue': _queuePayload(
            action: action,
            state: 'queued',
            lastWaitingReason: 'root_busy',
          ),
        },
        MaintenanceOperation.cancelQueue => {
          'state': 'queue_cancelled',
          'queue': _queuePayload(
            action: action,
            state: 'cancelled',
            outcome: 'cancelled',
          ),
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));

      // Open confirmation dialog and inspect its contents (no Voice checkbox when Voice isn't running).
      await tapButton(tester, const Key('maintenance-queue'));
      expect(find.text(l.maint_queue_confirm_title), findsOneWidget);
      expect(find.text(l.maint_queue_confirm_body), findsOneWidget);
      expect(
        find.byKey(const Key('maintenance-queue-voice-consent')),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pumpAndSettle();

      // Verify durable intent was persisted BEFORE channel.execute ran!
      expect(channel.operations.last, MaintenanceOperation.queueWhenIdle);
      expect(channel.ledgerBeforeExecute, isNotNull);
      final preLedger =
          jsonDecode(channel.ledgerBeforeExecute!) as Map<String, dynamic>;
      expect(preLedger['operation'], 'queueWhenIdle');
      expect(preLedger['uncertain'], isTrue);

      // Queued state rendered with waiting title, last checked, plain reason, expiry, and Cancel.
      expect(find.text(l.maint_queue_waiting_title), findsOneWidget);
      expect(find.textContaining('2026-12-15'), findsAtLeastNWidgets(1));
      expect(find.textContaining('2026-12-22'), findsAtLeastNWidgets(1));
      expect(
        find.text(l.maint_queue_waiting_reason(l.maintenance_ux_reason_busy)),
        findsOneWidget,
      );
      // Raw backend reason token stays out of main UI while details are collapsed.
      expect(find.textContaining('root_busy'), findsNothing);
      expect(find.byKey(const Key('maintenance-cancel-queue')), findsOneWidget);

      // Cancel requires confirmation first; cancelling dialog sends nothing.
      await tapButton(tester, const Key('maintenance-cancel-queue'));
      expect(find.text(l.maint_queue_confirm_cancel_title), findsOneWidget);
      await tester.tap(find.text(l.rel_ops_host_cancel));
      await tester.pumpAndSettle();
      expect(channel.operations.last, MaintenanceOperation.queueWhenIdle);

      // Confirm cancel -> dispatches cancelQueue, clears ledger, shows cancelled outcome.
      await tapAndConfirm(tester, const Key('maintenance-cancel-queue'));
      expect(channel.operations.last, MaintenanceOperation.cancelQueue);
      expect(find.text(l.maint_queue_outcome_cancelled), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_ledgerKey(_scope)), isNull);
    },
  );

  testWidgets(
    'queue confirm dialog includes Voice pause checkbox only when Voice is proven idle and dispatches queueWhenIdleWithVoice when checked',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      channel.handler = (op, action) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'd' * 64,
          'voice_cooperation': 'busy',
          'voice_eligible': false,
          'queue_eligible': true,
          'voice_queue_eligible': true,
          'voice_running': true,
          'voice_idle': true,
          'root_idle': false,
          'readiness_reasons': ['root_busy'],
        },
        MaintenanceOperation.queueWhenIdleWithVoice => {
          'state': 'queued',
          'pid': 12345,
          'queue': _queuePayload(
            action: action,
            state: 'queued',
            voice: true,
            lastWaitingReason: 'root_busy',
          ),
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tapButton(tester, const Key('maintenance-queue'));

      final cbFinder = find.byKey(const Key('maintenance-queue-voice-consent'));
      expect(cbFinder, findsOneWidget);
      expect(find.text(l.maint_queue_voice_checkbox), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(cbFinder).value, isFalse);

      await tester.tap(cbFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(cbFinder).value, isTrue);

      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pumpAndSettle();

      expect(
        channel.operations.last,
        MaintenanceOperation.queueWhenIdleWithVoice,
      );
      expect(find.text(l.maint_queue_waiting_title), findsOneWidget);
    },
  );

  testWidgets(
    'route re-entry restores queued state and displays done, failed-with-recovery, and expired outcomes',
    (tester) async {
      const queuedAction = '11111111-2222-4333-8444-555555555555';
      const host = ManagedServerHost(_targetHost, 22, 'sam', _validPin);
      SharedPreferences.setMockInitialValues({
        _ledgerKey(_scope): jsonEncode({
          'identity': host.identity,
          'action': queuedAction,
          'source': maintenanceSource,
          'payload': maintenancePayloadSha256,
          'base': maintenanceBase,
          'state': MaintenanceState.queued.name,
          'uncertain': false,
          'operation': MaintenanceOperation.queueWhenIdle.name,
          'queue': _queuePayload(
            action: queuedAction,
            state: 'queued',
            lastWaitingReason: 'root_busy',
          ),
        }),
      });

      // 1. Re-enter route -> shows queued waiting state + Check status + Cancel.
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;
      expect(find.text(l.maint_queue_waiting_title), findsOneWidget);
      expect(find.byKey(const Key('maintenance-receipt')), findsOneWidget);
      expect(find.byKey(const Key('maintenance-cancel-queue')), findsOneWidget);

      // 2. Server finished -> receipt returns activated_awaiting_feature + queue done -> Ready + Finish.
      channel.handler = (_, action) => {
        'state': 'activated_awaiting_feature',
        'pid': 12346,
        'active_source': maintenanceSource,
        'queue': _queuePayload(
          action: action,
          state: 'done',
          outcome: 'done',
          linkedState: 'activated_awaiting_feature',
          linkedPid: 12346,
        ),
      };
      await tapAndConfirm(tester, const Key('maintenance-receipt'));
      expect(find.text(l.maint_queue_outcome_done), findsOneWidget);
      expect(find.byKey(const Key('maintenance-new-action')), findsOneWidget);

      // 3. Re-enter on a failed mid-mutation action -> shows failed reason AND keeps recovery controls!
      SharedPreferences.setMockInitialValues({
        _ledgerKey(_scope): jsonEncode({
          'identity': host.identity,
          'action': queuedAction,
          'source': maintenanceSource,
          'payload': maintenancePayloadSha256,
          'base': maintenanceBase,
          'state': MaintenanceState.queued.name,
          'uncertain': false,
          'operation': MaintenanceOperation.queueWhenIdle.name,
        }),
      });
      await tester.pumpWidget(buildApp(controller: makeController()));
      await tester.pumpAndSettle();
      channel.handler = (_, action) => {
        'state': 'applied_awaiting_activation',
        'pid': 12345,
        'queue': _queuePayload(
          action: action,
          state: 'failed',
          outcome: 'activation_readback_unknown',
          linkedState: 'applied_awaiting_activation',
        ),
      };
      await tapAndConfirm(tester, const Key('maintenance-receipt'));
      expect(
        find.byKey(const Key('maintenance-queue-outcome')),
        findsOneWidget,
      );
      expect(
        find.text(
          l.maint_queue_outcome_failed(l.maintenance_ux_reason_lifecycle),
        ),
        findsOneWidget,
      );
      // Existing recovery CTA (activate) is present and rollback is available in Details!
      expect(find.byKey(const Key('maintenance-activate')), findsOneWidget);
      await tapButton(tester, const Key('maintenance-details-toggle'));
      expect(find.byKey(const Key('maintenance-rollback')), findsOneWidget);

      // 4. Re-enter via inspect when server queue expired -> shows expired outcome!
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(buildApp(controller: makeController()));
      await tester.pumpAndSettle();
      channel.handler = (_, action) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'e' * 64,
        'voice_cooperation': 'not_needed',
        'voice_eligible': false,
        'queue_eligible': false,
        'voice_queue_eligible': false,
        'voice_running': false,
        'voice_idle': false,
        'root_idle': true,
        'readiness_reasons': <String>[],
        'queue': _queuePayload(
          action: queuedAction,
          state: 'expired',
          outcome: 'expired',
        ),
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.text(l.maint_queue_outcome_expired), findsOneWidget);
    },
  );

  testWidgets('Polish locale renders localized maint_queue_* copy', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp(locale: const Locale('pl')));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(
      tester.element(find.byType(ServerMaintenanceScreen)),
    )!;
    channel.handler = (_, _) => {
      'state': 'inspected',
      'pid': 12345,
      'binding_digest': 'f' * 64,
      'voice_cooperation': 'busy',
      'voice_eligible': false,
      'queue_eligible': true,
      'voice_queue_eligible': false,
      'voice_running': false,
      'voice_idle': false,
      'root_idle': false,
      'readiness_reasons': ['root_busy'],
    };
    await tapAndConfirm(tester, const Key('maintenance-inspect'));
    expect(find.text(l.maint_queue_cta_run_when_idle), findsOneWidget);
    expect(l.maint_queue_cta_run_when_idle, isNot('Run when idle'));
  });

  test('all 15 ARB files contain all maint_queue_* and whats_new_539 keys', () {
    final arbFiles = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'))
        .toList();
    expect(arbFiles.length, 15);
    const requiredKeys = [
      'maint_queue_cta_run_when_idle',
      'maint_queue_cta_cancel',
      'maint_queue_confirm_title',
      'maint_queue_confirm_body',
      'maint_queue_confirm_cancel_title',
      'maint_queue_confirm_cancel_body',
      'maint_queue_voice_checkbox',
      'maint_queue_badge_waiting',
      'maint_queue_badge_running',
      'maint_queue_badge_failed',
      'maint_queue_badge_expired',
      'maint_queue_badge_cancelled',
      'maint_queue_waiting_title',
      'maint_queue_waiting_body',
      'maint_queue_running_body',
      'maint_queue_last_checked',
      'maint_queue_waiting_reason',
      'maint_queue_expires',
      'maint_queue_outcome_done',
      'maint_queue_outcome_failed',
      'maint_queue_outcome_expired',
      'maint_queue_outcome_cancelled',
      'maint_queue_details_state',
      'whats_new_539_run_when_idle',
    ];
    for (final file in arbFiles) {
      final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final key in requiredKeys) {
        final value = data[key];
        expect(value, isA<String>(), reason: 'Missing $key in ${file.path}');
        expect(
          (value as String).trim(),
          isNotEmpty,
          reason: 'Empty $key in ${file.path}',
        );
      }
    }
  });

  test(
    'controller enforces queue_not_eligible and voice_consent_required',
    () async {
      final ctrl = makeController();
      const host = ManagedServerHost(_targetHost, 22, 'sam', _validPin);
      final notEligible = MaintenanceReceipt(
        '11111111-2222-4333-8444-555555555555',
        MaintenanceState.inspected,
        pid: 12345,
        voiceCooperation: MaintenanceVoiceCooperation.unsupported,
        readinessReasons: const ['other_gateway_running'],
        hostIdentity: host.identity,
        bindingDigest: 'a' * 64,
        queueEligible: false,
        voiceQueueEligible: false,
      );
      await expectLater(
        ctrl.run(
          operation: MaintenanceOperation.queueWhenIdle,
          host: host,
          password: 'pw',
          consent: true,
          verifiedInspection: notEligible,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'queue_not_eligible',
          ),
        ),
      );
      final rootBusyNoVoice = MaintenanceReceipt(
        '11111111-2222-4333-8444-555555555555',
        MaintenanceState.inspected,
        pid: 12345,
        voiceCooperation: MaintenanceVoiceCooperation.busy,
        readinessReasons: const ['root_busy'],
        hostIdentity: host.identity,
        bindingDigest: 'a' * 64,
        queueEligible: true,
        voiceQueueEligible: false,
      );
      await expectLater(
        ctrl.run(
          operation: MaintenanceOperation.queueWhenIdleWithVoice,
          host: host,
          password: 'pw',
          consent: true,
          voiceConsent: true,
          verifiedInspection: rootBusyNoVoice,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'voice_consent_required',
          ),
        ),
      );
      expect(channel.operations, isEmpty);
    },
  );

  group('5.4.1 refused gateway stop', () {
    const host = ManagedServerHost(_targetHost, 22, 'sam', _validPin);
    const action = '11111111-2222-4333-8444-555555555555';

    Future<void> seedLedger(Map<String, dynamic> extra) async {
      SharedPreferences.setMockInitialValues({
        _ledgerKey(_scope): jsonEncode({
          'identity': host.identity,
          'action': action,
          'source': maintenanceSource,
          'payload': maintenancePayloadSha256,
          'base': maintenanceBase,
          ...extra,
        }),
      });
    }

    test('a failed queue with no action left releases a ledger that '
        'remembered paused Voice', () async {
      await seedLedger({
        'state': MaintenanceState.unknown.name,
        'uncertain': true,
        'operation': 'queueWhenIdleWithVoice',
        'voiceWasRunning': true,
        'voiceState': MaintenanceVoiceState.paused.name,
      });
      channel.handler = (op, a) => {
        'state': 'queue_failed',
        'reason': 'native_cli_refused',
        'queue': _queuePayload(
          action: a,
          state: 'failed',
          voice: true,
          outcome: 'native_cli_refused',
        ),
      };
      final receipt = await makeController().run(
        operation: MaintenanceOperation.receipt,
        host: host,
        password: 'pw',
        consent: true,
      );
      expect(receipt.state, MaintenanceState.queueFailed);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(_ledgerKey(_scope)), isFalse);
    });

    test(
      'a missing Voice block is still refused while the action exists',
      () async {
        await seedLedger({
          'state': MaintenanceState.unknown.name,
          'uncertain': true,
          'operation': 'queueWhenIdleWithVoice',
          'voiceWasRunning': true,
          'voiceState': MaintenanceVoiceState.paused.name,
        });
        channel.handler = (op, a) => {
          'state': 'queue_failed',
          'queue': _queuePayload(
            action: a,
            state: 'failed',
            voice: true,
            outcome: 'native_cli_refused',
            linkedState: 'stopping',
          ),
        };
        await expectLater(
          makeController().run(
            operation: MaintenanceOperation.receipt,
            host: host,
            password: 'pw',
            consent: true,
          ),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'voice_receipt_missing',
            ),
          ),
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey(_ledgerKey(_scope)), isTrue);
      },
    );

    test('Install refused by a busy gateway returns to prepared and can be '
        'tried again', () async {
      await seedLedger({
        'state': MaintenanceState.staged.name,
        'uncertain': false,
        'operation': 'stage',
      });
      var refuse = true;
      channel.handler = (op, a) => refuse
          ? {'state': 'staged', 'pid': 4242, 'reason': 'gateway_stop_refused'}
          : {'state': 'applied_awaiting_activation', 'pid': 4242};
      final ctrl = makeController();
      final first = await ctrl.run(
        operation: MaintenanceOperation.apply,
        host: host,
        password: 'pw',
        consent: true,
      );
      expect(first.state, MaintenanceState.staged);
      expect(first.reason, 'gateway_stop_refused');
      final prefs = await SharedPreferences.getInstance();
      final ledger =
          jsonDecode(prefs.getString(_ledgerKey(_scope))!)
              as Map<String, dynamic>;
      expect(ledger['uncertain'], isFalse);
      expect(ledger['state'], MaintenanceState.staged.name);
      refuse = false;
      final second = await ctrl.run(
        operation: MaintenanceOperation.apply,
        host: host,
        password: 'pw',
        consent: true,
      );
      expect(second.state, MaintenanceState.appliedAwaitingActivation);
    });

    test('Hermes restarting reads as restarting, never as a refusal', () {
      for (final code in [
        'root_not_running',
        'root_gateway_missing',
        'root_pid_unknown',
        'root_birth_unknown',
        'native_cli_process_mismatch',
      ]) {
        expect(
          classifyBackendReason(code),
          MaintenanceBackendReasonGroup.restarting,
          reason: code,
        );
      }
    });

    test('a refused stop reads as busy, never as an unsupported server', () {
      expect(
        classifyBackendReason('gateway_stop_refused'),
        MaintenanceBackendReasonGroup.busy,
      );
      expect(
        classifyBackendReason('native_cli_refused'),
        MaintenanceBackendReasonGroup.lifecycleUnconfirmed,
      );
    });
  });
}
