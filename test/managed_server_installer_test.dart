import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/managed_server_installer_screen.dart';
import 'package:hermes_android/core/services/managed_server_installer.dart';
import 'package:hermes_android/core/services/managed_server_release.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Channel implements ManagedServerChannel {
  final calls = <(String, String)>[];
  bool closed = false;
  bool loseReply = false;
  @override
  Future<String> execute(
    String operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    check();
    calls.add((operation, action));
    if (loseReply) throw StateError('lost');
    return jsonEncode({
      'schema': 1,
      'action': action,
      'release': managedServerRelease,
      'state': operation == 'start' ? 'ready_loopback' : 'staged',
      'runtime_describe': true,
      'chat_bridge_describe': true,
      'sharing_enabled': false,
    });
  }

  @override
  void close() {
    closed = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final host = ManagedServerHost(
    '127.0.0.1',
    2222,
    'test',
    'SHA256:${'A' * 43}',
  );
  final bytes = utf8.encode('test-only-runner');
  late Channel channel;
  late bool current;
  ManagedServerInstaller installer({
    Future<List<int>> Function()? download,
    ManagedServerConnect? connect,
  }) => ManagedServerInstaller.testing(
    scope: 'original-connection',
    isCurrent: () => current,
    expectedDigest: sha256.convert(bytes).toString(),
    download: download ?? () async => bytes,
    connect:
        connect ??
        (host, password, check) async {
          check();
          return channel;
        },
  );
  Future<ManagedServerReceipt> run(
    ManagedServerInstaller service, {
    String operation = 'stage',
    bool consent = true,
    ManagedServerHost? target,
  }) => service.run(
    host: target ?? host,
    password: 'synthetic-test-only',
    consent: consent,
    operation: operation,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    channel = Channel();
    current = true;
  });

  test('no consent means no download or physical command', () async {
    var downloads = 0;
    final service = installer(
      download: () async {
        downloads++;
        return bytes;
      },
    );
    await expectLater(run(service, consent: false), throwsStateError);
    expect(downloads, 0);
    expect(channel.calls, isEmpty);
  });
  test('invalid SSH identity is rejected before admission', () async {
    expect(
      () =>
          ManagedServerHost('host;id', 22, 'test', host.fingerprint).validate(),
      throwsFormatException,
    );
    expect(
      () => ManagedServerHost(
        'localhost',
        22,
        'root\ncommand',
        host.fingerprint,
      ).validate(),
      throwsFormatException,
    );
    expect(
      () => ManagedServerHost('localhost', 22, 'test', 'unknown').validate(),
      throwsFormatException,
    );
    expect(channel.calls, isEmpty);
  });
  test('wrong digest never opens SSH', () async {
    var connections = 0;
    final service = installer(
      download: () async => [0],
      connect: (host, password, check) async {
        connections++;
        return channel;
      },
    );
    expect((await run(service)).state, ManagedServerState.unknown);
    expect(connections, 0);
  });
  test(
    'dispose while download awaits cannot revive remote admission',
    () async {
      final pending = Completer<List<int>>();
      final service = installer(download: () => pending.future);
      final result = run(service);
      await Future<void>.delayed(Duration.zero);
      service.close();
      pending.complete(bytes);
      expect((await result).state, ManagedServerState.unknown);
      expect(channel.calls, isEmpty);
    },
  );
  test('account switch after connect closes channel without writing', () async {
    final service = installer(
      connect: (host, password, check) async {
        current = false;
        return channel;
      },
    );
    expect((await run(service)).state, ManagedServerState.unknown);
    expect(channel.closed, isTrue);
    expect(channel.calls, isEmpty);
  });
  test(
    'lost reply survives controller replacement and only permits exact receipt read',
    () async {
      channel.loseReply = true;
      final first = await run(installer());
      expect(first.state, ManagedServerState.unknown);
      final service = installer();
      await expectLater(run(service), throwsStateError);
      expect(channel.calls, hasLength(1));
      channel.loseReply = false;
      final readback = await run(service, operation: 'receipt');
      expect(readback.action, first.action);
      expect(channel.calls.last, ('receipt', first.action));
    },
  );
  test('changed target cannot read or redirect an earlier action', () async {
    await run(installer());
    final other = ManagedServerHost(
      'other.invalid',
      host.port,
      host.user,
      host.fingerprint,
    );
    await expectLater(
      run(installer(), operation: 'receipt', target: other),
      throwsStateError,
    );
    expect(channel.calls, hasLength(1));
  });
  test(
    'stage does not start; activation needs new consent and fresh action',
    () async {
      final service = installer();
      final staged = await run(service);
      expect(staged.state, ManagedServerState.staged);
      expect(channel.calls.single.$1, 'stage');
      await expectLater(
        run(service, operation: 'start', consent: false),
        throwsStateError,
      );
      expect(channel.calls, hasLength(1));
      final started = await run(service, operation: 'start');
      expect(started.state, ManagedServerState.readyLoopback);
      expect(started.action, isNot(staged.action));
      await expectLater(run(service, operation: 'start'), throwsStateError);
    },
  );
  test('exit0 and download receipt cannot masquerade as native readiness', () {
    final text = jsonEncode({
      'schema': 1,
      'action': 'test',
      'release': managedServerRelease,
      'state': 'ready_loopback',
    });
    expect(
      ManagedServerReceipt.parse(text, 'test').state,
      ManagedServerState.readbackFailed,
    );
    expect(
      () => ManagedServerReceipt.parse(text, 'other'),
      throwsFormatException,
    );
  });
  testWidgets('opening installer has no automatic action or activation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ManagedServerInstallerScreen(
          scope: 'test',
          isCurrent: () => true,
        ),
      ),
    );
    expect(find.byKey(const Key('managed-server-install')), findsOneWidget);
    final start = tester.widget<OutlinedButton>(
      find.byKey(const Key('managed-server-start')),
    );
    expect(start.onPressed, isNull);
    expect(find.textContaining('No provider credentials'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
