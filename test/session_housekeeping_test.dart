// Tests for Item 2: Session housekeeping REST client and NextGen screen.
//
// Wire shapes pinned against:
// - `hermes-agent/hermes_cli/web_routers/sessions.py`:
//   - `POST /api/sessions/bulk-delete` (lines 587-623)
//   - `POST /api/sessions/import` (lines 626-642)
//   - `GET /api/sessions/empty/count` (lines 645-650)
//   - `DELETE /api/sessions/empty` (lines 653-676)
//   - `GET /api/sessions/stats` (lines 679-700)
//   - `GET /api/sessions/{session_id}/export` (lines 1249-1281)
//   - `POST /api/sessions/prune` (lines 1284-1306; `_prune_sessions` 114-146)
// - `hermes-agent/hermes_cli/web_models.py` lines 301-309, 336-361
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/session_housekeeping.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/session_housekeeping_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _connection({String? profile = 'work'}) => SavedConnection(
  id: 'conn-hk',
  label: 'Test Hermes',
  host: '127.0.0.1',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://127.0.0.1:9119',
  gatewayProfile: profile,
  singleLogin: true,
  signInMethod: 'none',
);

DashboardClient _dashboard(
  MockClientHandler handler, {
  String? profile = 'work',
}) => DashboardClient(
  host: '127.0.0.1',
  port: 9119,
  gatewayProfile: profile,
  deploymentToken: 'test-token',
  httpClient: MockClient(handler),
);

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SessionHousekeepingClient wire shapes', () {
    test('pins all 7 REST routes, query/body shapes and responses', () async {
      final seen = <({String method, Uri uri, Object? body})>[];
      final dashboard = _dashboard((request) async {
        final raw = request.body.isEmpty ? null : jsonDecode(request.body);
        seen.add((method: request.method, uri: request.url, body: raw));
        final path = request.url.path;
        if (request.method == 'GET' && path == '/api/sessions/stats') {
          return _json({
            'total': 12,
            'active_store': 9,
            'archived': 3,
            'messages': 340,
            'by_source': {'gui': 7, 'cli': 5},
          });
        }
        if (request.method == 'GET' && path == '/api/sessions/empty/count') {
          return _json({'count': 4});
        }
        if (request.method == 'DELETE' && path == '/api/sessions/empty') {
          return _json({'ok': true, 'deleted': 4});
        }
        if (request.method == 'POST' && path == '/api/sessions/bulk-delete') {
          return _json({
            'ok': true,
            'deleted': 2,
            'skipped_active': ['s-live'],
          });
        }
        if (request.method == 'POST' && path == '/api/sessions/prune') {
          final map = raw as Map<String, dynamic>;
          if (map['dry_run'] == true) {
            return _json({
              'ok': true,
              'removed': 0,
              'matched': 5,
              'skipped_open': 1,
              'oldest_last_active': 1700000000.0,
              'newest_last_active': 1700500000.0,
              'sessions': [],
            });
          }
          return _json({'ok': true, 'removed': 5, 'skipped_open': 1});
        }
        if (request.method == 'GET' && path == '/api/sessions/s-1/export') {
          return _json({
            'id': 's-1',
            'source': 'gui',
            'title': 'Exported chat',
            'messages': [
              {'id': 1, 'role': 'user', 'content': 'hi'},
            ],
          });
        }
        if (request.method == 'GET' &&
            path == '/api/sessions/s-1/mutation-snapshot') {
          return _json({'exists': false});
        }
        if (request.method == 'POST' && path == '/api/sessions/import') {
          return _json({
            'ok': true,
            'imported': 1,
            'skipped': 0,
            'imported_ids': ['s-1'],
            'skipped_ids': [],
            'revision': 1,
          });
        }
        return _json({'detail': 'Not Found'}, status: 404);
      });
      addTearDown(dashboard.close);

      final client = SessionHousekeepingClient(
        dashboard,
        profile: 'work',
        newRequestId: () => 'req-fixed-1',
      );

      final stats = await client.getStats();
      expect(stats, isNotNull);
      expect(stats!.total, 12);
      expect(stats.activeStore, 9);
      expect(stats.archived, 3);
      expect(stats.messages, 340);
      expect(stats.bySource, {'gui': 7, 'cli': 5});
      expect(seen.last.uri.queryParameters['profile'], 'work');

      expect(await client.countEmptySessions(), 4);
      expect(seen.last.uri.path, '/api/sessions/empty/count');
      expect(seen.last.uri.queryParameters['profile'], 'work');

      final emptyRes = await client.deleteEmptySessions();
      expect(emptyRes.deleted, 4);
      expect(seen.last.method, 'DELETE');
      expect(seen.last.uri.path, '/api/sessions/empty');
      expect(seen.last.uri.queryParameters['profile'], 'work');

      final bulkRes = await client.bulkDeleteSessions(['s-1', 's-2', 's-live']);
      expect(bulkRes.deleted, 2);
      expect(bulkRes.skippedActive, ['s-live']);
      expect(seen.last.method, 'POST');
      expect(seen.last.uri.path, '/api/sessions/bulk-delete');
      expect(seen.last.body, {
        'ids': ['s-1', 's-2', 's-live'],
        'profile': 'work',
      });

      final preview = await client.previewPrune(
        olderThanDays: 30,
        includeArchived: true,
      );
      expect(preview.matched, 5);
      expect(preview.skippedOpen, 1);
      expect(seen.last.body, {
        'older_than_days': 30.0,
        'include_archived': true,
        'dry_run': true,
        'profile': 'work',
      });

      final pruned = await client.pruneSessions(
        olderThanDays: 30,
        includeArchived: true,
      );
      expect(pruned.removed, 5);
      expect(pruned.skippedOpen, 1);
      expect(seen.last.body, {
        'older_than_days': 30.0,
        'include_archived': true,
        'dry_run': false,
        'profile': 'work',
      });

      final exported = await client.exportSessionJson('s-1');
      expect(seen.last.method, 'GET');
      expect(seen.last.uri.path, '/api/sessions/s-1/export');
      expect(seen.last.uri.queryParameters['profile'], 'work');

      // Round-trip: parse exported single-session JSON and import it.
      final parsedSessions = parseSessionImportJson(exported);
      expect(parsedSessions, hasLength(1));
      final imported = await client.importSessions(parsedSessions);
      expect(imported.imported, 1);
      expect(imported.skipped, 0);
      expect(imported.importedIds, ['s-1']);
      expect(seen.last.method, 'POST');
      expect(seen.last.uri.path, '/api/sessions/import');
      expect(seen.last.body, {
        'request_id': 'req-fixed-1',
        'expected_revision': 0,
        'sessions': parsedSessions,
        'profile': 'work',
      });
    });

    test(
      'older gateway (404) hides stats and empty count with no throw',
      () async {
        final dashboard = _dashboard(
          (_) async => _json({'detail': 'Not Found'}, status: 404),
          profile: null,
        );
        addTearDown(dashboard.close);

        final client = SessionHousekeepingClient(dashboard);
        expect(await client.getStats(), isNull);
        expect(await client.countEmptySessions(), isNull);
        await expectLater(
          client.deleteEmptySessions(),
          throwsA(isA<SessionHousekeepingUnsupportedException>()),
        );
      },
    );

    test(
      'parseSessionImportJson accepts envelope, array, and single session',
      () {
        expect(
          parseSessionImportJson('{"id":"a","messages":[]}'),
          hasLength(1),
        );
        expect(
          parseSessionImportJson('{"sessions":[{"id":"a"},{"id":"b"}]}'),
          hasLength(2),
        );
        expect(parseSessionImportJson('[{"id":"a"},{"id":"b"}]'), hasLength(2));
        expect(() => parseSessionImportJson('{}'), throwsFormatException);
        expect(() => parseSessionImportJson('[]'), throwsFormatException);
      },
    );
  });

  group('NgSessionHousekeepingPage widget tests', () {
    Future<void> pumpPage(
      WidgetTester tester, {
      required DashboardClient dashboard,
      VoidCallback? onSessionsMutated,
      SessionExportFileSaver? saveExportFile,
      SessionImportFilePicker? pickImportFile,
      Size size = const Size(320, 700),
      double textScale = 2.0,
    }) async {
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();
      final connManager = ConnectionManager(prefs);
      final gateway = NextGenGateway(_connection(), dashboard: dashboard);
      addTearDown(gateway.dispose);

      tester.view.physicalSize = size;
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
              ).copyWith(textScaler: TextScaler.linear(textScale)),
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
            child: NgSessionHousekeepingPage(
              onSessionsMutated: onSessionsMutated,
              saveExportFile: saveExportFile ?? defaultSaveSessionExportFile,
              pickImportFile: pickImportFile ?? defaultPickSessionImportFile,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets(
      'confirms counts and reads back after delete empty, bulk delete, prune, export and import',
      (tester) async {
        var emptyCount = 3;
        var total = 5;
        var sessions = [
          {
            'id': 'chat-1',
            'title': 'Alpha chat',
            'source': 'gui',
            'message_count': 4,
            'started_at': 1700000000.0,
            'last_active': 1700000100.0,
          },
          {
            'id': 'chat-2',
            'title': 'Beta chat',
            'source': 'gui',
            'message_count': 2,
            'started_at': 1700000200.0,
            'last_active': 1700000300.0,
          },
        ];
        var statsReads = 0;
        var mutatedCallbacks = 0;
        final savedExports = <({String filename, String content})>[];

        final dashboard = _dashboard((request) async {
          final path = request.url.path;
          if (request.method == 'GET' && path == '/api/sessions/stats') {
            statsReads++;
            return _json({
              'total': total,
              'active_store': total,
              'archived': 0,
              'messages': 42,
              'by_source': {'gui': total},
            });
          }
          if (request.method == 'GET' && path == '/api/sessions/empty/count') {
            return _json({'count': emptyCount});
          }
          if (request.method == 'GET' && path == '/api/sessions') {
            return _json({'sessions': sessions, 'total': sessions.length});
          }
          if (request.method == 'DELETE' && path == '/api/sessions/empty') {
            final removed = emptyCount;
            emptyCount = 0;
            total -= removed;
            return _json({'ok': true, 'deleted': removed});
          }
          if (request.method == 'POST' && path == '/api/sessions/bulk-delete') {
            final ids = List<String>.from(
              (jsonDecode(request.body) as Map)['ids'] as List,
            );
            sessions = sessions
                .where((row) => !ids.contains(row['id']))
                .toList();
            total -= ids.length;
            return _json({
              'ok': true,
              'deleted': ids.length,
              'skipped_active': [],
            });
          }
          if (request.method == 'POST' && path == '/api/sessions/prune') {
            final body = jsonDecode(request.body) as Map;
            if (body['dry_run'] == true) {
              return _json({
                'ok': true,
                'removed': 0,
                'matched': 2,
                'skipped_open': 1,
                'sessions': [],
              });
            }
            total = 0;
            return _json({'ok': true, 'removed': 2, 'skipped_open': 1});
          }
          if (request.method == 'GET' &&
              path == '/api/sessions/chat-1/export') {
            return _json({
              'id': 'chat-1',
              'title': 'Alpha chat',
              'messages': [],
            });
          }
          if (request.method == 'GET' &&
              path == '/api/sessions/imported-1/mutation-snapshot') {
            return _json({'exists': false});
          }
          if (request.method == 'POST' && path == '/api/sessions/import') {
            total += 1;
            return _json({
              'ok': true,
              'imported': 1,
              'skipped': 0,
              'imported_ids': ['imported-1'],
              'skipped_ids': [],
              'revision': 1,
            });
          }
          return _json({'detail': 'Not Found'}, status: 404);
        });

        await pumpPage(
          tester,
          dashboard: dashboard,
          onSessionsMutated: () => mutatedCallbacks++,
          saveExportFile:
              ({required title, required filename, required content}) async {
                savedExports.add((filename: filename, content: content));
                return true;
              },
          pickImportFile: () async =>
              jsonEncode({'id': 'imported-1', 'source': 'gui', 'messages': []}),
          size: const Size(320, 720),
          textScale: 2.0,
        );

        expect(find.byKey(const ValueKey('ng-hk-stats-card')), findsOneWidget);
        expect(find.text('Delete empty chats (3)'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final listScroll = find.byType(Scrollable).first;
        Future<void> revealAndTap(Finder target, {double delta = 200}) async {
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              delta,
              scrollable: listScroll,
            );
          }
          await tester.ensureVisible(target);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(target);
        }

        // 1. Export chat-1 as JSON.
        await revealAndTap(find.byKey(const ValueKey('ng-hk-export-chat-1')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(savedExports, hasLength(1));
        expect(savedExports.single.filename, 'session-chat-1.json');

        // 2. Delete empty chats: must confirm naming count (3) and read back.
        final readsBeforeEmpty = statsReads;
        await revealAndTap(
          find.byKey(const ValueKey('ng-hk-delete-empty')),
          delta: -200,
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Delete 3 empty chats?'), findsOneWidget);
        await tester.tap(find.text('Delete'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(statsReads, greaterThan(readsBeforeEmpty));
        expect(find.text('No empty chats to delete'), findsOneWidget);
        expect(mutatedCallbacks, 1);

        // 3. Multi-select bulk delete: select 2 chats, confirm naming count 2.
        await revealAndTap(find.byKey(const ValueKey('ng-hk-check-chat-1')));
        await tester.pump(const Duration(milliseconds: 20));
        await revealAndTap(find.byKey(const ValueKey('ng-hk-check-chat-2')));
        await tester.pump(const Duration(milliseconds: 20));

        await revealAndTap(
          find.byKey(const ValueKey('ng-hk-bulk-delete')),
          delta: -200,
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Delete 2 chats?'), findsOneWidget);
        await tester.tap(find.text('Delete'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(mutatedCallbacks, 2);

        // 4. Prune by age: preview -> confirm naming matched count 2 -> prune -> read-back.
        await revealAndTap(
          find.byKey(const ValueKey('ng-hk-prune')),
          delta: -200,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final previewBtn = find.byKey(
          const ValueKey('ng-hk-prune-preview-btn'),
        );
        await tester.ensureVisible(previewBtn);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(previewBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Prune 2 chats?'), findsOneWidget);
        await tester.tap(find.text('Delete'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(mutatedCallbacks, 3);

        // 5. Import chats from JSON -> read-back.
        await revealAndTap(find.byKey(const ValueKey('ng-hk-import')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(mutatedCallbacks, 4);
      },
    );

    testWidgets('older gateway (404) shows clean unavailable state', (
      tester,
    ) async {
      final dashboard = _dashboard((request) async {
        if (request.url.path == '/api/sessions') {
          return _json({'sessions': [], 'total': 0});
        }
        return _json({'detail': 'Not Found'}, status: 404);
      });

      await pumpPage(
        tester,
        dashboard: dashboard,
        size: const Size(1280, 800),
        textScale: 1.0,
      );

      expect(find.byKey(const ValueKey('ng-hk-unavailable')), findsOneWidget);
      expect(find.text('Session housekeeping unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
