// Approval card visibility receipt (`approval.received`) and open
// server→client request fallback (`request.answer`).
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/tui_gateway/contracts/prompt_voice.py:291-302`
//   (`RequestAnswerParams`, `RequestAnswerResult`, `request.answer`)
// - `hermes-agent/tui_gateway/contracts/prompt_voice.py:320-329`
//   (`ApprovalReceivedParams`, `ApprovalReceivedResult`, `approval.received`)
// - `hermes-agent/gateway/session_ancillary.py:203-225`
// - `hermes-agent/tui_gateway/methods_prompt.py:1337-1375`
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/strict_authority_server.dart';

Widget _scope({
  required NextGenGateway gateway,
  required ConnectionManager connManager,
  required Widget child,
}) => NgScope(
  connManager: connManager,
  gateway: gateway,
  connections: [gateway.connection],
  switchTo: (_) async {},
  addGateway: () async {},
  signOut: (_) async {},
  reload: () async {},
  signInAgain: () async {},
  child: child,
);

class _FakeReceiptGateway extends NextGenGateway {
  _FakeReceiptGateway(super.connection)
    : super(
        dashboard: DashboardClient.fromConnection(
          connection,
          httpClient: MockClient((_) async => http.Response('not found', 404)),
        ),
      ) {
    readyFrame = const {
      'params': {
        'type': 'gateway.ready',
        'payload': {'session_authority': true},
      },
    };
  }

  final List<({String sessionId, String requestId})> receipts = [];
  bool ackReturn = true;
  bool unsupportedReceipt = false;

  @override
  bool get isApprovalReceivedUnsupported => unsupportedReceipt;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<bool> acknowledgeApprovalReceived({
    required String sessionId,
    required String requestId,
  }) async {
    if (unsupportedReceipt) return false;
    receipts.add((sessionId: sessionId, requestId: requestId));
    return ackReturn;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpOverrides? previousHttp;

  setUp(() {
    previousHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.wheelModelPickerKey: false,
    });
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  tearDown(() {
    HermesSignInVault.resetForTesting();
    HttpOverrides.global = previousHttp;
  });

  group('Wire-shape tests against StrictAuthorityGateway', () {
    test(
      'approval.received and request.answer match canonical contracts with zero refusals',
      () async {
        final gw = await StrictAuthorityGateway.start(
          handler: (method, params) {
            if (method == 'approval.received') {
              return {'acknowledged': true};
            }
            if (method == 'request.answer') {
              return {
                'status': params['id'] == 'srq-expired' ? 'expired' : 'ok',
              };
            }
            return null;
          },
        );
        addTearDown(gw.close);

        final client = await gw.connect(profile: 'work');
        addTearDown(client.close);

        final ack = await client.acknowledgeApprovalReceived(
          sessionId: 'rt-1',
          requestId: 'apr-1',
        );
        expect(ack, isTrue);
        expect(gw.calls('approval.received').single, {
          'session_id': 'rt-1',
          'request_id': 'apr-1',
          'profile': 'work',
        });

        final okStatus = await client.answerOpenRequest(
          id: 'srq-1',
          result: const {'choice': 'once'},
        );
        expect(okStatus, OpenRequestAnswerStatus.ok);
        expect(gw.calls('request.answer').first, {
          'id': 'srq-1',
          'result': {'choice': 'once'},
          'profile': 'work',
        });

        final expiredStatus = await client.answerOpenRequest(
          id: 'srq-expired',
          result: const {'choice': 'deny'},
        );
        expect(expiredStatus, OpenRequestAnswerStatus.expired);
        expect(gw.refused, isEmpty);
      },
    );

    test(
      'older gateway (-32601) disables approval.received and request.answer cleanly with no throw',
      () async {
        final gw = await StrictAuthorityGateway.start(
          handler: (method, params) {
            if (method == 'approval.received' || method == 'request.answer') {
              return {
                'error': {'code': -32601, 'message': 'unknown method: $method'},
              };
            }
            return null;
          },
        );
        addTearDown(gw.close);

        final client = await gw.connect();
        addTearDown(client.close);

        expect(
          await client.acknowledgeApprovalReceived(
            sessionId: 'rt-1',
            requestId: 'apr-1',
          ),
          isFalse,
        );
        expect(client.isApprovalReceivedUnsupported, isTrue);
        // Second call is short-circuited without hitting the wire again.
        expect(
          await client.acknowledgeApprovalReceived(
            sessionId: 'rt-1',
            requestId: 'apr-2',
          ),
          isFalse,
        );
        expect(gw.calls('approval.received'), hasLength(1));

        expect(
          await client.answerOpenRequest(
            id: 'srq-1',
            result: const {'choice': 'once'},
          ),
          OpenRequestAnswerStatus.unsupported,
        );
        expect(client.isRequestAnswerUnsupported, isTrue);
        expect(
          await client.answerOpenRequest(
            id: 'srq-2',
            result: const {'choice': 'once'},
          ),
          OpenRequestAnswerStatus.unsupported,
        );
        expect(gw.calls('request.answer'), hasLength(1));
      },
    );
  });

  group('Approval card visibility receipt (widget + controller)', () {
    testWidgets(
      'sends approval.received only once the approval card is actually on screen and deduplicates rebuilds',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final gw = _FakeReceiptGateway(
          SavedConnection(
            id: 'apr-ui',
            label: 'Approval UI',
            host: '127.0.0.1',
            port: 8765,
            dashboardPortOverride: 8765,
            apiKey: 'k',
            desktopGatewayUrl: 'http://127.0.0.1:8765',
            singleLogin: true,
            signInMethod: 'token',
            deploymentToken: 'tok',
          ),
        );
        final chat = NgChatController(gw, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        addTearDown(() {
          chat.dispose();
          gw.dispose();
        });

        // Park the approval BEFORE NgChatView is mounted: NOT on screen yet!
        gw.debugRequest(
          GatewayServerRequest.forTesting(
            id: 'srq-10',
            method: 'approval',
            params: const {
              'session_id': 'rt-1',
              'request_id': 'apr-queue-10',
              'command': 'rm -rf tmp',
              'description': 'Remove temp files',
              'choices': ['once', 'deny'],
            },
          ),
        );
        await tester.pump();
        expect(chat.request, isNotNull);
        expect(gw.receipts, isEmpty);

        // Now render NgChatView at 320px width and 2.0x text scale.
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: _scope(
                gateway: gw,
                connManager: connManager,
                child: Scaffold(body: NgChatView(chat: chat)),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(gw.receipts, [(sessionId: 'rt-1', requestId: 'apr-queue-10')]);

        // Rebuilding the view does not send a duplicate receipt.
        chat.notifyListeners();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(gw.receipts, hasLength(1));
      },
    );
  });

  group('Missed open-request fallback via request.answer', () {
    test(
      'surfaceMissedOpenRequest wires response through request.answer and never clobbers a live request',
      () async {
        final gw = await StrictAuthorityGateway.start(
          handler: (method, params) {
            if (method == 'request.answer') return {'status': 'ok'};
            return null;
          },
        );
        addTearDown(gw.close);

        final ng = NextGenGateway(gw.connection(profile: 'work'));
        addTearDown(ng.dispose);
        ng.start();
        await ng.connected();

        final chat = NgChatController(ng, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        addTearDown(chat.dispose);

        // Surface a missed open approval (e.g. from snapshot/approval.pending).
        expect(
          ng.surfaceMissedOpenRequest(
            id: 'srq-missed-1',
            method: 'approval',
            params: const {
              'session_id': 'rt-1',
              'request_id': 'apr-missed-1',
              'command': 'git push',
              'description': 'Push commits',
            },
          ),
          isTrue,
        );
        // Duplicate call must not clobber the already-open request.
        expect(
          ng.surfaceMissedOpenRequest(
            id: 'srq-missed-1',
            method: 'approval',
            params: const {'session_id': 'rt-1', 'command': 'other'},
          ),
          isFalse,
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request?.request.id, 'srq-missed-1');

        // User answers the card -> dispatches `request.answer` cleanly.
        expect(chat.answerApproval('once'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 60));

        expect(gw.calls('request.answer').single, {
          'id': 'srq-missed-1',
          'result': {'choice': 'once'},
          'profile': 'work',
        });
        expect(gw.refused, isEmpty);
        expect(chat.request, isNull);
        expect(ng.openRequests, isEmpty);
      },
    );

    test(
      'falls back to request.answer when direct socket response returns false on a connected socket',
      () async {
        final gw = await StrictAuthorityGateway.start(
          handler: (method, params) {
            if (method == 'request.answer') return {'status': 'ok'};
            return null;
          },
        );
        addTearDown(gw.close);

        final ng = NextGenGateway(gw.connection());
        addTearDown(ng.dispose);
        ng.start();
        await ng.connected();

        final chat = NgChatController(ng, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        addTearDown(chat.dispose);

        // Simulate a card whose original socket closed (respond returns false).
        ng.debugRequest(
          GatewayServerRequest.forTesting(
            id: 'srq-stale-socket',
            method: 'clarify',
            params: const {
              'session_id': 'rt-1',
              'questions': [
                {
                  'qid': 'q1',
                  'question': 'Proceed?',
                  'choices': ['Yes', 'No'],
                },
              ],
            },
            respond: (_) => false,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request?.request.id, 'srq-stale-socket');

        expect(
          chat.answerClarify(const [
            ['Yes'],
          ]),
          isTrue,
        );
        await Future<void>.delayed(const Duration(milliseconds: 60));

        expect(gw.calls('request.answer').single, {
          'id': 'srq-stale-socket',
          'result': {
            'answers': {'q1': 'Yes'},
          },
        });
        expect(gw.refused, isEmpty);
      },
    );
  });
}
