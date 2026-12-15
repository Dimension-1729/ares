import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/model_booster_installer.dart';
import 'package:hermes_android/core/services/model_booster_runner.dart';
import 'package:hermes_android/core/workspace/ssh_terminal_dialog.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/model_booster_install_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pin = 'SHA256:qE7DINQygLvL65rC8Sg9X6JJCR6CfWr9J/+JuQGheCg';
const _host = ManagedServerHost('gateway.example', 22, 'me', _pin);

Map<String, dynamic> status({
  bool installed = false,
  String? sha,
  String mode = 'observe',
  int rules = 0,
}) => {
  'hermes_found': true,
  'installed': installed,
  'installed_version': installed ? modelBoosterPluginVersion : null,
  'installed_sha256': installed ? (sha ?? modelBoosterBundleSha256) : null,
  'managed': installed ? true : null,
  'enabled': installed,
  'scheduler': installed ? 'loaded' : 'missing',
  'mode': mode,
  'paused': false,
  'rules': rules,
  'main_model': 'claude/fable',
  'boosting': null,
  'last_decision': 'none',
  'last_error': false,
};

/// Answers like booster-runner.py: echoes the action and operation it got.
class FakeChannel implements BoosterChannel {
  FakeChannel(this.answer);
  final Map<String, dynamic> Function(BoosterOperation op) answer;
  final calls = <(BoosterOperation, String, List<int>)>[];
  bool closed = false;

  @override
  Future<String> execute(
    BoosterOperation operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    calls.add((operation, action, runner));
    return jsonEncode({
      'schema': 1,
      'version': modelBoosterPluginVersion,
      'bundle_sha256': modelBoosterBundleSha256,
      'operation': operation.name,
      'action': action,
      ...answer(operation),
    });
  }

  @override
  void close() => closed = true;
}

