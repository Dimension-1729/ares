// Issue #595 coverage for transcript text selection.
//
// Three guards live here:
//
// 1. Handle drags must extend a selection across markdown blocks (paragraph
//    -> bullet list) in both the phone and the two-pane transcript layout.
//    This is the #595 acceptance criterion and a regression guard for the
//    single-SelectionArea wiring from PR #277.
// 2. Copying a dragged partial selection must yield exactly the selected
//    text: no list marker glyphs, and nothing from outside the selection.
// 3. A select-all copy must carry no marker glyphs (bullet or number) while
//    the glyphs stay rendered. Without the NgMarkdownProse bulletBuilder
//    fix the copy yields "•bullet one...1.first item"; these tests fail on
//    main and pass with the fix.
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
    '1. first item\n2. second item\n3. third item\n\n'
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

/// True once the list item whose text starts with [prefix] reports an active
/// selection span.
bool selectionReaches(WidgetTester tester, String prefix) {
  for (final e in find.byType(RichText).evaluate()) {
    final w = e.widget as RichText;
    if (!w.text.toPlainText().startsWith(prefix)) continue;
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
  /// until the selection reaches the list item starting with [targetPrefix], and
  /// assert the selection followed across blocks.
  Future<void> dragEndIntoList(
    WidgetTester tester,
    String label, {
    String targetPrefix = "bullet one",
  }) async {
    final rich = find
        .byType(RichText)
        .evaluate()
        .firstWhere(
          (e) => (e.widget as RichText).text.toPlainText().contains(
            'Charlie line three',
          ),
        );
    final ro = rich.renderObject! as RenderParagraph;
    // The taller fixture can push the paragraph off the viewport fold; the
    // long press must land on a visible caret offset.
    ro.showOnScreen();
    await tester.pumpAndSettle();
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
      selectionReaches(tester, "bullet one"),
      isFalse,
      reason: '$label: word-only selection starts above the list',
    );

    final g = await tester.startGesture(before);
    await tester.pump();
    // Drag down step by step; the selection must reach the list at some point
    // (block heights differ per layout, so stop as soon as it does).
    var reached = false;
    for (var dy = 5.0; dy <= 200.0 && !reached; dy += 5) {
      await g.moveTo(Offset(before.dx, before.dy + dy));
      await tester.pump();
      reached = selectionReaches(tester, targetPrefix);
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(
      selectionReaches(tester, targetPrefix),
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

  /// Installs a clipboard spy and returns the list of copied texts.
  List<String> spyClipboard() {
    final clipboardLog = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardLog.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    return clipboardLog;
  }

  Future<void> tapToolbarButton(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(TextButton, label).first);
    await tester.pumpAndSettle();
  }

  testWidgets('copying a dragged partial selection excludes the markers '
      'and everything outside the selection', (tester) async {
    final clipboardLog = spyClipboard();
    await pumpChat(tester, twoPane: true);
    // End the drag inside bullet two so bullet one is fully selected and
    // everything from bullet three onward is outside the selection.
    await dragEndIntoList(tester, 'copy-drag', targetPrefix: 'bullet two');
    await tapToolbarButton(tester, 'Copy');

    expect(clipboardLog, hasLength(1));
    final copied = clipboardLog.single;
    expect(copied, contains('bullet one'));
    expect(
      copied,
      isNot(contains('•')),
      reason: 'list marker glyphs must not leak into copied text',
    );
    // A Copy path that dumped the whole message (raw markdown, like the
    // bubble copy icon) instead of the selection would show up here.
    expect(copied, isNot(contains('bullet three')));
    expect(copied, isNot(contains('Echo line after')));
  });

  testWidgets('select-all copy keeps every marker glyph out and the glyphs '
      'stay rendered', (tester) async {
    final clipboardLog = spyClipboard();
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
    ro.showOnScreen();
    await tester.pumpAndSettle();
    final target =
        ro.localToGlobal(
          ro.getOffsetForCaret(const TextPosition(offset: 2), Rect.zero),
        ) +
        const Offset(4, 8);
    await tester.longPressAt(target);
    await tester.pumpAndSettle();
    await tapToolbarButton(tester, 'Select all');
    await tapToolbarButton(tester, 'Copy');

    expect(clipboardLog, hasLength(1));
    final copied = clipboardLog.single;
    expect(copied, contains('bullet one'));
    expect(copied, contains('first item'));
    expect(
      copied,
      isNot(contains('•')),
      reason: 'unordered marker glyphs must not leak into copied text',
    );
    expect(
      copied,
      isNot(contains('1.')),
      reason: 'ordered marker glyphs must not leak into copied text',
    );
    // Disabling selection must not delete the glyphs from the transcript.
    expect(find.text('•'), findsWidgets);
    expect(find.text('1.'), findsWidgets);
    // Pin the whole ordered sequence: '1.' alone would still match a
    // zero-based off-by-one mutant rendering the list as 0./1./2..
    expect(find.text('3.'), findsWidgets);
  });
}
