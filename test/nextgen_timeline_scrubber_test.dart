// Tests for Item 3: edge timeline scrubber in NextGen chat transcripts.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sticky_prompt_header.dart';
import 'package:hermes_android/nextgen/ui/timeline_scrubber.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/more_search_capture.dart';

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

class _FakeDashboard extends DashboardClient {
  _FakeDashboard(this.handler) : super(host: 'fixture.local');

  final Future<http.Response> Function(
    String method,
    String endpoint,
    Map<String, String>? query,
  )
  handler;

  @override
  Future<http.Response> apiRequest(
    String method,
    String endpoint, {
    Object? body,
    Map<String, String>? queryParameters,
    Duration timeout = ApiClient.requestTimeout,
    bool retried = false,
    bool Function()? maySend,
  }) => handler(method, endpoint, queryParameters);
}

List<NgTimelinePrompt> _prompts(int count) => [
  for (var i = 0; i < count; i++)
    NgTimelinePrompt(
      itemKey: 'u$i',
      rowId: (i + 1) * 10,
      preview: 'Prompt number ${i + 1}',
    ),
];

void main() {
  setUpAll(loadMoreCaptureFonts);
  setUp(() => nextGenHistoryLinePosition.value = NgHistoryLinePosition.right);
  tearDown(
    () => nextGenHistoryLinePosition.value = NgHistoryLinePosition.right,
  );

  test(
    'history preference has safe migration and restores all choices',
    () async {
      for (final raw in [null, false, 42, 'future-value']) {
        SharedPreferences.setMockInitialValues({
          NextGenPreferences.historyLinePositionKey: ?raw,
        });
        final prefs = await SharedPreferences.getInstance();
        NextGenPreferences.load(prefs);
        expect(nextGenHistoryLinePosition.value, NgHistoryLinePosition.right);
      }
      final prefs = await SharedPreferences.getInstance();
      for (final position in NgHistoryLinePosition.values) {
        await NextGenPreferences.setHistoryLinePosition(prefs, position);
        expect(
          prefs.getString(NextGenPreferences.historyLinePositionKey),
          position.name,
        );
        nextGenHistoryLinePosition.value = NgHistoryLinePosition.right;
        NextGenPreferences.load(prefs);
        expect(nextGenHistoryLinePosition.value, position);
      }
    },
  );

  testWidgets(
    'physical sides move hit targets and preview in RTL with safe gesture clearance',
    (t) async {
      final viewport = ValueNotifier(
        const NgTranscriptViewportState(activePromptKey: 'u1'),
      );
      addTearDown(viewport.dispose);
      final jumps = <NgTimelinePrompt>[];
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        try {
          for (final rtl in [false, true]) {
            for (final left in [false, true]) {
              await t.pumpWidget(
                MaterialApp(
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
                  home: MediaQuery(
                    data: const MediaQueryData(
                      size: Size(320, 640),
                      padding: EdgeInsets.only(left: 24),
                      systemGestureInsets: EdgeInsets.only(left: 32, right: 22),
                      textScaler: TextScaler.linear(2),
                    ),
                    child: Directionality(
                      textDirection: rtl
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: Scaffold(
                        body: SizedBox(
                          width: 320,
                          height: 640,
                          child: NgTimelineScrubber(
                            entries: _prompts(4),
                            viewportState: viewport,
                            onJump: jumps.add,
                            onLeft: left,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await t.pumpAndSettle();
              final rail = t.getRect(
                find.byKey(const ValueKey('ng-timeline-scrubber')),
              );
              if (left) {
                expect(rail.left, greaterThanOrEqualTo(40));
                expect(rail.right, lessThan(160));
              } else {
                expect(rail.right, lessThanOrEqualTo(290));
                expect(rail.left, greaterThan(160));
              }
              final count = jumps.length;
              await t.tapAt(Offset(rail.center.dx, rail.top + 12));
              await t.pump();
              expect(jumps.length, count + 1);
              final drag = await t.startGesture(
                Offset(rail.center.dx, rail.top + 12),
              );
              await drag.moveTo(Offset(rail.center.dx, rail.bottom - 12));
              await t.pump();
              final preview = t.getRect(
                find.byKey(const ValueKey('ng-timeline-scrubber-preview')),
              );
              expect(preview.left, greaterThanOrEqualTo(0));
              expect(preview.right, lessThanOrEqualTo(320));
              if (left) {
                expect(preview.left, greaterThan(rail.right));
              } else {
                expect(preview.right, lessThan(rail.left));
              }
              await drag.up();
              await t.pump();
              expect(t.takeException(), isNull);
            }
          }
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
    },
  );
  group('Pure timeline scrubber helpers', () {
    test('marker paint coordinates stay inside the 44 dp rail slot', () {
      for (final rtl in [false, true]) {
        for (final width in [8.0, 18.0, ngTimelineLatestBarWidth]) {
          final left = ngTimelineMarkerSlotLeft(
            slotWidth: ngTimelineScrubberHitWidth,
            markerWidth: width,
            rtl: rtl,
          );
          expect(left, greaterThanOrEqualTo(0));
          expect(left + width, lessThanOrEqualTo(ngTimelineScrubberHitWidth));
        }
      }
    });

    test('ngTimelineBarWidth peaks at active and focused markers', () {
      final atActive = ngTimelineBarWidth(3, 3, null);
      final neighbor = ngTimelineBarWidth(4, 3, null);
      final far = ngTimelineBarWidth(10, 3, null);
      expect(atActive, closeTo(18.0, 0.01));
      expect(neighbor, greaterThan(far));
      expect(far, closeTo(8.0, 0.01));
      expect(ngTimelineBarWidth(8, 3, 8.0), closeTo(18.0, 0.01));
    });

    test(
      'latest tick stays enlarged by width while muted at rest and uses accent when selected',
      () {
        const resting = Color(0x80999999);
        const accent = Color(0xFF2F6BF5);
        const focus = Color(0xFFFFFFFF);

        // Resting latest tick (index 9, active 1): wider than normal resting
        // (and even active), while color stays muted restingColor.
        final restingNormalWidth = ngTimelineBarWidth(5, 1, null);
        final restingLatestWidth = ngTimelineBarWidth(
          9,
          1,
          null,
          isLatest: true,
        );
        expect(restingLatestWidth, closeTo(ngTimelineLatestBarWidth, 0.01));
        expect(restingLatestWidth, greaterThan(restingNormalWidth));
        expect(
          ngTimelineBarColor(
            isActive: false,
            isFocused: false,
            isLoading: false,
            restingColor: resting,
            activeColor: accent,
            focusColor: focus,
          ),
          resting,
        );

        // Both latest and selected: accent wins on color, keeps enlarged width.
        final selectedLatestWidth = ngTimelineBarWidth(
          9,
          9,
          null,
          isLatest: true,
        );
        expect(selectedLatestWidth, closeTo(ngTimelineLatestBarWidth, 0.01));
        expect(
          ngTimelineBarColor(
            isActive: true,
            isFocused: false,
            isLoading: false,
            restingColor: resting,
            activeColor: accent,
            focusColor: focus,
          ),
          accent,
        );

        // Non-latest selected keeps normal active width and accent color,
        // visually distinct from both resting latest and selected latest.
        final selectedNormalWidth = ngTimelineBarWidth(1, 1, null);
        expect(selectedNormalWidth, closeTo(18.0, 0.01));
        expect(selectedLatestWidth, greaterThan(selectedNormalWidth));
      },
    );

    test('ngResolveActiveTimelineIndex matches itemKey then rowId', () {
      final entries = _prompts(4);
      expect(
        ngResolveActiveTimelineIndex(
          entries,
          const NgTranscriptViewportState(activePromptKey: 'u1'),
        ),
        1,
      );
      expect(
        ngResolveActiveTimelineIndex(
          entries,
          const NgTranscriptViewportState(activePromptRowId: 30),
        ),
        2,
      );
      expect(
        ngResolveActiveTimelineIndex(
          entries,
          const NgTranscriptViewportState(),
        ),
        3,
      );
    });
  });

  group('NgTimelineScrubber widget', () {
    testWidgets('is hidden when chat has fewer than three prompts', (t) async {
      final viewport = ValueNotifier(const NgTranscriptViewportState());
      addTearDown(viewport.dispose);

      for (final count in [0, 1, 2]) {
        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: NgTimelineScrubber(
                      entries: _prompts(count),
                      viewportState: viewport,
                      onJump: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pump();
        expect(
          find.byKey(const ValueKey('ng-timeline-scrubber')),
          findsNothing,
        );
      }
    });

    testWidgets(
      'supports tap, vertical drag with preview pill, semantics labels and edge clearance on touch and desktop',
      (t) async {
        final viewport = ValueNotifier(
          const NgTranscriptViewportState(activePromptKey: 'u3'),
        );
        addTearDown(viewport.dispose);
        final entries = _prompts(4);
        final jumped = <NgTimelinePrompt>[];

        // Verify touch clearance (Android) first.
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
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
                  body: Stack(
                    children: [
                      Positioned.fill(
                        child: NgTimelineScrubber(
                          entries: entries,
                          viewportState: viewport,
                          onJump: jumped.add,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();

          final rail = find.byKey(const ValueKey('ng-timeline-scrubber'));
          expect(rail, findsOneWidget);
          final railRect = t.getRect(rail);
          // Comfortable touch hit target width and clear of the back-gesture edge.
          expect(
            railRect.width,
            greaterThanOrEqualTo(ngTimelineScrubberHitWidth),
          );
          expect(
            320.0 - railRect.right,
            greaterThanOrEqualTo(ngTimelineScrubberTouchTrailingInset),
          );

          // Semantics labels for rail and individual prompt markers.
          final semHandle = t.ensureSemantics();
          try {
            expect(
              find.bySemanticsLabel(RegExp('Conversation timeline')),
              findsOneWidget,
            );
            expect(
              find.semantics.byLabel('Prompt 1 of 4: Prompt number 1'),
              findsOne,
            );
            expect(
              find.semantics.byLabel('Prompt 4 of 4: Prompt number 4'),
              findsOne,
            );
          } finally {
            semHandle.dispose();
          }

          // Tap near the top of the rail -> jumps to first prompt.
          await t.tapAt(Offset(railRect.center.dx, railRect.top + 12));
          await t.pump();
          expect(jumped.last.itemKey, 'u0');

          // Vertical drag along the rail shows the preview pill and commits on release.
          final gesture = await t.startGesture(
            Offset(railRect.center.dx, railRect.top + 12),
          );
          await gesture.moveTo(
            Offset(railRect.center.dx, railRect.bottom - 12),
          );
          await t.pump();
          expect(
            find.byKey(const ValueKey('ng-timeline-scrubber-preview')),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
          await gesture.up();
          await t.pump();
          expect(
            find.byKey(const ValueKey('ng-timeline-scrubber-preview')),
            findsNothing,
          );
          expect(jumped.last.itemKey, 'u3');

          // Desktop clearance leaves room for the scrollbar.
          debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
          await t.binding.setSurfaceSize(const Size(1280, 800));
          await t.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: nextGenTheme(Brightness.light, NextGenLook.instance),
              home: Scaffold(
                body: Stack(
                  children: [
                    Positioned.fill(
                      child: NgTimelineScrubber(
                        entries: entries,
                        viewportState: viewport,
                        onJump: jumped.add,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final desktopRect = t.getRect(rail);
          expect(
            1280.0 - desktopRect.right,
            greaterThanOrEqualTo(ngTimelineScrubberDesktopTrailingInset),
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'mounted NgChatView hides scrubber under 3 prompts and jumps to an unloaded server prompt when >= 3 prompts',
      (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await t.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => t.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final dash = _FakeDashboard((method, endpoint, query) async {
          if (endpoint == 'sessions/s1/timeline') {
            return http.Response(
              jsonEncode({
                'session_id': 's1',
                'profile': 'default',
                'entries': [
                  {'row_id': 1, 'preview': 'First old prompt', 'timestamp': 1},
                  {'row_id': 2, 'preview': 'Second prompt', 'timestamp': 2},
                  {'row_id': 3, 'preview': 'Third prompt', 'timestamp': 3},
                ],
                'pagination': {
                  'limit': 500,
                  'after_row_id': 0,
                  'returned': 3,
                  'total': 3,
                  'has_more': false,
                  'next_cursor': null,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (endpoint == 'sessions/s1/messages/around') {
            return http.Response(
              jsonEncode({
                'session_id': 's1',
                'profile': 'default',
                'messages': [
                  {'id': 1, 'role': 'user', 'content': 'First old prompt'},
                  {
                    'id': 2,
                    'role': 'assistant',
                    'content': 'Old reply from around page',
                  },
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
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'detail': 'Not Found'}),
            404,
            headers: {'content-type': 'application/json'},
          );
        });

        final capture = GlobalKey();
        final gateway = NextGenGateway(_conn(), dashboard: dash);
        final chat = NgChatController(gateway, sessionId: 's1', title: 'Rail');
        addTearDown(gateway.dispose);
        addTearDown(chat.dispose);

        // Start with only 2 loaded prompts -> scrubber hidden.
        chat.debugApplyHistory([
          {'id': 2, 'role': 'user', 'content': 'Second prompt'},
          {'id': 3, 'role': 'user', 'content': 'Third prompt'},
        ]);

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
              child: RepaintBoundary(
                key: capture,
                child: NgChatView(
                  chat: chat,
                  onOpenSidebar: () {},
                  onNewChat: () {},
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ng-timeline-scrubber')),
          findsNothing,
        );
        EdgeInsets transcriptPadding() =>
            t
                    .widget<ListView>(
                      find.byKey(const ValueKey('ng-transcript')),
                    )
                    .padding!
                as EdgeInsets;
        expect(transcriptPadding(), const EdgeInsets.fromLTRB(14, 12, 14, 12));

        // Load server timeline (3 prompts including unloaded row_id 1) -> scrubber appears.
        await chat.loadTimeline();
        await t.pumpAndSettle();

        final rail = find.byKey(const ValueKey('ng-timeline-scrubber'));
        expect(rail, findsOneWidget);
        final viewElement = find.byType(NgChatView).evaluate().single;
        final touchGutter =
            ngTimelineScrubberTouchTrailingInset + ngTimelineBottomArrowSize;
        expect(transcriptPadding().right, touchGutter);
        expect(transcriptPadding().left, 14);
        expect(t.getSize(rail).width, ngTimelineScrubberHitWidth);
        final transcriptRect = t.getRect(
          find.byKey(const ValueKey('ng-transcript')),
        );
        final contentRight = transcriptRect.right - transcriptPadding().right;
        final rightRail = t.getRect(rail);
        expect(
          rightRail.left,
          transcriptRect.right -
              ngTimelineScrubberTouchTrailingInset -
              ngTimelineScrubberHitWidth,
        );
        expect(
          transcriptRect.right - rightRail.right,
          greaterThanOrEqualTo(ngTimelineScrubberTouchTrailingInset),
        );
        final arrowRect = t.getRect(
          find.byKey(const ValueKey('ng-timeline-jump-to-bottom')),
        );
        expect(arrowRect.left, contentRight);
        expect(
          arrowRect.right,
          transcriptRect.right - ngTimelineScrubberTouchTrailingInset,
        );
        await captureMoreWidget(t, capture, 'history-right');
        await NextGenPreferences.setHistoryLinePosition(
          prefs,
          NgHistoryLinePosition.left,
        );
        await t.pumpAndSettle();
        expect(t.getRect(rail).center.dx, lessThan(180));
        expect(transcriptPadding().left, touchGutter);
        expect(transcriptPadding().right, 14);
        await captureMoreWidget(t, capture, 'history-left');
        final leftRail = t.getRect(rail);
        final contentLeft = transcriptRect.left + transcriptPadding().left;
        expect(
          leftRail.left,
          transcriptRect.left + ngTimelineScrubberTouchTrailingInset,
        );
        expect(leftRail.right, lessThanOrEqualTo(contentLeft));
        final leftArrowRect = t.getRect(
          find.byKey(const ValueKey('ng-timeline-jump-to-bottom')),
        );
        expect(
          leftArrowRect.left,
          transcriptRect.left + ngTimelineScrubberTouchTrailingInset,
        );
        expect(leftArrowRect.right, contentLeft);
        final activeDrag = await t.startGesture(
          Offset(leftRail.center.dx, leftRail.top + 12),
        );
        await activeDrag.moveTo(
          Offset(leftRail.center.dx, leftRail.bottom - 12),
        );
        await t.pump();
        expect(
          find.byKey(const ValueKey('ng-timeline-scrubber-preview')),
          findsOneWidget,
        );
        await NextGenPreferences.setHistoryLinePosition(
          prefs,
          NgHistoryLinePosition.off,
        );
        await t.pumpAndSettle();
        expect(find.byType(NgTimelineScrubber), findsNothing);
        await activeDrag.up();
        await t.pump();
        expect(transcriptPadding(), const EdgeInsets.fromLTRB(14, 12, 14, 12));
        expect(find.bySemanticsLabel('Conversation timeline'), findsNothing);
        expect(find.byType(NgChatView).evaluate().single, same(viewElement));
        expect(chat.viewingHistoryWindow, isFalse);
        await captureMoreWidget(t, capture, 'history-off');
        await NextGenPreferences.setHistoryLinePosition(
          prefs,
          NgHistoryLinePosition.right,
        );
        await t.pumpAndSettle();
        expect(rail, findsOneWidget);
        expect(transcriptPadding().right, touchGutter);
        expect(find.byType(NgChatView).evaluate().single, same(viewElement));
        final rect = t.getRect(rail);

        // Tap top of rail -> loads /messages/around for row_id 1.
        await t.tapAt(Offset(rect.left + 2, rect.top + 10));
        await t.pumpAndSettle();

        expect(chat.viewingHistoryWindow, isTrue);
        expect(find.text('Old reply from around page'), findsOneWidget);
        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets(
      'bottom arrow sits below ticks with >=48dp touch target, semantics label, and fires onJumpToBottom',
      (t) async {
        final viewport = ValueNotifier(
          const NgTranscriptViewportState(
            activePromptKey: 'u0',
            scrolledAway: true,
          ),
        );
        addTearDown(viewport.dispose);
        var bottomTaps = 0;

        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: NgTimelineScrubber(
                      entries: _prompts(4),
                      viewportState: viewport,
                      onJump: (_) {},
                      onJumpToBottom: () => bottomTaps++,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        final rail = find.byKey(const ValueKey('ng-timeline-scrubber'));
        final arrow = find.byKey(const ValueKey('ng-timeline-jump-to-bottom'));
        expect(rail, findsOneWidget);
        expect(arrow, findsOneWidget);

        final railRect = t.getRect(rail);
        final arrowRect = t.getRect(arrow);
        expect(arrowRect.width, greaterThanOrEqualTo(48.0));
        expect(arrowRect.height, greaterThanOrEqualTo(48.0));
        expect(
          arrowRect.top,
          greaterThanOrEqualTo(railRect.bottom),
          reason: 'bottom arrow must sit below the tick rail',
        );

        final semHandle = t.ensureSemantics();
        try {
          expect(find.semantics.byLabel('Jump to bottom'), findsOne);
        } finally {
          semHandle.dispose();
        }

        await t.tap(arrow);
        await t.pump();
        expect(bottomTaps, 1);

        // Screen readers (TalkBack/Switch Access) activate the outer Semantics
        // node, not the InkWell hit area; it must expose a tap action.
        final tapHandle = t.ensureSemantics();
        try {
          t.semantics.tap(find.semantics.byLabel('Jump to bottom'));
          await t.pump();
          expect(bottomTaps, 2);
        } finally {
          tapHandle.dispose();
        }
      },
    );

    testWidgets(
      'scrubber stays visible with <3 prompts when viewingHistoryWindow is true',
      (t) async {
        final viewport = ValueNotifier(const NgTranscriptViewportState());
        addTearDown(viewport.dispose);
        var jumpedBottom = false;

        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: NgTimelineScrubber(
                      entries: _prompts(2),
                      viewportState: viewport,
                      viewingHistoryWindow: true,
                      onJump: (_) {},
                      onJumpToBottom: () => jumpedBottom = true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        final arrow = find.byKey(const ValueKey('ng-timeline-jump-to-bottom'));
        expect(arrow, findsOneWidget);
        final semHandle = t.ensureSemantics();
        try {
          expect(find.semantics.byHint('Viewing earlier history'), findsOne);
        } finally {
          semHandle.dispose();
        }
        await t.tap(arrow);
        await t.pump();
        expect(jumpedBottom, isTrue);
      },
    );
  });
}
