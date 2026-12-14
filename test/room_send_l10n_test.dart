// Client presentation fixtures only; no live Room send or gateway is involved.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/room_send_l10n.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_responsive_capture.dart';

const _unsafe =
    'private https://secret.invalid/token=fixture\u001b[31m traceback';
const _capture = ValueKey('room-translated-capture');

Widget _roomApp(
  RemoteWorkspaceOwner owner,
  BotsReviewGateway gateway,
  Locale locale,
) => MaterialApp(
  locale: locale,
  theme: ThemeData(
    fontFamily: 'Geist',
    fontFamilyFallback: const ['RoomArabic'],
  ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: RepaintBoundary(
    key: _capture,
    child: BotRoomScreen(
      owner: owner,
      route: owner.route(),
      connection: botsReviewConnection,
      room: RoomSummary.fromJson(gateway.rooms['room-ops']!),
    ),
  ),
);

BotsReviewGateway _refusingGateway() {
  final gateway = BotsReviewGateway();
  gateway.roomOverride = (method, params) {
    if (method == 'groups.send') {
      return {
        'error': {
          'code': 4123,
          'message': _unsafe,
          'data': {'admitted': false, 'detail': _unsafe},
        },
      };
    }
    if (method == 'groups.state') {
      return {
        'result': {
          'room': gateway.rooms['room-ops'],
          'driver_status': {
            'running': true,
            'working': false,
            'last_error': _unsafe,
          },
          'context': {
            'purpose': '',
            'notes': '',
            'routing': 'everyone',
            'lead_member_id': '',
          },
        },
      };
    }
    return null;
  };
  return gateway;
}

Future<void> _sendFixture(WidgetTester tester) async {
  final input = find.byKey(const Key('room-message-input'));
  await botsStep(tester, 6);
  await tester.scrollUntilVisible(
    input,
    220,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('room-pinned-composer')),
          matching: find.byType(Scrollable),
        )
        .first,
    maxScrolls: 30,
  );
  await tester.ensureVisible(input);
  await tester.enterText(input, 'synthetic retained draft');
  final send = find.byKey(const Key('room-send-button'));
  await tester.ensureVisible(send);
  await tester.tap(send);
  await botsStep(tester, 4);
}

