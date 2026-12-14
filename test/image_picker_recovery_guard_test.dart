import 'dart:async';
import 'dart:convert';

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
      expect(prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey), isNull);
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

      expect(prefs.getString(ImagePickerRecoveryGuard.pendingClarifyKey), isNull);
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

    test('recoverForComposer skips retrieval while clarify picker is active', () async {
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
    });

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
          () async => LostDataResponse(
            files: [XFile('/tmp/clarify-lost.png')],
          ),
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
}
