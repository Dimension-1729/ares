import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/ui/composer_primitives.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/bots_review_fixture.dart';

// Canonical source: methods_groups.py:202-237,484-496 and
// hosted_room_service.py:1011-1040. These are isolated contract fixtures,
// not evidence of the user's live gateway accepting or refusing a message.
void main() {
  _extraTests();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'worker refusal retains typed gateway code instead of generic unavailable',
    () async {
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) => method == 'groups.send'
            ? {
                'error': {
                  'code': 4123,
                  'message':
                      'Group Chat worker is unavailable. Restart the Hermes gateway and try again.',
                  'data': {'admitted': false},
                },
              }
            : null;
      final owner = botsReviewOwner(gateway);
      final pane = owner.pane();
      final target = await pane.bind(owner.route());
      await expectLater(
        target.roomSend('room-ops', {'text': 'fixture'}, eventId: 'intent-1'),
        throwsA(
          isA<RoomRefusal>()
              .having((e) => e.code, 'code', 4123)
              .having((e) => e.message, 'safe explanation', contains('worker')),
        ),
      );
      pane.close();
    },
  );
  test('missing acceptance flag is not delivery confirmation', () {
    expect(
      RoomSendResult.fromJson({'client_event_id': 'intent-1'}).accepted,
      isFalse,
    );
  });
  testWidgets(
    'lost reply retains draft and retries the same id without duplicate admission',
    (tester) async {
      final gateway = BotsReviewGateway();
      final ids = <String>[];
      final committed = <String>{};
      gateway.roomOverride = (method, params) {
        if (method != 'groups.send') return null;
        final id = params['event_id'] as String;
        ids.add(id);
        committed.add(id);
        if (ids.length == 1) {
          throw TimeoutException(
            'private https://secret.invalid/token=fixture',
          );
        }
        return {
          'result': {
            'client_event_id': id,
            'accepted': true,
            'driver_started': true,
          },
        };
      };
      final owner = botsReviewOwner(gateway);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BotRoomScreen(
            owner: owner,
            route: owner.route(),
            connection: botsReviewConnection,
            room: RoomSummary.fromJson(gateway.rooms['room-ops']!),
          ),
        ),
      );
      await botsShown(tester, find.byKey(const Key('room-message-input')));
      final input = find.byKey(const Key('room-message-input'));
      await tester.ensureVisible(input);
      await tester.enterText(input, 'fixture draft');
      await tester.ensureVisible(find.byKey(const Key('room-send-button')));
      await tester.tap(find.byKey(const Key('room-send-button')));
      await botsStep(tester);
      expect(find.byKey(const Key('room-send-error')), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, 'fixture draft');
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
      expect(find.textContaining('secret.invalid'), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('room-send-button')));
      await tester.tap(find.byKey(const Key('room-send-button')));
      await botsStep(tester);
      expect(ids.length, 2);
      expect(ids[1], ids[0]);
      expect(committed.length, 1);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _HeldGateway extends BotsReviewGateway {
  final reply = Completer<Map<String, dynamic>>();
  Map<String, dynamic>? sent;
  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) {
    if (method != 'groups.send') return super.handle(method, params);
    sent = Map.of(params);
    calls.add(BotsReviewCall(method, Map.of(params)));
    return reply.future;
  }
}

