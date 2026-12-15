// #418: the "Typeset maths (LaTeX)" switch (default on, persisted, live on
// both transitions, off = plain Markdown exactly as before), plus the
// parser/layout guarantees: prices and runs of `$` stay prose, unclosed
// display maths never swallows the rest of a streaming reply, wide maths
// scrolls instead of overflowing, and hostile input parses in linear time.
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/latex_math.dart';
import 'package:hermes_android/core/render/rich_blocks.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/markdown_prose.dart';
import 'package:hermes_android/nextgen/ui/render_settings.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

Widget _host(Widget child, {double width = 360}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: SingleChildScrollView(child: child),
      ),
    ),
  ),
);

String _shown(WidgetTester tester) => [
  for (final rich in tester.widgetList<RichText>(find.byType(RichText)))
    rich.text.toPlainText(),
].join('\n');

/// Every math node the enabled syntaxes produce for [source].
List<md.Element> _mathNodes(String source) {
  final doc = md.Document(
    blockSyntaxes: latexMarkdownBlockSyntaxes(),
    inlineSyntaxes: latexMarkdownInlineSyntaxes(),
    encodeHtml: false,
  );
  final out = <md.Element>[];
  void walk(List<md.Node>? nodes) {
    for (final node in nodes ?? const <md.Node>[]) {
      if (node is md.Element) {
        if (node.tag == 'math' || node.tag == 'mathblock') out.add(node);
        walk(node.children);
      }
    }
  }

  walk(doc.parseLines(source.split('\n')));
  return out;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    latexMathTypesetting.value = true;
  });
  tearDown(() => latexMathTypesetting.value = true);

  group('preference', () {
    test('defaults on for a fresh install', () async {
      latexMathTypesetting.value = false;
      final prefs = await SharedPreferences.getInstance();
      NextGenPreferences.load(prefs);
      expect(latexMathTypesetting.value, isTrue);
      expect(prefs.containsKey(LatexMathPreference.storageKey), isFalse);
    });

    test('persists off and on across a restart', () async {
      final prefs = await SharedPreferences.getInstance();
      await LatexMathPreference.set(prefs, false);
      expect(prefs.getBool(LatexMathPreference.storageKey), isFalse);
      latexMathTypesetting.value = true; // a fresh process
      NextGenPreferences.load(prefs);
      expect(latexMathTypesetting.value, isFalse);
      await LatexMathPreference.set(prefs, true);
      latexMathTypesetting.value = false;
      NextGenPreferences.load(prefs);
      expect(latexMathTypesetting.value, isTrue);
    });

    test('a corrupt stored value falls back to on', () async {
      SharedPreferences.setMockInitialValues({
        LatexMathPreference.storageKey: 'yes',
      });
      final prefs = await SharedPreferences.getInstance();
      latexMathTypesetting.value = false;
      NextGenPreferences.load(prefs);
      expect(latexMathTypesetting.value, isTrue);
    });
  });

  group('reply rendering', () {
    const reply = r'Area is $x^2 + y_1$ and $$\frac{a}{b}$$ costs $5 and $10.';

    testWidgets('on typesets; off is plain Markdown; flips live both ways', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const NgMarkdownProse(text: reply)));
      expect(find.byType(LatexMathView), findsNWidgets(2));
      expect(_shown(tester), isNot(contains(r'$x^2')));
      expect(_shown(tester), contains(r'costs $5 and $10.'));

      latexMathTypesetting.value = false;
      await tester.pump();
      expect(find.byType(LatexMathView), findsNothing);
      final off = _shown(tester);
      expect(off, contains(r'Area is $x^2 + y_1$ and $$\frac{a}{b}$$'));

      // Off is exactly what plain Markdown (before maths support) shows.
      await tester.pumpWidget(_host(const MarkdownBody(data: reply)));
      final plain = _shown(tester);
      expect(off, plain);

      await tester.pumpWidget(_host(const NgMarkdownProse(text: reply)));
      latexMathTypesetting.value = true;
      await tester.pump();
      expect(find.byType(LatexMathView), findsNWidgets(2));
    });

    testWidgets('MathBlock follows the switch', (tester) async {
      await tester.pumpWidget(
        _host(const MathBlock(piece: MathPiece('x^2', display: true))),
      );
      expect(find.byType(LatexMathView), findsOneWidget);
      latexMathTypesetting.value = false;
      await tester.pump();
      expect(find.byType(LatexMathView), findsNothing);
      expect(find.text(r'$$x^2$$'), findsOneWidget);
      latexMathTypesetting.value = true;
      await tester.pump();
      expect(find.byType(LatexMathView), findsOneWidget);
    });
  });

  group('settings', () {
    testWidgets('switch toggles and persists; search finds it', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);

      await tester.pumpWidget(fixture.app(category: SettingsCategory.chat));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final toggle = find.byKey(const ValueKey('ng-typeset-maths-setting'));
      // The Chat page is longer than this window; the scroll needs a frame.
      await tester.ensureVisible(toggle);
      await tester.pump();
      expect(toggle.hitTestable(), findsOneWidget);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(find.text('Typeset maths (LaTeX)'), findsOneWidget);
      expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));

      await tester.tap(toggle);
      await tester.pump();
      expect(latexMathTypesetting.value, isFalse);
      expect(prefs.getBool(LatexMathPreference.storageKey), isFalse);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      await tester.tap(toggle);
      await tester.pump();
      expect(latexMathTypesetting.value, isTrue);
      expect(prefs.getBool(LatexMathPreference.storageKey), isTrue);

      await tester.pumpWidget(fixture.app());
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.enterText(find.byType(TextField).first, 'latex');
      await tester.pump();
      expect(find.text('Typeset maths (LaTeX)'), findsWidgets);
    });

    testWidgets('no overflow at 320 px with 2x text', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 900),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: NgTypesetMathsSetting(prefs: prefs),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('parser guarantees', () {
    test('prices, runs of dollars and empty pairs are not maths', () {
      expect(_mathNodes(r'costs $5 and $10'), isEmpty);
      expect(_mathNodes(r'$5-$10 or $5/$10'), isEmpty);
      expect(_mathNodes(r'$$$$'), isEmpty);
      expect(_mathNodes(r'$$ $5 and $10 $$'), isEmpty);
      expect(_mathNodes(r'zero: $$ here'), isEmpty);
      expect(_mathNodes(r'price \$5 and $x$').single.textContent, 'x');
    });

    test('code spans and fences stay literal', () {
      expect(_mathNodes(r'Use `$x^2$` here'), isEmpty);
      expect(_mathNodes('```\n\$\$x\$\$\n```'), isEmpty);
    });

    test('inline and display maths parse', () {
      final nodes = _mathNodes(
        r'Inline $a+b$ then'
        '\n\n\$\$\n\\frac{1}{2}\n\$\$',
      );
      expect(nodes.map((n) => n.tag), ['math', 'mathblock']);
      expect(nodes.last.attributes['tex'], r'\frac{1}{2}');
    });

    test('an unclosed display block never swallows the rest', () {
      final doc = md.Document(
        blockSyntaxes: latexMarkdownBlockSyntaxes(),
        inlineSyntaxes: latexMarkdownInlineSyntaxes(),
      );
      final html = md.renderToHtml(
        doc.parseLines(
          '\$\$\nx + y\n\n**bold** and `code`\n\n- item'.split('\n'),
        ),
      );
      expect(html, contains('<strong>bold</strong>'));
      expect(html, contains('<code>code</code>'));
      expect(html, contains('<li>item</li>'));
      expect(html, isNot(contains('mathblock')));
      expect(_mathNodes('\$\$\nx + y'), isEmpty);
      expect(_mathNodes(r'streaming $x + y'), isEmpty);
    });

    test('hostile input parses in linear time', () {
      final shapes = <String, String>{
        'dollars': r'$' * 20000,
        'openers': r'$$a' * 7000,
        'pairs': r'$a $' * 5000,
        'lines': List.filled(5000, r'$$x').join('\n'),
        'escapes': r'\$' * 10000,
      };
      for (final entry in shapes.entries) {
        final watch = Stopwatch()..start();
        final nodes = _mathNodes(entry.value);
        watch.stop();
        expect(
          watch.elapsedMilliseconds,
          lessThan(2000),
          reason: '${entry.key} took ${watch.elapsedMilliseconds} ms',
        );
        if (entry.key == 'dollars') expect(nodes, isEmpty);
      }
      // Doubling the input roughly doubles the work (no quadratic blow-up).
      int timeFor(int n) {
        final watch = Stopwatch()..start();
        _mathNodes(r'$$a' * n);
        return watch.elapsedMicroseconds;
      }

      timeFor(2000); // warm up
      final small = timeFor(4000);
      final big = timeFor(16000);
      expect(big, lessThan(small * 16), reason: '4x input took $small→$big µs');
    });
  });

  group('layout', () {
    const wide =
        r'\sum_{k=0}^{n} a_k x^k + b_0 + b_1 + b_2 + b_3 + b_4 + b_5 + b_6 + b_7 + b_8 + b_9';

    testWidgets('wide display maths scrolls instead of overflowing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const NgMarkdownProse(text: '\$\$$wide\$\$'), width: 200),
      );
      expect(tester.takeException(), isNull);
      final scroll = find.ancestor(
        of: find.byType(LatexMathView),
        matching: find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
      );
      expect(scroll, findsOneWidget);
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: scroll, matching: find.byType(Scrollable)),
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
    });

    testWidgets('a reply that is only a display block renders cleanly', (
      tester,
    ) async {
      for (final text in [
        r'$$x^2$$',
        '\$\$\na_k + b_1\n\$\$',
        'Intro\n\n\$\$x^2\$\$\n\nOutro',
      ]) {
        await tester.pumpWidget(_host(NgMarkdownProse(text: text)));
        expect(tester.takeException(), isNull, reason: text);
        expect(find.byType(LatexMathView), findsOneWidget, reason: text);
      }
    });

    testWidgets('wide inline maths and MathBlock do not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NgMarkdownProse(text: 'See \$$wide\$ here'),
              MathBlock(piece: MathPiece(wide, display: true)),
              MathBlock(piece: MathPiece(wide, display: false)),
            ],
          ),
          width: 200,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(LatexMathView), findsNWidgets(3));
    });
  });
}
