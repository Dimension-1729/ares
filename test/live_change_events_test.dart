// Live gateway change-event watchers and session lifecycle events.
//
// Wire shapes pinned to Hermes Agent v1.0.0:
// - `hermes-agent/tui_gateway/contracts/events.py:576-622`
//   (`session.resume_progress`, `session.reclaimed`, `approval.cancelled`)
// - `hermes-agent/tui_gateway/contracts/events.py:930-965`
//   (`cron.changed`, `platforms.changed`, `projects.changed`,
//    `pairing.changed`, `skills.changed`, `groups.changed`)
// - `hermes-agent/tui_gateway/contracts/display.py:174-187`
//   (`display.status`, `display.lease`)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/live_change_refresher.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/slash_catalog.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/scheduled_page.dart';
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

SavedConnection _conn({String id = 'live-ev', String? profile}) =>
    SavedConnection(
      id: id,
      label: 'Live events test',
      host: '127.0.0.1',
      port: 8765,
      dashboardPortOverride: 8765,
      apiKey: 'test-key',
      desktopGatewayUrl: 'http://127.0.0.1:8765',
      singleLogin: true,
      signInMethod: 'token',
      deploymentToken: 'tok',
      gatewayProfile: profile,
    );

class _FakeEventGateway extends NextGenGateway {
  _FakeEventGateway(
    super.connection, {
    super.dashboard,
    required this.onCall,
    Map<String, dynamic>? ready,
  }) {
    readyFrame =
        ready ??
        const {
          'params': {
            'type': 'gateway.ready',
            'payload': {'session_authority': true, 'change_events': true},
          },
        };
  }

