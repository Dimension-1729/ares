import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/pantheon.dart';
import 'package:hermes_android/core/bots/room_image_store.dart';
import 'package:hermes_android/core/bots/room_medallion.dart';
import 'package:hermes_android/core/services/config_backup_service.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

List<RoomMember> _members(int count) => [
  for (var i = 0; i < count; i++)
    RoomMember(
      memberId: 'agent-$i',
      profile: 'agent-$i',
      handle: 'agent_$i',
      displayName: 'Agent $i',
    ),
];

List<BotRosterProfile> _roster(int count) => [
  for (var i = 0; i < count; i++)
    BotRosterProfile(
      name: 'agent-$i',
      path: '/home/bots/agent-$i',
      isDefault: false,
      displayName: 'Agent $i',
    ),
];

Widget _medallionHost(Widget child, {double textScale = 1.0}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  builder: (context, widget) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: widget!,
  ),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('RoomMedallion geometry and rendering', () {
    for (final size in [26.0, 44.0, 96.0]) {
      for (final count in [1, 2, 3, 6, 9]) {
        testWidgets(
          'lays out $count member(s) cleanly inside the rim at ${size.toInt()} px',
          (tester) async {
            final overflowErrors = <FlutterErrorDetails>[];
            final prevOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              overflowErrors.add(details);
            };
            addTearDown(() => FlutterError.onError = prevOnError);

            await tester.pumpWidget(
              _medallionHost(
                RoomMedallion(
                  key: const Key('test-medallion'),
                  members: _members(count),
                  // Omit the last member from roster to verify fallback god.
                  roster: _roster(math.max(0, count - 1)),
                  size: size,
                ),
                textScale: 2.0,
              ),
            );
            await tester.pump();

            expect(overflowErrors, isEmpty);

            final medallionRect = tester.getRect(
              find.byKey(const Key('test-medallion')),
            );
            expect(medallionRect.width, closeTo(size, 0.01));
            expect(medallionRect.height, closeTo(size, 0.01));

            final medallionCentre = medallionRect.center;
            final innerRimRadius = size * (PantheonPainter.rimInner / 64.0);
            final expectedVisible = count > 6 ? 5 : count;

            final slotRects = <Rect>[];
            for (var i = 0; i < expectedVisible; i++) {
              final slotFinder = find.byKey(Key('room-medallion-slot-$i'));
              expect(slotFinder, findsOneWidget);
              slotRects.add(tester.getRect(slotFinder));
            }
            expect(
              find.byKey(Key('room-medallion-slot-$expectedVisible')),
              findsNothing,
            );

            if (count > 6) {
              final overflowFinder = find.byKey(
                const Key('room-medallion-overflow'),
              );
              expect(overflowFinder, findsOneWidget);
              expect(find.text('+${count - 5}'), findsOneWidget);
              slotRects.add(tester.getRect(overflowFinder));
            } else {
              expect(
                find.byKey(const Key('room-medallion-overflow')),
                findsNothing,
              );
            }

            if (count == 1) {
              // Single member is centred inside the coin.
              expect(
                (slotRects.single.center - medallionCentre).distance,
                lessThan(0.1),
              );
            }

            // Every face / overflow disc stays strictly inside the coin's inner rim.
            for (final rect in slotRects) {
              final radius = rect.width / 2;
              final distFromCentre = (rect.center - medallionCentre).distance;
              expect(
                distFromCentre + radius,
                lessThanOrEqualTo(innerRimRadius + 0.05),
              );
            }

            // No two slots overlap.
            for (var i = 0; i < slotRects.length; i++) {
              for (var j = i + 1; j < slotRects.length; j++) {
                final dist =
                    (slotRects[i].center - slotRects[j].center).distance;
                final minDist = slotRects[i].width / 2 + slotRects[j].width / 2;
                expect(dist, greaterThanOrEqualTo(minDist - 0.05));
              }
            }
          },
        );
      }
    }

    testWidgets('shows custom image inside rim and reverts when cleared', (
      tester,
    ) async {
      final pngBytes = base64Decode(botsFixturePng);
      await tester.pumpWidget(
        _medallionHost(
          RoomMedallion(
            members: _members(3),
            roster: _roster(3),
            customImage: pngBytes,
            size: 96,
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('room-medallion-custom-image')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('room-medallion-slot-0')), findsNothing);

      // Clearing customImage restores the member faces in a circle.
      await tester.pumpWidget(
        _medallionHost(
          RoomMedallion(
            members: _members(3),
            roster: _roster(3),
            customImage: null,
            size: 96,
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('room-medallion-custom-image')),
        findsNothing,
      );
      expect(find.byKey(const Key('room-medallion-slot-0')), findsOneWidget);
      expect(find.byKey(const Key('room-medallion-slot-1')), findsOneWidget);
      expect(find.byKey(const Key('room-medallion-slot-2')), findsOneWidget);
    });
  });

  group('RoomImageStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'round trips, isolates per connection, and notifies revision',
      () async {
        final prefs = await SharedPreferences.getInstance();
        const dataUrl = 'data:image/png;base64,$botsFixturePng';
        final expectedBytes = base64Decode(botsFixturePng);
        final revBefore = RoomImageStore.revision.value;

        await RoomImageStore.save(prefs, 'conn-a', 'room-1', dataUrl);
        expect(RoomImageStore.revision.value, greaterThan(revBefore));
        expect(
          RoomImageStore.readBytes(prefs, 'conn-a', 'room-1'),
          expectedBytes,
        );
        expect(RoomImageStore.readBytes(prefs, 'conn-b', 'room-1'), isNull);

        await RoomImageStore.save(prefs, 'conn-b', 'room-1', dataUrl);
        await RoomImageStore.remove(prefs, 'conn-a', 'room-1');
        expect(RoomImageStore.readBytes(prefs, 'conn-a', 'room-1'), isNull);
        expect(
          RoomImageStore.readBytes(prefs, 'conn-b', 'room-1'),
          expectedBytes,
        );

        await RoomImageStore.clearConnection(prefs, 'conn-b');
        expect(RoomImageStore.readAll(prefs, 'conn-b'), isEmpty);
      },
    );

    test(
      'rejects images over per-image size bound and evicts oldest past total cap',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final oversized = Uint8List(roomImageMaxBytes + 1);
        final oversizedUrl = 'data:image/png;base64,${base64Encode(oversized)}';

        await expectLater(
          () => RoomImageStore.save(prefs, 'conn-a', 'room-big', oversizedUrl),
          throwsA(isA<RoomImageTooLarge>()),
        );

        // Save 10 rooms of 220 KiB each (~2.2 MiB > 2 MiB budget) -> oldest evicted.
        final chunk = Uint8List(220 * 1024)..fillRange(0, 220 * 1024, 7);
        final chunkUrl = 'data:image/png;base64,${base64Encode(chunk)}';
        for (var i = 0; i < 10; i++) {
          await RoomImageStore.save(prefs, 'conn-a', 'room-$i', chunkUrl);
        }
        final stored = RoomImageStore.readAll(prefs, 'conn-a');
        expect(stored.containsKey('room-9'), isTrue);
        expect(stored.containsKey('room-0'), isFalse);
        final totalBytes = stored.values.fold<int>(
          0,
          (sum, b) => sum + b.length,
        );
        expect(totalBytes, lessThanOrEqualTo(roomImagesMaxTotalBytes));
      },
    );

    test(
      'device-only room image key matches pantheon backup exclusion precedent',
      () {
        expect(
          ConfigBackupService.isBackedUpKey(roomImagesPrefsKey('conn-a')),
          isFalse,
        );
      },
    );
  });

  group('ng_room_ l10n coverage', () {
    test('every ng_room_ key in app_en.arb exists in all 14 ARB files', () {
      final dir = Directory('lib/l10n');
      final arbFiles =
          dir
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.arb'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(arbFiles, hasLength(14));

      final enMap =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final roomKeys = enMap.keys
          .where((k) => k.startsWith('ng_room_'))
          .toList();
      expect(roomKeys, isNotEmpty);

      for (final file in arbFiles) {
        final decoded =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in roomKeys) {
          expect(
            decoded.containsKey(key),
            isTrue,
            reason: 'Missing $key in ${file.path}',
          );
          expect(
            (decoded[key] as String).trim(),
            isNotEmpty,
            reason: 'Empty $key in ${file.path}',
          );
        }
        if (!file.path.endsWith('app_en.arb')) {
          for (final key in roomKeys) {
            expect(
              decoded.containsKey('@$key'),
              isFalse,
              reason: 'Unexpected @$key metadata in ${file.path}',
            );
          }
        }
      }
    });
  });
}
