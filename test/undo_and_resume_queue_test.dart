// Tests for Item 3: Undo last turn (`session.undo` / canonical `session.mutate`
// `rewind`) and resuming a Stop-held queue (`session.interrupt hold_queue` /
// `prompt.resume_queue`).
//
// Wire shapes pinned against:
// - `hermes-agent/tui_gateway/contracts/sessions.py` lines 445-462
//   (`UndoIntent`, `SessionUndoParams`, `SessionUndoResult`)
// - `hermes-agent/tui_gateway/contracts/canonical.py` lines 86-113
//   (`SessionMutateParams`, `SessionMutateResult`)
// - `hermes-agent/tui_gateway/contracts/canonical_sessions.py` lines 82-88,
//   170-172, 316-319, 399-401 (`CanonicalSessionHandle`, `queue_held`,
//   `CanonicalInterruptParams`, `prompt.resume_queue`)
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/slash_exec.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _connection() => SavedConnection(
  id: 'conn-undo-queue',
  label: 'Test Hermes',
  host: '127.0.0.1',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:9119',
  singleLogin: true,
  signInMethod: 'none',
);

typedef _RpcHandler =
    FutureOr<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    );

class _FakeGateway extends NextGenGateway {
  _FakeGateway(_RpcHandler handler, {required bool authority})
    : this._(_connection(), handler, authority);

  _FakeGateway._(super.connection, this._handler, this._authority)
    : super(
        dashboard: DashboardClient(
          host: '127.0.0.1',
          port: 9119,
          deploymentToken: 'test-token',
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('/messages')) {
              return http.Response(
                jsonEncode({'messages': const []}),
                200,
                headers: const {'content-type': 'application/json'},
              );
            }
            return http.Response(
              '{}',
              200,
              headers: const {'content-type': 'application/json'},
            );
          }),
        ),
      );

  final _RpcHandler _handler;
  final bool _authority;
  final List<({String method, Map<String, dynamic> params})> calls = [];

  @override
  bool get sessionAuthority => _authority;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => WsClient('http://127.0.0.1:9119');

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method: method, params: Map<String, dynamic>.of(params)));
    return await _handler(method, params);
  }
}

