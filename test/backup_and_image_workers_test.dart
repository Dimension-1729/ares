// Backup key stretching and photo sanitising run in worker isolates, so the
// root isolate keeps serving timers (and frames) while they work.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';
import 'package:hermes_android/core/services/config_backup.dart';
import 'package:image/image.dart' as image_lib;

/// Completes [work] and reports whether a zero-delay timer scheduled before
/// it fired while it was still running. Work done on the root isolate in one
/// synchronous stretch would starve the timer until it finished.
Future<bool> _rootStaysResponsive(Future<Object?> Function() work) async {
  var done = false;
  var tickedDuringWork = false;
  Timer(Duration.zero, () => tickedDuringWork = !done);
  await work();
  done = true;
  return tickedDuringWork;
}

ConfigBackup _backup() => ConfigBackup(
  createdAt: DateTime.utc(2026, 12, 19),
  appVersion: '5.5.4+6064',
  connections: [
    SavedConnection(
      id: 'conn-1',
      label: 'Home',
      host: 'home.example',
      port: 8642,
      apiKey: 'sk-secret-key',
    ),
  ],
  preferences: const <String, Object>{'theme_mode': 'dark'},
);

void main() {
  group('backup cryptography off the root isolate', () {
    test(
      'the default 210,000 rounds keep the root isolate responsive',
      () async {
        late String armored;
        expect(
          await _rootStaysResponsive(() async {
            armored = await ConfigBackupCodec.encrypt(
              _backup(),
              passphrase: 'correct horse',
            );
            return armored;
          }),
          isTrue,
        );
        expect(
          await _rootStaysResponsive(
            () =>
                ConfigBackupCodec.decrypt(armored, passphrase: 'correct horse'),
          ),
          isTrue,
        );
        final restored = await ConfigBackupCodec.decrypt(
          armored,
          passphrase: 'correct horse',
        );
        expect(restored.connections.single.apiKey, 'sk-secret-key');
      },
    );

    test('a wrong passphrase still fails authentication', () async {
      final armored = await ConfigBackupCodec.encrypt(
        _backup(),
        passphrase: 'right',
        iterations: 1000,
      );
      await expectLater(
        ConfigBackupCodec.decrypt(armored, passphrase: 'wrong'),
        throwsA(isA<ConfigBackupException>()),
      );
    });
  });

  group('photo sanitising in a worker', () {
    late Directory sandbox;

    setUp(() {
      sandbox = Directory.systemTemp.createTempSync('ares-image-worker-');
    });

    tearDown(() {
      if (sandbox.existsSync()) sandbox.deleteSync(recursive: true);
    });

    String write(String name, List<int> bytes) {
      final file = File('${sandbox.path}${Platform.pathSeparator}$name')
        ..writeAsBytesSync(bytes);
      return file.path;
    }

    test('a very wide image is downscaled to the longest-edge bound', () {
      final wide = image_lib.Image(width: 5000, height: 10);
      final result = sanitizeImageFileForAttachment(
        write('wide.png', image_lib.encodePng(wide)),
      );
      expect(result.failure, isNull);
      expect(result.isJpeg, isFalse);
      final decoded = image_lib.decodePng(result.bytes!)!;
      expect(decoded.width, maxAttachmentImageEdge);
      expect(decoded.height, lessThanOrEqualTo(10));
    });

    test('a tall photo keeps its aspect ratio and stays JPEG', () {
      final tall = image_lib.Image(width: 100, height: 6000);
      final result = sanitizeImageFileForAttachment(
        write('tall.jpg', image_lib.encodeJpg(tall)),
        maxEdge: 3000,
      );
      expect(result.isJpeg, isTrue);
      expect(result.format, AttachmentImageFormat.jpeg);
      final decoded = image_lib.decodeJpg(result.bytes!)!;
      expect(decoded.height, 3000);
      expect(decoded.width, 50);
    });

    test('a small image keeps its size and its transparency', () {
      final small = image_lib.Image(width: 3, height: 2, numChannels: 4)
        ..setPixelRgba(0, 0, 10, 20, 30, 0);
      final result = sanitizeImageFileForAttachment(
        write('small.png', image_lib.encodePng(small)),
      );
      final decoded = image_lib.decodePng(result.bytes!)!;
      expect(decoded.width, 3);
      expect(decoded.height, 2);
      expect(decoded.getPixel(0, 0).a, 0);
    });

    test('an unsupported file gives the same user-facing error', () {
      final result = sanitizeImageFileForAttachment(
        write('notes.png', 'not an image'.codeUnits),
      );
      expect(result.bytes, isNull);
      expect(result.failure, contains('Unsupported image format'));
    });

    test('prepareImage keeps the root isolate responsive', () async {
      final service = AttachmentDraftService(
        cacheDirectoryProvider: () async =>
            Directory('${sandbox.path}${Platform.pathSeparator}cache'),
      );
      final path = write(
        'big.png',
        image_lib.encodePng(image_lib.Image(width: 1200, height: 900)),
      );
      late AttachmentDraft draft;
      expect(
        await _rootStaysResponsive(() async {
          draft = await service.prepareImage(
            sourcePath: path,
            displayName: 'big.png',
            existingDrafts: const [],
            mode: AttachmentDraftMode.remoteGateway,
          );
          return draft;
        }),
        isTrue,
      );
      expect(draft.mediaType, 'image/png');
      expect(draft.sanitized, isTrue);
      expect(File(draft.cachedPath).existsSync(), isTrue);
    });
  });
}
