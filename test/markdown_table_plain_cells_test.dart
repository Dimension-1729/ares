// Plain table cells skip the Markdown parse; cells with any markup keep it,
// and plain cells keep the paragraph (and header strong) style.
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/rich_blocks.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 640, child: child)),
);

void main() {
  test('plain cells are words only; any markup keeps the Markdown path', () {
    for (final plain in [
      'Cedar',
      'Review the data before importing.',
      "It's 42%, roughly",
      'Café, naïve; résumé?',
      '10 = ten',
    ]) {
      expect(isPlainMarkdownTableCell(plain), isTrue, reason: plain);
    }
    for (final marked in [
      '',
      ' padded',
      'two  spaces',
      '**bold**',
      '_em_',
      '`code`',
      '[link](x)',
      'see www.example.com',
      'https://example.com',
      'a@b.com',
      r'$x$',
      r'a \| b',
      '<b>x</b>',
      '- item',
      '+ item',
      '1. first',
      '2) second',
      '# heading',
      '> quote',
      '~~gone~~',
      'a/b',
      'emoji :smile:',
      'a & b',
      'yes!',
    ]) {
      expect(isPlainMarkdownTableCell(marked), isFalse, reason: marked);
    }
  });

  testWidgets('only cells with markup are parsed as Markdown', (tester) async {
    await tester.pumpWidget(
      _app(
        const ResizableMarkdownTable(
          table: TablePiece(
            ['Project', 'Notes'],
            [
              ['Cedar', 'Plain words here'],
              ['**Maple**', 'Use `code` here'],
              ['Oak', 'Still plain'],
            ],
          ),
        ),
      ),
    );
    // 2 headers + 4 plain body cells; 2 body cells carry markup.
    expect(find.byKey(const Key('table-plain-cell')), findsNWidgets(6));
    expect(find.byType(MarkdownBody), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('plain cells keep the Markdown paragraph and strong styles', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const ResizableMarkdownTable(
          table: TablePiece(
            ['Header'],
            [
              ['Body words'],
            ],
          ),
        ),
      ),
    );
    final context = tester.element(find.byType(ResizableMarkdownTable));
    final sheet = MarkdownStyleSheet.fromTheme(Theme.of(context));
    TextStyle? styleOf(String words) {
      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        TextStyle? found;
        rich.text.visitChildren((span) {
          if (span is TextSpan && span.text == words) found = span.style;
          return found == null;
        });
        if (found != null) return found;
      }
      return null;
    }

    expect(styleOf('Body words'), sheet.p);
    expect(styleOf('Header')?.fontWeight, FontWeight.bold);
    expect(styleOf('Header')?.fontSize, sheet.p?.fontSize);
  });

  testWidgets('a caller-supplied Markdown builder still renders every cell', (
    tester,
  ) async {
    final seen = <String>[];
    await tester.pumpWidget(
      _app(
        ResizableMarkdownTable(
          table: const TablePiece(
            ['A'],
            [
              ['plain'],
            ],
          ),
          markdown: (text) {
            seen.add(text);
            return Text(text);
          },
        ),
      ),
    );
    expect(seen.toSet(), {'**A**', 'plain'});
    expect(find.byKey(const Key('table-plain-cell')), findsNothing);
  });
}
