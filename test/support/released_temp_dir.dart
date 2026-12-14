import 'dart:io';

/// Windows ERROR_SHARING_VIOLATION: another handle still has a file open.
const int _sharingViolation = 32;

/// Deletes a test's temporary [dir] once every file handle inside it is closed.
///
/// Widget tests start real file I/O (journals, caches, image copies) inside the
/// fake-async zone, and it can still be finishing when teardown runs. macOS and
/// Linux let an open file be unlinked; Windows refuses with errno 32. This
/// waits, in real time, for those operations to close their handles and
/// retries only that error. Any other failure, or a handle that is still open
/// after [deadline] (a real leak), rethrows the original exception so the test
/// fails.
///
/// Call it from a teardown that runs outside fake async (`tearDown`, or
/// `addTearDown` in a widget test), never from a widget test body.
Future<void> deleteTempDirWhenReleased(
  Directory dir, {
  Duration deadline = const Duration(seconds: 10),
}) async {
  final stopwatch = Stopwatch()..start();
  while (true) {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
      return;
    } on FileSystemException catch (error) {
      final inUse = error.osError?.errorCode == _sharingViolation;
      if (!inUse || stopwatch.elapsed >= deadline) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}
