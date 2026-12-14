import 'dart:convert';
import 'dart:io';

/// Process-owned cache protocol. A native reader may outlive its Dart widget:
/// retain the OS lock (and its descriptor) until confirmed native disposal, or
/// process death. Never infer reader death from a directory's age or a PID.
class AttachmentVideoDirectoryOwner {
  AttachmentVideoDirectoryOwner._(this.directory, this._marker);

  static const _markerName = '.owner-v1';
  static final _name = RegExp(r'^hermes-video-v1-([1-9][0-9]*)-');

  // A failed native release must not lose its lock when its widget/session is
  // garbage collected. The OS releases these descriptors at process death.
  static final _liveMarkers = <RandomAccessFile>{};

  final Directory directory;
  final RandomAccessFile _marker;
  Future<void>? _closing;

  static Future<AttachmentVideoDirectoryOwner> create(Directory root) async {
    final directory = await root.createTemp('hermes-video-v1-$pid-');
    final markerFile = _markerFile(directory);
    RandomAccessFile? marker;
    try {
      marker = await markerFile.open(mode: FileMode.append);
      await marker.lock(FileLock.exclusive);
      await marker.writeString('hermes-video-v1:$pid\n');
      await marker.flush();
      _liveMarkers.add(marker);
      return AttachmentVideoDirectoryOwner._(directory, marker);
    } catch (_) {
      // No bytes have been staged or given to a native player yet. Close the
      // handle before unlinking so Windows does not reject deletion (ERROR 32).
      try {
        await marker?.close();
      } catch (_) {
        // Preserve the original acquisition failure.
      }
      if (marker != null) _liveMarkers.remove(marker);
      try {
        await _removeMarkerAndEmptyDirectory(directory, markerFile);
      } catch (_) {
        // A partial/unknown marker is deliberately not eligible for reaping.
      }
      rethrow;
    }
  }

  /// Reap only versioned, unlocked owners from other processes, on the next
  /// video preparation. Unknown/legacy paths and symlinks fail closed.
  static Future<void> sweep(Directory root) async {
    try {
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = _entityName(entity);
        final match = _name.firstMatch(name);
        if (match == null) continue;
        final ownerPid = int.tryParse(match[1]!);
        // POSIX fcntl locks are process-wide, not isolate/descriptor-wide.
        // Even opening/closing a second descriptor can release our own lock.
        // Skip this PID BEFORE opening the marker, including reused PIDs.
        if (ownerPid == null || ownerPid == pid) continue;
        final markerFile = _markerFile(entity);
        if (await FileSystemEntity.type(markerFile.path, followLinks: false) !=
            FileSystemEntityType.file) {
          continue;
        }
        RandomAccessFile? marker;
        var readyToRemove = false;
        try {
          marker = await markerFile.open(mode: FileMode.append);
          // Nonblocking. A live (even very old) owner is never a stale owner.
          await marker.lock(FileLock.exclusive);
          if (await marker.length() > 64) continue;
          await marker.setPosition(0);
          final contents = utf8.decode(await marker.read(64));
          if (contents != 'hermes-video-v1:$ownerPid\n') continue;
          // Marker-last cleanup: delete only owned non-marker payload while
          // holding the exclusive lock, without following symlinks.
          await _deleteOwnedPayload(entity);
          readyToRemove = true;
        } on FileSystemException {
          // Busy owner, disappeared path, or rejected deletion: retain it.
        } on FormatException {
          // Unknown/corrupt ownership is not evidence of a dead native reader.
        } finally {
          try {
            await marker?.close();
          } on FileSystemException {
            readyToRemove = false;
          }
        }
        if (readyToRemove) {
          try {
            await _removeMarkerAndEmptyDirectory(entity, markerFile);
          } on FileSystemException {
            // Concurrent reaper or lingering handle: leave fail-closed.
          }
        }
      }
    } on FileSystemException {
      // Cache cleanup is optional; it must not mask staging/codec errors.
    }
  }

  /// Call only after native disposal succeeds (or before native acquisition).
  Future<void> close() => _closing ??= _delete();

  Future<void> _delete() async {
    final markerFile = _markerFile(directory);
    if (!await directory.exists()) {
      await _releaseMarker();
      return;
    }
    // Marker-last cleanup: while holding the exclusive lock, remove only owned
    // non-marker payload entries without following symlinks. If payload removal
    // fails (e.g. a lingering reader on Windows), retain the lock in
    // _liveMarkers until process death rather than releasing protection early.
    await _deleteOwnedPayload(directory);
    await _releaseMarker();
    await _removeMarkerAndEmptyDirectory(
      directory,
      markerFile,
      retryTransientSharing: true,
    );
  }

  Future<void> _releaseMarker() async {
    // Keep custody if native handle closure fails; dropping the strong
    // reference is safe only after the OS confirms the descriptor is closed.
    await _marker.close();
    _liveMarkers.remove(_marker);
  }

  static File _markerFile(Directory directory) =>
      File('${directory.path}${Platform.pathSeparator}$_markerName');

  static String _entityName(FileSystemEntity entity) =>
      entity.uri.pathSegments.where((s) => s.isNotEmpty).last;

  static Future<void> _deleteOwnedPayload(Directory directory) async {
    try {
      await for (final child in directory.list(followLinks: false)) {
        if (_entityName(child) == _markerName) continue;
        await _deleteEntryNoFollow(child);
      }
    } on PathNotFoundException {
      // Directory already removed.
    }
  }

  static Future<void> _deleteEntryNoFollow(FileSystemEntity entity) async {
    try {
      if (entity is Link || entity is File) {
        await entity.delete();
        return;
      }
      if (entity is Directory) {
        if (await FileSystemEntity.type(entity.path, followLinks: false) !=
            FileSystemEntityType.directory) {
          await Link(entity.path).delete();
          return;
        }
        await for (final child in entity.list(followLinks: false)) {
          await _deleteEntryNoFollow(child);
        }
        await entity.delete();
      }
    } on PathNotFoundException {
      // Entry already removed.
    }
  }

  static Future<void> _removeMarkerAndEmptyDirectory(
    Directory directory,
    File markerFile, {
    bool retryTransientSharing = false,
  }) async {
    final maxAttempts = retryTransientSharing ? 6 : 1;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        try {
          if (await FileSystemEntity.type(
                markerFile.path,
                followLinks: false,
              ) ==
              FileSystemEntityType.file) {
            await markerFile.delete();
          }
        } on PathNotFoundException {
          // Concurrent reaper already unlinked the marker.
        }
        try {
          await directory.delete();
        } on PathNotFoundException {
          // Concurrent reaper already removed the directory.
        }
        return;
      } on FileSystemException {
        if (!await directory.exists()) return;
        if (attempt + 1 >= maxAttempts) rethrow;
        // Another process's sweep may briefly hold .owner-v1 between marker
        // close and unlink on Windows; wait briefly for it to release/finish.
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
  }
}
