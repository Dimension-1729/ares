// Tests for Item 1: server-backed conversation timeline, bounded prompt-page
// jump, and on-demand full message fetch ("Show all").
//
// Wire shapes pinned against Hermes Agent v1.0.0:
// - hermes-agent/hermes_cli/web_routers/sessions.py:1060 (/timeline)
// - hermes-agent/hermes_cli/web_routers/sessions.py:1085 (/messages/around)
// - hermes-agent/hermes_cli/web_routers/sessions.py:1112 (/messages/{id})
// - hermes-agent/persistence/conversation/messages.py:1072-1140
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/dashboard_api_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/history_rows.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/transcript_history_banner.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _conn({String? profile}) => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  gatewayProfile: profile,
);

typedef _RecordedRequest = ({
  String method,
  String endpoint,
  Map<String, String>? query,
});

/// Fake [DashboardClient] that records REST calls and answers via [handler].
class _FakeDashboard extends DashboardClient {
  _FakeDashboard(this.handler) : super(host: 'fixture.local');

  final Future<http.Response> Function(
    String method,
    String endpoint,
    Map<String, String>? query,
  )
  handler;
  final List<_RecordedRequest> requests = [];

  @override
  Future<http.Response> apiRequest(
    String method,
    String endpoint, {
    Object? body,
    Map<String, String>? queryParameters,
    Duration timeout = ApiClient.requestTimeout,
    bool retried = false,
    bool Function()? maySend,
  }) async {
    requests.add((method: method, endpoint: endpoint, query: queryParameters));
    return handler(method, endpoint, queryParameters);
  }
}

