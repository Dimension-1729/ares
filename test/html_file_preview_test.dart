import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';
import 'package:hermes_android/core/widgets/document_file_preview.dart';
import 'package:hermes_android/core/widgets/markdown_file_preview.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  test('HTML filename admission is exact and case insensitive', () {
    for (final name in ['page.html', 'PAGE.HTM', 'document.xhtml']) {
      expect(isHtmlFilename(name), isTrue);
      expect(isDocumentPreviewFilename(name), isTrue);
    }
    for (final name in [
      'page.html.txt',
      'page.html?url=x',
      'notes.md',
      'picture.svg',
    ]) {
      expect(isHtmlFilename(name), isFalse);
    }
    expect(isDocumentPreviewFilename('notes.md'), isTrue);
  });

  testWidgets('authorized HTML uses isolated rendered view by default', (
    tester,
  ) async {
    const source =
        '<!doctype html><html><head><style>h1{color:red}</style></head>'
        '<body><h1>Rendered document</h1><p>Public body</p>'
        '<script>fetch("https://example.invalid/")</script>'
        '<iframe src="https://example.invalid/private"></iframe></body></html>';
    await tester.pumpWidget(
      app(const DocumentFilePreview(filename: 'page.html', text: source)),
    );
    await tester.pumpAndSettle();
    final view = tester.widget<SandboxHtmlDocumentView>(
      find.byType(SandboxHtmlDocumentView),
    );
    expect(view.document.renderHtml, contains('Rendered document'));
    expect(view.document.renderHtml, contains("connect-src 'none'"));
    expect(view.document.renderHtml, isNot(contains('<iframe')));
    expect(find.byKey(const Key('html-preview-source')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('source remains available without replacing the original bytes', (
    tester,
  ) async {
    const source = '<h1>Result</h1><p>UTF-8 café 😀</p>';
    await tester.pumpWidget(app(const HtmlFilePreview(text: source)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('html-preview-source-toggle')));
    await tester.pumpAndSettle();
    final text = tester.widget<SelectableText>(
      find.byKey(const Key('html-preview-source')),
    );
    expect(text.data, source);
    expect(find.byType(SandboxHtmlDocumentView), findsNothing);
  });

  testWidgets('a replacement document resets source state and old content', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const HtmlFilePreview(text: '<h1>Old owner</h1>')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('html-preview-source-toggle')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      app(const HtmlFilePreview(text: '<h1>New owner</h1>')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('html-preview-source')), findsNothing);
    final view = tester.widget<SandboxHtmlDocumentView>(
      find.byType(SandboxHtmlDocumentView),
    );
    expect(view.document.text, contains('New owner'));
    expect(view.document.renderHtml, isNot(contains('Old owner')));
  });

  testWidgets('dense hostile markup falls back without recursive rendering', (
    tester,
  ) async {
    await tester.pumpWidget(app(HtmlFilePreview(text: '<div>' * 2050)));
    await tester.pumpAndSettle();
    expect(find.byType(SandboxHtmlDocumentView), findsNothing);
    expect(find.byKey(const Key('html-preview-source')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Markdown keeps its existing renderer', (tester) async {
    await tester.pumpWidget(
      app(const DocumentFilePreview(filename: 'README.md', text: '# Notes')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFilePreview), findsOneWidget);
    expect(find.byType(HtmlFilePreview), findsNothing);
  });
}
