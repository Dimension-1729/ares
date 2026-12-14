import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/composer_intake.dart';
import 'package:hermes_android/core/composer/inline_refs.dart';
import 'package:hermes_android/core/composer/reference_completion.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/widgets/composer_reference_assist.dart';
import 'package:hermes_android/core/widgets/slash_command_highlight.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/composer_inline_refs.dart';

Widget _wrap(Widget child, {double textScale = 1.0, Size? size}) {
  final theme = nextGenTheme(Brightness.dark, NextGenLook());
  Widget app = MaterialApp(
    locale: const Locale('en'),
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
  if (size != null || textScale != 1.0) {
    app = MediaQuery(
      data: MediaQueryData(
        size: size ?? const Size(800, 600),
        textScaler: TextScaler.linear(textScale),
      ),
      child: app,
    );
  }
  return app;
}

void main() {
  group('wire-shape parity with Hermes Desktop & Agent v1.0.0', () {
    // Contract refs:
    // - hermes-agent/apps/desktop/src/components/assistant-ui/reference-kinds.ts:138-147,201-224
    // - hermes-agent/apps/desktop/src/app/chat/composer/rich-editor.ts:113-140
    // - hermes-agent/apps/desktop/src/components/assistant-ui/directive-text.tsx:154-172,299-322
    // - hermes-agent/agent/context_references.py:108-119,171-179
    test('serialises all 8 Desktop wire kinds with backtick fencing', () {
      expect(
        serializeInlineRef(InlineRefKind.file, 'lib/main.dart'),
        '@file:`lib/main.dart`',
      );
      expect(
        serializeInlineRef(InlineRefKind.folder, 'lib/nextgen/'),
        '@folder:`lib/nextgen/`',
      );
      expect(
        serializeInlineRef(InlineRefKind.url, 'https://example.com/docs'),
        '@url:`https://example.com/docs`',
      );
      expect(
        serializeInlineRef(InlineRefKind.image, 'shots/screen (1).png'),
        '@image:`shots/screen (1).png`',
      );
      expect(
        serializeInlineRef(InlineRefKind.tool, 'search'),
        '@tool:`search`',
      );
      expect(
        serializeInlineRef(InlineRefKind.line, 'lib/main.dart:12-28'),
        '@line:`lib/main.dart:12-28`',
      );
      expect(
        serializeInlineRef(InlineRefKind.terminal, 'zsh:10-24'),
        '@terminal:`zsh:10-24`',
      );
      expect(
        serializeInlineRef(InlineRefKind.session, 'default/20260101_abc123'),
        '@session:`default/20260101_abc123`',
      );
    });

    test(
      'falls back from backticks to double and single quotes like Desktop',
      () {
        expect(quoteInlineRefValue('plain.dart'), '`plain.dart`');
        expect(quoteInlineRefValue('weird `name`.md'), '"weird `name`.md"');
        expect(
          quoteInlineRefValue('both `back` and "dbl"'),
          "'both `back` and \"dbl\"'",
        );
      },
    );

    test('parses all 8 kinds, quoted paths with spaces, and line ranges', () {
      const text =
          'Check @file:`my docs/a (1).dart` @folder:`lib/nextgen/` '
          '@url:`https://www.example.com/guide/` @image:`img.png` '
          '@tool:`web_search` @line:`src/a.ts:10-20` @terminal:`zsh:1-4` '
          '@session:`work/20260101_abc12345` and @file:`space file.py`:5-9.';
      final spans = parseInlineRefs(text);
      expect(spans.map((s) => s.kind).toList(), [
        InlineRefKind.file,
        InlineRefKind.folder,
        InlineRefKind.url,
        InlineRefKind.image,
        InlineRefKind.tool,
        InlineRefKind.line,
        InlineRefKind.terminal,
        InlineRefKind.session,
        InlineRefKind.file,
      ]);
      expect(spans[0].value, 'my docs/a (1).dart');
      expect(spans[2].value, 'https://www.example.com/guide/');
      expect(spans[7].value, 'work/20260101_abc12345');
      expect(spans[8].value, 'space file.py:5-9');
      expect(spans[8].raw, '@file:`space file.py`:5-9');
    });

    test(
      'sheds trailing prose punctuation on bare refs only, ignores emails',
      () {
        final spans = parseInlineRefs(
          'See @file:report.md, not me@file:nope or a/@session:x, and @file:`keep!.md`.',
        );
        expect(spans.length, 2);
        expect(spans[0].raw, '@file:report.md');
        expect(spans[0].value, 'report.md');
        expect(spans[1].raw, '@file:`keep!.md`');
        expect(spans[1].value, 'keep!.md');
      },
    );

    test('formats chip labels to match Desktop refChipLabel', () {
      expect(
        inlineRefDisplayLabel(InlineRefKind.file, './lib/main.dart'),
        'lib/main.dart',
      );
      expect(
        inlineRefDisplayLabel(InlineRefKind.folder, './apps/desktop/'),
        'apps/desktop/',
      );
      expect(
        inlineRefDisplayLabel(
          InlineRefKind.url,
          'https://www.hermes.dev/docs/api/',
        ),
        'hermes.dev/docs/api',
      );
      expect(inlineRefDisplayLabel(InlineRefKind.terminal, ''), 'terminal');
      expect(
        inlineRefDisplayLabel(
          InlineRefKind.session,
          'default/20260101_abcdef12345',
        ),
        '20260101…',
      );
      expect(
        inlineRefDisplayLabel(
          InlineRefKind.session,
          'default/20260101_abcdef12345',
          sessionLabelResolver: (v) =>
              v == 'default/20260101_abcdef12345' ? 'Release checklist' : null,
        ),
        'Release checklist',
      );
    });

    test(
      'formats accepted completions like Desktop hermesDirectiveFormatter',
      () {
        expect(formatSuggestionInsertForInlineChip('@file:'), '@file:');
        expect(formatSuggestionInsertForInlineChip('@session:'), '@session:');
        expect(
          formatSuggestionInsertForInlineChip('@file:lib/main.dart'),
          '@file:`lib/main.dart` ',
        );
        expect(
          formatSuggestionInsertForInlineChip('@folder:lib/nextgen/'),
          '@folder:`lib/nextgen/` ',
        );
        expect(formatSuggestionInsertForInlineChip('@diff'), '@diff ');
        expect(formatSuggestionInsertForInlineChip('@staged'), '@staged ');
        expect(
          formatSuggestionInsertForInlineChip('@researcher'),
          '@researcher ',
        );
      },
    );

    test(
      'complete.path contract shape (tui_gateway/methods_complete.py:230-283)',
      () {
        // Exact params from tui_gateway/contracts/profiles_vault_complete_foreign_subagents.py:48
        final params = pathCompletionParams(
          query: 'file',
          sessionId: 'sess-1',
          cwd: '/repo',
        );
        expect(params, {
          'word': '@file:',
          'session_id': 'sess-1',
          'cwd': '/repo',
        });
        // Exact item shape from methods_complete.py:17-18
        final parsed = parseReferenceCompletions({
          'items': [
            {
              'text': '@file:lib/app.dart',
              'display': 'app.dart',
              'meta': 'lib',
            },
            {
              'text': '@folder:lib/nextgen/',
              'display': 'nextgen/',
              'meta': 'dir',
            },
            {
              'text': '@line:lib/app.dart:10-20',
              'display': 'app.dart:10-20',
              'meta': '',
            },
          ],
        });
        expect(parsed.map((r) => (r.kind, r.insert)).toList(), [
          ('file', '@file:lib/app.dart'),
          ('folder', '@folder:lib/nextgen/'),
          ('line', '@line:lib/app.dart:10-20'),
        ]);
      },
    );
  });

  group('NgComposerController & InlineRefTextInputFormatter', () {
    testWidgets(
      'renders inline chips for all 8 kinds and keeps plainText length exact',
      (tester) async {
        const draft =
            'Review @file:`a.dart` @folder:`lib/` @url:`https://a.test` '
            '@image:`p.png` @tool:`grep` @line:`a.dart:4` '
            '@terminal:`zsh:1-2` @session:`default/s1` now';
        final controller = NgComposerController(text: draft);
        late TextSpan built;

        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) {
                built = controller.buildTextSpan(
                  context: context,
                  style: NgType.body,
                  withComposing: true,
                );
                return TextField(controller: controller);
              },
            ),
          ),
        );

        // Exact UTF-16 offset alignment invariant between backing text and span.
        expect(built.toPlainText().length, draft.length);
        expect(find.byType(NgInlineRefChip), findsNWidgets(8));
        // Draft text stays byte-for-byte the serialised wire form.
        expect(controller.text, draft);
      },
    );

    testWidgets(
      'coexists with leading /command highlight and preserves length',
      (tester) async {
        const draft = '/review @file:`lib/main.dart` please';
        final controller = NgComposerController(text: draft)
          ..resolver = (name) => name == 'review'
              ? const SlashCommandTokenInfo(
                  typed: 'review',
                  canonical: 'review',
                  description: 'Review changes',
                )
              : null;
        late TextSpan built;

        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) {
                built = controller.buildTextSpan(
                  context: context,
                  style: NgType.body,
                  withComposing: true,
                );
                return TextField(controller: controller);
              },
            ),
          ),
        );

        expect(built.toPlainText().length, draft.length);
        expect(find.byType(NgInlineRefChip), findsOneWidget);
        expect(find.text('lib/main.dart'), findsOneWidget);
      },
    );

    testWidgets('tapping remove button deletes the chip and collapses spaces', (
      tester,
    ) async {
      final controller = NgComposerController(
        text: 'See @file:`lib/main.dart` next',
      );
      await tester.pumpWidget(_wrap(TextField(controller: controller)));

      expect(find.byType(NgInlineRefChip), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('ng-inline-ref-remove-file-4')),
      );
      await tester.pump();

      expect(controller.text, 'See next');
      expect(find.byType(NgInlineRefChip), findsNothing);
    });

    test('Backspace at chip trailing edge removes the whole chip atomically', () {
      const text = 'See @file:`lib/main.dart` ok';
      final chipEnd = text.indexOf(' ok');
      final controller = NgComposerController(text: text);
      final formatter = InlineRefTextInputFormatter(controller);

      final oldValue = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: chipEnd),
      );
      // Simulate Backspace deleting the single closing backtick before chipEnd.
      final rawAfterBackspace = TextEditingValue(
        text: text.substring(0, chipEnd - 1) + text.substring(chipEnd),
        selection: TextSelection.collapsed(offset: chipEnd - 1),
      );

      final result = formatter.formatEditUpdate(oldValue, rawAfterBackspace);
      expect(result.text, 'See ok');
      expect(result.selection, const TextSelection.collapsed(offset: 4));
    });

    test('Delete at chip leading edge removes the whole chip atomically', () {
      const text = 'See @url:`https://example.com` ok';
      final chipStart = text.indexOf('@url:');
      final controller = NgComposerController(text: text);
      final formatter = InlineRefTextInputFormatter(controller);

      final oldValue = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: chipStart),
      );
      final rawAfterDelete = TextEditingValue(
        text: text.substring(0, chipStart) + text.substring(chipStart + 1),
        selection: TextSelection.collapsed(offset: chipStart),
      );

      final result = formatter.formatEditUpdate(oldValue, rawAfterDelete);
      expect(result.text, 'See ok');
      expect(result.selection, TextSelection.collapsed(offset: chipStart));
    });

    test('draft save/restore round-trips serialised text back into chips', () {
      final original = NgComposerController(
        text: 'Compare @file:`a.dart` and @session:`default/s9`',
      );
      final savedDraft = original.text;
      final restored = NgComposerController(text: savedDraft);
      final chips = restored.activeChipsFor(
        restored.value,
        withComposing: false,
      );
      expect(chips.length, 2);
      expect(chips[0].kind, InlineRefKind.file);
      expect(chips[0].value, 'a.dart');
      expect(chips[1].kind, InlineRefKind.session);
      expect(chips[1].value, 'default/s9');
    });

    test(
      'selection snaps over chips and range selection captures full wire text',
      () {
        const text = 'Hi @file:`a.dart` bye';
        final controller = NgComposerController.fromValue(
          const TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: 17), // trailing edge
          ),
        );
        // Left arrow from trailing edge (17) into chip (16) snaps to start (3).
        controller.selection = const TextSelection.collapsed(offset: 16);
        expect(controller.selection, const TextSelection.collapsed(offset: 3));

        // Right arrow from leading edge (3) into chip (4) snaps to end (17).
        controller.selection = const TextSelection.collapsed(offset: 4);
        expect(controller.selection, const TextSelection.collapsed(offset: 17));

        // Range selection partially covering chip expands to full chip so Copy
        // yields the complete serialised wire token.
        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 10,
        );
        expect(
          controller.selection,
          const TextSelection(baseOffset: 0, extentOffset: 17),
        );
        expect(
          controller.selection.textInside(controller.text),
          'Hi @file:`a.dart`',
        );
      },
    );

    testWidgets(
      'IME composing preserves underline and avoids premature chipping',
      (tester) async {
        const text = '@file:`a.dart` nihongo';
        final controller = NgComposerController.fromValue(
          const TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: TextRange(start: 15, end: 22),
          ),
        );
        late TextSpan built;
        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) {
                built = controller.buildTextSpan(
                  context: context,
                  style: NgType.body,
                  withComposing: true,
                );
                return TextField(controller: controller);
              },
            ),
          ),
        );
        expect(built.toPlainText().length, text.length);
        expect(find.byType(NgInlineRefChip), findsOneWidget);

        // Formatter never interferes with an active IME composing edit.
        final formatter = InlineRefTextInputFormatter(controller);
        const nextIme = TextEditingValue(
          text: '@file:`a.dart` nihong',
          selection: TextSelection.collapsed(offset: 21),
          composing: TextRange(start: 15, end: 21),
        );
        expect(formatter.formatEditUpdate(controller.value, nextIme), nextIme);
      },
    );

    test(
      'long-paste detection keeps working alongside InlineRefTextInputFormatter',
      () {
        const before = 'Look at @file:`a.dart` ';
        final bigPaste = 'x' * 3100;
        final controller = NgComposerController(text: before);
        final formatter = InlineRefTextInputFormatter(controller);

        const oldValue = TextEditingValue(
          text: before,
          selection: TextSelection.collapsed(offset: before.length),
        );
        final newValue = TextEditingValue(
          text: '$before$bigPaste',
          selection: TextSelection.collapsed(
            offset: before.length + bigPaste.length,
          ),
        );
        final afterRefFormatter = formatter.formatEditUpdate(
          oldValue,
          newValue,
        );
        expect(afterRefFormatter, newValue);

        final pasted = PastedChunk.detect(
          oldValue.text,
          oldValue.selection.start,
          oldValue.selection.end,
          afterRefFormatter.text,
        );
        expect(pasted, isNotNull);
        expect(pasted!.text.length, 3100);
      },
    );

    testWidgets(
      '320px phone at 2.0x text scale renders long inline chips without overflow',
      (tester) async {
        final controller = NgComposerController(
          text:
              'Inspect @file:`very/deeply/nested/workspace/directory/component_implementation.dart` '
              'and @url:`https://docs.example.com/very/long/reference/path/to/spec`',
        );
        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 320,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(controller: controller, maxLines: 6),
              ),
            ),
            size: const Size(320, 568),
            textScale: 2.0,
          ),
        );
        await tester.pump();
        expect(find.byType(NgInlineRefChip), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ComposerReferenceAssist inline-chip mode & older-gateway gating', () {
    testWidgets(
      'accepting a path completion inserts fenced chip and avoids duplicate InputChip',
      (tester) async {
        final controller = NgComposerController(text: '@fi');
        controller.selection = const TextSelection.collapsed(offset: 3);

        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                ComposerReferenceAssist(
                  controller: controller,
                  inlineChipsInEditor: true,
                  debounce: Duration.zero,
                  completePath: (query) async => const [
                    ReferenceSuggestion(
                      insert: '@file:lib/main.dart',
                      label: 'lib/main.dart',
                      meta: 'lib',
                      kind: 'file',
                    ),
                  ],
                ),
                TextField(controller: controller),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        await tester.tap(find.text('lib/main.dart'));
        await tester.pump();

        expect(controller.text, '@file:`lib/main.dart` ');
        // Rendered inline inside TextField, not duplicated as an InputChip above.
        expect(find.byType(NgInlineRefChip), findsOneWidget);
        expect(find.byType(InputChip), findsNothing);
      },
    );

    testWidgets(
      'older gateway missing complete.path (-32601) stops dialing with no throw',
      (tester) async {
        var calls = 0;
        final controller = NgComposerController(text: '@f');
        controller.selection = const TextSelection.collapsed(offset: 2);

        await tester.pumpWidget(
          _wrap(
            ComposerReferenceAssist(
              controller: controller,
              cacheScope: 'old-gw',
              inlineChipsInEditor: true,
              debounce: Duration.zero,
              completePath: (query) async {
                calls++;
                throw JsonRpcError(
                  'complete.path',
                  'Method not found',
                  code: -32601,
                );
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(calls, 1);

        // Further typing must not keep hitting the missing method on the old gateway.
        controller.value = const TextEditingValue(
          text: '@fi',
          selection: TextSelection.collapsed(offset: 3),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(calls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