Future<void> _captureError(WidgetTester tester, String label) async {
  final path = Platform.environment['ARES_BROWSER_ZOOM_CAPTURE'];
  if (path == null) return;
  await tester.ensureVisible(find.byKey(const Key('room-send-error')));
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_capture),
  );
  await tester.runAsync(() async {
    final picture = await boundary.toImage(pixelRatio: 2);
    final data = await picture.toByteData(format: ui.ImageByteFormat.png);
    await Directory(path).create(recursive: true);
    await File(
      '$path/room-error-$label-synthetic.png',
    ).writeAsBytes(data!.buffer.asUint8List());
    picture.dispose();
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final arabic = File('/System/Library/Fonts/GeezaPro.ttc');
    if (arabic.existsSync()) {
      await (FontLoader('RoomArabic')..addFont(
            Future.value(ByteData.sublistView(await arabic.readAsBytes())),
          ))
          .load();
    }
  });

  for (final locale in AppLocalizations.supportedLocales) {
    test(
      'safe Room explanations and typed RPC placeholders in $locale',
      () async {
        final l = await AppLocalizations.delegate.load(locale);
        for (final (code, reason, expected) in <(int, String?, String)>[
          (-32601, null, l.ng_room_send_unsupported),
          (401, null, l.ng_room_send_denied),
          (403, null, l.ng_room_send_denied),
          (5124, null, l.ng_room_send_owner_unreachable),
          (4123, 'permission_denied', l.ng_room_send_worker_unavailable),
          (
            999,
            'runtime_coordination_required',
            l.ng_room_send_runtime_required,
          ),
          (999, 'permission_denied', l.ng_room_send_account_denied),
          (999, 'profile_mismatch', l.ng_room_send_account_denied),
          (999, 'pending_approval', l.ng_room_send_approval_pending),
          (999, 'room_approval_pending', l.ng_room_send_approval_pending),
          (999, 'room_not_found', l.ng_room_send_room_missing),
          (999, _unsafe, l.ng_room_send_unconfirmed),
        ]) {
          expect(localizedRoomSendExplanation(l, code, reason), expected);
        }
        for (final admitted in <bool?>[false, null, true]) {
          final failure = RoomSendFailurePresentation(
            code: 4123,
            reason: _unsafe,
            admitted: admitted,
          );
          final text = failure.localize(l);
          expect(text, contains('4123'));
          expect(
            text,
            contains(
              admitted == false
                  ? l.ng_room_send_not_admitted
                  : l.ng_room_send_unknown_kept,
            ),
          );
          expect(text, isNot(contains('secret.invalid')));
          expect(text, isNot(contains('token=')));
          expect(text, isNot(contains('\u001b')));
          expect(text, isNot(contains('traceback')));
        }
      },
    );
  }

  test(
    'all 14 ARBs retain new translated keys and exact placeholder types',
    () {
      final request =
          jsonDecode(
                File(
                  'artifacts/room-send/l10n-request.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final keys = (request['entries'] as Map).keys.cast<String>().toList();
      keys.addAll([
        'ng_host_browser_zoom_in',
        'ng_host_browser_zoom_out',
        'ng_host_browser_zoom_reset',
      ]);
      final paths = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.arb'))
          .toList();
      expect(paths.length, 15);
      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final placeholders = RegExp(r'\{([A-Za-z_][A-Za-z_0-9]*)\}');
      for (final file in paths) {
        final arb = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        for (final key in keys) {
          expect(arb[key], isA<String>(), reason: '${file.path}: $key');
          expect((arb[key] as String).trim(), isNotEmpty);
          expect(
            placeholders
                .allMatches(arb[key] as String)
                .map((m) => m[1])
                .toSet(),
            placeholders.allMatches(en[key] as String).map((m) => m[1]).toSet(),
          );
          if (!file.path.endsWith('app_en.arb') &&
              key != 'ng_room_send_rpc_code') {
            expect(
              arb[key],
              isNot(en[key]),
              reason: '${file.path}: untranslated $key',
            );
          }
        }
        if (file.path.endsWith('app_en.arb')) {
          final typed = arb['@ng_room_send_rpc_code']['placeholders'];
          expect(typed['explanation']['type'], 'String');
          expect(typed['code']['type'], 'int');
        } else {
          expect(
            arb.containsKey('@ng_room_send_rpc_code'),
            isFalse,
            reason:
                '${file.path}: placeholder metadata belongs in English only',
          );
        }
      }
    },
  );

  testWidgets(
    'visible Room error follows locale changes without another send',
    (tester) async {
      final gateway = _refusingGateway();
      final owner = botsReviewOwner(gateway);
      await tester.pumpWidget(_roomApp(owner, gateway, const Locale('en')));
      await _sendFixture(tester);
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      var text = tester
          .widget<Text>(find.byKey(const Key('room-send-error')))
          .data!;
      expect(text, contains(en.ng_room_send_worker_unavailable));
      expect(find.textContaining('secret.invalid'), findsNothing);
      final attempts = gateway.calls
          .where((call) => call.method == 'groups.send')
          .length;
      await tester.pumpWidget(_roomApp(owner, gateway, const Locale('de')));
      await tester.pumpAndSettle();
      final de = await AppLocalizations.delegate.load(const Locale('de'));
      text = tester
          .widget<Text>(find.byKey(const Key('room-send-error')))
          .data!;
      expect(text, contains(de.ng_room_send_worker_unavailable));
      expect(text, contains(de.ng_room_send_not_admitted));
      expect(text, contains('4123'));
      expect(
        gateway.calls.where((call) => call.method == 'groups.send').length,
        attempts,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('room-message-input')))
            .controller!
            .text,
        'synthetic retained draft',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('room-header-medallion')),
        -220,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-pinned-composer')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(de.ng_room_execution_problem), findsOneWidget);
      expect(find.textContaining('traceback'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final locale in [const Locale('de'), const Locale('ar')]) {
    testWidgets('translated inline Room refusal fits 320px at 2x in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final gateway = _refusingGateway();
      final owner = botsReviewOwner(gateway);
      await tester.pumpWidget(_roomApp(owner, gateway, locale));
      await _sendFixture(tester);
      final error = find.byKey(const Key('room-send-error'));
      await tester.scrollUntilVisible(
        error,
        -180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-pinned-composer')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
      final bounds = tester.getRect(error);
      expect(bounds.width, lessThanOrEqualTo(320));
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(320));
      final l = await AppLocalizations.delegate.load(locale);
      expect(
        tester.widget<Text>(error).data,
        contains(l.ng_room_send_worker_unavailable),
      );
      expect(tester.widget<Text>(error).data, contains('4123'));
      expect(find.textContaining('secret.invalid'), findsNothing);
      expect(tester.takeException(), isNull);
      await _captureError(tester, '$locale-320-2x');
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const Key('room-pinned-composer')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final errorBottomInContent =
          tester.getRect(error).bottom + scroll.position.pixels;
      final recheck = find.byKey(const Key('room-send-recheck'));
      await tester.scrollUntilVisible(
        recheck,
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-pinned-composer')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(recheck).top + scroll.position.pixels,
        greaterThanOrEqualTo(errorBottomInContent),
      );
      expect(tester.widget<TextButton>(recheck).onPressed, isNotNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
