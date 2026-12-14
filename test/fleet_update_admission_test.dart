import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/fleet_ssh.dart';
import 'package:hermes_android/core/services/gateway_fleet.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard_origin_test.dart' show MemoryCredentials;
import 'support/fleet_fixture.dart';
import 'support/mtls_fixture.dart';
import 'support/parallel_workspace_fixture.dart';

Future<void> _until(bool Function() predicate) async {
  final w = Stopwatch()..start();
  while (!predicate() && w.elapsed < const Duration(seconds: 5)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(predicate(), true);
}

final class _PlainIO extends IOOverrides {}

/// Real file I/O; only the timing after the first create/open is stretched,
/// as a slow disk or a second window would.
class _SlowPin implements File {
  _SlowPin(String path, this.gate, this.opened)
    : _f = _PlainIO().createFile(path);
  final File _f;
  final Future<void> gate;
  final Completer<void> opened;
  @override
  String get path => _f.path;
  @override
  Uri get uri => _f.uri;
  @override
  File get absolute => _f.absolute;
  @override
  Future<bool> exists() => _f.exists();
  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    final r = await _f.create(recursive: recursive, exclusive: exclusive);
    await gate;
    return r;
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    final r = await _f.open(mode: mode);
    if (!opened.isCompleted) opened.complete();
    await gate;
    return r;
  }

  @override
  Future<int> length() => _f.length();
  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      _f.readAsString(encoding: encoding);
  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) =>
      _f.writeAsString(contents, mode: mode, encoding: encoding, flush: flush);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

/// Real file + real RandomAccessFile wrapper that simulates Windows mandatory
/// byte-range lock contention immediately after the enrollment handle closes.
/// Any post-unlock descriptor read during `enroll` fails with OS error 33.
class _LockVerificationProbe {
  bool lockHeld = false;
  bool wrote = false;
  bool verifiedUnderLock = false;
  bool closed = false;
  int postUnlockReads = 0;

  void reset() {
    lockHeld = false;
    wrote = false;
    verifiedUnderLock = false;
    closed = false;
    postUnlockReads = 0;
  }
}

class _ProbedRaf implements RandomAccessFile {
  _ProbedRaf(this._raf, this._probe);
  final RandomAccessFile _raf;
  final _LockVerificationProbe _probe;

  @override
  String get path => _raf.path;

  @override
  Future<RandomAccessFile> lock([
    FileLock mode = FileLock.exclusive,
    int start = 0,
    int end = -1,
  ]) async {
    await _raf.lock(mode, start, end);
    _probe.lockHeld = true;
    return this;
  }

  @override
  Future<RandomAccessFile> unlock([int start = 0, int end = -1]) async {
    await _raf.unlock(start, end);
    _probe.lockHeld = false;
    return this;
  }