  final Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  onCall;
  final List<(String, Map<String, dynamic>)> calls = [];

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => WsClient('http://127.0.0.1:8765');

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method, Map<String, dynamic>.from(params)));
    return onCall(method, params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.wheelModelPickerKey: false,
    });
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
  });

  group('LiveChangeRefresher & payload matchers', () {
    test(
      'debounces bursts, keeps one read in flight, and runs one trailing read',
      () async {
        var started = 0;
        var active = 0;
        var maxActive = 0;
        final gate1 = Completer<void>();
        final gate2 = Completer<void>();

        final refresher = LiveChangeRefresher(
          debounce: const Duration(milliseconds: 20),
          refresh: () async {
            final n = ++started;
            active++;
            if (active > maxActive) maxActive = active;
            try {
              if (n == 1) {
                await gate1.future;
              } else {
                await gate2.future;
              }
            } finally {
              active--;
            }
          },
        );
        addTearDown(refresher.dispose);

        // Burst of 5 notifications collapses into 1 read.
        for (var i = 0; i < 5; i++) {
          refresher.notify();
        }
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(started, 1);
        expect(maxActive, 1);

        // Notifications arriving mid-flight schedule one trailing read.
        refresher.notify();
        refresher.notify();
        expect(started, 1);

        gate1.complete();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(started, 2);
        expect(maxActive, 1);

        gate2.complete();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(started, 2);
      },
    );

    test('skips refresh while hidden and deduplicates broadcast_id', () async {
      var visible = false;
      var reads = 0;
      final refresher = LiveChangeRefresher(
        debounce: const Duration(milliseconds: 10),
        isVisible: () => visible,
        refresh: () async {
          reads++;
        },
      );
      addTearDown(refresher.dispose);

      refresher.notify();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(reads, 0);

      visible = true;
      refresher.notify();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(reads, 1);

      final deduper = BroadcastIdDeduper(maxEntries: 2);
      expect(deduper.accept(null), isTrue);
      expect(deduper.accept(''), isTrue);
      expect(deduper.accept('ep:1'), isTrue);
      expect(deduper.accept('ep:1'), isFalse);
      expect(deduper.accept('ep:2'), isTrue);
      expect(deduper.accept('ep:3'), isTrue);
      // Oldest id evicted at maxEntries=2.
      expect(deduper.accept('ep:1'), isTrue);
    });

    test(
      'matches ProjectsChangedPayload, GroupsChangedPayload and display profile',
      () {
        // Legacy empty payload always refreshes.
        expect(matchesProjectsChanged(const {}, profile: 'work'), isTrue);
        expect(
          matchesProjectsChanged(const {
            'profiles': ['work'],
            'profile_seqs': {'work': 3},
            'full_refresh': true,
            'broadcast_id': 'e1:1',
          }, profile: 'work'),
          isTrue,
        );
        expect(
          matchesProjectsChanged(const {
            'profiles': ['coder'],
          }, profile: 'work'),
          isFalse,
        );
        expect(
          matchesProjectsChanged(const {
            'profiles': ['default'],
          }, profile: null),
          isTrue,
        );

        // GroupsChangedPayload: process-wide vs room-scoped.
        expect(matchesGroupsChanged(const {}, roomId: 'room-a'), isTrue);
        expect(
          matchesGroupsChanged(const {
            'room_ids': ['room-a', 'room-b'],
            'broadcast_id': 'e1:2',
          }, roomId: 'room-a'),
          isTrue,
        );
        expect(
          matchesGroupsChanged(const {
            'room_ids': ['room-b'],
          }, roomId: 'room-a'),
          isFalse,
        );
        // Rooms list view (null roomId) refreshes for any room change.
        expect(
          matchesGroupsChanged(const {
            'room_ids': ['room-b'],
          }, roomId: null),
          isTrue,
        );

        // DisplayStatusPayload / DisplayLeasePayload profile_key matching.
        expect(
          matchesDisplayProfile(const {
            'profile_key': 'bot-a',
          }, profileKey: 'bot-a'),
          isTrue,
        );
        expect(
          matchesDisplayProfile(const {
            'profile_key': 'bot-b',
          }, profileKey: 'bot-a'),
          isFalse,
        );
      },
    );
  });

  group('approval.cancelled (events.py:605-622)', () {
    test(
      'clears matching pending approval card and spares a newer approval on the same session',
      () async {
        final gw = _FakeEventGateway(_conn(), onCall: (_, _) async => const {});
        final chat = NgChatController(gw, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        gw.bindRuntime('rt-1', 'stored-1');
        addTearDown(() {
          chat.dispose();
          gw.dispose();
        });

        gw.debugRequest(
          GatewayServerRequest.forTesting(
            id: 'req-1',
            method: 'approval',
            params: const {
              'session_id': 'rt-1',
              'request_id': 'req-1',
              'command': 'rm -rf build',
              'description': 'Delete build',
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request?.request.id, 'req-1');
        expect(gw.openRequests.containsKey('req-1'), isTrue);

        // Cancelled broadcast for a DIFFERENT request_id spares the active card.
        gw.debugEmit(
          StreamEvent(
            type: 'approval.cancelled',
            data: const {
              'session_id': 'rt-1',
              'stored_session_id': 'stored-1',
              'reason': 'ws_orphan_reap',
              'cancelled_count': 1,
              'request_ids': ['req-old'],
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request?.request.id, 'req-1');
        expect(gw.openRequests.containsKey('req-1'), isTrue);

        // Cancelled broadcast naming another session spares this card.
        gw.debugEmit(
          StreamEvent(
            type: 'approval.cancelled',
            data: const {
              'session_id': 'rt-other',
              'stored_session_id': 'stored-other',
              'reason': 'interrupt',
              'cancelled_count': 1,
              'request_ids': ['req-1'],
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request?.request.id, 'req-1');

        // Cancelled broadcast naming req-1 clears the card so no ghost remains.
        gw.debugEmit(
          StreamEvent(
            type: 'approval.cancelled',
            data: const {
              'session_id': 'rt-1',
              'stored_session_id': 'stored-1',
              'reason': 'interrupt',
              'cancelled_count': 1,
              'request_ids': ['req-1'],
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request, isNull);
        expect(gw.openRequests, isEmpty);
      },
    );

    test(
      'empty request_ids clears the session approval card wholesale',
      () async {
        final gw = _FakeEventGateway(_conn(), onCall: (_, _) async => const {});
        final chat = NgChatController(gw, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        gw.bindRuntime('rt-1', 'stored-1');
        addTearDown(() {
          chat.dispose();
          gw.dispose();
        });

        gw.debugRequest(
          GatewayServerRequest.forTesting(
            id: 'req-2',
            method: 'approval',
            params: const {
              'session_id': 'rt-1',
              'request_id': 'req-2',
              'command': 'sudo reboot',
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request, isNotNull);

        gw.debugEmit(
          StreamEvent(
            type: 'approval.cancelled',
            data: const {
              'session_id': 'rt-1',
              'stored_session_id': 'stored-1',
              'reason': 'interrupt',
              'cancelled_count': 1,
              'request_ids': <String>[],
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request, isNull);
        expect(gw.openRequests, isEmpty);
      },
    );

    test(
      'WsClient clears canonical prompt cache on approval.cancelled',
      () async {
        final previous = HttpOverrides.current;
        HttpOverrides.global = null;
        HermesSignInVault.resetForTesting(MemorySignInSecretStore());
        final server = await StrictAuthorityGateway.start();
        final client = WsClient(
          server.baseUrl,
          token: StrictAuthorityGateway.token,
          heartbeatInterval: Duration.zero,
        );
        client.onServerRequest = (_) => true;
        addTearDown(() async {
          client.close();
          await server.close();
          HermesSignInVault.resetForTesting();
          HttpOverrides.global = previous;
        });

        await client.connect();
        await client.waitForGatewayReady();
        server.emit(
          'approval.request',
          sessionId: 'rt-9',
          payload: const {
            'prompt_id': 'prm-9',
            'command': 'rm -rf /tmp/x',
            'description': 'Clean temp',
            'choices': ['once', 'deny'],
          },
          envelope: const {'execution_generation': 1},
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(client.holdsCanonicalPrompt('prm-9'), isTrue);

        server.emit(
          'approval.cancelled',
          payload: const {
            'session_id': 'rt-9',
            'stored_session_id': 'stored-9',
            'reason': 'interrupt',
            'cancelled_count': 1,
            'request_ids': ['prm-9'],
          },
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(client.holdsCanonicalPrompt('prm-9'), isFalse);
      },
    );
  });

  group('session.reclaimed (events.py:594-602)', () {
    test(
      'unbinds dead runtime, clears parked prompts, keeps transcript and re-attaches',
      () async {
        var resumeCalls = 0;
        final gw = _FakeEventGateway(
          _conn(),
          onCall: (method, params) async {
            if (method == 'session.resume') {
              resumeCalls++;
              return {
                'session_id': 'rt-fresh',
                'stored_session_id': 'stored-1',
                'running': false,
                'revision': 2,
                'execution_generation': 2,
                'replay_epoch': 'ep-2',
                'last_sequence': 0,
                'open_requests': const <Object>[],
              };
            }
            return const {};
          },
        );
        final chat = NgChatController(gw, sessionId: 'stored-1')
          ..runtimeId = 'rt-dead'
          ..running = true
          ..items.add(NgUserItem('u1', 'Keep me visible'));
        gw.bindRuntime('rt-dead', 'stored-1');
        addTearDown(() {
          chat.dispose();
          gw.dispose();
        });

        gw.debugRequest(
          GatewayServerRequest.forTesting(
            id: 'req-stale',
            method: 'approval',
            params: const {'session_id': 'rt-dead', 'command': 'ls'},
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(chat.request, isNotNull);

        gw.debugEmit(
          StreamEvent(
            type: 'session.reclaimed',
            data: const {
              'session_id': 'rt-dead',
              'stored_session_id': 'stored-1',
              'reason': 'idle_timeout',
            },
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(chat.request, isNull);
        expect(gw.openRequests, isEmpty);
        expect(gw.storedIdFor('rt-dead'), isNull);
        // Existing transcript stays visible (never wiped).
        expect(chat.items, hasLength(1));
        expect(resumeCalls, 1);
        expect(chat.runtimeId, 'rt-fresh');
      },
    );
  });

  group('session.resume_progress (events.py:576-591)', () {
    testWidgets(
      'shows restoring indicator on loading at 320px/2.0x text and clears on complete/failed',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final gw = _FakeEventGateway(_conn(), onCall: (_, _) async => const {});
        final chat = NgChatController(gw, sessionId: 'stored-1')
          ..runtimeId = 'rt-1';
        addTearDown(() {
          chat.dispose();
          gw.dispose();
        });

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
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const ValueKey('ng-resume-hydrating')), findsNothing);

        // loading -> shows subtle hydration indicator with no overflow.
        gw.debugEmit(
          StreamEvent(
            type: 'session.resume_progress',
            sessionId: 'rt-1',
            data: const {'phase': 'history', 'status': 'loading'},
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byKey(const ValueKey('ng-resume-hydrating')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // complete -> clears hydration indicator.
        gw.debugEmit(
          StreamEvent(
            type: 'session.resume_progress',
            sessionId: 'rt-1',
            data: const {
              'phase': 'history',
              'status': 'complete',
              'message_count': 0,
            },
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const ValueKey('ng-resume-hydrating')), findsNothing);

        // failed -> clears indicator, surfaces message, and drops dead runtime.
        gw.debugEmit(
          StreamEvent(
            type: 'session.resume_progress',
            sessionId: 'rt-1',
            data: const {
              'phase': 'history',
              'status': 'failed',
              'message': 'Database busy',
            },
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(chat.resumeHydrating, isFalse);
        expect(chat.error, 'Database busy');
        expect(chat.runtimeId, isNull);
      },
    );
  });

  group('skills.changed & cron.changed live refresh', () {
    test(
      'NgSlashCatalog invalidates and refetches commands.catalog on skills.changed',
      () async {
        var fetches = 0;
        final gw = _FakeEventGateway(
          _conn(),
          onCall: (method, params) async {
            if (method == 'commands.catalog') {
              fetches++;
              return {
                'pairs': [
                  ['/skill_$fetches', 'Skill $fetches'],
                ],
                'categories': [
                  [
                    'Skills',
                    [
                      ['/skill_$fetches', 'Skill $fetches'],
                    ],
                  ],
                ],
                'canon': const <String, Object>{},
                'sub': const <String, Object>{},
              };
            }
            return const {};
          },
        );
        final catalog = NgSlashCatalog();
        void listener() {}
        catalog.addListener(listener);
        addTearDown(() {
          catalog.removeListener(listener);
          catalog.dispose();
          NgSlashCatalog.clearCache(gw);
          gw.dispose();
        });

        catalog.scopeTo(gw, sessionId: 'rt-1');
        await catalog.ensureLoaded();
        expect(fetches, 1);
        expect(catalog.resolve('skill_1'), isNotNull);

        // Emit skills.changed (events.py:947) -> debounced refetch runs once.
        gw.debugEmit(StreamEvent(type: 'skills.changed', data: const {}));
        gw.debugEmit(StreamEvent(type: 'skills.changed', data: const {}));
        await Future<void>.delayed(const Duration(milliseconds: 400));

        expect(fetches, 2);
        expect(catalog.resolve('skill_2'), isNotNull);
      },
    );

    testWidgets(
      'NgScheduledPage refreshes on cron.changed while visible and stays quiet on older gateway',
      (tester) async {
        var cronReads = 0;
        final conn = _conn(id: 'cron-live');
        final mockHttp = MockClient((req) async {
          if (req.url.path == '/api/cron/jobs') {
            cronReads++;
            return http.Response(
              jsonEncode([
                {
                  'id': 'j-$cronReads',
                  'name': 'Daily check $cronReads',
                  'enabled': true,
                  'schedule_display': 'Every day',
                },
              ]),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });
        final dashboard = DashboardClient.fromConnection(
          conn,
          httpClient: mockHttp,
        );
        final prefs = await SharedPreferences.getInstance();
        final connManager = ConnectionManager(prefs);
        final gw = _FakeEventGateway(
          conn,
          dashboard: dashboard,
          ready: const {
            'params': {
              'type': 'gateway.ready',
              'payload': {'change_events': false},
            },
          },
          onCall: (_, _) async => const {},
        );
        addTearDown(gw.dispose);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _scope(
              gateway: gw,
              connManager: connManager,
              child: NgScheduledPage(onOpenSession: (_) {}),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(cronReads, 1);
        expect(find.text('Daily check 1'), findsOneWidget);

        // Older gateway: emits no cron.changed -> stays at 1 read, no errors.
        await tester.pump(const Duration(milliseconds: 400));
        expect(cronReads, 1);

        // Live cron.changed burst -> refreshes once after debounce.
        gw.debugEmit(StreamEvent(type: 'cron.changed', data: const {}));
        gw.debugEmit(StreamEvent(type: 'cron.changed', data: const {}));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 50));
        expect(cronReads, 2);
        expect(find.text('Daily check 2'), findsOneWidget);
      },
    );
  });
}