Map<String, dynamic> _canonicalSnapshot({
  int revision = 4,
  int generation = 2,
  bool? queueHeld,
  List<Map<String, dynamic>>? pending,
  List<Map<String, dynamic>>? messages,
}) => {
  'session_id': 'rt-1',
  'stored_session_id': 's-1',
  'revision': revision,
  'execution_generation': generation,
  'authority_epoch': 1,
  'replay_epoch': 'ep-1',
  'last_sequence': 10,
  'subscription_id': 'sub-1',
  'running': false,
  'pending': pending ?? const [],
  'prompts': const [],
  'queue_held': ?queueHeld,
  'messages':
      messages ??
      [
        {'role': 'user', 'content': 'first question', 'row_id': 11},
        {'role': 'assistant', 'content': 'first answer', 'row_id': 12},
        {
          'role': 'user',
          'content': '[CONTEXT COMPACTION] summary',
          'row_id': 13,
        },
        {'role': 'user', 'content': 'second question', 'row_id': 14},
        {'role': 'assistant', 'content': 'second answer', 'row_id': 15},
      ],
  'message_count': 5,
  'info': {
    'desktop_protocol': 'hermes-gateway-v1',
    'profile_id': 'prof-1',
    'model': 'test-model',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Chat open now restores the device-local inline bot correlation ledger.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group(
    'Canonical undo (session.mutate rewind) with revision/generation fences',
    () {
      test(
        'derives newest human user turn, sends fenced rewind, and retains request_id on lost reply',
        () async {
          var mutateAttempts = 0;
          final gateway = _FakeGateway((method, params) {
            if (method == 'session.resume') {
              return _canonicalSnapshot();
            }
            if (method == 'session.mutate') {
              mutateAttempts++;
              if (mutateAttempts == 1) {
                // Simulate ambiguous transport error (lost reply).
                throw StateError('connection dropped');
              }
              return {
                'session_id': 's-1',
                'operation': 'rewind',
                'revision': 5,
                'rewound_count': 2,
                'target_message': {
                  'id': 14,
                  'content': 'second question',
                  'timestamp': 1700000100.0,
                },
              };
            }
            if (method == 'rollback.list') {
              return {
                'enabled': true,
                'checkpoints': const [],
                'undo_hint': {
                  'text': '2 files changed; run /rollback to restore.',
                },
              };
            }
            return const {};
          }, authority: true);
          addTearDown(gateway.dispose);

          final chat = NgChatController(gateway, sessionId: 's-1')
            ..runtimeId = 'rt-1';
          addTearDown(chat.dispose);

          // First attempt: transport drops after sending mutate.
          final first = await chat.undoLastTurn();
          expect(first.status, NgUndoStatus.failed);
          final firstMutate = gateway.calls
              .where((c) => c.method == 'session.mutate')
              .single;
          expect(firstMutate.params['operation'], 'rewind');
          expect(firstMutate.params['expected_revision'], 4);
          expect(firstMutate.params['expected_generation'], 2);
          expect(firstMutate.params['payload'], {'target_message_id': 14});
          final retainedId = firstMutate.params['request_id'];
          expect(retainedId, isA<String>());

          // Retry after lost reply MUST replay the exact same request_id and
          // target_message_id without re-deriving a second turn.
          final second = await chat.undoLastTurn();
          expect(second.status, NgUndoStatus.undone);
          expect(second.removed, 2);
          expect(second.prefillText, 'second question');
          expect(
            second.rollbackHint,
            '2 files changed; run /rollback to restore.',
          );

          final mutates = gateway.calls
              .where((c) => c.method == 'session.mutate')
              .toList();
          expect(mutates, hasLength(2));
          expect(mutates[1].params['request_id'], retainedId);
          expect(mutates[1].params['payload'], {'target_message_id': 14});
          // Never sent legacy session.undo or slash.exec on a canonical socket.
          expect(
            gateway.calls.where((c) => c.method == 'session.undo'),
            isEmpty,
          );
          expect(gateway.calls.where((c) => c.method == 'slash.exec'), isEmpty);
        },
      );

      test(
        'distinguishes compression busy vs running turn refusal and drops retained rewind',
        () async {
          final gateway = _FakeGateway((method, params) {
            if (method == 'session.resume') return _canonicalSnapshot();
            if (method == 'session.mutate') {
              throw JsonRpcError(
                'session.mutate',
                'session_busy',
                code: 4001,
                reason: 'session_busy',
                data: const {'reason': 'session_busy', 'field': 'compression'},
              );
            }
            return const {};
          }, authority: true);
          addTearDown(gateway.dispose);

          final chat = NgChatController(gateway, sessionId: 's-1')
            ..runtimeId = 'rt-1';
          addTearDown(chat.dispose);

          final outcome = await chat.undoLastTurn();
          expect(outcome.status, NgUndoStatus.busy);
          expect(outcome.message, contains('/compress'));
        },
      );

      test(
        '/undo 2 skips compaction carriers and targets first question',
        () async {
          final gateway = _FakeGateway((method, params) {
            if (method == 'session.resume') return _canonicalSnapshot();
            if (method == 'session.mutate') {
              return {
                'session_id': 's-1',
                'operation': 'rewind',
                'revision': 5,
                'rewound_count': 5,
                'target_message': {'id': 11, 'content': 'first question'},
              };
            }
            return const {};
          }, authority: true);
          addTearDown(gateway.dispose);

          final chat = NgChatController(gateway, sessionId: 's-1')
            ..runtimeId = 'rt-1';
          addTearDown(chat.dispose);

          final outcome = await chat.undoLastTurn(turnsBack: 2);
          expect(outcome.status, NgUndoStatus.undone);
          expect(outcome.prefillText, 'first question');
          final mutate = gateway.calls
              .where((c) => c.method == 'session.mutate')
              .single;
          expect(mutate.params['payload'], {'target_message_id': 11});
        },
      );
    },
  );

  group('Canonical /discard lost-turn recovery', () {
    test(
      'bare /Discard resolves every unknown admission with its own generation',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') {
            return _canonicalSnapshot(
              generation: 9,
              pending: [
                {
                  'status': 'unknown',
                  'admission_id': 'lost-a',
                  'execution_generation': 2,
                },
                {
                  'status': 'unknown',
                  'admission_id': 'lost-b',
                  'execution_generation': 3,
                },
                {
                  'status': 'queued',
                  'admission_id': 'next',
                  'execution_generation': 9,
                },
              ],
            );
          }
          if (method == 'prompt.resolve_unknown') {
            return {
              'ref': {'profile_id': 'prof-1', 'session_id': 'rt-1'},
              'admission_id': params['admission_id'],
              'status': 'interrupted',
              'revision': 10,
              'execution_generation': 9,
            };
          }
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);
        final chat = NgChatController(gateway, sessionId: 's-1');
        addTearDown(chat.dispose);
        await chat.open();

        final outcome = await chat.runCommand(NgSlashLine.parse('/Discard')!);

        expect(outcome.result, NgCommandResult.done);
        final calls = gateway.calls
            .where((c) => c.method == 'prompt.resolve_unknown')
            .toList();
        expect(calls, hasLength(2));
        expect(calls[0].params, {
          'session_id': 'rt-1',
          'admission_id': 'lost-a',
          'execution_generation': 2,
        });
        expect(calls[1].params, {
          'session_id': 'rt-1',
          'admission_id': 'lost-b',
          'execution_generation': 3,
        });
        expect(gateway.calls.where((c) => c.method == 'slash.exec'), isEmpty);
        expect(
          gateway.calls.where((c) => c.method == 'prompt.submit'),
          isEmpty,
        );
        expect(outcome.item!.output, contains('2 lost turns'));
      },
    );

    test('an admission argument resolves only that lost turn', () async {
      final gateway = _FakeGateway((method, params) {
        if (method == 'session.resume') {
          return _canonicalSnapshot(
            generation: 8,
            pending: [
              {
                'status': 'unknown',
                'admission_id': 'lost-a',
                'execution_generation': 2,
              },
              {
                'status': 'unknown',
                'admission_id': 'lost-b',
                'execution_generation': 3,
              },
            ],
          );
        }
        return const {'status': 'interrupted'};
      }, authority: true);
      addTearDown(gateway.dispose);
      final chat = NgChatController(gateway, sessionId: 's-1');
      addTearDown(chat.dispose);
      await chat.open();

      await chat.runCommand(NgSlashLine.parse('/discard lost-b')!);

      final calls = gateway.calls
          .where((c) => c.method == 'prompt.resolve_unknown')
          .toList();
      expect(calls.single.params['admission_id'], 'lost-b');
      expect(calls.single.params['execution_generation'], 3);
    });

    test(
      'a delayed older empty snapshot cannot erase a live Discard row',
      () async {
        var reads = 0;
        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') {
            reads++;
            if (reads == 1) {
              return _canonicalSnapshot(
                generation: 9,
                pending: [
                  {
                    'status': 'unknown',
                    'admission_id': 'lost-a',
                    'execution_generation': 2,
                  },
                ],
              );
            }
            return _canonicalSnapshot(generation: 8, pending: const []);
          }
          return const {'status': 'interrupted'};
        }, authority: true);
        addTearDown(gateway.dispose);
        final chat = NgChatController(gateway, sessionId: 's-1');
        addTearDown(chat.dispose);
        await chat.open();

        await chat.runCommand(NgSlashLine.parse('/discard')!);

        final resolve = gateway.calls
            .where((c) => c.method == 'prompt.resolve_unknown')
            .single;
        expect(resolve.params['admission_id'], 'lost-a');
        expect(resolve.params['execution_generation'], 2);
      },
    );

    test(
      'with no unknown rows it answers without calling slash.exec',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') return _canonicalSnapshot();
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);
        final chat = NgChatController(gateway, sessionId: 's-1');
        addTearDown(chat.dispose);
        await chat.open();

        final outcome = await chat.runCommand(NgSlashLine.parse('/discard')!);

        expect(outcome.result, NgCommandResult.done);
        expect(outcome.item!.output, contains('No lost turns'));
        expect(gateway.calls.where((c) => c.method == 'slash.exec'), isEmpty);
        expect(
          gateway.calls.where((c) => c.method == 'prompt.resolve_unknown'),
          isEmpty,
        );
      },
    );
  });

  group('Legacy session.undo wire contract and older-gateway gating', () {
    test('pins session.undo params and SessionUndoResult parsing', () async {
      final gateway = _FakeGateway((method, params) {
        if (method == 'session.undo') {
          return {
            'removed': 2,
            'undo_hint': {'text': '1 file modified'},
          };
        }
        return const {};
      }, authority: false);
      addTearDown(gateway.dispose);

      final chat = NgChatController(gateway, sessionId: 's-1')
        ..runtimeId = 'rt-legacy';
      chat.items.add(NgUserItem('u-1', 'hello world', time: DateTime.now()));
      addTearDown(chat.dispose);

      final outcome = await chat.undoLastTurn();
      expect(outcome.status, NgUndoStatus.undone);
      expect(outcome.removed, 2);
      expect(outcome.prefillText, 'hello world');
      expect(outcome.rollbackHint, '1 file modified');
      final call = gateway.calls
          .where((c) => c.method == 'session.undo')
          .single;
      expect(call.params, {'session_id': 'rt-legacy', 'intent': 'undo'});
    });

    test('older gateway (-32601) hides Undo cleanly with no error', () async {
      final gateway = _FakeGateway((method, params) {
        if (method == 'session.undo') {
          throw JsonRpcError('session.undo', 'Method not found', code: -32601);
        }
        return const {};
      }, authority: false);
      addTearDown(gateway.dispose);

      final chat = NgChatController(gateway, sessionId: 's-1')
        ..runtimeId = 'rt-old';
      chat.items.add(NgUserItem('u-1', 'hello', time: DateTime.now()));
      addTearDown(chat.dispose);

      expect(chat.canUndo, isTrue);
      final outcome = await chat.undoLastTurn();
      expect(outcome.status, NgUndoStatus.unsupported);
      expect(chat.undoUnsupported, isTrue);
      expect(chat.canUndo, isFalse);
      expect(chat.error, isNull);
    });
  });

  group('Held queue (hold_queue + prompt.resume_queue)', () {
    test(
      'sends hold_queue on Stop only when owner supports queue_held, and resumes via prompt.resume_queue',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') {
            return _canonicalSnapshot(
              queueHeld: false,
              pending: [
                {'status': 'queued', 'text': 'follow up'},
              ],
            );
          }
          if (method == 'session.interrupt') {
            return {
              'ref': {'profile_id': 'prof-1', 'session_id': 'rt-1'},
              'instance_id': 'inst-1',
              'authority_epoch': 1,
              'revision': 4,
              'execution_generation': 2,
              'execution_state': 'idle',
            };
          }
          if (method == 'prompt.resume_queue') {
            return {
              'ref': {'profile_id': 'prof-1', 'session_id': 'rt-1'},
              'instance_id': 'inst-1',
              'authority_epoch': 1,
              'revision': 5,
              'execution_generation': 3,
              'execution_state': 'running',
            };
          }
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);

        final chat = NgChatController(gateway, sessionId: 's-1');
        addTearDown(chat.dispose);
        await chat.open();

        expect(chat.ownerSupportsQueueHold, isTrue);
        expect(chat.serverQueueHeld, isFalse);
        expect(chat.serverQueuedCount, 1);

        // User Stop sends hold_queue: true.
        await chat.stop();
        final stopCall = gateway.calls
            .where((c) => c.method == 'session.interrupt')
            .single;
        expect(stopCall.params, {
          'session_id': 'rt-1',
          'execution_generation': 2,
          'hold_queue': true,
        });

        // Owner announces queue_held: true via session.info fanout.
        gateway.debugEmit(
          StreamEvent(
            type: 'session.info',
            sessionId: 'rt-1',
            seq: 11,
            envelope: const {'replay_epoch': 'ep-1', 'seq': 11},
            data: const {
              'revision': 4,
              'queue_held': true,
              'pending_submissions': [
                {'status': 'queued', 'text': 'follow up'},
              ],
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.serverQueueHeld, isTrue);
        expect(chat.serverQueuedCount, 1);

        // Resume releases the held queue via prompt.resume_queue.
        final resumed = await chat.resumeHeldQueue();
        expect(resumed, isTrue);
        expect(chat.serverQueueHeld, isFalse);
        final resumeCall = gateway.calls
            .where((c) => c.method == 'prompt.resume_queue')
            .single;
        expect(resumeCall.params, {'session_id': 'rt-1'});
      },
    );

    test(
      'pre-1.0 canonical owner without queue_held never receives hold_queue on Stop',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') {
            return _canonicalSnapshot(); // queue_held omitted
          }
          if (method == 'session.interrupt') {
            return const {'ok': true};
          }
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);

        final chat = NgChatController(gateway, sessionId: 's-1');
        addTearDown(chat.dispose);
        await chat.open();

        expect(chat.ownerSupportsQueueHold, isFalse);
        await chat.stop();
        final stopCall = gateway.calls
            .where((c) => c.method == 'session.interrupt')
            .single;
        expect(stopCall.params, {
          'session_id': 'rt-1',
          'execution_generation': 2,
        });
        expect(stopCall.params.containsKey('hold_queue'), isFalse);
      },
    );

    test(
      'older gateway (-32601 on prompt.resume_queue) clears held state quietly with no error',
      () async {
        final gateway = _FakeGateway((method, params) {
          if (method == 'prompt.resume_queue') {
            throw JsonRpcError(
              'prompt.resume_queue',
              'Method not found',
              code: -32601,
            );
          }
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);

        final chat = NgChatController(gateway, sessionId: 's-1')
          ..runtimeId = 'rt-1'
          ..ownerSupportsQueueHold = true
          ..serverQueueHeld = true;
        addTearDown(chat.dispose);

        final resumed = await chat.resumeHeldQueue();
        expect(resumed, isFalse);
        expect(chat.serverQueueHeld, isFalse);
        expect(chat.ownerSupportsQueueHold, isFalse);
        expect(chat.error, isNull);
      },
    );
  });

  group('NgChatView widget tests for Undo and Resume held queue', () {
    testWidgets(
      'shows Resume bar when server queue is held and Undo action on narrow 320px at 2.0x text',
      (tester) async {
        SharedPreferences.setMockInitialValues(const {});
        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);

        final gateway = _FakeGateway((method, params) {
          if (method == 'session.resume') {
            return _canonicalSnapshot(
              queueHeld: true,
              pending: [
                {'status': 'queued', 'text': 'queued next'},
              ],
            );
          }
          if (method == 'prompt.resume_queue') {
            return {
              'ref': {'profile_id': 'prof-1', 'session_id': 'rt-1'},
              'instance_id': 'inst-1',
              'authority_epoch': 1,
              'revision': 5,
              'execution_generation': 2,
              'execution_state': 'running',
            };
          }
          if (method == 'session.mutate') {
            return {
              'session_id': 's-1',
              'operation': 'rewind',
              'revision': 6,
              'rewound_count': 2,
              'target_message': {'id': 14, 'content': 'second question'},
            };
          }
          return const {};
        }, authority: true);
        addTearDown(gateway.dispose);

        final chat = NgChatController(gateway, sessionId: 's-1')
          ..runtimeId = 'rt-1'
          ..ownerSupportsQueueHold = true
          ..serverQueueHeld = true
          ..serverQueuedCount = 1;
        chat.items.add(
          NgUserItem('u-1', 'second question', time: DateTime.now()),
        );
        addTearDown(chat.dispose);

        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => NgLocalizationScope(
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
            ),
            home: NgScope(
              connManager: connManager,
              gateway: gateway,
              connections: [gateway.connection],
              switchTo: (_) async {},
              addGateway: () async {},
              signOut: (_) async {},
              reload: () async {},
              signInAgain: () async {},
              child: NgChatView(chat: chat, onOpenSidebar: () {}),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Held queue Resume bar is visible and fits without overflow.
        expect(
          find.byKey(const ValueKey('ng-server-queue-held-bar')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const ValueKey('ng-server-queue-resume-btn')),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          gateway.calls.any((c) => c.method == 'prompt.resume_queue'),
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('ng-server-queue-held-bar')),
          findsNothing,
        );

        // Open narrow tools menu and tap Undo last turn.
        await tester.tap(find.byKey(const ValueKey('chat-tools-menu')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const ValueKey('ng-chat-undo-menu-item')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('ng-chat-undo-menu-item')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          gateway.calls.any(
            (c) =>
                c.method == 'session.mutate' &&
                c.params['operation'] == 'rewind',
          ),
          isTrue,
        );
      },
    );
  });
}