void main() {
  group('pins', () {
    test('the compiled runner matches its pin and carries the bundle pin', () {
      expect(
        sha256.convert(utf8.encode(modelBoosterRunnerPython)).toString(),
        modelBoosterRunnerSha256,
      );
      expect(
        modelBoosterRunnerPython,
        contains('BUNDLE_SHA256 = "$modelBoosterBundleSha256"'),
      );
      expect(
        modelBoosterRunnerPython,
        contains('VERSION = "$modelBoosterPluginVersion"'),
      );
    });
  });

  group('installer', () {
    test('sends the exact pinned runner with a v4 action and parses', () async {
      final channel = FakeChannel(
        (_) => {'state': 'done', 'status': status(installed: true)},
      );
      final installer = ModelBoosterInstaller(
        isCurrent: () => true,
        connect: (_, _, _) async => channel,
      );
      final r = await installer.run(BoosterOperation.install, _host, 'pw');
      expect(r.state, BoosterReceiptState.done);
      expect(r.status!.installed && r.status!.current, isTrue);
      final (op, action, bytes) = channel.calls.single;
      expect(op, BoosterOperation.install);
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-').hasMatch(action),
        isTrue,
      );
      expect(utf8.decode(bytes), modelBoosterRunnerPython);
      expect(channel.closed, isTrue);
    });

    test('a runner that does not match the pin never connects', () async {
      var connected = false;
      final installer = ModelBoosterInstaller(
        isCurrent: () => true,
        runner: '${modelBoosterRunnerPython}print("extra")\n',
        connect: (_, _, _) async {
          connected = true;
          return FakeChannel((_) => {});
        },
      );
      await expectLater(
        installer.run(BoosterOperation.install, _host, 'pw'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'digest_mismatch',
          ),
        ),
      );
      expect(connected, isFalse);
    });

    test('invalid SSH details never connect', () async {
      var connected = false;
      final installer = ModelBoosterInstaller(
        isCurrent: () => true,
        connect: (_, _, _) async {
          connected = true;
          return FakeChannel((_) => {});
        },
      );
      for (final host in const [
        ManagedServerHost('gateway.example', 22, 'me', 'ED25519 abc'),
        ManagedServerHost('gateway.example; rm', 22, 'me', _pin),
        ManagedServerHost('gateway.example', 0, 'me', _pin),
      ]) {
        await expectLater(
          installer.run(BoosterOperation.inspect, host, 'pw'),
          throwsA(isA<FormatException>()),
        );
      }
      expect(connected, isFalse);
    });

    test('a page that went away stops the run', () async {
      var current = true;
      final installer = ModelBoosterInstaller(
        isCurrent: () => current,
        connect: (_, _, check) async {
          current = false;
          return FakeChannel((_) => {'state': 'done', 'status': status()});
        },
      );
      await expectLater(
        installer.run(BoosterOperation.install, _host, 'pw'),
        throwsStateError,
      );
    });
  });

  group('receipts', () {
    const action = '7d3f1b2a-1c2d-4e5f-8a9b-0c1d2e3f4a5b';
    String receipt(Map<String, dynamic> over) => jsonEncode({
      'schema': 1,
      'version': modelBoosterPluginVersion,
      'bundle_sha256': modelBoosterBundleSha256,
      'operation': 'install',
      'action': action,
      'state': 'done',
      'status': status(installed: true),
      ...over,
    });

    test('anything not answering exactly this request is refused', () {
      for (final over in <Map<String, dynamic>>[
        {'action': '00000000-0000-4000-8000-000000000000'},
        {'operation': 'uninstall'},
        {'bundle_sha256': '0' * 64},
        {'version': '9.9.9'},
        {'schema': 2},
        {'state': 'inspected'}, // only an inspect may answer "inspected"
        {'state': 'mystery'},
      ]) {
        expect(
          () => BoosterReceipt.parse(
            receipt(over),
            action,
            BoosterOperation.install,
          ),
          throwsFormatException,
          reason: '$over',
        );
      }
      expect(
        () => BoosterReceipt.parse('nope', action, BoosterOperation.install),
        throwsFormatException,
      );
    });

    test('reasons are codes only, and an older install is not current', () {
      final r = BoosterReceipt.parse(
        receipt({
          'state': 'refused',
          'reason': 'Traceback: /home/x/secret.py',
          'status': status(installed: true, sha: '1' * 64),
        }),
        action,
        BoosterOperation.install,
      );
      expect(r.state, BoosterReceiptState.refused);
      expect(r.reason, isNull);
      expect(r.status!.installed, isTrue);
      expect(r.status!.current, isFalse);
    });
  });

  group('page', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      NextGenLook.instance
        ..themeMode = ThemeMode.dark
        ..accent = NgAccent.blue;
    });

    Future<FakeChannel> open(
      WidgetTester tester,
      Map<String, dynamic> Function(BoosterOperation op) answer, {
      Size size = const Size(800, 1400),
      double scale = 1,
      Locale locale = const Locale('en'),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final channel = FakeChannel(answer);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: NgLocalizationScope(child: child!),
          ),
          home: NgModelBoosterInstallPage(
            gatewayHost: 'gateway.example',
            isCurrent: () => true,
            installer: ModelBoosterInstaller(
              isCurrent: () => true,
              connect: (_, _, _) async => channel,
            ),
            // A typed fingerprint skips the host-key probe.
            promptLogin: (_) async => (
              host: 'gateway.example',
              port: 22,
              user: 'me',
              pin: _pin,
              password: 'pw',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return channel;
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('check, install, then switch on with confirmation', (
      tester,
    ) async {
      var installed = false;
      var mode = 'observe';
      final channel = await open(tester, (op) {
        switch (op) {
          case BoosterOperation.install:
            installed = true;
          case BoosterOperation.activate:
            mode = 'active';
          default:
        }
        return {
          'state': op == BoosterOperation.inspect ? 'inspected' : 'done',
          'status': status(installed: installed, mode: mode),
        };
      });
      expect(
        find.text(
          'Not checked yet. Check connects over SSH and changes nothing.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('booster-host-activate')), findsNothing);

      await tap(tester, 'booster-host-check');
      expect(find.text('Not installed'), findsOneWidget);
      expect(find.text('Install'), findsOneWidget);

      await tap(tester, 'booster-host-install');
      expect(
        find.text('Installed: $modelBoosterPluginVersion'),
        findsOneWidget,
      );
      expect(find.text('Schedule: runs every 5 minutes'), findsOneWidget);
      expect(find.text('Mode: Observe only'), findsOneWidget);
      expect(find.text('No allowances watched'), findsOneWidget);
      expect(find.text('Done.'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);

      // Declining the confirmation sends nothing.
      await tap(tester, 'booster-host-activate');
      expect(find.text('Switch the booster on?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(channel.calls, hasLength(2));

      await tap(tester, 'booster-host-activate');
      await tap(tester, 'booster-host-confirm');
      expect(channel.calls.last.$1, BoosterOperation.activate);
      expect(find.text('Mode: Active'), findsOneWidget);
      expect(find.byKey(const ValueKey('booster-host-observe')), findsOne);
    });

    testWidgets('a refusal is explained without host detail', (tester) async {
      await open(
        tester,
        (_) => {
          'state': 'refused',
          'reason': 'busy',
          'status': status(installed: true),
        },
      );
      await tap(tester, 'booster-host-install');
      expect(
        find.text(
          'Another booster change is running on the server. Try again in a moment.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an older install offers the update', (tester) async {
      await open(
        tester,
        (_) => {
          'state': 'inspected',
          'status': status(installed: true, sha: '1' * 64, rules: 7),
        },
      );
      await tap(tester, 'booster-host-check');
      expect(
        find.text('An update is available ($modelBoosterPluginVersion).'),
        findsOneWidget,
      );
      expect(find.text('Watching 7 allowances'), findsOneWidget);
    });

    testWidgets('remove asks first', (tester) async {
      final channel = await open(
        tester,
        (op) => {
          'state': op == BoosterOperation.inspect ? 'inspected' : 'done',
          'status': status(installed: op != BoosterOperation.uninstall),
        },
      );
      await tap(tester, 'booster-host-check');
      await tap(tester, 'booster-host-remove');
      expect(find.text('Remove the quota booster?'), findsOneWidget);
      await tap(tester, 'booster-host-confirm');
      expect(channel.calls.last.$1, BoosterOperation.uninstall);
      expect(find.text('Not installed'), findsOneWidget);
    });

    for (final locale in const [Locale('de'), Locale('ar'), Locale('ru')]) {
      testWidgets('fits a narrow phone at large text in $locale', (
        tester,
      ) async {
        await open(
          tester,
          (_) => {
            'state': 'inspected',
            'status': status(installed: true, sha: '1' * 64, rules: 3),
          },
          size: const Size(320, 640),
          scale: 2,
          locale: locale,
        );
        final list = find.byType(Scrollable).first;
        Future<void> reveal(String key) async {
          await tester.scrollUntilVisible(
            find.byKey(ValueKey(key)),
            150,
            scrollable: list,
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$locale $key');
        }

        await reveal('booster-host-check');
        await tap(tester, 'booster-host-check');
        for (final key in [
          'booster-host-installed',
          'booster-host-mode',
          'booster-host-install',
          'booster-host-activate',
          'booster-host-remove',
        ]) {
          await reveal(key);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // Keep the SshLogin record shape honest for the fake prompt above.
  test('SshLogin record has the fields the page reads', () {
    const SshLogin login = (
      host: 'h',
      port: 22,
      user: 'u',
      pin: _pin,
      password: 'p',
    );
    expect(login.pin, _pin);
  });
}