http.Response _jsonResponse(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('Wire-shape contracts (hermes_cli/web_routers/sessions.py)', () {
    test(
      'GET /api/sessions/{id}/timeline pins route, params and pagination',
      () async {
        // Shape from hermes_cli/web_routers/sessions.py:1060-1080
        final dash = _FakeDashboard((method, endpoint, query) async {
          return _jsonResponse({
            'session_id': 'sess/1',
            'profile': 'work',
            'entries': [
              {
                'row_id': 10,
                'preview': 'First prompt from compacted history',
                'timestamp': 1740000100.5,
              },
              {
                'row_id': 42,
                'preview': 'Second prompt',
                'timestamp': 1740000200.0,
              },
            ],
            'pagination': {
              'limit': 500,
              'after_row_id': 5,
              'returned': 2,
              'total': 12,
              'has_more': true,
              'next_cursor': 42,
            },
          });
        });
        final api = DashboardApiClient.withDashboard(dash, profile: 'work');

        final page = await api.getSessionTimeline(
          'sess/1',
          limit: 500,
          afterRowId: 5,
        );
        expect(page, isNotNull);
        expect(dash.requests.single.method, 'GET');
        expect(dash.requests.single.endpoint, 'sessions/sess%2F1/timeline');
        expect(dash.requests.single.query, {
          'profile': 'work',
          'limit': '500',
          'after_row_id': '5',
        });
        expect(page!.sessionId, 'sess/1');
        expect(page.profile, 'work');
        expect(page.entries.length, 2);
        expect(page.entries.first.rowId, 10);
        expect(
          page.entries.first.preview,
          'First prompt from compacted history',
        );
        expect(page.entries.first.timestamp, 1740000100.5);
        expect(page.total, 12);
        expect(page.hasMore, isTrue);
        expect(page.nextCursor, 42);
      },
    );

    test(
      'GET /api/sessions/{id}/messages/around pins route, params and result',
      () async {
        // Shape from hermes_cli/web_routers/sessions.py:1085-1109
        final dash = _FakeDashboard((method, endpoint, query) async {
          return _jsonResponse({
            'session_id': 'sess-1',
            'profile': 'default',
            'messages': [
              {'id': 10, 'role': 'user', 'content': 'Old prompt'},
              {
                'id': 11,
                'role': 'assistant',
                'content': '',
                'tool_calls': [
                  {
                    'id': 'call_1',
                    'function': {'name': 'terminal', 'arguments': '{}'},
                  },
                ],
              },
              {
                'id': 12,
                'role': 'tool',
                'tool_call_id': 'call_1',
                'content': 'preview output…',
                'content_truncated': true,
                'content_bytes': 50000,
                'content_chars': 50000,
              },
            ],
            'pagination': {
              'row_id': 10,
              'limit': 120,
              'returned': 3,
              'order': 'oldest',
              'offset': 4,
              'total': 300,
              'has_older': true,
              'has_newer': true,
            },
          });
        });
        final api = DashboardApiClient.withDashboard(dash, profile: 'default');

        final bytes = await api.getMessagesAroundBytes('sess-1', rowId: 10);
        expect(bytes, isNotNull);
        expect(dash.requests.single.method, 'GET');
        expect(
          dash.requests.single.endpoint,
          'sessions/sess-1/messages/around',
        );
        expect(dash.requests.single.query, {
          'profile': 'default',
          'row_id': '10',
          'limit': '120',
          'tool_preview_chars': '2048',
        });

        final page = await ngDecodeMessagesAround(bytes!);
        expect(page.sessionId, 'sess-1');
        expect(page.rowId, 10);
        expect(page.offset, 4);
        expect(page.total, 300);
        expect(page.hasOlder, isTrue);
        expect(page.hasNewer, isTrue);
        expect(page.messages.length, 3);
        expect(page.messages[2]['content_truncated'], isTrue);
        expect(page.messages[2]['content_bytes'], 50000);
      },
    );

    test(
      'GET /api/sessions/{id}/messages/{message_id} pins route and untruncated message',
      () async {
        // Shape from hermes_cli/web_routers/sessions.py:1112-1146
        final fullBody = 'Z' * 12000;
        final dash = _FakeDashboard((method, endpoint, query) async {
          return _jsonResponse({
            'session_id': 'sess-1',
            'profile': 'default',
            'message': {
              'id': 12,
              'role': 'tool',
              'tool_call_id': 'call_1',
              'content': fullBody,
            },
          });
        });
        final api = DashboardApiClient.withDashboard(dash, profile: 'default');

        final full = await api.getSessionMessage('sess-1', 12);
        expect(full, isNotNull);
        expect(dash.requests.single.method, 'GET');
        expect(dash.requests.single.endpoint, 'sessions/sess-1/messages/12');
        expect(dash.requests.single.query, {
          'profile': 'default',
          'inline_images': 'false',
        });
        expect(full!.message['id'], 12);
        expect(full.message['content'], fullBody);
      },
    );
  });

  group('Older gateway capability gating (HTTP 404 route missing)', () {
    test(
      'missing /timeline, /messages/around and /messages/{id} return null without throwing and fall back to in-memory timeline',
      () async {
        final dash = _FakeDashboard((method, endpoint, query) async {
          // FastAPI default 404 for an unmounted route.
          return _jsonResponse({'detail': 'Not Found'}, status: 404);
        });
        final gateway = NextGenGateway(_conn(), dashboard: dash);
        final chat = NgChatController(gateway, sessionId: 'old-sess');
        addTearDown(gateway.dispose);
        addTearDown(chat.dispose);

        chat.debugApplyHistory([
          {'id': 1, 'role': 'user', 'content': 'Loaded prompt one'},
          {
            'id': 2,
            'role': 'assistant',
            'content': '',
            'tool_calls': [
              {
                'id': 'c1',
                'function': {'name': 'terminal', 'arguments': '{}'},
              },
            ],
          },
          {
            'id': 3,
            'role': 'tool',
            'tool_call_id': 'c1',
            'content': 'trimmed',
            'content_truncated': true,
          },
          {'id': 4, 'role': 'user', 'content': 'Loaded prompt two'},
        ]);

        await chat.loadTimeline();
        expect(gateway.api.timelineSupported, isFalse);
        expect(chat.serverTimelineSupported, isFalse);
        // Existing in-memory timeline is used unchanged.
        expect(chat.timelinePrompts.map((e) => e.preview).toList(), [
          'Loaded prompt one',
          'Loaded prompt two',
        ]);

        final jumped = await chat.jumpToTimelinePrompt(
          const NgTimelinePrompt(rowId: 999, preview: 'Unloaded'),
        );
        expect(jumped, isNull);
        expect(gateway.api.messagesAroundSupported, isFalse);
        expect(chat.viewingHistoryWindow, isFalse);
        expect(chat.items.length, 3); // Current transcript preserved.

        final tool = chat.items
            .whereType<NgAssistantItem>()
            .single
            .tools
            .single;
        final loaded = await chat.fetchFullToolOutput(tool);
        expect(loaded, isFalse);
        expect(gateway.api.fullMessageSupported, isFalse);
        expect(chat.fullMessageSupported, isFalse);
        expect(tool.fullLoadError, isNull); // No error noise on older gateway.
      },
    );
  });

  group('History window older paging and assistant/user Show all', () {
    test(
      'loadOlder while viewing a jumped window walks back via timeline index and Show all expands truncated assistant/user rows',
      () async {
        final dash = _FakeDashboard((method, endpoint, query) async {
          if (endpoint == 'sessions/s2/timeline') {
            return _jsonResponse({
              'session_id': 's2',
              'profile': 'default',
              'entries': [
                {'row_id': 1, 'preview': 'Prompt 1', 'timestamp': 1.0},
                {'row_id': 10, 'preview': 'Prompt 2', 'timestamp': 2.0},
                {'row_id': 20, 'preview': 'Prompt 3', 'timestamp': 3.0},
              ],
              'pagination': {
                'limit': 500,
                'after_row_id': 0,
                'returned': 3,
                'total': 3,
                'has_more': false,
                'next_cursor': null,
              },
            });
          }
          if (endpoint == 'sessions/s2/messages/around') {
            final rowId = int.parse(query!['row_id']!);
            if (rowId == 10) {
              return _jsonResponse({
                'session_id': 's2',
                'profile': 'default',
                'messages': [
                  {
                    'id': 10,
                    'role': 'user',
                    'content': 'Prompt 2 short…',
                    'content_truncated': true,
                    'content_bytes': 8192,
                  },
                  {
                    'id': 11,
                    'role': 'assistant',
                    'content': 'Reply 2 short…',
                    'content_truncated': true,
                    'content_bytes': 16384,
                  },
                ],
                'pagination': {
                  'row_id': 10,
                  'limit': 120,
                  'returned': 2,
                  'order': 'oldest',
                  'offset': 2,
                  'total': 6,
                  'has_older': true,
                  'has_newer': true,
                },
              });
            }
            if (rowId == 1) {
              return _jsonResponse({
                'session_id': 's2',
                'profile': 'default',
                'messages': [
                  {'id': 1, 'role': 'user', 'content': 'Prompt 1'},
                  {'id': 2, 'role': 'assistant', 'content': 'Reply 1'},
                ],
                'pagination': {
                  'row_id': 1,
                  'limit': 120,
                  'returned': 2,
                  'order': 'oldest',
                  'offset': 0,
                  'total': 6,
                  'has_older': false,
                  'has_newer': true,
                },
              });
            }
          }
          if (endpoint == 'sessions/s2/messages/10') {
            return _jsonResponse({
              'session_id': 's2',
              'profile': 'default',
              'message': {
                'id': 10,
                'role': 'user',
                'content': 'Prompt 2 complete untruncated text',
              },
            });
          }
          if (endpoint == 'sessions/s2/messages/11') {
            return _jsonResponse({
              'session_id': 's2',
              'profile': 'default',
              'message': {
                'id': 11,
                'role': 'assistant',
                'content': 'Reply 2 complete untruncated text',
              },
            });
          }
          return _jsonResponse({'detail': 'Not Found'}, status: 404);
        });

        final gateway = NextGenGateway(_conn(), dashboard: dash);
        final chat = NgChatController(gateway, sessionId: 's2');
        addTearDown(gateway.dispose);
        addTearDown(chat.dispose);
        chat.debugApplyHistory([
          {'id': 20, 'role': 'user', 'content': 'Prompt 3'},
          {'id': 21, 'role': 'assistant', 'content': 'Reply 3'},
        ]);
        await chat.loadTimeline();

        final jumpedKey = await chat.jumpToTimelinePrompt(
          chat.timelinePrompts[1],
        );
        expect(jumpedKey, isNotNull);
        expect(chat.viewingHistoryWindow, isTrue);
        expect(chat.hasOlder, isTrue);

        // Expand truncated user and assistant rows on demand.
        final userItem = chat.items.whereType<NgUserItem>().single;
        final assistantItem = chat.items.whereType<NgAssistantItem>().single;
        expect(userItem.truncated, isTrue);
        expect(assistantItem.truncated, isTrue);
        expect(await chat.fetchFullUserMessage(userItem), isTrue);
        expect(userItem.text, 'Prompt 2 complete untruncated text');
        expect(userItem.fullLoaded, isTrue);
        expect(await chat.fetchFullAssistantMessage(assistantItem), isTrue);
        expect(assistantItem.text, 'Reply 2 complete untruncated text');
        expect(assistantItem.fullLoaded, isTrue);

        // loadOlder walks to Prompt 1 via the timeline index and prepends contiguously.
        await chat.loadOlder();
        expect(chat.hasOlder, isFalse);
        expect(chat.items.whereType<NgUserItem>().map((u) => u.text).toList(), [
          'Prompt 1',
          'Prompt 2 complete untruncated text',
        ]);
      },
    );
  });

  group('Server-backed timeline jump, paging and Show all UI', () {
    testWidgets(
      'timeline dialog lists unloaded prompts, jumps via /messages/around, shows return banner and fetches full tool output on Show all',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fullToolText =
            'FULL_MARKER_START\n${'A' * 4500}\nFULL_MARKER_END';

        final dash = _FakeDashboard((method, endpoint, query) async {
          if (endpoint == 'sessions/s1/timeline') {
            final after = int.tryParse(query?['after_row_id'] ?? '0') ?? 0;
            if (after == 0) {
              return _jsonResponse({
                'session_id': 's1',
                'profile': 'default',
                'entries': [
                  {
                    'row_id': 1,
                    'preview': 'Compacted oldest prompt',
                    'timestamp': 1740000001.0,
                  },
                ],
                'pagination': {
                  'limit': 500,
                  'after_row_id': 0,
                  'returned': 1,
                  'total': 2,
                  'has_more': true,
                  'next_cursor': 1,
                },
              });
            }
            return _jsonResponse({
              'session_id': 's1',
              'profile': 'default',
              'entries': [
                {
                  'row_id': 50,
                  'preview': 'Latest loaded prompt',
                  'timestamp': 1740000050.0,
                },
              ],
              'pagination': {
                'limit': 500,
                'after_row_id': 1,
                'returned': 1,
                'total': 2,
                'has_more': false,
                'next_cursor': null,
              },
            });
          }
          if (endpoint == 'sessions/s1/messages/around') {
            return _jsonResponse({
              'session_id': 's1',
              'profile': 'default',
              'messages': [
                {'id': 1, 'role': 'user', 'content': 'Compacted oldest prompt'},
                {
                  'id': 2,
                  'role': 'assistant',
                  'content': '',
                  'tool_calls': [
                    {
                      'id': 'tc1',
                      'function': {'name': 'terminal', 'arguments': '{}'},
                    },
                  ],
                },
                {
                  'id': 3,
                  'role': 'tool',
                  'tool_call_id': 'tc1',
                  'content': 'short preview…',
                  'content_truncated': true,
                  'content_bytes': 50074,
                  'content_chars': 50074,
                },
                {
                  'id': 4,
                  'role': 'assistant',
                  'content': 'Old compacted answer',
                },
              ],
              'pagination': {
                'row_id': 1,
                'limit': 120,
                'returned': 4,
                'order': 'oldest',
                'offset': 0,
                'total': 100,
                'has_older': false,
                'has_newer': true,
              },
            });
          }
          if (endpoint == 'sessions/s1/messages/3') {
            return _jsonResponse({
              'session_id': 's1',
              'profile': 'default',
              'message': {
                'id': 3,
                'role': 'tool',
                'tool_call_id': 'tc1',
                'content': fullToolText,
              },
            });
          }
          if (endpoint == 'sessions/s1/messages') {
            return _jsonResponse({
              'session_id': 's1',
              'messages': [
                {'id': 50, 'role': 'user', 'content': 'Latest loaded prompt'},
                {'id': 51, 'role': 'assistant', 'content': 'Latest answer'},
              ],
            });
          }
          return _jsonResponse({'detail': 'Not Found'}, status: 404);
        });

        final gateway = NextGenGateway(_conn(), dashboard: dash);
        final chat = NgChatController(gateway, sessionId: 's1', title: 'Long');
        addTearDown(gateway.dispose);
        addTearDown(chat.dispose);
        chat.debugApplyHistory([
          {'id': 50, 'role': 'user', 'content': 'Latest loaded prompt'},
          {'id': 51, 'role': 'assistant', 'content': 'Latest answer'},
        ]);
        await chat.loadTimeline();

        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            home: NgScope(
              connManager: ConnectionManager(prefs),
              gateway: gateway,
              connections: [gateway.connection],
              switchTo: (_) async {},
              addGateway: () async {},
              signOut: (_) async {},
              reload: () async {},
              signInAgain: () async {},
              child: NgChatView(
                chat: chat,
                onOpenSidebar: () {},
                onNewChat: () {},
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        // Open Find bar, then open Prompt Timeline dialog.
        // Default toolbar: Find is an overflow-menu command, not an icon.
        expect(find.byTooltip('Find in transcript'), findsNothing);
        await t.tap(find.byKey(const ValueKey('chat-tools-menu')));
        await t.pumpAndSettle();
        await t.tap(find.text('Find in transcript'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Prompt timeline'));
        await t.pumpAndSettle();

        expect(find.text('Compacted oldest prompt'), findsOneWidget);
        expect(find.text('Load more prompts'), findsOneWidget);

        // Page timeline forward.
        await t.tap(find.text('Load more prompts'));
        await t.pumpAndSettle();
        expect(find.text('Load more prompts'), findsNothing);

        // Jump to the unloaded oldest prompt.
        await t.tap(find.text('Compacted oldest prompt'));
        await t.pumpAndSettle();

        expect(chat.viewingHistoryWindow, isTrue);
        expect(
          find.byKey(const ValueKey('ng-history-window-banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ng-history-jump-latest')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('ng-timeline-jump-to-bottom')),
          findsOneWidget,
        );
        expect(find.text('Old compacted answer'), findsOneWidget);

        // Expand the tool group, then expand the tool row to see Show all.
        await t.tap(find.text('Used terminal'));
        await t.pumpAndSettle();
        await t.tap(find.text('terminal'));
        await t.pumpAndSettle();

        expect(find.text('Show all (48.9 KB)'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('ng-show-all-button')));
        await t.pumpAndSettle();

        expect(find.byKey(const ValueKey('ng-show-all-button')), findsNothing);
        expect(find.textContaining('FULL_MARKER_END'), findsOneWidget);

        // Jump back to latest via scrubber bottom arrow restores the live tail.
        await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
        await t.pumpAndSettle();
        expect(chat.viewingHistoryWindow, isFalse);
        expect(
          find.byKey(const ValueKey('ng-history-window-banner')),
          findsNothing,
        );
        expect(find.text('Latest answer'), findsOneWidget);
      },
    );

    testWidgets(
      'NgHistoryWindowBanner and NgShowAllButton fit 320px width at 2.0x text scale',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));

        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const NgHistoryWindowBanner(),
                    NgShowAllButton(
                      onShowAll: () {},
                      contentBytes: 128000,
                      error: 'Could not load full message',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  });
}
