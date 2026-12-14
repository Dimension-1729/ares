import 'dart:async';
import 'dart:io';

import 'package:flutter/painting.dart';

import '../models/attachment_draft.dart';
import '../services/attachment_draft_service.dart';

/// Exact decoded thumbnail bounds for each draft thumbnail surface.
///
/// Display widgets and cache eviction both use these extents through
/// [draftThumbnailImageProvider] so `ResizeImageKey` identity cannot drift.
const int ngClarifyThumbnailCacheExtent = 96;
const int legacyClarifyThumbnailCacheExtent = 112;
const int attachmentDraftTileThumbnailCacheExtent = 112;

class _UnexpectedPendingLoad implements Exception {
  const _UnexpectedPendingLoad();
}

/// Builds the exact [ImageProvider] displayed for a cached draft thumbnail.
ImageProvider<Object> draftThumbnailImageProvider(
  String cachedPath, {
  required int cacheWidth,
  required int cacheHeight,
  double scale = 1.0,
}) {
  return ResizeImage.resizeIfNeeded(
    cacheWidth,
    cacheHeight,
    FileImage(File(cachedPath), scale: scale),
  );
}

ImageStreamCompleter? _peekPendingCompleter(ImageCache cache, Object key) {
  if (!cache.statusForKey(key).pending) return null;
  try {
    return cache.putIfAbsent(key, () => throw const _UnexpectedPendingLoad());
  } on _UnexpectedPendingLoad {
    return null;
  } catch (_) {
    return null;
  }
}

Future<bool> _joinPendingCompleter(
  ImageStreamCompleter completer, {
  Duration? timeout,
}) {
  final settled = Completer<bool>();
  Timer? timer;
  var detached = false;
  late final ImageStreamListener listener;

  void detach() {
    if (detached) return;
    detached = true;
    completer.removeListener(listener);
  }

  void complete(bool ok) {
    timer?.cancel();
    timer = null;
    detach();
    if (!settled.isCompleted) {
      settled.complete(ok);
    }
  }

  listener = ImageStreamListener(
    (ImageInfo image, bool synchronousCall) {
      try {
        image.dispose();
      } finally {
        complete(true);
      }
    },
    onError: (Object error, StackTrace? stackTrace) {
      complete(true);
    },
  );

  try {
    completer.addListener(listener);
  } catch (_) {
    timer?.cancel();
    return Future<bool>.value(false);
  }

  if (!settled.isCompleted && timeout != null) {
    timer = Timer(timeout, () => complete(false));
  }
  return settled.future;
}

/// Joins any pending native decode on [provider]'s exact [ImageCache] key,
/// detaches its listener and disposes any received [ImageInfo], then evicts
/// only that exact key from [cache].
///
/// Returns `true` when no pending native reader remains for this provider and
/// the underlying file may be unlinked. Returns `false` if joining could not
/// be decided, in which case callers must retain the file rather than deleting
/// underneath an active native reader.
Future<bool> releaseDraftThumbnailProvider(
  ImageProvider<Object> provider, {
  ImageCache? cache,
  ImageConfiguration configuration = ImageConfiguration.empty,
  Duration? joinTimeout,
}) async {
  final imageCache = cache ?? PaintingBinding.instance.imageCache;
  final Object key;
  try {
    key = await provider.obtainKey(configuration);
  } catch (_) {
    return false;
  }

  if (imageCache.statusForKey(key).pending) {
    final completer = _peekPendingCompleter(imageCache, key);
    if (completer == null) return false;
    final joined = await _joinPendingCompleter(completer, timeout: joinTimeout);
    if (!joined) return false;
    if (imageCache.statusForKey(key).pending) {
      final current = _peekPendingCompleter(imageCache, key);
      if (!identical(current, completer)) return false;
    }
  }

  imageCache.evict(key, includeLive: true);
  return true;
}

/// Releases each owned image draft's exact resized thumbnail provider before
/// removing its cached file from [service].
///
/// Unrelated cache entries (such as composer drafts or another request's
/// images) are never evicted or deleted.
Future<void> cleanupDraftThumbnails({
  required AttachmentDraftService service,
  required Iterable<AttachmentDraft> drafts,
  required int cacheWidth,
  required int cacheHeight,
  Future<void>? pendingWork,
  ImageCache? cache,
  Duration? joinTimeout,
}) async {
  if (pendingWork != null) {
    try {
      await pendingWork;
    } catch (_) {
      // Ignore failures from superseded work; still clean owned drafts.
    }
  }
  final snapshot = List<AttachmentDraft>.of(drafts);
  for (final draft in snapshot) {
    if (draft.isImage) {
      final released = await releaseDraftThumbnailProvider(
        draftThumbnailImageProvider(
          draft.cachedPath,
          cacheWidth: cacheWidth,
          cacheHeight: cacheHeight,
        ),
        cache: cache,
        joinTimeout: joinTimeout,
      );
      if (!released) continue;
    }
    await service.removeCachedFile(draft);
  }
}
