// Regression tests for issues #562 & #563: "Jump to latest" / "Jump to bottom"
// must land on the true last message, not the last prompt anchor, use a smooth
// quick scroll for nearby jumps (instant jump for >3 screens), and never bounce
// back to the bottom if the reader swipes away mid-reload or mid-animation.
import 'dart:async';
import 'dart:convert';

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

_FakeDashboard _tailServingDashboard({Completer<void>? tailGate}) =>
    _FakeDashboard((method, endpoint, query) async {
    if (endpoint == 'sessions/s1/timeline') {
      return http.Response(
        jsonEncode({
          'session_id': 's1',
          'profile': 'default',
          'entries': [
            {'row_id': 1, 'preview': 'First prompt', 'timestamp': 1},
            {'row_id': 3, 'preview': 'Second prompt', 'timestamp': 3},
            {'row_id': 5, 'preview': 'Third prompt', 'timestamp': 5},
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
      // A tall history page: the window's list must be scrollable so the
      // pre-jump offset is meaningful (issue #562 needs a non-trivial
      // landing offset to prove the pin).
      return http.Response(
        jsonEncode({
          'session_id': 's1',
          'profile': 'default',
          'messages': [
            {'id': 1, 'role': 'user', 'content': 'First prompt'},
            {
              'id': 2,
              'role': 'assistant',
              'content': 'Old reply from around page. ' * 8,
            },
            {'id': 3, 'role': 'user', 'content': 'Second prompt'},
            {'id': 4, 'role': 'assistant', 'content': 'Second reply. ' * 8},
            {'id': 5, 'role': 'user', 'content': 'Third prompt'},
            {
              'id': 6,
              'role': 'assistant',
              'content': 'Third reply in the window. ' * 8,
            },
          ],
          'pagination': {
            'row_id': 1,
            'limit': 120,
            'returned': 6,
            'order': 'oldest',
            'offset': 0,
            'total': 12,
            'has_older': false,
            'has_newer': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (endpoint == 'sessions/s1/messages') {
      // The tail page reloadTranscript() fetches: the newest turn is a
      // multi-bubble reply, so landing on the last prompt alone would leave
      // the final bubble below the fold. When a tailGate is supplied the
      // fetch stays pending until the gate completes, so a test can swipe
      // mid-reload (issue #562 bounce regression).
      if (tailGate != null) await tailGate.future;
      return http.Response(
        jsonEncode({
          'session_id': 's1',
          'profile': 'default',
          'messages': [
            {'id': 5, 'role': 'user', 'content': 'Third prompt'},
            {'id': 6, 'role': 'assistant', 'content': 'Third reply'},
            {'id': 7, 'role': 'user', 'content': 'Fourth prompt'},
            {'id': 8, 'role': 'assistant', 'content': 'Fourth reply'},
            {'id': 9, 'role': 'user', 'content': 'Fifth prompt'},
            {'id': 10, 'role': 'assistant', 'content': 'Fifth reply'},
            {'id': 11, 'role': 'user', 'content': 'Sixth prompt'},
            {
              'id': 12,
              'role': 'assistant',
              // Tall enough that a start-anchored landing would push the
              // true bottom below the fold — the distinction issue #562
              // is about.
              'content': 'Newest reply below the fold. ' * 30,
            },
          ],
          'pagination': {
            'row_id': 5,
            'limit': 120,
            'returned': 8,
            'order': 'oldest',
            'offset': 4,
            'total': 12,
            'has_older': true,
            'has_newer': false,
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
  },
);

/// Stages a session whose last turn is a multi-bubble reply, pumps the full
/// NextGen chat view, and returns the pieces both jump surfaces need.
Future<({NgChatController chat, WidgetTester t})> _stageChat(
  WidgetTester t, {
  Completer<void>? tailGate,
  List<Map<String, dynamic>>? initialHistory,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final gateway = NextGenGateway(
    _conn(),
    dashboard: _tailServingDashboard(tailGate: tailGate),
  );
  final chat = NgChatController(gateway, sessionId: 's1', title: 'Jump');
  addTearDown(gateway.dispose);
  addTearDown(chat.dispose);

  // Stage the loaded tail only: the oldest prompt (row 1) stays unloaded so
  // the scrubber rail's top tap fetches /messages/around, exactly like the
  // repro's "scroll up into a history window" step.
  chat.debugApplyHistory(
    initialHistory ??
        [
          {'id': 3, 'role': 'user', 'content': 'Second prompt'},
          {'id': 4, 'role': 'assistant', 'content': 'Second reply'},
          {'id': 5, 'role': 'user', 'content': 'Third prompt'},
          {
            'id': 6,
            'role': 'assistant',
            'content': 'Newest reply below the fold',
          },
        ],
  );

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
  return (chat: chat, t: t);
}

/// Enters the history window via the scrubber rail, the way the repro does.
Future<void> _enterHistoryWindow(WidgetTester t) async {
  await t.tapAt(
    Offset(
      t.getRect(find.byKey(const ValueKey('ng-timeline-scrubber'))).center.dx,
      t.getRect(find.byKey(const ValueKey('ng-timeline-scrubber'))).top + 10,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadMoreCaptureFonts);

  void expectNewestReplyVisible(WidgetTester t) {
    final reply = find.textContaining('Newest reply below the fold');
    expect(
      reply,
      findsOneWidget,
      reason: 'the tail reload must keep the newest bubble in the list',
    );
    final view = t.getRect(find.byKey(const ValueKey('ng-transcript')));
    final rect = t.getRect(reply);
    expect(
      rect.bottom,
      greaterThan(view.top),
      reason: 'jump-to-latest must land on the newest message, not the last '
          'prompt anchor (issue #562)',
    );
    expect(rect.top, lessThan(view.bottom));

    // The landing must pin the newest content to the BOTTOM of the chat
    // window (offset at minScrollExtent on the reverse list), not anchor
    // the start of the latest reply at the top.
    final list = t.widget<ListView>(
      find.byKey(const ValueKey('ng-transcript')),
    );
    final controller = list.controller;
    expect(controller, isNotNull, reason: 'transcript list needs a controller');
    expect(
      controller!.offset,
      controller.position.minScrollExtent,
      reason: 'jump-to-latest must pin to the bottom of the chat window, '
          'not the start of the latest reply (issue #562)',
    );
  }

  testWidgets(
    'scrubber bottom arrow clears history window and lands on the newest message while top shows slim orientation indicator only',
    (t) async {
      final staged = await _stageChat(t);
      final chat = staged.chat;
      await chat.loadTimeline();
      await t.pumpAndSettle();
      await _enterHistoryWindow(t);
      expect(chat.viewingHistoryWindow, isTrue);
      // Issue #567: the scrubber alone carries orientation, so the banner row
      // is gone and the bottom arrow remains the return-to-latest control.
      expect(
        find.byKey(const ValueKey('ng-history-window-banner')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ng-history-jump-latest')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ng-timeline-jump-to-bottom')),
        findsOneWidget,
      );

      // Scroll up inside the window so the pre-jump landing offset is
      // non-trivial — the bug is precisely that the reload keeps it.
      await t.drag(
        find.byKey(const ValueKey('ng-transcript')),
        const Offset(0, 200),
      );
      await t.pumpAndSettle();

      await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await t.pumpAndSettle();

      expect(chat.viewingHistoryWindow, isFalse);
      expect(
        find.byKey(const ValueKey('ng-history-window-banner')),
        findsNothing,
      );
      expectNewestReplyVisible(t);
    },
  );

  testWidgets(
    'scrubber dialog jump-to-latest lands on the newest message from a history window',
    (t) async {
      final staged = await _stageChat(t);
      final chat = staged.chat;
      await chat.loadTimeline();
      await t.pumpAndSettle();
      await _enterHistoryWindow(t);
      expect(chat.viewingHistoryWindow, isTrue);

      // Scroll up inside the window so the pre-jump landing offset is
      // non-trivial — the bug is precisely that the reload keeps it.
      await t.drag(
        find.byKey(const ValueKey('ng-transcript')),
        const Offset(0, 200),
      );
      await t.pumpAndSettle();

      // Open the find-in-transcript overlay from the toolbar overflow menu,
      // then its prompt-timeline button, which carries the "Jump to latest"
      // choice.
      await t.tap(find.byKey(const ValueKey('chat-tools-menu')));
      await t.pumpAndSettle();
      await t.tap(find.text('Find in transcript'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.format_list_numbered));
      await t.pumpAndSettle();

      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byIcon(Icons.vertical_align_bottom),
        ),
      );
      await t.pumpAndSettle();

      expect(chat.viewingHistoryWindow, isFalse);
      expectNewestReplyVisible(t);
    },
  );

  testWidgets(
    'bottom arrow uses smooth animateTo for nearby jumps and does not bounce when user swipes away mid-animation',
    (t) async {
      final staged = await _stageChat(
        t,
        initialHistory: [
          for (var i = 0; i < 6; i++) ...[
            {'id': i * 2 + 1, 'role': 'user', 'content': 'Prompt $i'},
            {
              'id': i * 2 + 2,
              'role': 'assistant',
              'content': 'Reply $i with enough text to scroll cleanly. ' * 10,
            },
          ],
        ],
      );
      await staged.chat.loadTimeline();
      await t.pumpAndSettle();

      final list = t.widget<ListView>(
        find.byKey(const ValueKey('ng-transcript')),
      );
      final controller = list.controller!;
      // Scroll up ~400px (well within 3 viewports) on the live tail.
      controller.jumpTo(400);
      await t.pumpAndSettle();
      expect(controller.offset, closeTo(400, 1));

      // Tap bottom arrow: mid-animation (60ms of 250ms) it should be moving
      // smoothly rather than snapping instantly to 0.
      await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      final midOffset = controller.offset;
      expect(
        midOffset,
        greaterThan(0),
        reason: 'nearby jump should animate smoothly, not jumpTo instantly',
      );
      expect(
        midOffset,
        lessThan(400),
        reason: 'smooth scroll should already be progressing toward bottom',
      );

      // User swipes away mid-animation: must not bounce back to bottom.
      await t.drag(
        find.byKey(const ValueKey('ng-transcript')),
        const Offset(0, 260),
      );
      await t.pumpAndSettle();
      expect(
        controller.offset,
        greaterThan(100),
        reason: 'swiping away mid-animation must cancel the bottom pin',
      );

      // Tapping bottom arrow again without interrupting lands smoothly at 0.
      await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await t.pumpAndSettle();
      expect(controller.offset, controller.position.minScrollExtent);
    },
  );

  testWidgets(
    'swiping away mid-reload does not bounce back to bottom when tail fetch resolves',
    (t) async {
      final tailGate = Completer<void>();
      final staged = await _stageChat(t, tailGate: tailGate);
      final chat = staged.chat;
      await chat.loadTimeline();
      await t.pumpAndSettle();
      await _enterHistoryWindow(t);
      expect(chat.viewingHistoryWindow, isTrue);

      final list = t.widget<ListView>(
        find.byKey(const ValueKey('ng-transcript')),
      );
      final controller = list.controller!;
      await t.drag(
        find.byKey(const ValueKey('ng-transcript')),
        const Offset(0, 180),
      );
      await t.pumpAndSettle();

      // Tap bottom arrow while the tail reload is gated.
      await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await t.pump();

      // Swipe further up mid-reload.
      await t.drag(
        find.byKey(const ValueKey('ng-transcript')),
        const Offset(0, 220),
      );
      await t.pump();
      final offsetBeforeResolve = controller.offset;
      expect(offsetBeforeResolve, greaterThan(0));

      // Release the reload gate: stale pin must NOT yank back to 0.
      tailGate.complete();
      await t.pumpAndSettle();
      expect(
        controller.offset,
        greaterThan(0),
        reason: 'mid-reload swipe must prevent stale bottom bounce',
      );
    },
  );

  testWidgets(
    'bottom arrow uses instant jump for very long jumps (>3 screens)',
    (t) async {
      final staged = await _stageChat(
        t,
        initialHistory: [
          for (var i = 0; i < 24; i++) ...[
            {'id': i * 2 + 1, 'role': 'user', 'content': 'Long prompt $i'},
            {
              'id': i * 2 + 2,
              'role': 'assistant',
              'content': 'Long reply $i body text to make many screens. ' * 16,
            },
          ],
        ],
      );
      await staged.chat.loadTimeline();
      await t.pumpAndSettle();

      final list = t.widget<ListView>(
        find.byKey(const ValueKey('ng-transcript')),
      );
      final controller = list.controller!;
      final farOffset = controller.position.viewportDimension * 4.5;
      controller.jumpTo(farOffset.clamp(0, controller.position.maxScrollExtent));
      await t.pumpAndSettle();
      expect(
        controller.offset,
        greaterThan(controller.position.viewportDimension * 3),
      );

      // Tapping bottom arrow across >3 viewports jumps immediately on the next
      // frame instead of taking 250ms.
      await t.tap(find.byKey(const ValueKey('ng-timeline-jump-to-bottom')));
      await t.pump();
      expect(controller.offset, controller.position.minScrollExtent);
    },
  );
}
