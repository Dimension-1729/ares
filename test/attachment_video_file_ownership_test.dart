import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/attachment_video_file_ownership.dart';
import 'package:hermes_android/core/services/attachment_video_service.dart';

const _child = 'test/support/video_directory_owner_process.dart';

String _dartExecutable() {
  final binary = Platform.isWindows ? 'dart.exe' : 'dart';
  final sep = Platform.pathSeparator;
  Directory dir = File(Platform.resolvedExecutable).parent;
  for (var depth = 0; depth < 8; depth++) {
    for (final candidate in [
      '${dir.path}$sep$binary',
      '${dir.path}${sep}dart-sdk${sep}bin$sep$binary',
      '${dir.path}${sep}bin${sep}cache${sep}dart-sdk${sep}bin$sep$binary',
    ]) {
      if (File(candidate).existsSync()) return candidate;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    final candidate =
        '$flutterRoot${sep}bin${sep}cache${sep}dart-sdk${sep}bin$sep$binary';
    if (File(candidate).existsSync()) return candidate;
  }
  final pathEnv = Platform.environment['PATH'] ?? '';
  final pathSep = Platform.isWindows ? ';' : ':';
  for (final entry in pathEnv.split(pathSep)) {
    if (entry.isEmpty) continue;
    final candidate = '$entry$sep$binary';
    if (File(candidate).existsSync()) return candidate;
  }
  return binary;
}

final _dart = _dartExecutable();

Future<ProcessResult> _run(String mode, String path) =>
    Process.run(_dart, [_child, mode, path]);

void main() {
  late Directory root;
  setUp(() async {
    final build = await Directory(
      'build/attachment-video-ownership-test',
    ).create(recursive: true);
    root = await build.createTemp('case-');
  });
  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('real live process lock defeats age and a different-process sweep; '
      'process death permits restart cleanup', () async {
    final child = await Process.start(_dart, [_child, 'own', root.path]);
    addTearDown(() async {
      child.kill(ProcessSignal.sigkill);
      await child.exitCode;
    });
    final line = await child.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    final record = jsonDecode(line) as Map;
    expect(record['pid'], isNot(pid));
    final directory = Directory(record['path'] as String);
    final source = File('${directory.path}/attachment.mp4');
    final marker = File('${directory.path}/.owner-v1');
    await marker.setLastModified(DateTime.utc(2000));
    await AttachmentVideoDirectoryOwner.sweep(root);
    expect(await source.readAsBytes(), [1, 2, 3]);
    final concurrent = await _run('sweep', root.path);
    expect(concurrent.exitCode, 0, reason: '${concurrent.stderr}');
    expect(await source.readAsBytes(), [1, 2, 3]);
    child.kill(ProcessSignal.sigkill);
    await child.exitCode;
    // The next real video stage in a different process must perform cleanup,
    // not merely expose an unused reaping helper.
    final staged = await AttachmentVideoFileStore(
      temporaryDirectoryProvider: () async => root,
    ).stage(Uint8List.fromList([4, 5]), 'mp4');
    expect(await directory.exists(), isFalse);
    expect(await staged.file.readAsBytes(), [4, 5]);
    await staged.close();
  });

  test(
    'same-process sweep never opens its markers or releases POSIX locks',
    () async {
      final owner = await AttachmentVideoDirectoryOwner.create(root);
      addTearDown(owner.close);
      final marker = '${owner.directory.path}/.owner-v1';
      expect((await _run('probe', marker)).stdout.toString().trim(), 'locked');
      await AttachmentVideoDirectoryOwner.sweep(root);
      expect(await owner.directory.exists(), isTrue);
      expect((await _run('probe', marker)).stdout.toString().trim(), 'locked');
      final closing = owner.close();
      expect(identical(closing, owner.close()), isTrue);
      await closing;
      expect(await owner.directory.exists(), isFalse);
    },
  );

  test('unknown, missing, corrupt and symlink ownership fail closed', () async {
    final outside = await root.parent.absolute.createTemp('outside-');
    addTearDown(() => outside.delete(recursive: true));
    final sentinel = File('${outside.path}/keep')..writeAsStringSync('safe');
    final oldPid = pid + 1000000;
    final legacy = Directory('${root.path}/hermes-video-legacy')..createSync();
    final missing = Directory('${root.path}/hermes-video-v1-$oldPid-missing')
      ..createSync();
    final corrupt = Directory('${root.path}/hermes-video-v1-$oldPid-corrupt')
      ..createSync();
    File('${corrupt.path}/.owner-v1').writeAsStringSync('unknown');
    final mismatch = Directory('${root.path}/hermes-video-v1-$oldPid-mismatch')
      ..createSync();
    File(
      '${mismatch.path}/.owner-v1',
    ).writeAsStringSync('hermes-video-v1:${oldPid + 1}\n');
    final linkedMarker = Directory(
      '${root.path}/hermes-video-v1-$oldPid-marker',
    )..createSync();
    Link('${linkedMarker.path}/.owner-v1').createSync(sentinel.path);
    final linkedDirectory = Link('${root.path}/hermes-video-v1-$oldPid-link')
      ..createSync(outside.path);
    final unrelated = Directory('${root.path}/keep')..createSync();
    await AttachmentVideoDirectoryOwner.sweep(root);
    for (final directory in [
      legacy,
      missing,
      corrupt,
      mismatch,
      linkedMarker,
      unrelated,
    ]) {
      expect(await directory.exists(), isTrue, reason: directory.path);
    }
    expect(await linkedDirectory.exists(), isTrue);
    expect(await sentinel.readAsString(), 'safe');
  });

  test(
    'marker-last cleanup removes nested payload and symlinks without '
    'following symlink targets, and handles concurrent other-process sweeps',
    () async {
      final outside = await root.parent.absolute.createTemp('outside-payload-');
      addTearDown(() async {
        if (await outside.exists()) await outside.delete(recursive: true);
      });
      final outsideFile = File(
        '${outside.path}${Platform.pathSeparator}keep.txt',
      )..writeAsStringSync('untouched');

      // 1. Live owner close removes payload, nested dir, and symlink without
      // touching the symlink target, while concurrent sweeps race against root.
      final owner = await AttachmentVideoDirectoryOwner.create(root);
      final payload = File(
        '${owner.directory.path}${Platform.pathSeparator}attachment.mp4',
      );
      await payload.writeAsBytes([7, 8, 9]);
      final nestedDir = await Directory(
        '${owner.directory.path}${Platform.pathSeparator}nested',
      ).create();
      await File(
        '${nestedDir.path}${Platform.pathSeparator}part.bin',
      ).writeAsBytes([1, 2]);
      final foreignLink = Link(
        '${owner.directory.path}${Platform.pathSeparator}foreign-link',
      );
      await foreignLink.create(outsideFile.path);

      // Concurrent other-process sweep while owner is live must retain everything.
      final whileLive = await _run('sweep', root.path);
      expect(whileLive.exitCode, 0, reason: '${whileLive.stderr}');
      expect(await payload.readAsBytes(), [7, 8, 9]);

      // Race owner.close() against an external sweep process.
      final closeAndSweep = await Future.wait([
        owner.close(),
        _run('sweep', root.path),
      ]);
      final sweepResult = closeAndSweep[1] as ProcessResult;
      expect(sweepResult.exitCode, 0, reason: '${sweepResult.stderr}');
      expect(await owner.directory.exists(), isFalse);
      expect(await outsideFile.readAsString(), 'untouched');

      // 2. Dead child owner with a symlink payload inside: concurrent sweeps
      // from multiple processes remove the dead owner cleanly without following
      // the foreign symlink.
      final child = await Process.start(_dart, [_child, 'own', root.path]);
      addTearDown(() async {
        child.kill(ProcessSignal.sigkill);
        await child.exitCode;
      });
      final line = await child.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first;
      final record = jsonDecode(line) as Map;
      final deadDir = Directory(record['path'] as String);
      await Link(
        '${deadDir.path}${Platform.pathSeparator}outside-ref',
      ).create(outside.path);
      child.kill(ProcessSignal.sigkill);
      await child.exitCode;

      final racers = await Future.wait([
        _run('sweep', root.path),
        _run('sweep', root.path),
        AttachmentVideoDirectoryOwner.sweep(root),
      ]);
      expect((racers[0] as ProcessResult).exitCode, 0);
      expect((racers[1] as ProcessResult).exitCode, 0);
      expect(await deadDir.exists(), isFalse);
      expect(await outsideFile.readAsString(), 'untouched');
    },
  );
}