Widget _roomApp(
  RemoteWorkspaceOwner owner,
  BotsReviewGateway gateway, {
  String roomId = 'room-ops',
  bool attachment = false,
}) => RepaintBoundary(
  key: const Key('fixture-capture'),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: BotRoomScreen(
      owner: owner,
      route: owner.route(),
      connection: botsReviewConnection,
      room: RoomSummary.fromJson({
        ...gateway.rooms['room-ops']!,
        'room_id': roomId,
      }),
      pickRoomAttachment: attachment
          ? () async => (
              name: 'fixture.pdf',
              mime: 'application/pdf',
              bytes: Uint8List.fromList(utf8.encode('%PDF-1.4')),
            )
          : null,
    ),
  ),
);
Future<void> _sendFixture(WidgetTester tester) async {
  final button = find.byKey(const Key('room-send-button'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await botsStep(tester, 4);
}

Future<void> _draftFixture(WidgetTester tester) async {
  final input = find.byKey(const Key('room-message-input'));
  await botsShown(tester, input);
  await tester.ensureVisible(input);
  await tester.enterText(input, 'fixture draft');
}

void _extraTests() {
  for (final reason in [
    'runtime_coordination_required',
    'permission_denied',
    'profile_mismatch',
  ]) {
    test('canonical owner reason in message is allowlisted: $reason', () async {
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) => method == 'groups.send'
            ? {
                'error': {
                  'code': 4000,
                  'message': reason,
                  'data': {'admitted': false},
                },
              }
            : null;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      final pane = owner.pane();
      final target = await pane.bind(owner.route());
      await expectLater(
        target.roomSend('room-ops', {'text': 'fixture'}, eventId: 'intent'),
        throwsA(
          isA<RoomRefusal>()
              .having((e) => e.reasonCode, 'canonical reason', reason)
              .having((e) => e.admitted, 'not admitted', false)
              .having(
                (e) => e.message,
                'actionable',
                contains(
                  reason == 'runtime_coordination_required'
                      ? 'worker'
                      : 'permissions',
                ),
              ),
        ),
      );
      pane.close();
    });
  }
  testWidgets(
    'approval state blocks dispatch without claiming worker readiness',
    (tester) async {
      final gateway = BotsReviewGateway();
      gateway.roomOverride = (method, params) => method == 'groups.state'
          ? {
              'result': {
                'room': gateway.rooms['room-ops'],
                'context': gateway.roomContexts['room-ops'],
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': true,
                  'counts': {},
                  'pending_actions': [
                    {
                      'kind': 'approval',
                      'member_id': 'workbot',
                      'task_id': 'task-1',
                      'execution_generation': 1,
                      'request_id': 'req-1',
                      'status': 'pending_approval',
                    },
                  ],
                },
              },
            }
          : null;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      await tester.pumpWidget(_roomApp(owner, gateway));
      await botsStep(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('room-message-input')),
        250,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-pinned-composer')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await botsShown(tester, find.byKey(const Key('room-message-input')));
      expect(
        find.byKey(const Key('room-approval-blocks-send')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<NgComposerSendButton>(
              find.byKey(const Key('room-send-button')),
            )
            .onPressed,
        isNull,
      );
      expect(gateway.named('groups.send'), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  for (final scenario
      in <
        ({
          String name,
          int code,
          String? reason,
          bool? admitted,
          String explanation,
        })
      >[
        (
          name: 'worker absent',
          code: 4123,
          reason: null,
          admitted: false,
          explanation: 'worker',
        ),
        (
          name: 'unsupported',
          code: -32601,
          reason: null,
          admitted: false,
          explanation: 'support',
        ),
        (
          name: 'permission denied',
          code: 403,
          reason: null,
          admitted: false,
          explanation: 'permissions',
        ),
        (
          name: 'forwarded owner unreachable',
          code: 5124,
          reason: null,
          admitted: null,
          explanation: 'owns this room',
        ),
        (
          name: 'post-commit validation error is unknown',
          code: 5112,
          reason: 'invalid_params',
          admitted: null,
          explanation: 'confirm',
        ),
        (
          name: 'unsafe gateway data',
          code: 5112,
          reason: 'https://private.invalid/Bearer_SECRET',
          admitted: null,
          explanation: 'confirm',
        ),
      ]) {
    test('safe typed send refusal: ${scenario.name}', () async {
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) => method == 'groups.send'
            ? {
                'error': {
                  'code': scenario.code,
                  'message':
                      '\u001b[31mTraceback https://private.invalid token=SECRET',
                  'data': {
                    'reason': scenario.reason,
                    'detail': 'Bearer SECRET /private/config',
                    if (scenario.admitted != null)
                      'admitted': scenario.admitted,
                  },
                },
              }
            : null;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      final pane = owner.pane();
      final target = await pane.bind(owner.route());
      await expectLater(
        target.roomSend('room-ops', {'text': 'fixture'}, eventId: 'intent'),
        throwsA(
          isA<RoomRefusal>()
              .having((e) => e.code, 'code', scenario.code)
              .having((e) => e.admitted, 'admission proof', scenario.admitted)
              .having(
                (e) => e.message,
                'safe text',
                contains(scenario.explanation),
              )
              .having(
                (e) =>
                    e.message.contains('SECRET') ||
                    e.message.contains('private.invalid'),
                'no leaked server diagnostics',
                false,
              )
              .having((e) => e.detail, 'raw detail discarded', isNull),
        ),
      );
      pane.close();
    });
  }
  for (final receipt in [
    <String, dynamic>{},
    {'accepted': false, 'client_event_id': 'intent'},
    {'accepted': true, 'client_event_id': 'different-intent'},
  ]) {
    test('unconfirmed receipt retains uncertainty: $receipt', () async {
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) =>
            method == 'groups.send' ? {'result': receipt} : null;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      final pane = owner.pane();
      final target = await pane.bind(owner.route());
      await expectLater(
        target.roomSend('room-ops', {'text': 'fixture'}, eventId: 'intent'),
        throwsA(isA<WorkspaceException>()),
      );
      pane.close();
    });
  }
  testWidgets(
    'worker refusal is persistent, safe, and recheck performs reads only (fixture capture)',
    (tester) async {
      final gateway = BotsReviewGateway()
        ..roomOverride = (method, params) => method == 'groups.send'
            ? {
                'error': {
                  'code': 4123,
                  'message': 'Traceback private endpoint SECRET',
                  'data': {'admitted': false},
                },
              }
            : null;
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        final root =
            Platform.environment['FLUTTER_ROOT'] ??
            '/opt/homebrew/share/flutter';
        final geist = await File(
          'assets/fonts/geist/Geist-Regular.ttf',
        ).readAsBytes();
        await (FontLoader(
          'Geist',
        )..addFont(Future.value(ByteData.sublistView(geist)))).load();
        for (final family in ['Roboto', 'MaterialIcons']) {
          final file = File(
            '$root/bin/cache/artifacts/material_fonts/${family == 'Roboto' ? 'Roboto-Regular.ttf' : 'MaterialIcons-Regular.otf'}',
          );
          await (FontLoader(family)..addFont(
                Future.value(ByteData.sublistView(await file.readAsBytes())),
              ))
              .load();
        }
      });
      await tester.pumpWidget(_roomApp(owner, gateway));
      await _draftFixture(tester);
      await _sendFixture(tester);
      await tester.pump(const Duration(seconds: 8));
      expect(find.byKey(const Key('room-send-error')), findsOneWidget);
      expect(find.textContaining('SECRET'), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('room-message-input')))
            .controller!
            .text,
        'fixture draft',
      );
      expect(
        tester
            .widget<NgComposerSendButton>(
              find.byKey(const Key('room-send-button')),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.byKey(const Key('room-send-error')));
      await tester.pump();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('fixture-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'artifacts/room-send/worker-refusal-fixture.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      await tester.tap(find.byKey(const Key('room-send-recheck')));
      await botsStep(tester);
      expect(gateway.named('groups.send').length, 1);
      expect(
        tester
            .widget<NgComposerSendButton>(
              find.byKey(const Key('room-send-button')),
            )
            .onPressed,
        isNotNull,
      );
      expect(gateway.named('groups.state').length, greaterThan(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('definitive capability absence blocks send before dispatch', (
    tester,
  ) async {
    final gateway = BotsReviewGateway()..roomMethods.remove('groups.send');
    final owner = botsReviewOwner(gateway);
    addTearDown(owner.close);
    await tester.pumpWidget(_roomApp(owner, gateway));
    await _draftFixture(tester);
    expect(find.byKey(const Key('room-send-error')), findsOneWidget);
    expect(
      tester
          .widget<NgComposerSendButton>(
            find.byKey(const Key('room-send-button')),
          )
          .onPressed,
      isNull,
    );
    expect(gateway.named('groups.send'), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final switchKind in [
    'new draft',
    'room',
    'owner',
    'account',
    'dispose',
  ]) {
    testWidgets('held acceptance cannot affect replacement: $switchKind', (
      tester,
    ) async {
      final gateway = _HeldGateway();
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      await tester.pumpWidget(_roomApp(owner, gateway));
      await _draftFixture(tester);
      await _sendFixture(tester);
      final sent = gateway.sent!;
      final readsBefore = gateway.named('groups.state').length;
      if (switchKind == 'new draft') {
        final field = tester.widget<TextField>(
          find.byKey(const Key('room-message-input')),
        );
        expect(field.readOnly, isTrue);
        field.controller!.text = 'new draft';
      } else if (switchKind == 'room') {
        await tester.pumpWidget(_roomApp(owner, gateway, roomId: 'room-new'));
        await botsStep(tester);
        await _draftFixture(tester);
      } else if (switchKind == 'owner') {
        final replacement = botsReviewOwner(gateway);
        addTearDown(replacement.close);
        await tester.pumpWidget(_roomApp(replacement, gateway));
        await botsStep(tester);
        await _draftFixture(tester);
      } else if (switchKind == 'account') {
        final lease = ConnectionMutationBarrier.begin(['c-bots']);
        addTearDown(lease.release);
        await tester.pump();
      } else {
        await tester.pumpWidget(const SizedBox.shrink());
      }
      final readsAfterSwitch = gateway.named('groups.state').length;
      gateway.reply.complete({
        'result': {
          'accepted': true,
          'client_event_id': sent['event_id'],
          'driver_started': true,
        },
      });
      await botsStep(tester);
      expect(tester.takeException(), isNull);
      if (const ['new draft', 'room', 'owner'].contains(switchKind)) {
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('room-message-input')))
              .focusNode!
              .hasFocus,
          isTrue,
        );
      }
      if (switchKind == 'new draft') {
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('room-message-input')))
              .controller!
              .text,
          'new draft',
        );
        expect(gateway.named('groups.state').length, greaterThan(readsBefore));
      } else {
        expect(gateway.named('groups.state').length, readsAfterSwitch);
        if (switchKind == 'room') {
          expect(
            tester
                .widget<TextField>(find.byKey(const Key('room-message-input')))
                .controller!
                .text,
            'fixture draft',
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
    'transport uncertainty retains attachment manifest and locks edits until exact receipt',
    (tester) async {
      final gateway = BotsReviewGateway()
        ..roomMethods.add('groups.attachment.upload');
      final payloads = <Map<String, dynamic>>[];
      gateway.roomOverride = (method, params) {
        if (method == 'groups.attachment.upload') {
          return {
            'result': {
              'attachment_id': 'att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
              'kind': 'pdf',
              'name': 'fixture.pdf',
              'mime': 'application/pdf',
              'size': 8,
            },
          };
        }
        if (method != 'groups.send') return null;
        payloads.add(Map.of(params));
        if (payloads.length == 1) throw TimeoutException('fixture disconnect');
        return {
          'result': {
            'client_event_id': params['event_id'],
            'accepted': true,
            'driver_started': true,
          },
        };
      };
      final owner = botsReviewOwner(gateway);
      addTearDown(owner.close);
      await tester.pumpWidget(_roomApp(owner, gateway, attachment: true));
      await _draftFixture(tester);
      final attach = find.byKey(const Key('room-attach-button'));
      await tester.ensureVisible(attach);
      await tester.tap(attach);
      await botsStep(tester);
      expect(
        find.byKey(
          const Key(
            'room-staged-attachment-att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          ),
        ),
        findsOneWidget,
      );
      await _sendFixture(tester);
      expect(
        find.byKey(
          const Key(
            'room-staged-attachment-att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('room-message-input')))
            .readOnly,
        isTrue,
      );
      await _sendFixture(tester);
      expect(payloads.length, 2);
      expect(payloads[1], payloads[0]);
      expect(
        find.byKey(
          const Key(
            'room-staged-attachment-att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          ),
        ),
        findsNothing,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('room-message-input')))
            .controller!
            .text,
        isEmpty,
      );
      expect(gateway.named('groups.log').length, greaterThan(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
