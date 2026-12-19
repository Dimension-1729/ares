import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/image_picker_recovery_guard.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ImagePickerRecoveryGuard', () {
    test('sets marker while picking and clears after pick completes', () async {
      final prefs = await SharedPreferences.getInstance();
      String? recordedInsidePick;

      final result = await ImagePickerRecoveryGuard.pickForClarification<int>(
        owner: 'req-1:q-1',
        pick: () async {
          recordedInsidePick = prefs.getString(
            ImagePickerRecoveryGuard.pendingClarifyKey,
          );
          return 42;
        },
      );

      expect(result, 42);
      expect(recordedInsidePick, isNotNull);
      final decoded = jsonDecode(recordedInsidePick!) as Map<String, dynamic>;
      expect(decoded['purpose'], 'clarify');
      expect(decoded['owner'], 'req-1:q-1');
      expect((decoded['token'] as String).isNotEmpty, isTrue);
      expect(
        prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey),
        isNull,
      );
    });

    test('clears marker even when pick throws', () async {
      final prefs = await SharedPreferences.getInstance();

      await expectLater(
        () => ImagePickerRecoveryGuard.pickForClarification<void>(
          owner: 'req-err:q-1',
          pick: () async => throw StateError('permission denied'),
        ),
        throwsStateError,
      );

      expect(
        prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey),
        isNull,
      );
    });

    test('rejects concurrent clarify picker calls with StateError', () async {
      final gate = Completer<void>();
      final firstStarted = Completer<void>();

      final first = ImagePickerRecoveryGuard.pickForClarification<String>(
        owner: 'req-1:q-1',
        pick: () async {
          firstStarted.complete();
          await gate.future;
          return 'first';
        },
      );
      await firstStarted.future;

      await expectLater(
        () => ImagePickerRecoveryGuard.pickForClarification<String>(
          owner: 'req-2:q-1',
          pick: () async => 'second',
        ),
        throwsStateError,
      );

      gate.complete();
      expect(await first, 'first');
    });

    test(
      'recoverForComposer skips retrieval while clarify picker is active',
      () async {
        final gate = Completer<void>();
        final started = Completer<void>();
        var retrieved = false;

        final pending = ImagePickerRecoveryGuard.pickForClarification<void>(
          owner: 'req-active:q-1',
          pick: () async {
            started.complete();
            await gate.future;
          },
        );
        await started.future;

        final recovered = await ImagePickerRecoveryGuard.recoverForComposer(
          () async {
            retrieved = true;
            return LostDataResponse(file: XFile('/tmp/photo.png'));
          },
        );

        expect(recovered, isNull);
        expect(retrieved, isFalse);

        gate.complete();
        await pending;
      },
    );

    test(
      'recoverForComposer keeps clarify marker when LostDataResponse is empty',
      () async {
        const staleMarker = '{"purpose":"clarify","owner":"old","token":"t1"}';
        SharedPreferences.setMockInitialValues({
          ImagePickerRecoveryGuard.pendingClarifyKey: staleMarker,
        });
        final prefs = await SharedPreferences.getInstance();

        final recovered = await ImagePickerRecoveryGuard.recoverForComposer(
          () async => LostDataResponse.empty(),
        );

        expect(recovered, isNull);
        expect(
          prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey),
          staleMarker,
        );
      },
    );

    test(
      'recoverForComposer discards non-empty lost data and clears clarify marker',
      () async {
        const staleMarker = '{"purpose":"clarify","owner":"old","token":"t2"}';
        SharedPreferences.setMockInitialValues({
          ImagePickerRecoveryGuard.pendingClarifyKey: staleMarker,
        });
        final prefs = await SharedPreferences.getInstance();

        final recovered = await ImagePickerRecoveryGuard.recoverForComposer(
          () async => LostDataResponse(files: [XFile('/tmp/clarify-lost.png')]),
        );

        expect(recovered, isNull);
        expect(
          prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey),
          isNull,
        );
      },
    );

    test(
      'recoverForComposer passes through lost data when no clarify marker exists',
      () async {
        final lost = LostDataResponse(files: [XFile('/tmp/composer-lost.png')]);

        final recovered = await ImagePickerRecoveryGuard.recoverForComposer(
          () async => lost,
        );

        expect(recovered, same(lost));
        expect(recovered?.files?.single.path, '/tmp/composer-lost.png');
      },
    );
  });

  group('composer picker ownership', () {
    String marker(String owner) => jsonEncode({
      'purpose': 'composer',
      'owner': owner,
      'token': 't-$owner',
    });

    test(
      'pickForComposer records the owner while picking and clears after',
      () async {
        final prefs = await SharedPreferences.getInstance();
        String? inside;
        final picked = await ImagePickerRecoveryGuard.pickForComposer<int>(
          owner: 'chat-a',
          pick: () async {
            inside = prefs.getString(
              ImagePickerRecoveryGuard.pendingComposerKey,
            );
            return 7;
          },
        );
        expect(picked, 7);
        final decoded = jsonDecode(inside!) as Map<String, dynamic>;
        expect(decoded['purpose'], 'composer');
        expect(decoded['owner'], 'chat-a');
        expect(
          prefs.getString(ImagePickerRecoveryGuard.pendingComposerKey),
          isNull,
        );
      },
    );

    test(
      'a lost pick comes back to its own chat and clears the marker',
      () async {
        SharedPreferences.setMockInitialValues({
          ImagePickerRecoveryGuard.pendingComposerKey: marker('chat-a'),
        });
        final prefs = await SharedPreferences.getInstance();
        final files = await ImagePickerRecoveryGuard.recoverComposerFor(
          'chat-a',
          () async => LostDataResponse(
            files: [XFile('/tmp/a1.jpg'), XFile('/tmp/a2.jpg')],
          ),
        );
        expect(files?.map((f) => f.path), ['/tmp/a1.jpg', '/tmp/a2.jpg']);
        expect(
          prefs.getString(ImagePickerRecoveryGuard.pendingComposerKey),
          isNull,
        );
        // Only once.
        expect(
          await ImagePickerRecoveryGuard.recoverComposerFor(
            'chat-a',
            () async => fail('retrieved twice'),
          ),
          isNull,
        );
      },
    );

    test('another chat never retrieves (or consumes) the lost pick', () async {
      SharedPreferences.setMockInitialValues({
        ImagePickerRecoveryGuard.pendingComposerKey: marker('chat-a'),
      });
      final prefs = await SharedPreferences.getInstance();
      var retrieved = false;
      final files = await ImagePickerRecoveryGuard.recoverComposerFor(
        'chat-b',
        () async {
          retrieved = true;
          return LostDataResponse(files: [XFile('/tmp/a1.jpg')]);
        },
      );
      expect(files, isNull);
      expect(retrieved, isFalse);
      expect(
        prefs.getString(ImagePickerRecoveryGuard.pendingComposerKey),
        marker('chat-a'),
      );
    });

    test('no marker: nothing is retrieved (no owner to prove)', () async {
      final files = await ImagePickerRecoveryGuard.recoverComposerFor(
        'chat-a',
        () async => fail('retrieved without an owner'),
      );
      expect(files, isNull);
    });

    test('an empty result keeps the marker for a later look', () async {
      SharedPreferences.setMockInitialValues({
        ImagePickerRecoveryGuard.pendingComposerKey: marker('chat-a'),
      });
      final prefs = await SharedPreferences.getInstance();
      final files = await ImagePickerRecoveryGuard.recoverComposerFor(
        'chat-a',
        () async => LostDataResponse.empty(),
      );
      expect(files, isNull);
      expect(
        prefs.getString(ImagePickerRecoveryGuard.pendingComposerKey),
        marker('chat-a'),
      );
    });

    test(
      'a clarification result is discarded, never given to a chat',
      () async {
        SharedPreferences.setMockInitialValues({
          ImagePickerRecoveryGuard.pendingClarifyKey:
              '{"purpose":"clarify","owner":"q","token":"t"}',
        });
        final prefs = await SharedPreferences.getInstance();
        final files = await ImagePickerRecoveryGuard.recoverComposerFor(
          'chat-a',
          () async => LostDataResponse(files: [XFile('/tmp/clarify.png')]),
        );
        expect(files, isNull);
        expect(
          prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey),
          isNull,
        );
      },
    );

    test('nothing is recovered while a picker is open', () async {
      final gate = Completer<void>();
      final started = Completer<void>();
      final open = ImagePickerRecoveryGuard.pickForComposer<void>(
        owner: 'chat-a',
        pick: () async {
          started.complete();
          await gate.future;
        },
      );
      await started.future;
      final files = await ImagePickerRecoveryGuard.recoverComposerFor(
        'chat-a',
        () async => fail('retrieved while the picker is open'),
      );
      expect(files, isNull);
      gate.complete();
      await open;
    });

    test('a recovered error is not offered as photos', () async {
      SharedPreferences.setMockInitialValues({
        ImagePickerRecoveryGuard.pendingComposerKey: marker('chat-a'),
      });
      final files = await ImagePickerRecoveryGuard.recoverComposerFor(
        'chat-a',
        () async => LostDataResponse(
          exception: PlatformException(code: 'camera_access_denied'),
        ),
      );
      expect(files, isNull);
    });
  });
}
