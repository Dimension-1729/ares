// Group chat single-host actions wire & widget tests.
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/tui_gateway/contracts/groups_bot_relay.py:228-461`
//   (`RoomDriverStatus`, `RoomLogEvent`, `groups.members.update`,
//    `groups.disband`, `groups.stop`, `groups.continue`, `groups.approve`,
//    `groups.retry`)
// - `hermes-agent/tui_gateway/contracts/canonical.py:644-706`
//   (`groups.attachment.upload`, `groups.attachment.download`, `groups.discard`)
// - `hermes-agent/session_rules/hosted_attachments.py:16-38`
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/composer_primitives.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/strict_authority_gateway.dart';
import 'support/strict_authority_server.dart';

RoomSummary _room({bool disbanded = false}) => RoomSummary.fromJson({
  'room_id': 'room-ops',
  'name': 'Ops Room',
  'members': [
    {
      'member_id': 'workbot',
      'profile': 'workbot',
      'handle': 'workbot',
      'display_name': 'WorkBot',
      'target': {'kind': 'local', 'profile': 'workbot'},
    },
    {
      'member_id': 'researchbot',
      'profile': 'researchbot',
      'handle': 'researchbot',
      'display_name': 'ResearchBot',
      'target': {'kind': 'local', 'profile': 'researchbot'},
    },
  ],
  'revision': 3,
  if (disbanded) 'disbanded_at': 1750000100.0,
});

Widget _roomApp(
  RemoteWorkspaceOwner owner,
  RoomSummary room, {
  Locale? locale,
  double textScale = 1.0,
  double keyboardHeight = 0,
  Future<({String name, String mime, Uint8List bytes})?> Function()?
  pickRoomAttachment,
  Future<String?> Function({
    required String filename,
    required Uint8List bytes,
  })?
  saveRoomAttachment,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      viewInsets: EdgeInsets.only(bottom: keyboardHeight),
    ),
    child: child!,
  ),
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: room,
    pickRoomAttachment: pickRoomAttachment,
    saveRoomAttachment: saveRoomAttachment,
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Group chat RPC wire contracts (Hermes v1.0.0)', () {
    test(
      'approve, continue, retry, discard, attachment upload/download pass strict authority contract check and map -32601 to unsupported',
      () async {
        final api = BotsReviewGateway();
        final checked = <(String, Map<String, dynamic>)>[];
        api.roomOverride = (method, params) {
          checked.add((method, Map<String, dynamic>.from(params)));
          // Validate every outgoing frame against the generated canonical
          // authority wire contract table.
          final verdict = strictAuthorityRefusal(method, params);
          expect(verdict, isNull, reason: 'Contract refused $method: $verdict');

          switch (method) {
            case 'groups.approve':
              return {
                'result': {
                  'approved': true,
                  'result': {'ok': true},
                },
              };
            case 'groups.continue':
              return {
                'result': {
                  'continued': true,
                  'event': {
                    'room_id': 'room-ops',
                    'seq': 10,
                    'event_id': 'ev-cont-1',
                    'kind': 'room.continued',
                    'actor': {'kind': 'user', 'id': 'desktop'},
                    'payload': {
                      'discussion_event_id': params['discussion_event_id'],
                    },
                    'created_at': 1750000010.0,
                  },
                },
              };
            case 'groups.retry':
              return {
                'result': {
                  'retried': true,
                  'task': {
                    'room_id': 'room-ops',
                    'task_id': params['task_id'],
                    'thread_id': 'th-1',
                    'turn_id': 'turn-1',
                    'status': 'queued',
                    'execution_generation': 2,
                    'cancel_generation': 0,
                  },
                },
              };
            case 'groups.discard':
              return {
                'result': {
                  'discarded': true,
                  'task': {
                    'room_id': 'room-ops',
                    'task_id': params['task_id'],
                    'thread_id': 'th-1',
                    'turn_id': 'turn-1',
                    'status': 'discarded',
                    'execution_generation': 1,
                    'cancel_generation': 0,
                  },
                },
              };
            case 'groups.attachment.upload':
              return {
                'result': {
                  'attachment_id': 'att_0123456789abcdef0123456789abcdef',
                  'kind': params['kind'],
                  'name': params['name'],
                  'size': base64Decode(params['data_base64'] as String).length,
                  'mime': params['mime'],
                  'sha256':
                      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
                  'state': 'staged',
                  'created_at': 1750000001.0,
                  'idempotent': false,
                },
              };
            case 'groups.attachment.download':
              return {
                'result': {
                  'attachment_id': params['attachment_id'],
                  'event_id': params['event_id'],
                  'kind': 'file',
                  'name': 'report.txt',
                  'size': 5,
                  'mime': 'text/plain',
                  'sha256':
                      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
                  'state': 'committed',
                  'created_at': 1750000001.0,
                  'idempotent': false,
                  'data_base64': base64Encode(utf8.encode('hello')),
                },
              };
            default:
              return null;
          }
        };

        final owner = botsReviewOwner(api);
        addTearDown(owner.close);
        final target = await owner.pane().bind(owner.route());

        final approveRes = await target.roomApprove(
          'room-ops',
          memberId: 'workbot',
          taskId: 'task-1',
          executionGeneration: 1,
          choice: 'once',
          requestId: 'req-1',
        );
        expect(approveRes['ok'], true);

        final contEvent = await target.roomContinue(
          'room-ops',
          discussionEventId: 'ev-user-1',
        );
        expect(contEvent.kind, 'room.continued');
        expect(contEvent.discussionEventId, 'ev-user-1');

        final retryReceipt = await target.roomRetry(
          'room-ops',
          taskId: 'task-2',
          memberId: 'workbot',
          executionGeneration: 1,
        );
        expect(retryReceipt.status, 'queued');
        expect(retryReceipt.executionGeneration, 2);

        final discardReceipt = await target.roomDiscard(
          'room-ops',
          memberId: 'workbot',
          taskId: 'task-3',
          executionGeneration: 1,
        );
        expect(discardReceipt.status, 'discarded');

        final uploaded = await target.roomAttachmentUpload(
          'room-ops',
          uploadId: 'up-1',
          kind: 'file',
          name: 'report.txt',
          mime: 'text/plain',
          bytes: Uint8List.fromList(utf8.encode('hello')),
        );
        expect(uploaded.attachmentId, 'att_0123456789abcdef0123456789abcdef');
        expect(uploaded.toSendManifest(), {
          'attachment_id': 'att_0123456789abcdef0123456789abcdef',
          'kind': 'file',
          'name': 'report.txt',
          'mime': 'text/plain',
          'size': 5,
        });

        final downloaded = await target.roomAttachmentDownload(
          'room-ops',
          eventId: 'ev-msg-1',
          attachmentId: uploaded.attachmentId,
        );
        expect(utf8.decode(downloaded.bytes), 'hello');

        // Client-side validation rejects invalid choice & oversized upload.
        await expectLater(
          target.roomApprove(
            'room-ops',
            memberId: 'workbot',
            taskId: 'task-1',
            executionGeneration: 1,
            choice: 'always',
            requestId: 'req-1',
          ),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.invalid,
            ),
          ),
        );
        await expectLater(
          target.roomAttachmentUpload(
            'room-ops',
            uploadId: 'up-big',
            kind: 'file',
            name: 'huge.bin',
            mime: 'application/octet-stream',
            bytes: Uint8List(roomMaxAttachmentBytes + 1),
          ),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.invalid,
            ),
          ),
        );

        // Older gateway (-32601) maps cleanly to WorkspaceFailure.unsupported.
        api.roomOverride = (method, _) => {
          'error': {'code': -32601, 'message': 'Method not found: $method'},
        };
        await expectLater(
          target.roomContinue('room-ops', discussionEventId: 'ev-1'),
          throwsA(
            isA<WorkspaceException>().having(
              (e) => e.reason,
              'reason',
              WorkspaceFailure.unsupported,
            ),
          ),
        );
      },
    );

    test('pausedRoomDiscussions tracks grants, stops, and thread fences', () {
      RoomLogEvent ev(int seq, String kind, Map<String, dynamic> payload) =>
          RoomLogEvent.fromJson({
            'seq': seq,
            'event_id': 'ev-$seq',
            'kind': kind,
            'actor': {'kind': 'member', 'id': 'workbot'},
            'payload': payload,
          });

      final events = [
        ev(1, 'message.user', {'thread_id': 't1', 'text': 'go'}),
        ev(2, 'message.member', {'discussion_event_id': 'ev-1', 'text': 'a'}),
        ev(3, 'message.member', {'discussion_event_id': 'ev-1', 'text': 'b'}),
        ev(4, 'room.activity', {
          'status': 'bounded',
          'discussion_event_id': 'ev-1',
          'thread_id': 't1',
        }),
      ];
      final initial = pausedRoomDiscussions(events, 2);
      expect(initial[4]?.count, 2);
      expect(initial[4]?.actionable, isTrue);

      // Once maxContinues == 0, Continue is not actionable.
      expect(pausedRoomDiscussions(events, 0)[4]?.actionable, isFalse);

      // After room.continued, the earlier pause is retired.
      final continued = [
        ...events,
        ev(5, 'room.continued', {'discussion_event_id': 'ev-1'}),
      ];
      expect(pausedRoomDiscussions(continued, 2)[4]?.actionable, isFalse);

      // After room.stop_requested, the pause is fenced.
      final stopped = [...events, ev(5, 'room.stop_requested', {})];
      expect(pausedRoomDiscussions(stopped, 2)[4]?.actionable, isFalse);
    });
  });

  group('BotRoomScreen actions UI', () {
    testWidgets(
      'room approvals: reviewable allows once (no double submit), blocks send, incomplete hides allow once',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway()
          ..roomMethods = [
            ...BotsReviewGateway().roomMethods,
            'groups.approve',
            'groups.retry',
            'groups.discard',
          ];
        final approveGate = Completer<void>();
        var pending = <Map<String, dynamic>>[
          {
            'kind': 'approval',
            'member_id': 'workbot',
            'task_id': 'task-run-1',
            'execution_generation': 2,
            'request_id': 'req-ok',
            'approval': {
              'request_id': 'req-ok',
              'command': 'rm -rf build',
              'description': 'Clean build output',
              'choices': ['once', 'deny'],
            },
          },
          {
            'kind': 'approval',
            'member_id': 'researchbot',
            'task_id': 'task-incomplete',
            'execution_generation': 1,
            'request_id': 'req-missing',
            'approval': {
              'request_id': 'req-missing',
              'command': '',
              'description': 'Opaque action without command',
              'choices': ['once', 'deny'],
            },
          },
        ];

        api.roomOverride = (method, params) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': api.rooms['room-ops'],
                'context': api.roomContexts['room-ops'],
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': pending.isNotEmpty,
                  'counts': {'waiting': pending.length},
                  'pending_actions': pending,
                },
                'change_events': true,
              },
            };
          }
          if (method == 'groups.approve') {
            pending = [
              for (final p in pending)
                if (p['task_id'] != params['task_id']) p,
            ];
            return {
              'result': {
                'approved': true,
                'result': {'ok': true},
              },
            };
          }
          return null;
        };
        // Hold the first groups.approve so a rapid second tap cannot double-submit.
        api.holds['groups.approve:null:'] = approveGate;

        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(_roomApp(owner, _room()));
        await botsShown(
          tester,
          find.byKey(const Key('room-pending-approval-task-run-1')),
        );

        // Send is blocked while a pending approval exists (never bypasses approval).
        expect(
          find.byKey(const Key('room-approval-blocks-send')),
          findsOneWidget,
        );
        final sendBtn = tester.widget<NgComposerSendButton>(
          find.byKey(const Key('room-send-button')),
        );
        expect(sendBtn.onPressed, isNull);

        // Incomplete approval hides Allow once and shows Refresh instead.
        expect(
          find.byKey(const Key('room-approve-once-task-incomplete')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('room-approval-refresh-task-incomplete')),
          findsOneWidget,
        );

        // Tap Allow once twice rapidly while in flight -> only 1 RPC leaves!
        final allowOnce = find.byKey(const Key('room-approve-once-task-run-1'));
        await tester.ensureVisible(allowOnce);
        await tester.tap(allowOnce);
        await tester.pump();
        await tester.tap(allowOnce, warnIfMissed: false);
        await tester.pump();
        expect(api.named('groups.approve').length, 1);

        approveGate.complete();
        await botsStep(tester, 6);

        final call = api.named('groups.approve').single;
        expect(call.params, {
          'room_id': 'room-ops',
          'member_id': 'workbot',
          'task_id': 'task-run-1',
          'execution_generation': 2,
          'choice': 'once',
          'request_id': 'req-ok',
        });
        expect(
          find.byKey(const Key('room-pending-approval-task-run-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'retry and confirmed discard, continue after cap, and attachments upload/send/download',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway()
          ..roomMethods = [
            ...BotsReviewGateway().roomMethods,
            'groups.approve',
            'groups.retry',
            'groups.discard',
            'groups.continue',
            'groups.attachment.upload',
            'groups.attachment.download',
          ];

        var pending = <Map<String, dynamic>>[
          {
            'kind': 'retry',
            'member_id': 'workbot',
            'task_id': 'task-retry-1',
            'execution_generation': 1,
          },
          {
            'kind': 'discard',
            'member_id': 'researchbot',
            'task_id': 'task-discard-1',
            'execution_generation': 3,
          },
        ];
        final logEvents = <Map<String, dynamic>>[
          {
            'seq': 1,
            'event_id': 'ev-u1',
            'kind': 'message.user',
            'actor': {'kind': 'user', 'id': 'desktop'},
            'payload': {
              'thread_id': 'th-1',
              'text': 'Check this spec',
              'attachments': [
                {
                  'attachment_id': 'att_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                  'kind': 'file',
                  'name': 'spec.txt',
                  'mime': 'text/plain',
                  'size': 4,
                },
              ],
            },
          },
          {
            'seq': 2,
            'event_id': 'ev-m1',
            'kind': 'message.member',
            'actor': {
              'kind': 'member',
              'id': 'workbot',
              'display_name': 'WorkBot',
            },
            'payload': {'discussion_event_id': 'ev-u1', 'text': 'Reviewed.'},
          },
          {
            'seq': 3,
            'event_id': 'ev-pause',
            'kind': 'room.activity',
            'actor': {'kind': 'system', 'id': 'driver'},
            'payload': {
              'status': 'bounded',
              'discussion_event_id': 'ev-u1',
              'thread_id': 'th-1',
            },
          },
        ];

        api.roomOverride = (method, params) {
          switch (method) {
            case 'groups.state':
              return {
                'result': {
                  'room': api.rooms['room-ops'],
                  'context': api.roomContexts['room-ops'],
                  'driver_status': {
                    'running': true,
                    'working': false,
                    'blocked': false,
                    'counts': {},
                    'max_continues': 2,
                    'pending_actions': pending,
                  },
                  'change_events': true,
                },
              };
            case 'groups.log':
              return {
                'result': {
                  'events': List<Map<String, dynamic>>.from(logEvents),
                  'cursor': logEvents.length,
                  'latest_seq': logEvents.length,
                  'has_more': false,
                },
              };
            case 'groups.retry':
              pending = [
                for (final p in pending)
                  if (p['task_id'] != params['task_id']) p,
              ];
              return {
                'result': {
                  'retried': true,
                  'task': {
                    'room_id': 'room-ops',
                    'task_id': params['task_id'],
                    'thread_id': 'th-1',
                    'turn_id': 'turn-1',
                    'status': 'queued',
                    'execution_generation': 2,
                    'cancel_generation': 0,
                  },
                },
              };
            case 'groups.discard':
              pending = [
                for (final p in pending)
                  if (p['task_id'] != params['task_id']) p,
              ];
              return {
                'result': {
                  'discarded': true,
                  'task': {
                    'room_id': 'room-ops',
                    'task_id': params['task_id'],
                    'thread_id': 'th-1',
                    'turn_id': 'turn-2',
                    'status': 'discarded',
                    'execution_generation': 3,
                    'cancel_generation': 0,
                  },
                },
              };
            case 'groups.continue':
              logEvents.add({
                'seq': 4,
                'event_id': 'ev-cont',
                'kind': 'room.continued',
                'actor': {'kind': 'user', 'id': 'desktop'},
                'payload': {
                  'discussion_event_id': params['discussion_event_id'],
                },
              });
              return {
                'result': {'continued': true, 'event': logEvents.last},
              };
            case 'groups.attachment.upload':
              return {
                'result': {
                  'attachment_id': 'att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
                  'kind': params['kind'],
                  'name': params['name'],
                  'size': base64Decode(params['data_base64'] as String).length,
                  'mime': params['mime'],
                  'sha256':
                      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
                  'state': 'staged',
                  'created_at': 1750000002.0,
                  'idempotent': false,
                },
              };
            case 'groups.attachment.download':
              return {
                'result': {
                  'attachment_id': params['attachment_id'],
                  'event_id': params['event_id'],
                  'kind': 'file',
                  'name': 'spec.txt',
                  'size': 4,
                  'mime': 'text/plain',
                  'sha256':
                      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
                  'state': 'committed',
                  'created_at': 1750000002.0,
                  'idempotent': false,
                  'data_base64': base64Encode(utf8.encode('SPEC')),
                },
              };
            default:
              return null;
          }
        };

        String? savedFilename;
        Uint8List? savedBytes;
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          _roomApp(
            owner,
            _room(),
            pickRoomAttachment: () async => (
              name: 'notes.pdf',
              mime: 'application/pdf',
              bytes: Uint8List.fromList(utf8.encode('%PDF-1.4')),
            ),
            saveRoomAttachment: ({required filename, required bytes}) async {
              savedFilename = filename;
              savedBytes = bytes;
              return '/tmp/$filename';
            },
          ),
        );
        await botsShown(
          tester,
          find.byKey(const Key('room-retry-task-retry-1')),
        );

        // 1) Retry sends groups.retry with exact attempt identity.
        await tester.tap(find.byKey(const Key('room-retry-task-retry-1')));
        await botsStep(tester, 4);
        expect(api.named('groups.retry').single.params, {
          'room_id': 'room-ops',
          'task_id': 'task-retry-1',
          'member_id': 'workbot',
          'execution_generation': 1,
        });

        // 2) Discard asks confirmation first; cancelling sends nothing; confirming sends groups.discard.
        await tester.tap(find.byKey(const Key('room-discard-task-discard-1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('room-discard-dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('room-discard-cancel')));
        await tester.pumpAndSettle();
        expect(api.named('groups.discard'), isEmpty);

        await tester.tap(find.byKey(const Key('room-discard-task-discard-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('room-discard-confirm')));
        await botsStep(tester, 4);
        expect(api.named('groups.discard').single.params, {
          'room_id': 'room-ops',
          'member_id': 'researchbot',
          'task_id': 'task-discard-1',
          'execution_generation': 3,
        });

        // 3) Upload attachment and send attachment-only message through groups.send.
        final attachBtn = find.byKey(const Key('room-attach-button'));
        await tester.ensureVisible(attachBtn);
        await tester.tap(attachBtn);
        await botsStep(tester, 4);
        final uploadCall = api.named('groups.attachment.upload').single;
        expect(uploadCall.params['kind'], 'pdf');
        expect(uploadCall.params['name'], 'notes.pdf');
        expect(
          find.byKey(
            const Key(
              'room-staged-attachment-att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('room-send-button')));
        await botsStep(tester, 4);
        final sendCall = api.named('groups.send').single;
        expect(sendCall.params['payload'], {
          'text': '',
          'thread_id': sendCall.params['event_id'],
          'attachments': [
            {
              'attachment_id': 'att_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
              'kind': 'pdf',
              'name': 'notes.pdf',
              'mime': 'application/pdf',
              'size': 8,
            },
          ],
        });

        // 4) Download committed log attachment.
        final downloadBtn = find.byKey(
          const Key(
            'room-download-attachment-att_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          ),
        );
        await tester.ensureVisible(downloadBtn);
        await tester.tap(downloadBtn);
        await botsStep(tester, 4);
        expect(savedFilename, 'spec.txt');
        expect(utf8.decode(savedBytes!), 'SPEC');

        // 5) Continue paused discussion.
        final continueBtn = find.byKey(const Key('room-continue-3'));
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await botsStep(tester, 4);
        expect(api.named('groups.continue').single.params, {
          'room_id': 'room-ops',
          'discussion_event_id': 'ev-u1',
        });
        // After room.continued is appended, the Continue button retires.
        expect(find.byKey(const Key('room-continue-3')), findsNothing);
      },
    );

    testWidgets(
      'older gateway hides attach, download, approve, retry, discard, and continue cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway()
          ..roomMethods = [
            'groups.list',
            'groups.state',
            'groups.log',
            'groups.send',
          ];
        api.roomOverride = (method, _) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': api.rooms['room-ops'],
                'context': api.roomContexts['room-ops'],
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': false,
                  'counts': {},
                  'pending_actions': [
                    {
                      'kind': 'retry',
                      'member_id': 'workbot',
                      'task_id': 't-old',
                      'execution_generation': 1,
                    },
                  ],
                },
              },
            };
          }
          return null;
        };

        final owner = botsReviewOwner(api);
        addTearDown(owner.close);
        await tester.pumpWidget(_roomApp(owner, _room()));
        await botsShown(tester, find.byKey(const Key('room-send-button')));

        // Composer parity keeps Plus visible, but unsupported uploads stay disabled.
        expect(
          tester
              .widget<NgComposerAttachButton>(
                find.byKey(const Key('room-attach-button')),
              )
              .onPressed,
          isNull,
        );
        expect(find.byKey(const Key('room-retry-t-old')), findsNothing);
        expect(find.byKey(const Key('room-continue-3')), findsNothing);
      },
    );

    testWidgets(
      'RoomMemberPicker enforces server 6-member cap and BotRoomScreen updates on groups.changed disband',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // 1) RoomMemberPicker caps selection at 6 members.
        final options = [
          for (var i = 1; i <= 7; i++)
            RoomMemberOption(profile: 'bot$i', title: 'Bot $i'),
        ];
        final selected = {'bot1', 'bot2', 'bot3', 'bot4', 'bot5', 'bot6'};
        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: RoomMemberPicker(
                options: options,
                selectedProfiles: selected,
                enabled: true,
                onToggle: (_, _) {},
              ),
            ),
          ),
        );
        final seventhChip = tester.widget<FilterChip>(
          find.byKey(const Key('room-member-chip-bot7')),
        );
        expect(seventhChip.onSelected, isNull);
        final firstChip = tester.widget<FilterChip>(
          find.byKey(const Key('room-member-chip-bot1')),
        );
        expect(firstChip.onSelected, isNotNull);

        // 2) Live groups.changed updates BotRoomScreen when room is disbanded remotely.
        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = null;
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final api = BotsReviewGateway();
        late StrictAuthorityGateway gw;
        late WsClient socket;
        await tester.runAsync(() async {
          gw = await StrictAuthorityGateway.start(
            handler: (method, params) async {
              final res = await api.handle(method, params);
              if (res.containsKey('error')) return {'error': res['error']};
              return res['result'];
            },
          );
          socket = await gw.connect();
        });
        final dashboard = DashboardClient(
          host: '127.0.0.1',
          port: gw.port,
          username: 'fixture',
          password: 'fixture-password',
          gatewayProfile: 'work',
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final owner = RemoteWorkspaceOwner(
          connectionId: 'c-live-room',
          expectedBaseUrl: gw.baseUrl,
          profile: 'work',
          dashboard: dashboard,
          connect: () async => socket,
          ownsSocket: (_) => true,
        );
        addTearDown(() async {
          owner.close();
          await tester.runAsync(() async {
            socket.close();
            await gw.close();
          });
        });

        await tester.pumpWidget(_roomApp(owner, _room()));
        await botsShown(tester, find.byKey(const Key('room-send-button')));
        expect(gw.refused, isEmpty);
        expect(find.byKey(const Key('room-disbanded-banner')), findsNothing);

        api.rooms['room-ops']!['disbanded_at'] = 1750000999.0;
        gw.emit(
          'groups.changed',
          payload: const {
            'room_ids': ['room-ops'],
            'broadcast_id': 'bcast-disband-1',
          },
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        // Advance FakeAsync past LiveChangeRefresher's 300 ms debounce window.
        await tester.pump(const Duration(milliseconds: 350));
        await botsShown(tester, find.byKey(const Key('room-disbanded-banner')));
        await tester.scrollUntilVisible(
          find.byKey(const Key('room-send-button')),
          120,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('room-conversation-list')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          tester
              .widget<NgComposerSendButton>(
                find.byKey(const Key('room-send-button')),
              )
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets(
      'BotRoomScreen renders pending approval, paused discussion, and attachments at 320 px, 2.0x text, Arabic RTL, keyboard up with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prev);

        final api = BotsReviewGateway()
          ..roomMethods = [
            ...BotsReviewGateway().roomMethods,
            'groups.approve',
            'groups.continue',
            'groups.attachment.upload',
            'groups.attachment.download',
          ];
        api.roomOverride = (method, _) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': api.rooms['room-ops'],
                'context': api.roomContexts['room-ops'],
                'driver_status': {
                  'running': true,
                  'working': false,
                  'blocked': true,
                  'counts': {'waiting': 1},
                  'max_continues': 2,
                  'pending_actions': [
                    {
                      'kind': 'approval',
                      'member_id': 'workbot',
                      'task_id': 'task-320',
                      'execution_generation': 1,
                      'request_id': 'req-320',
                      'approval': {
                        'request_id': 'req-320',
                        'command': 'git status --short',
                        'description': 'Inspect git workspace',
                        'choices': ['once', 'deny'],
                      },
                    },
                  ],
                },
              },
            };
          }
          if (method == 'groups.log') {
            return {
              'result': {
                'events': [
                  {
                    'seq': 1,
                    'event_id': 'ev-u1',
                    'kind': 'message.user',
                    'actor': {'kind': 'user', 'id': 'desktop'},
                    'payload': {
                      'thread_id': 'th-1',
                      'text': 'Hello room',
                      'attachments': [
                        {
                          'attachment_id':
                              'att_cccccccccccccccccccccccccccccccc',
                          'kind': 'file',
                          'name':
                              'very-long-attachment-filename-for-320px-layout.txt',
                          'mime': 'text/plain',
                          'size': 12,
                        },
                      ],
                    },
                  },
                  {
                    'seq': 2,
                    'event_id': 'ev-pause',
                    'kind': 'room.activity',
                    'actor': {'kind': 'system', 'id': 'driver'},
                    'payload': {
                      'status': 'bounded',
                      'discussion_event_id': 'ev-u1',
                      'thread_id': 'th-1',
                    },
                  },
                ],
                'cursor': 2,
                'latest_seq': 2,
                'has_more': false,
              },
            };
          }
          return null;
        };

        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        try {
          await tester.pumpWidget(
            _roomApp(
              owner,
              _room(),
              locale: const Locale('ar'),
              textScale: 2.0,
              keyboardHeight: 220,
            ),
          );
          await botsShown(tester, find.text('Ops Room'));
          await botsStep(tester, 4);
          final timeline = find.byKey(const Key('room-conversation-list'));
          // Opening a chat now follows its newest content, not the settings at
          // the start. Verify both controls explicitly from the history start.
          for (final key in [
            'room-continue-2',
            'room-pending-actions-header',
          ]) {
            tester.widget<ListView>(timeline).controller!.jumpTo(0);
            await tester.pump();
            await tester.scrollUntilVisible(
              find.byKey(Key(key)),
              80,
              scrollable: find
                  .descendant(of: timeline, matching: find.byType(Scrollable))
                  .first,
            );
            expect(find.byKey(Key(key)), findsOneWidget);
          }
          await tester.pump();
        } finally {
          FlutterError.onError = prev;
        }
        expect(errors, isEmpty);
      },
    );
  });
}