  @override
  Future<int> length() => _raf.length();

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await _raf.setPosition(position);
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    final bytes = await _raf.read(count);
    if (_probe.lockHeld && bytes.isNotEmpty) {
      _probe.verifiedUnderLock = true;
    }
    return bytes;
  }

  @override
  Future<int> readInto(List<int> buffer, [int start = 0, int? end]) async {
    final n = await _raf.readInto(buffer, start, end);
    if (_probe.lockHeld && n > 0) {
      _probe.verifiedUnderLock = true;
    }
    return n;
  }

  @override
  Future<RandomAccessFile> writeString(
    String string, {
    Encoding encoding = utf8,
  }) async {
    await _raf.writeString(string, encoding: encoding);
    _probe.wrote = true;
    return this;
  }

  @override
  Future<RandomAccessFile> flush() async {
    await _raf.flush();
    return this;
  }

  @override
  Future<void> close() async {
    await _raf.close();
    _probe.lockHeld = false;
    _probe.closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _ProbedPinFile implements File {
  _ProbedPinFile(String path, this._probe) : _f = _PlainIO().createFile(path);
  final File _f;
  final _LockVerificationProbe _probe;

  bool get _isPin => _f.path.endsWith('host.pin');

  Never _throwMandatoryLock() => throw FileSystemException(
    'readInto failed',
    _f.path,
    const OSError(
      'The process cannot access the file because another process has locked a portion of the file',
      33,
    ),
  );

  @override
  String get path => _f.path;
  @override
  Uri get uri => _f.uri;
  @override
  File get absolute => _f.absolute;
  @override
  Future<bool> exists() => _f.exists();
  @override
  Future<int> length() => _f.length();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    if (_isPin && _probe.closed) {
      _probe.postUnlockReads++;
      _throwMandatoryLock();
    }
    final raf = await _f.open(mode: mode);
    return _isPin ? _ProbedRaf(raf, _probe) : raf;
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) {
    if (_isPin && _probe.closed) {
      _probe.postUnlockReads++;
      _throwMandatoryLock();
    }
    return _f.readAsString(encoding: encoding);
  }

  @override
  Future<Uint8List> readAsBytes() {
    if (_isPin && _probe.closed) {
      _probe.postUnlockReads++;
      _throwMandatoryLock();
    }
    return _f.readAsBytes();
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

int _updatePosts(FleetFixture f) => f.requests
    .where((r) => r.method == 'POST' && r.uri.path == '/api/hermes/update')
    .length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting();
  });

  test(
    'a chat that starts while eligibility is rechecked holds the update POST',
    () => withPlatformTrust(() async {
      final manager = ConnectionManager(
        await SharedPreferences.getInstance(),
        credentialStore: MemoryCredentials(),
        nativePushSupported: false,
      );
      final fleet = GatewayFleet(manager);
      final a = await FleetFixture.start('A');
      try {
        final c = a.connection;
        final saved = await manager.saveSingleLoginConnection(
          url: GatewayUrl.parse(c.desktopGatewayUrl!),
          signInMethod: 'password',
          username: 'test',
          password: c.dashboardPassword,
          profile: 'work',
          fleetKind: 'direct',
        );
        final h = await fleet.attach(saved.id);
        await _until(() => h.target != null);
        h.attachProfile('studio', h.target!);
        final s = h.attachedProfiles.single;
        await _until(() => s.target != null);
        final row = s.sessions.single;
        final chat = await s.openSession(row, s.target!);
        await _until(() => chat.runtimeId != null);
        final update = (await fleet.checkUpdates()).single;
        expect(update.canStart, true);
        final release = a.holdCheck = Completer<void>();
        final started = update.start();
        try {
          await a.enteredCheck.future.timeout(const Duration(seconds: 4));
          expect(await s.send(row, chat, 'fixture-only', s.target!), true);
          expect(h.busyInstallation, true);
        } finally {
          release.complete();
        }
        await started;
        expect(_updatePosts(a), 0);
        expect(update.state, 'Skipped: a chat on this installation is running');
        expect(update.hasReceipt, false);
      } finally {
        fleet.dispose();
        await a.close();
      }
    }),
  );

  test(
    'a busy chat through another saved address for the same installation blocks the update',
    () => withPlatformTrust(() async {
      final manager = ConnectionManager(
        await SharedPreferences.getInstance(),
        credentialStore: MemoryCredentials(),
        nativePushSupported: false,
      );
      final fleet = GatewayFleet(manager);
      final a = await FleetFixture.start('A');
      try {
        Future<FleetHost> direct(String host, String profile) async {
          final saved = await manager.saveSingleLoginConnection(
            url: GatewayUrl.parse('http://$host:${a.server.port}'),
            signInMethod: 'password',
            username: 'test',
            password: 'fixture-A',
            profile: profile,
            fleetKind: 'direct',
          );
          return fleet.attach(saved.id);
        }

        final idle = await direct('127.0.0.1', 'work');
        final busy = await direct('localhost', 'studio');
        expect(idle.gateway.connection.id, isNot(busy.gateway.connection.id));
        await _until(() => idle.target != null && busy.target != null);
        expect(idle.installId, isNotNull);
        expect(busy.installId, idle.installId);
        final row = busy.sessions.single;
        final chat = await busy.openSession(row, busy.target!);
        await _until(() => chat.runtimeId != null);
        expect(await busy.send(row, chat, 'fixture-only', busy.target!), true);
        expect(busy.busyInstallation, true);
        expect(idle.busyInstallation, false);
        final plan = await fleet.checkUpdates();
        expect(plan.where((r) => r.canStart), isEmpty);
        for (final r in plan) {
          await r.start();
        }
        expect(_updatePosts(a), 0);
      } finally {
        fleet.dispose();
        await a.close();
      }
    }),
  );

  Future<(GatewayFleet, FleetFixture, FleetHost)> directHost() async {
    final manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: MemoryCredentials(),
      nativePushSupported: false,
    );
    final fleet = GatewayFleet(manager);
    final a = await FleetFixture.start('A');
    final c = a.connection;
    final saved = await manager.saveSingleLoginConnection(
      url: GatewayUrl.parse(c.desktopGatewayUrl!),
      signInMethod: 'password',
      username: 'test',
      password: c.dashboardPassword,
      profile: 'work',
      fleetKind: 'direct',
    );
    final h = await fleet.attach(saved.id);
    await _until(() => h.target != null);
    return (fleet, a, h);
  }

  for (final (outcome, shown) in const [
    ('success', 'Updated'),
    ('partial', 'Partially updated'),
    ('failed', 'Update failed'),
    ('refused', 'Update refused'),
  ]) {
    test(
      'a $outcome receipt releases the installation for a later update',
      () => withPlatformTrust(() async {
        final (fleet, a, _) = await directHost();
        try {
          a.receiptOutcome = outcome;
          final first = (await fleet.checkUpdates()).single;
          expect(first.canStart, true);
          await first.start();
          expect(_updatePosts(a), 1);
          expect(first.state, 'Awaiting matching receipt');

          // Still pending: the reservation holds and nothing is resent.
          final pending = (await fleet.checkUpdates()).single;
          expect(pending, same(first));
          expect(pending.canStart, false);
          await pending.start();
          expect(_updatePosts(a), 1);

          // The matching receipt settles the request; this check shows it.
          a.receipt = '1' * 32;
          final settled = (await fleet.checkUpdates()).single;
          expect(settled, same(first));
          expect(settled.state, shown);
          expect(settled.canStart, false);

          // The next check offers a fresh row that can be sent again.
          final again = (await fleet.checkUpdates()).single;
          expect(again, isNot(same(first)));
          expect(again.canStart, true);
          await again.start();
          expect(_updatePosts(a), 2);
          // The handed-off settled row can never send on its own.
          await first.start();
          expect(_updatePosts(a), 2);
        } finally {
          fleet.dispose();
          await a.close();
        }
      }),
    );
  }

  test(
    'an unrecognised receipt outcome keeps the reservation and never resends',
    () => withPlatformTrust(() async {
      final (fleet, a, _) = await directHost();
      try {
        a.receiptOutcome = 'interrupted';
        final first = (await fleet.checkUpdates()).single;
        await first.start();
        a.receipt = '1' * 32;
        final row = (await fleet.checkUpdates()).single;
        expect(row, same(first));
        expect(row.state, 'Not confirmed');
        final later = (await fleet.checkUpdates()).single;
        expect(later, same(first));
        expect(later.canStart, false);
        await later.start();
        expect(_updatePosts(a), 1);
      } finally {
        fleet.dispose();
        await a.close();
      }
    }),
  );

  testWidgets('NextGen primary startup does not replace last-used routing', (
    t,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final manager = ConnectionManager(
      prefs,
      credentialStore: MemoryCredentials(),
      nativePushSupported: false,
    );
    final c = ParallelFixture(dashboard: true);
    final a = c.connection;
    final b = SavedConnection(
      id: 'last-used-B',
      label: 'B',
      host: '127.0.0.1',
      port: 2,
      apiKey: '',
    );
    await manager.importConnections([a, b], replaceExisting: true);
    await prefs.setString(
      'ares.fleet.primary.v1',
      sha256.convert(utf8.encode(jsonEncode(a.toMap()))).toString(),
    );
    await NextGenPreferences.setCurrentConnectionId(prefs, b.id);
    String? selectedId;
    await t.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NextGenHome(
          connManager: manager,
          testGatewayFactory: (picked) {
            selectedId = picked.id;
            return ParallelFixtureGateway(c);
          },
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    final last = NextGenPreferences.currentConnectionId(prefs);
    await t.pumpWidget(const SizedBox.shrink());
    expect(selectedId, a.id);
    expect(last, b.id);
  });

  test(
    'an interrupted, empty host-key pin can be completed but never replaced',
    () async {
      final work = await Directory.systemTemp.createTemp('fleet-pin-');
      try {
        String sshKeygenExecutable() {
          if (!Platform.isWindows) {
            if (File('/usr/bin/ssh-keygen').existsSync()) {
              return '/usr/bin/ssh-keygen';
            }
            return 'ssh-keygen';
          }
          final sep = Platform.pathSeparator;
          final systemRoot =
              Platform.environment['SystemRoot'] ?? r'C:\Windows';
          for (final candidate in [
            '$systemRoot${sep}System32${sep}OpenSSH${sep}ssh-keygen.exe',
            r'C:\dev\git\usr\bin\ssh-keygen.exe',
          ]) {
            if (File(candidate).existsSync()) return candidate;
          }
          final pathEnv = Platform.environment['PATH'] ?? '';
          for (final entry in pathEnv.split(';')) {
            if (entry.isEmpty) continue;
            final candidate = '$entry${sep}ssh-keygen.exe';
            if (File(candidate).existsSync()) return candidate;
          }
          return 'ssh-keygen';
        }

        final sshKeygen = sshKeygenExecutable();
        Future<SshPublicKey> key(String name) async {
          final path = File.fromUri(work.uri.resolve(name)).path;
          final gen = await Process.run(sshKeygen, [
            '-q',
            '-t',
            'ed25519',
            '-N',
            '',
            '-f',
            path,
          ]);
          expect(gen.exitCode, 0);
          final pub = (await File(
            '$path.pub',
          ).readAsString()).trim().split(' ');
          return SshPublicKey.parse('${pub[0]} ${pub[1]}');
        }

        final first = await key('k1'), second = await key('k2');
        final ssh = FleetSsh(Directory.fromUri(work.uri.resolve('pins/')));
        final d = SshDestination('127.0.0.1', 2222, 'fixture');
        // Simulate a crash between exclusive creation and the write.
        await ssh.enroll(d, first);
        final pin = Directory.fromUri(
          work.uri.resolve('pins/'),
        ).listSync(recursive: true).whereType<File>().single;
        await pin.writeAsString('');
        expect(await ssh.enrolled(d), isNull);
        await ssh.enroll(d, second);
        expect((await ssh.enrolled(d))?.encoded, second.encoded);
        await expectLater(
          ssh.enroll(d, first),
          throwsA(
            isA<FleetSshException>().having(
              (e) => e.reason,
              'reason',
              FleetSshFailure.differentKeyPinned,
            ),
          ),
        );
        expect((await ssh.enrolled(d))?.encoded, second.encoded);

        // A slow first enrollment holds the pin; a second, different key
        // must wait and then be refused, never complete the still-empty file.
        final slowRoot = Directory.fromUri(work.uri.resolve('slow/'));
        final slowDst = SshDestination('127.0.0.1', 2999, 'fixture');
        final gate = Completer<void>();
        final firstOpened = Completer<void>();
        final slow = IOOverrides.runZoned(
          () => FleetSsh(slowRoot).enroll(slowDst, first),
          createFile: (p) => _SlowPin(p, gate.future, firstOpened),
        ).then((_) => 'ok', onError: (Object _) => 'refused');
        // Establish the first enrollment's real I/O barrier, not a 100ms
        // scheduling guess that lets Windows start the second writer first.
        await firstOpened.future.timeout(const Duration(seconds: 5));
        var otherDone = false;
        final other = FleetSsh(slowRoot)
            .enroll(slowDst, second)
            .then((_) => 'ok', onError: (Object _) => 'refused')
            .whenComplete(() => otherDone = true);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(otherDone, false, reason: 'second enrollment waits');
        gate.complete();
        expect(await slow, 'ok');
        expect(await other, 'refused');
        expect(
          (await FleetSsh(slowRoot).enrolled(slowDst))?.encoded,
          first.encoded,
        );

        // Concurrent enrollments of different keys (two screens or windows),
        // from no pin and from an interrupted empty pin: exactly one is told
        // the key is pinned, and the pin holds that key. Separate FleetSsh
        // instances stand in for separate screens.
        Future<String> outcome(Future<void> f) =>
            f.then((_) => 'ok', onError: (Object _) => 'refused');
        for (var round = 0; round < 20; round++) {
          final root = Directory.fromUri(work.uri.resolve('race-$round/'));
          final dst = SshDestination('127.0.0.1', 3000 + round, 'fixture');
          if (round.isOdd) {
            await FleetSsh(root).enroll(dst, first);
            Directory.fromUri(root.uri)
                .listSync(recursive: true)
                .whereType<File>()
                .single
                .writeAsStringSync('');
          }
          final results = await Future.wait([
            outcome(FleetSsh(root).enroll(dst, first)),
            outcome(FleetSsh(root).enroll(dst, second)),
          ]);
          expect(results.where((r) => r == 'ok').length, 1, reason: '$round');
          final winner = results.first == 'ok' ? first : second;
          expect(
            (await FleetSsh(root).enrolled(dst))?.encoded,
            winner.encoded,
            reason: '$round',
          );
        }
      } finally {
        await work.delete(recursive: true);
      }
    },
  );

  test(
    'host-key enrollment verifies through the locked handle before unlock/close',
    () async {
      final work = await Directory.systemTemp.createTemp('ares-ssh-lock-');
      try {
        SshPublicKey syntheticKey(int seed) {
          final raw = Uint8List(51);
          final prefix = [
            0,
            0,
            0,
            11,
            ...ascii.encode('ssh-ed25519'),
            0,
            0,
            0,
            32,
          ];
          raw.setRange(0, prefix.length, prefix);
          for (var i = 0; i < 32; i++) {
            raw[prefix.length + i] = (seed + i * 7) & 0xff;
          }
          return SshPublicKey.parse('ssh-ed25519 ${base64.encode(raw)}');
        }

        final first = syntheticKey(1);
        final second = syntheticKey(2);
        final root = Directory.fromUri(work.uri.resolve('pins/'));
        final dst = SshDestination('127.0.0.1', 2444, 'fixture');
        final probe = _LockVerificationProbe();

        // First enrollment must write and verify under the same locked RAF
        // without opening or reading a second descriptor after close/unlock.
        await IOOverrides.runZoned(
          () => FleetSsh(root).enroll(dst, first),
          createFile: (p) => _ProbedPinFile(p, probe),
        );
        expect(probe.wrote, isTrue);
        expect(probe.verifiedUnderLock, isTrue);
        expect(probe.closed, isTrue);
        expect(probe.postUnlockReads, 0);
        expect((await FleetSsh(root).enrolled(dst))?.encoded, first.encoded);

        // Second enrollment with a different key must refuse under the same
        // locked RAF without overwriting or doing post-unlock reads.
        probe.reset();
        await expectLater(
          IOOverrides.runZoned(
            () => FleetSsh(root).enroll(dst, second),
            createFile: (p) => _ProbedPinFile(p, probe),
          ),
          throwsA(
            isA<FleetSshException>().having(
              (e) => e.reason,
              'reason',
              FleetSshFailure.differentKeyPinned,
            ),
          ),
        );
        expect(probe.wrote, isFalse);
        expect(probe.verifiedUnderLock, isTrue);
        expect(probe.closed, isTrue);
        expect(probe.postUnlockReads, 0);
        expect((await FleetSsh(root).enrolled(dst))?.encoded, first.encoded);

        // Oversized or corrupted saved pin must be refused without overwriting.
        final badDst = SshDestination('127.0.0.1', 2445, 'fixture');
        final badSsh = FleetSsh(root);
        await badSsh.enroll(badDst, first);
        final badPin = Directory.fromUri(
          root.uri.resolve('${badDst.pinKey}/'),
        ).listSync().whereType<File>().single;
        await badPin.writeAsString('ares-pinned ${'x' * 512}\n');

        probe.reset();
        await expectLater(
          IOOverrides.runZoned(
            () => badSsh.enroll(badDst, second),
            createFile: (p) => _ProbedPinFile(p, probe),
          ),
          throwsA(
            isA<FleetSshException>().having(
              (e) => e.reason,
              'reason',
              FleetSshFailure.invalidSavedKey,
            ),
          ),
        );
        expect(probe.wrote, isFalse);
        expect(probe.verifiedUnderLock, isTrue);
        expect(probe.postUnlockReads, 0);
      } finally {
        await work.delete(recursive: true);
      }
    },
  );
}
