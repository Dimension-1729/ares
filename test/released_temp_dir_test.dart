import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/released_temp_dir.dart';

void main() {
  test(
    'deletes a temporary directory and tolerates one already gone',
    () async {
      final dir = await Directory.systemTemp.createTemp('released-temp-');
      await File('${dir.path}/a.txt').writeAsString('a');
      await deleteTempDirWhenReleased(dir);
      expect(await dir.exists(), isFalse);
      await deleteTempDirWhenReleased(dir);
    },
  );

  test(
    'waits for a handle that closes shortly, then deletes',
    () async {
      final dir = await Directory.systemTemp.createTemp('released-temp-');
      final file = await File(
        '${dir.path}/held.bin',
      ).open(mode: FileMode.write);
      final closing = Future<void>.delayed(
        const Duration(milliseconds: 300),
        file.close,
      );
      await deleteTempDirWhenReleased(dir);
      await closing;
      expect(await dir.exists(), isFalse);
    },
    skip: Platform.isWindows
        ? false
        : 'Only Windows refuses to delete open files',
  );

  test(
    'a handle that never closes still fails after the deadline',
    () async {
      final dir = await Directory.systemTemp.createTemp('released-temp-');
      final file = await File(
        '${dir.path}/leaked.bin',
      ).open(mode: FileMode.write);
      try {
        await expectLater(
          deleteTempDirWhenReleased(
            dir,
            deadline: const Duration(milliseconds: 300),
          ),
          throwsA(isA<FileSystemException>()),
        );
      } finally {
        await file.close();
        await dir.delete(recursive: true);
      }
    },
    skip: Platform.isWindows
        ? false
        : 'Only Windows refuses to delete open files',
  );
}
