// Issue #595 coverage for transcript text selection.
//
// Two guards live here:
//
// 1. Handle drags must extend a selection across markdown blocks (paragraph
//    -> bullet list) in both the phone and the two-pane transcript layout.
//    This is the #595 acceptance criterion and a regression guard for the
//    single-SelectionArea wiring from PR #277.
// 2. List markers (the bullet/number glyphs flutter_markdown renders as
//    their own one-character Text) must not be part of the selection copy.
//    Without the NgMarkdownProse bulletBuilder fix, copying a selected list
//    yields "•bullet one•bullet two"; with it the copy is clean. This test
//    fails on main and passes with the fix.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String reply =
    'Alpha line one of the reply. Bravo line two of the reply. '
    'Charlie line three of the reply. Delta line four of the reply.\n\n'
    '- bullet one\n- bullet two\n- bullet three\n\n'
    '```dart\nvoid main() {\n  print("echo");\n}\n```\n\n'
    'Echo line after the code fence closes the reply.';

/// Center of the rightmost visible selection handle's interactive rect.
Offset endHandleCenter(WidgetTester tester) {
  final handles = find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == '_SelectionHandleOverlay',
  );
  var center = Offset.zero;
  var best = -1.0;
  for (final el in handles.evaluate()) {
    for (final e
        in find
            .descendant(
              of: find.byWidgetPredicate((w) => identical(w, el.widget)),
              matching: find.byType(RawGestureDetector),
            )
            .evaluate()) {
      final ro = e.renderObject!;
      final rect = MatrixUtils.transformRect(
        ro.getTransformTo(null),
        Offset.zero & ro.paintBounds.size,
      );
      if (rect.right > best) {
        best = rect.right;
        center = rect.center;
      }
    }
  }
  return center;
}

/// True once the "bullet one" list item reports an active selection span.
bool selectionReachesBullets(WidgetTester tester) {
  for (final e in find.byType(RichText).evaluate()) {
    final w = e.widget as RichText;
    if (!w.text.toPlainText().startsWith('bullet one')) continue;
    final ro = e.renderObject! as RenderParagraph;
    if (ro.selections.isNotEmpty) return true;
  }
  return false;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpChat(WidgetTester tester, {required bool twoPane}) async {
    tester.view.physicalSize = twoPane
        ? const Size(1280, 900)
        : const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    final connection = SavedConnection(
      id: 'c1',
      label: 'Home',
      host: '127.0.0.1',
      port: 9,
      apiKey: '',
      desktopGatewayUrl: 'http://127.0.0.1:9',
      singleLogin: true,
      signInMethod: 'none',
    );
    final gateway = NextGenGateway(connection);
    final chat = NgChatController(gateway, sessionId: 's595', title: 'Sel')
      ..runtimeId = 's595'
      ..debugApplyHistory([
        for (var i = 1; i <= 8; i++) ...[
          {'role': 'user', 'content': 'Question number $i'},
          {'role': 'assistant', 'content': 'Reply number $i.'},
        ],
        {'role': 'user', 'content': 'Question nine'},
        {'role': 'assistant', 'content': reply},
      ]);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    final view = NgScope(
      connManager: ConnectionManager(prefs),
      gateway: gateway,
      connections: [connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: NgChatView(chat: chat),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: twoPane
              ? Row(
                  children: [
                    const SizedBox(
                      width: 300,
                      child: ColoredBox(color: Colors.black12),
                    ),
                    Expanded(child: view),
                  ],
                )
              : view,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // The timeline scrubber rail must be present (>=3 prompts) so the drag
    // competes with the same neighbours a real chat has.
    expect(
      find.byKey(const ValueKey('ng-timeline-scrubber')),
      findsOneWidget,
      reason: '$twoPane: scrubber rail rendered',
    );
  }

  /// Long-press a word in the reply paragraph, then drag the end handle down
  /// into the bullet list and assert the selection followed across blocks.
  Future<void> dragEndIntoList(WidgetTester tester, String label) async {
    final rich = find
        .byType(RichText)
        .evaluate()
        .firstWhere(
          (e) => (e.widget as RichText).text.toPlainText().contains(
            'Charlie line three',
          ),
        );
    final ro = rich.renderObject! as RenderParagraph;
    final text = ro.text.toPlainText();
    final local = ro.getOffsetForCaret(
      TextPosition(offset: text.indexOf('Charlie') + 3),
      Rect.zero,
    );
    final target = ro.localToGlobal(local) + const Offset(4, 8);
    await tester.longPressAt(target);
    await tester.pumpAndSettle();
    final before = endHandleCenter(tester);
    expect(
      before,
      isNot(Offset.zero),
      reason: '$label: handles shown after long press',
    );
    expect(
      selectionReachesBullets(tester),
      isFalse,
      reason: '$label: word-only selection starts above the list',
    );

    final g = await tester.startGesture(before);
    await tester.pump();
    // Drag down step by step; the selection must reach the list at some point
    // (block heights differ per layout, so stop as soon as it does).
    var reached = false;
    for (var dy = 5.0; dy <= 150.0 && !reached; dy += 5) {
      await g.moveTo(Offset(before.dx, before.dy + dy));
      await tester.pump();
      reached = selectionReachesBullets(tester);
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(
      selectionReachesBullets(tester),
      isTrue,
      reason:
          '$label: dragging the end handle down must extend the '
          'selection into the bullet list',
    );
  }

  testWidgets('phone layout: dragging the end handle extends the selection '
      'across markdown blocks', (tester) async {
    await pumpChat(tester, twoPane: false);
    await dragEndIntoList(tester, 'phone');
  });

  testWidgets('two-pane layout: dragging the end handle extends the selection '
      'across markdown blocks', (tester) async {
    await pumpChat(tester, twoPane: true);
    await dragEndIntoList(tester, 'two-pane');
  });

  testWidgets('list markers stay out of the selection copy', (tester) async {
    final clipboardLog = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardLog.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    await pumpChat(tester, twoPane: true);

    // Long-press a word in the reply, then use the selection toolbar's
    // Select all and Copy buttons.
    final e = find
        .byType(RichText)
        .evaluate()
        .firstWhere(
          (e) => (e.widget as RichText).text.toPlainText().contains(
            'Alpha line one',
          ),
        );
    final ro = e.renderObject! as RenderParagraph;
    final target =
        ro.localToGlobal(
          ro.getOffsetForCaret(const TextPosition(offset: 2), Rect.zero),
        ) +
        const Offset(4, 8);
    await tester.longPressAt(target);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Select all').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Copy').first);
    await tester.pumpAndSettle();

    expect(clipboardLog, hasLength(1));
    final copied = clipboardLog.single;
    expect(copied, contains('bullet one'));
    expect(
      copied,
      isNot(contains('•')),
      reason: 'list marker glyphs must not leak into copied text',
    );
  });
}
