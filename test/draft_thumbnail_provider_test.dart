import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ErrorDescription;
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';
import 'package:hermes_android/core/widgets/draft_thumbnail_provider.dart';

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _DelayedImageStreamCompleter extends ImageStreamCompleter {
  bool get hasActiveListeners => hasListeners;

  void emitFrame(ui.Image image) {
    setImage(ImageInfo(image: image));
  }

  void emitFailure(Object error) {
    reportError(
      context: ErrorDescription('delayed draft thumbnail decode'),
      exception: error,
      stack: StackTrace.current,
      silent: true,
    );
  }
}

Future<ui.Image> _decodeOnePixelImage() async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(_pngBytes);
  final codec = await ui.instantiateImageCodecWithSize(buffer);
  try {
    final frame = await codec.getNextFrame();
    return frame.image;
  } finally {
    codec.dispose();
  }
}

AttachmentDraft _draftFor(File file) => AttachmentDraft(
  id: file.uri.pathSegments.last,
  cachedPath: file.path,
  name: file.uri.pathSegments.last,
  byteLength: _pngBytes.length,
  mediaType: 'image/png',
  kind: AttachmentDraftKind.image,
  sourceImageFormat: AttachmentImageFormat.png,
  sanitized: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AttachmentDraftService service;
  late ImageCache cache;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('draft_thumb_provider_');
    service = AttachmentDraftService(
      cacheDirectoryProvider: () async => tempDir,
    );
    cache = ImageCache();
  });

  tearDown(() async {
    cache.clear();
    cache.clearLiveImages();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'joins delayed pending decode, detaches listener, evicts exact key, and preserves unrelated entries',
    () async {
      final ownedFile = File(
        '${tempDir.path}${Platform.pathSeparator}owned.png',
      )..writeAsBytesSync(_pngBytes, flush: true);
      final composerFile = File(
        '${tempDir.path}${Platform.pathSeparator}composer.png',
      )..writeAsBytesSync(_pngBytes, flush: true);

      final ownedProvider = draftThumbnailImageProvider(
        ownedFile.path,
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
      );
      final composerProvider = draftThumbnailImageProvider(
        composerFile.path,
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
      );
      final ownedKey = await ownedProvider.obtainKey(ImageConfiguration.empty);
      final composerKey = await composerProvider.obtainKey(
        ImageConfiguration.empty,
      );

      // Register both in the cache: composer is already keepAlive; owned is pending.
      final composerCompleter = _DelayedImageStreamCompleter();
      cache.putIfAbsent(composerKey, () => composerCompleter);
      composerCompleter.emitFrame(await _decodeOnePixelImage());
      expect(cache.statusForKey(composerKey).keepAlive, isTrue);

      final pendingCompleter = _DelayedImageStreamCompleter();
      cache.putIfAbsent(ownedKey, () => pendingCompleter);
      expect(cache.statusForKey(ownedKey).pending, isTrue);

      // Start cleanup while the native decode is still pending.
      var cleanupDone = false;
      final cleanupFuture = cleanupDraftThumbnails(
        service: service,
        drafts: [_draftFor(ownedFile)],
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
        cache: cache,
      ).whenComplete(() => cleanupDone = true);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Must NOT evict or delete before the pending decode finishes.
      expect(cleanupDone, isFalse);
      expect(ownedFile.existsSync(), isTrue);
      expect(cache.statusForKey(ownedKey).pending, isTrue);

      // Complete the delayed decode; cleanup must join, evict exact key, and unlink.
      final frameImage = await _decodeOnePixelImage();
      pendingCompleter.emitFrame(frameImage);
      await cleanupFuture;

      expect(cleanupDone, isTrue);
      expect(ownedFile.existsSync(), isFalse);
      final ownedStatus = cache.statusForKey(ownedKey);
      expect(ownedStatus.pending, isFalse);
      expect(ownedStatus.live, isFalse);
      expect(ownedStatus.keepAlive, isFalse);
      expect(pendingCompleter.hasActiveListeners, isFalse);
      // Our join listener immediately disposed its own cloned ImageInfo; only
      // the evicted cache's deferred post-frame handle remains until frame end.
      expect(frameImage.debugGetOpenHandleStackTraces(), hasLength(1));
      SchedulerBinding.instance.handleBeginFrame(Duration.zero);
      SchedulerBinding.instance.handleDrawFrame();
      expect(frameImage.debugDisposed, isTrue);

      // Unrelated composer cache entry and file remain untouched.
      expect(composerFile.existsSync(), isTrue);
      expect(cache.statusForKey(composerKey).keepAlive, isTrue);
    },
  );

  test(
    'joins delayed pending decode error, detaches listener, evicts exact key, and unlinks file',
    () async {
      final ownedFile = File(
        '${tempDir.path}${Platform.pathSeparator}broken.png',
      )..writeAsBytesSync(_pngBytes, flush: true);

      final provider = draftThumbnailImageProvider(
        ownedFile.path,
        cacheWidth: legacyClarifyThumbnailCacheExtent,
        cacheHeight: legacyClarifyThumbnailCacheExtent,
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);

      final pendingCompleter = _DelayedImageStreamCompleter();
      cache.putIfAbsent(key, () => pendingCompleter);
      expect(cache.statusForKey(key).pending, isTrue);

      final cleanupFuture = cleanupDraftThumbnails(
        service: service,
        drafts: [_draftFor(ownedFile)],
        cacheWidth: legacyClarifyThumbnailCacheExtent,
        cacheHeight: legacyClarifyThumbnailCacheExtent,
        cache: cache,
      );

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ownedFile.existsSync(), isTrue);

      pendingCompleter.emitFailure(StateError('decode failed'));
      await cleanupFuture;

      expect(ownedFile.existsSync(), isFalse);
      final status = cache.statusForKey(key);
      expect(status.pending, isFalse);
      expect(status.live, isFalse);
      expect(status.keepAlive, isFalse);
      expect(pendingCompleter.hasActiveListeners, isFalse);
    },
  );

  test(
    'retains file rather than deleting underneath an undecidable pending decode',
    () async {
      final stuckFile = File(
        '${tempDir.path}${Platform.pathSeparator}stuck.png',
      )..writeAsBytesSync(_pngBytes, flush: true);

      final provider = draftThumbnailImageProvider(
        stuckFile.path,
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);

      final neverCompleting = _DelayedImageStreamCompleter();
      cache.putIfAbsent(key, () => neverCompleting);
      expect(cache.statusForKey(key).pending, isTrue);

      await cleanupDraftThumbnails(
        service: service,
        drafts: [_draftFor(stuckFile)],
        cacheWidth: ngClarifyThumbnailCacheExtent,
        cacheHeight: ngClarifyThumbnailCacheExtent,
        cache: cache,
        joinTimeout: const Duration(milliseconds: 30),
      );

      // File MUST be retained when joining could not settle.
      expect(stuckFile.existsSync(), isTrue);
      // Pending entry remains tracked (not blindly evicted underneath live reader).
      expect(cache.statusForKey(key).pending, isTrue);
    },
  );
}
