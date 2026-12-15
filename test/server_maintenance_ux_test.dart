// Guided maintenance UX regression suite.
// Uses only existing public screen/controller/SSH APIs so final bytes run RED
// against base 1c3246d8 and GREEN after the UX fix.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/server_maintenance_screen.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_release.dart';
import 'package:hermes_android/core/services/ssh_host_key_trust.dart';
import 'package:hermes_android/core/workspace/ssh_terminal_dialog.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _runnerBytes = utf8.encode('# synthetic ux regression double\n');
final _runnerDigest = sha256.convert(_runnerBytes).toString();

const _targetHost = '192.168.68.188';
const _scope = 'ux-owner:192.168.68.188:default';
const _validPin = 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

const SshLogin _goodLogin = (
  host: _targetHost,
  port: 22,
  user: 'sam',
  pin: _validPin,
  password: 'synthetic-test-password',
);

class _UxChannel implements MaintenanceChannel {
  final operations = <MaintenanceOperation>[];
  Completer<void>? holdExecute;
  Object? executeError;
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
    if (holdExecute case final held?) {
      await held.future;
      check();
    }
    if (executeError != null) {
      final err = executeError!;
      executeError = null;
      throw err;
    }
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

String _ledgerKey(String scope) =>
    'ares_maintenance_v1:${sha256.convert(utf8.encode(scope))}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _UxChannel channel;
  late bool current;
  late SshLogin nextLogin;
  late bool runtimeVerified;
  Completer<void>? holdConnect;
  Completer<void>? holdVerify;
  Object? connectError;
  int promptCalls = 0;
  final connectedPins = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    channel = _UxChannel();
    current = true;
    nextLogin = _goodLogin;
    runtimeVerified = true;
    holdConnect = null;
    holdVerify = null;
    connectError = null;
    promptCalls = 0;
    connectedPins.clear();
  });

  Widget buildApp({
    String gatewayHost = _targetHost,
    String scope = _scope,
    bool useDefaultDialog = false,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Brightness brightness = Brightness.dark,
    GatewayHostKeysLoader? gatewayHostKeys,
    HostKeyResolver? hostKeyResolver,
  }) {
    final controller = ServerMaintenanceController.testing(
      scope: scope,
      gatewayHost: gatewayHost,
      isCurrent: () => current,
      verifyRuntime: (pid, requireFeature) async {
        if (holdVerify case final held?) {
          await held.future;
        }
        return runtimeVerified;
      },
      connect: (host, password, check) async {
        check();
        connectedPins.add(host.fingerprint);
        if (holdConnect case final held?) {
          await held.future;
          check();
        }
        if (connectError != null) {
          final err = connectError!;
          connectError = null;
          throw err;
        }
        return channel;
      },
      bytes: () async => _runnerBytes,
      digest: _runnerDigest,
    );
    return MaterialApp(
      locale: locale,
      theme: ThemeData(
        brightness: brightness,
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2F6BF5),
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ServerMaintenanceScreen(
        scope: scope,
        gatewayHost: gatewayHost,
        isCurrent: () => current,
        verifyRuntime: (_, _) async => runtimeVerified,
        controller: controller,
        gatewayHostKeys: gatewayHostKeys,
        hostKeyResolver: hostKeyResolver,
        promptLogin: useDefaultDialog
            ? null
            : (_) async {
                promptCalls++;
                return nextLogin;
              },
      ),
    );
  }

  Future<void> tapAndConfirm(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    final confirm = find.byKey(const Key('maintenance-confirm'));
    expect(confirm, findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }

  int countPrimaryButtons(WidgetTester tester) {
    return find.byType(FilledButton).evaluate().length;
  }

  testWidgets(
    'initial state shows Update your server, target host, Not checked yet, and exactly one primary Check CTA without Stage',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      expect(find.text('Update your server'), findsOneWidget);
      expect(find.textContaining(_targetHost), findsAtLeastNWidgets(1));
      expect(find.textContaining('Not checked yet'), findsAtLeastNWidgets(1));
      expect(find.text(l.maintenance_unknown), findsNothing);
      expect(find.byKey(const Key('maintenance-inspect')), findsOneWidget);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(countPrimaryButtons(tester), 1);
    },
  );

  testWidgets(
    'failed readiness check does not show generic uncertain or enable Stage; explains safe read-only failure',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      connectError = const SocketException('Connection refused');
      await tapAndConfirm(tester, const Key('maintenance-inspect'));

      expect(find.text(l.maintenance_unknown), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byKey(const Key('maintenance-inspect')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);
      // Explains connection failure and that nothing changed.
      expect(find.textContaining('Could not reach'), findsAtLeastNWidgets(1));
      expect(find.textContaining('No changes'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'hostile custom exception containing FAKE_PASSWORD never leaks into UI or copied diagnostic report',
    (tester) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      connectError = Exception(
        'hostile stderr FAKE_PASSWORD_LEAK_999 private_key=BEGIN_RSA',
      );
      await tapAndConfirm(tester, const Key('maintenance-inspect'));

      expect(find.textContaining('FAKE_PASSWORD_LEAK_999'), findsNothing);
      expect(find.textContaining('BEGIN_RSA'), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);

      final copyBtn = find.byKey(const Key('maintenance-copy-diagnostic'));
      expect(copyBtn, findsOneWidget);
      await tester.ensureVisible(copyBtn);
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();

      expect(copiedText, isNotNull);
      expect(copiedText, contains(_targetHost));
      expect(copiedText, contains('inspect'));
      expect(copiedText, isNot(contains('FAKE_PASSWORD_LEAK_999')));
      expect(copiedText, isNot(contains('BEGIN_RSA')));
      expect(copiedText, isNot(contains('synthetic-test-password')));
    },
  );

  testWidgets(
    'gateway host mismatch explains required host without granting SSH/ledger, and default SSH dialog prefills gatewayHost with blank password',
    (tester) async {
      const requiredFqdn = 'ares.example.internal';
      nextLogin = (
        host: _targetHost,
        port: 22,
        user: 'sam',
        pin: _validPin,
        password: 'synthetic-test-password',
      );
      await tester.pumpWidget(buildApp(gatewayHost: requiredFqdn));
      await tester.pumpAndSettle();

      await tapAndConfirm(tester, const Key('maintenance-inspect'));

      expect(channel.operations, isEmpty);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      expect(find.textContaining(requiredFqdn), findsAtLeastNWidgets(2));
      expect(find.textContaining('exact host'), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);

      // Verify default SshTerminalDialog prefills gatewayHost and never prefills password.
      await tester.pumpWidget(
        buildApp(gatewayHost: requiredFqdn, useDefaultDialog: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();

      expect(find.byType(SshTerminalDialog), findsOneWidget);
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields.length, 5);
      expect(fields[0].controller?.text, requiredFqdn);
      expect(fields[1].controller?.text, '22');
      expect(fields[4].controller?.text, isEmpty);
      expect(fields[4].obscureText, isTrue);
    },
  );

  testWidgets(
    'host key pin mismatch and auth failure show distinct safe messages',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      connectError = SSHHostkeyError('fingerprint rejected');
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.textContaining('fingerprint'), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);

      connectError = SSHAuthFailError('auth failed');
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.textContaining('sign-in'), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
    },
  );

  testWidgets(
    'busy readiness shows friendly reason and recheck CTA without offering Stage; available readiness acknowledges success and enables Stage',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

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

      expect(find.textContaining('busy'), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byKey(const Key('maintenance-inspect')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);

      // Now inspect passes with idle Voice available.
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'b' * 64,
        'voice_cooperation': 'available',
        'voice_eligible': true,
        'voice_running': true,
        'voice_idle': true,
        'root_idle': true,
        'readiness_reasons': <String>[],
      };
      await tapAndConfirm(tester, const Key('maintenance-inspect'));

      expect(find.textContaining('passed'), findsAtLeastNWidgets(1));
      expect(
        find.byKey(const Key('maintenance-voice-consent')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('maintenance-stage')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);
    },
  );

  testWidgets(
    'held connect, remote execute, and verifyRuntime futures display truthful phases and block repeated taps',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      holdConnect = Completer<void>();
      final holdExecute = Completer<void>();
      holdVerify = Completer<void>();
      addTearDown(() {
        if (holdConnect != null && !holdConnect!.isCompleted) {
          holdConnect!.complete();
        }
        if (!holdExecute.isCompleted) holdExecute.complete();
        if (holdVerify != null && !holdVerify!.isCompleted) {
          holdVerify!.complete();
        }
      });
      channel.holdExecute = holdExecute;
      channel.handler = (_, _) => {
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

      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Phase 1: Connecting over SSH
      expect(find.textContaining('Connecting'), findsAtLeastNWidgets(1));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byKey(const Key('maintenance-progress-bar')), findsOneWidget);
      expect(find.textContaining('Step 2 of 5'), findsOneWidget);
      // Primary button on the screen is disabled while busy
      final busyButtons = tester
          .widgetList<FilledButton>(
            find.descendant(
              of: find.byType(ServerMaintenanceScreen),
              matching: find.byType(FilledButton),
            ),
          )
          .where((b) => b.onPressed != null);
      expect(busyButtons, isEmpty);
      final callsBefore = promptCalls;
      // Attempt repeated tap while busy
      if (find.byKey(const Key('maintenance-inspect')).evaluate().isNotEmpty) {
        await tester.tap(
          find.byKey(const Key('maintenance-inspect')),
          warnIfMissed: false,
        );
        await tester.pump();
      }
      expect(promptCalls, callsBefore);

      // Phase 2: Waiting for server result
      holdConnect!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.textContaining('Waiting for server result'),
        findsAtLeastNWidgets(1),
      );

      // Phase 3: Verifying runtime
      channel.holdExecute!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Verifying'), findsAtLeastNWidgets(1));

      // Complete verification
      holdVerify!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('maintenance-progress-bar')), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsOneWidget);
    },
  );

  testWidgets(
    'pending mutation on route reopen blocks Stage, shows saved record + recheck needed, and asks receipt',
    (tester) async {
      final identity = jsonEncode([_targetHost, 22, 'sam', _validPin]);
      SharedPreferences.setMockInitialValues({
        _ledgerKey(_scope): jsonEncode({
          'identity': identity,
          'action': '11111111-1111-4111-8111-111111111111',
          'source': maintenanceSource,
          'payload': maintenancePayloadSha256,
          'base': maintenanceBase,
          'state': MaintenanceState.staged.name,
          'uncertain': false,
          'operation': MaintenanceOperation.stage.name,
        }),
      });

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byKey(const Key('maintenance-receipt')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);
      expect(find.textContaining('recheck'), findsAtLeastNWidgets(1));

      // Pending unknown must reappear as unknown, NEVER idle "Not checked yet".
      SharedPreferences.setMockInitialValues({
        _ledgerKey('${_scope}_u'): jsonEncode({
          'identity': identity,
          'action': '22222222-2222-4222-8222-222222222222',
          'source': maintenanceSource,
          'payload': maintenancePayloadSha256,
          'base': maintenanceBase,
          'state': MaintenanceState.unknown.name,
          'uncertain': true,
          'operation': MaintenanceOperation.apply.name,
        }),
      });
      await tester.pumpWidget(buildApp(scope: '${_scope}_u'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Not checked yet'), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byKey(const Key('maintenance-receipt')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);
    },
  );

  testWidgets(
    'guided flow enforces one primary CTA per state, applied->restart, Voice pause not Done until restore, verified success only after controller ready',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'd' * 64,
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
        _ => throw StateError('unexpected $op'),
      };

      // Inspect
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(countPrimaryButtons(tester), 1);

      // Consent Voice + Stage
      await tester.tap(find.byKey(const Key('maintenance-voice-consent')));
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.byKey(const Key('maintenance-apply')), findsOneWidget);
      expect(
        find.byKey(const Key('maintenance-restore-voice')),
        findsOneWidget,
      );

      // Apply -> appliedAwaitingActivation (restart required)
      await tapAndConfirm(tester, const Key('maintenance-apply'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.byKey(const Key('maintenance-activate')), findsOneWidget);
      expect(find.textContaining('offline'), findsAtLeastNWidgets(1));

      // Activate -> Core verified, Voice paused -> NOT Done!
      await tapAndConfirm(tester, const Key('maintenance-activate'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.text(l.ng_core_handoff_supported), findsNothing);
      expect(
        find.byKey(const Key('maintenance-restore-voice')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('maintenance-new-action')), findsNothing);

      // Restore Voice -> Ready (verified success)
      await tapAndConfirm(tester, const Key('maintenance-restore-voice'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.text(l.ng_core_handoff_supported), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-new-action')), findsOneWidget);
    },
  );

  testWidgets(
    'lost ACK during apply offers receipt read and never resends apply',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'e' * 64,
          'voice_cooperation': 'not_needed',
          'voice_eligible': false,
          'voice_running': false,
          'voice_idle': true,
          'root_idle': true,
          'readiness_reasons': <String>[],
        },
        MaintenanceOperation.stage => {'state': 'staged', 'pid': 12345},
        MaintenanceOperation.receipt => {
          'state': 'applied_awaiting_activation',
          'pid': 12345,
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tapAndConfirm(tester, const Key('maintenance-stage'));

      channel.executeError = const SocketException('Connection reset by peer');
      await tapAndConfirm(tester, const Key('maintenance-apply'));

      expect(find.byKey(const Key('maintenance-apply')), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
      expect(find.byKey(const Key('maintenance-receipt')), findsOneWidget);
      expect(countPrimaryButtons(tester), 1);

      await tapAndConfirm(tester, const Key('maintenance-receipt'));
      expect(
        channel.operations.where((o) => o == MaintenanceOperation.apply).length,
        1,
      );
      expect(channel.operations.last, MaintenanceOperation.receipt);
      expect(find.byKey(const Key('maintenance-activate')), findsOneWidget);
    },
  );

  testWidgets(
    'rollback via collapsed recovery restores previous server and never claims new update ready',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;

      channel.handler = (op, _) => switch (op) {
        MaintenanceOperation.inspect => {
          'state': 'inspected',
          'pid': 12345,
          'binding_digest': 'f' * 64,
          'voice_cooperation': 'not_needed',
          'voice_eligible': false,
          'voice_running': false,
          'voice_idle': true,
          'root_idle': true,
          'readiness_reasons': <String>[],
        },
        MaintenanceOperation.stage => {'state': 'staged', 'pid': 12345},
        MaintenanceOperation.apply => {
          'state': 'applied_awaiting_activation',
          'pid': 12345,
        },
        MaintenanceOperation.rollback => {
          'state': 'rolled_back_stopped',
          'pid': 12345,
        },
        MaintenanceOperation.activateRollback => {
          'state': 'rolled_back_running',
          'active_source': maintenanceBase,
          'pid': 12346,
        },
        _ => throw StateError('unexpected $op'),
      };

      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      await tapAndConfirm(tester, const Key('maintenance-stage'));
      await tapAndConfirm(tester, const Key('maintenance-apply'));

      // Rollback is collapsed under Technical details & recovery by default.
      final detailsToggle = find.byKey(const Key('maintenance-details-toggle'));
      expect(detailsToggle, findsOneWidget);
      await tester.ensureVisible(detailsToggle);
      await tester.tap(detailsToggle);
      await tester.pumpAndSettle();

      await tapAndConfirm(tester, const Key('maintenance-rollback'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.byKey(const Key('maintenance-restart-old')), findsOneWidget);

      await tapAndConfirm(tester, const Key('maintenance-restart-old'));
      expect(countPrimaryButtons(tester), 1);
      expect(find.text(l.ng_core_handoff_supported), findsNothing);
      expect(find.textContaining('previous'), findsAtLeastNWidgets(1));
      expect(find.byKey(const Key('maintenance-new-action')), findsOneWidget);
    },
  );

  testWidgets(
    'source A-B-A and dispose during held connection do not write or advance UI',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      holdConnect = Completer<void>();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      // Account switches away (B) during held connection
      current = false;
      holdConnect!.complete();
      await tester.pumpAndSettle();

      expect(channel.operations, isEmpty);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);

      // Unmount during held connection must not throw or execute
      current = true;
      await tester.pumpWidget(buildApp(scope: '${_scope}_dispose'));
      await tester.pumpAndSettle();
      holdConnect = Completer<void>();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pump();
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      holdConnect!.complete();
      await tester.pumpAndSettle();
      expect(channel.operations, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '360x640 narrow viewport with 2x text scale and RTL lays out without overflow and keeps primary CTA reachable with >=48px height',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        buildApp(locale: const Locale('ar'), textScale: 2.0),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final primaryFinder = find.byKey(const Key('maintenance-inspect'));
      await tester.scrollUntilVisible(
        primaryFinder,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(primaryFinder, findsOneWidget);
      final size = tester.getSize(primaryFinder);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    },
  );

  group('5.3.6 host key without a typed fingerprint', () {
    const presented = 'SHA256:qE7DINQygLvL65rC8Sg9X6JJCR6CfWr9J/+JuQGheCg';
    const other = 'SHA256:BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
    const blankPin = (
      host: _targetHost,
      port: 22,
      user: 'sam',
      pin: '',
      password: 'synthetic-test-password',
    );
    Map<String, dynamic> inspected(String _, String _) => {
      'state': 'inspected',
      'pid': 12345,
      'binding_digest': 'd' * 64,
      'voice_cooperation': 'not_needed',
      'voice_eligible': false,
      'voice_running': false,
      'voice_idle': true,
      'root_idle': true,
      'readiness_reasons': <String>[],
    };
    HostKeyResolver resolver({String? key = presented}) =>
        HostKeyResolver(probe: (_, _) async => key);

    testWidgets('gateway-reported key is pinned with no prompt', (
      tester,
    ) async {
      nextLogin = blankPin;
      channel.handler = (op, a) => inspected('', a);
      await tester.pumpWidget(
        buildApp(
          gatewayHostKeys: () async => {other, presented},
          hostKeyResolver: resolver(),
        ),
      );
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-trust-host-key')), findsNothing);
      expect(connectedPins, [presented]);
      expect(channel.operations, [MaintenanceOperation.inspect]);
    });

    testWidgets('key the gateway does not report stops before signing in', (
      tester,
    ) async {
      nextLogin = blankPin;
      channel.handler = (op, a) => inspected('', a);
      await tester.pumpWidget(
        buildApp(
          gatewayHostKeys: () async => {other},
          hostKeyResolver: resolver(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;
      expect(
        find.text(l.maintenance_ux_err_host_key_gateway_body),
        findsOneWidget,
      );
      expect(connectedPins, isEmpty);
      expect(channel.operations, isEmpty);
    });

    testWidgets('first connection asks once, then remembers the key', (
      tester,
    ) async {
      nextLogin = blankPin;
      channel.handler = (op, a) => inspected('', a);
      await tester.pumpWidget(buildApp(hostKeyResolver: resolver()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('maintenance-trust-host-key')),
        findsOneWidget,
      );
      expect(find.text(presented), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('maintenance-trust-host-key-accept')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-confirm')));
      await tester.pumpAndSettle();
      expect(connectedPins, [presented]);
      expect(await const SshHostPinStore().read(_targetHost, 22), presented);

      // Second check: remembered, no prompt.
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(find.byKey(const Key('maintenance-trust-host-key')), findsNothing);
      expect(connectedPins, [presented, presented]);
    });

    testWidgets('declining the first-connection prompt changes nothing', (
      tester,
    ) async {
      nextLogin = blankPin;
      await tester.pumpWidget(buildApp(hostKeyResolver: resolver()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('maintenance-confirm')), findsNothing);
      expect(connectedPins, isEmpty);
      expect(await const SshHostPinStore().read(_targetHost, 22), isNull);
    });

    testWidgets('a key that changed since approval stops with a warning', (
      tester,
    ) async {
      await const SshHostPinStore().remember(_targetHost, 22, other);
      nextLogin = blankPin;
      await tester.pumpWidget(buildApp(hostKeyResolver: resolver()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maintenance-inspect')));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;
      expect(
        find.text(l.maintenance_ux_err_host_key_changed_body),
        findsOneWidget,
      );
      expect(find.byKey(const Key('maintenance-trust-host-key')), findsNothing);
      expect(connectedPins, isEmpty);
    });

    testWidgets('a typed fingerprint is used as-is without probing', (
      tester,
    ) async {
      var probed = false;
      channel.handler = (op, a) => inspected('', a);
      await tester.pumpWidget(
        buildApp(
          hostKeyResolver: HostKeyResolver(
            probe: (_, _) async {
              probed = true;
              return presented;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      expect(probed, isFalse);
      expect(connectedPins, [_validPin]);
    });
  });

  testWidgets(
    'busy-only readiness (root busy, work unknown) shows a wait, not unsupported',
    (tester) async {
      channel.handler = (_, _) => {
        'state': 'inspected',
        'pid': 12345,
        'binding_digest': 'e' * 64,
        'voice_cooperation': 'unsupported',
        'voice_eligible': false,
        'voice_running': false,
        'voice_idle': true,
        'root_idle': false,
        'readiness_reasons': ['root_active_work_unknown', 'root_busy'],
      };
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await tapAndConfirm(tester, const Key('maintenance-inspect'));
      final l = AppLocalizations.of(
        tester.element(find.byType(ServerMaintenanceScreen)),
      )!;
      expect(find.text(l.maintenance_ux_badge_busy), findsAtLeastNWidgets(1));
      expect(find.text(l.maintenance_ux_state_busy_body), findsOneWidget);
      expect(find.text(l.maintenance_ux_state_unsupported_body), findsNothing);
      expect(find.text(l.maintenance_ux_reason_generic), findsNothing);
      expect(find.byKey(const Key('maintenance-stage')), findsNothing);
    },
  );

  testWidgets('screen explains what the update does and the step at hand', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(
      tester.element(find.byType(ServerMaintenanceScreen)),
    )!;
    expect(find.text(l.maintenance_ux_how_it_works), findsOneWidget);
    expect(
      find.text(
        '1. ${l.maintenance_ux_step_check}: ${l.maintenance_ux_step_check_desc}',
      ),
      findsOneWidget,
    );
  });
}
